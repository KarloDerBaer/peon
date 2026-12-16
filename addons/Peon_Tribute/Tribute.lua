-- Peon_Tribute - Tribute.lua
-- Viele Abgaben derselben wiederholbaren Quest an einem NPC hintereinander (Konzept docs/konzepte/tribute).
-- Nur gemerkte Quests werden angefasst. Ablauf je Abgabe:
--   Gespraech (GOSSIP_SHOW / QUEST_GREETING) -> Quest waehlen (offen oder verfuegbar, z. B. blaues "!")
--   QUEST_DETAIL -> AcceptQuest() (falls der NPC die Quest erst anbietet)
--   QUEST_PROGRESS -> CompleteQuest()
--   QUEST_COMPLETE -> GetQuestReward(wahl)
-- Eine Serie laeuft, bis eine Stopp-Regel greift. Schliesst der NPC nach der Abgabe das Fenster (Marcy Baker),
-- geht es beim naechsten Ansprechen von selbst weiter. Die Tribute-Taste spricht dann das Ziel an.
-- Shift haelt immer an. Einstellungen und gemerkte Quests in PeonTributeDB.
-- Ab 0.4.0 (T3, T4): Ruf der Fraktion und Belohnung (Waehrung oder Gegenstand) je Quest, Rufgrenze je Fraktion,
-- feste Belohnung je Quest bei mehreren zur Wahl.

local ADDON_NAME, ns = ...
local L = ns.L

local ARM_DELAY   = 0.3     -- erst nach dieser Zeit gilt das Fenster als geschlossen (Wechsel Gruss -> Quest)
local SERIES_IDLE = 60      -- so lange wartet eine Serie auf das naechste Ansprechen

local mod = Peon:NewModule(ADDON_NAME, {
    key      = "tribute",
    title    = "Tribute",
    db       = "PeonTributeDB",
    defaults = {
        enabled   = true,
        auto      = false,  -- beim Ansprechen automatisch starten
        chat      = true,   -- Zusammenfassung im Chat
        panel     = true,   -- Schublade am NPC-Fenster
        open      = false,  -- Schublade ausgefahren (Standard: eingefahren, nur das Logo)
        quests    = {},     -- [questID] = { title, npc, items = { { id, need, name } }, n, faction, factionID,
                            --   choice, choices = { name, ... }, rewards = { { kind, id, name, amount, icon } } }
        repLimit  = {},     -- [Fraktion] = Rufstufe (5 Freundlich bis 8 Ehrfuerchtig), bei der die Serie anhaelt
    },
    keepOnReset = { quests = true, open = true, repLimit = true },
    -- bis 0.2.0 hiess der Wert "collapsed" (Standard ausgefahren). Ab 0.3.0 startet die Schublade eingefahren.
    migrate  = function(m, acc) acc.collapsed = nil end,
    slash    = { "/tribute" },
    onSlash  = function(m, cmd, rest)
        if cmd == "liste" or cmd == "list" then
            ns.PrintList()
        elseif cmd == "vergessen" or cmd == "forget" then
            local id = tonumber(rest)
            if id then ns.Forget(id) end
        elseif cmd == "stopp" or cmd == "stop" then
            ns.Stop("user")
        else
            m:OpenOptions()
        end
    end,
})
ns.mod = mod

---------------------------------------------------------------------------
-- Zustand
---------------------------------------------------------------------------
ns.ctx = nil            -- "gossip", "greeting", "detail", "progress", "complete" oder nil (kein NPC-Fenster)
local run = nil         -- laufende Serie: { gen, count, rep, last, npc, waiting, wait, hinted }
local gen = 0
local lastProgress = nil   -- { id, items } aus dem letzten QUEST_PROGRESS (fuer "Merken" im Belohnungsfenster)
local lastComplete = nil   -- { id, t } aus dem letzten QUEST_COMPLETE (Fraktion lernen, auch bei Abgabe von Hand)

local function Known(id)
    local db = mod.db
    return db and id and db.quests[id] or nil
end
ns.Known = Known

function ns.IsRunning() return run ~= nil end
function ns.RunCount() return run and run.count or 0 end
function ns.IsWaiting() return run ~= nil and run.waiting == true end

local function Refresh()
    if ns.RefreshPanel then ns.RefreshPanel() end
    local page = mod.page
    if page and page.panel and page.panel:IsShown() then page:Refresh() end
end
ns.Refresh = Refresh

local function NpcName() return UnitName and UnitName("npc") or nil end

---------------------------------------------------------------------------
-- Ware in den Taschen
---------------------------------------------------------------------------
local function ItemCount(id)
    if C_Item and C_Item.GetItemCount then return C_Item.GetItemCount(id) or 0 end
    if GetItemCount then return GetItemCount(id) or 0 end
    return 0
end

-- Wie oft reicht die Ware noch? nil = unbekannt (Quest noch nie bis QUEST_PROGRESS gesehen)
function ns.Possible(id)
    local q = Known(id)
    if not q or not q.items or #q.items == 0 then return nil end
    local best
    for _, it in ipairs(q.items) do
        local n = math.floor(ItemCount(it.id) / math.max(1, it.need))
        if not best or n < best then best = n end
    end
    return best
end

-- verlangte Gegenstaende im Fenster QUEST_PROGRESS lesen
local function ReadRequired()
    local items = {}
    local n = GetNumQuestItems and GetNumQuestItems() or 0
    for i = 1, n do
        local name, _, need = GetQuestItemInfo("required", i)
        local link = GetQuestItemLink and GetQuestItemLink("required", i)
        local id = link and tonumber(link:match("item:(%d+)"))
        if id then items[#items + 1] = { id = id, need = need or 1, name = name } end
    end
    return items
end

local function FreeSlots()
    if not (C_Container and C_Container.GetContainerNumFreeSlots) then return 99 end
    local free = 0
    for bag = 0, (NUM_BAG_SLOTS or 4) do
        local n, family = C_Container.GetContainerNumFreeSlots(bag)
        if (family or 0) == 0 then free = free + (n or 0) end
    end
    return free
end

---------------------------------------------------------------------------
-- Ruf der Fraktion (T3). Die Fraktion kennt das Modul aus der Rufmeldung im Chat (Name),
-- die ID sucht es einmal in der Ruf-Liste und merkt sie an der Quest.
---------------------------------------------------------------------------
local function RepData(id)
    local R = rawget(_G, "C_Reputation")
    if R and R.GetFactionDataByID then
        local ok, d = pcall(R.GetFactionDataByID, id)
        if ok and type(d) == "table" and d.name then return d end
    end
    local GetInfo = rawget(_G, "GetFactionInfoByID")
    if GetInfo then
        local name, _, reaction, low, high, cur = GetInfo(id)
        if name then
            return { name = name, factionID = id, reaction = reaction, currentReactionThreshold = low,
                     nextReactionThreshold = high, currentStanding = cur }
        end
    end
    return nil
end

local function FindFactionID(name)
    local R = rawget(_G, "C_Reputation")
    if R and R.GetWatchedFactionData then
        local ok, d = pcall(R.GetWatchedFactionData)
        if ok and type(d) == "table" and d.name == name and d.factionID then return d.factionID end
    end
    local n = (R and R.GetNumFactions and R.GetNumFactions()) or (GetNumFactions and GetNumFactions()) or 0
    for i = 1, n do
        local fname, id
        if R and R.GetFactionDataByIndex then
            local ok, d = pcall(R.GetFactionDataByIndex, i)
            if ok and type(d) == "table" then fname, id = d.name, d.factionID end
        elseif GetFactionInfo then
            local r = { GetFactionInfo(i) }
            fname, id = r[1], r[14]
        end
        if fname == name and id then return id end
    end
    return nil
end

function ns.StandingLabel(reaction)
    if not reaction then return "?" end
    return rawget(_G, "FACTION_STANDING_LABEL" .. reaction) or L["STANDING_" .. reaction] or tostring(reaction)
end

-- Ruf zu einer gemerkten Quest: { name, reaction, label, value, span } oder nil (Fraktion noch unbekannt)
-- value/span: Stand innerhalb der Stufe, span 0 = hoechste Stufe
function ns.RepInfo(q)
    if not (q and q.faction) then return nil end
    if not q.factionID then q.factionID = FindFactionID(q.faction) end
    local d = q.factionID and RepData(q.factionID)
    if not d then return nil end
    local low, high, cur = tonumber(d.currentReactionThreshold), tonumber(d.nextReactionThreshold), tonumber(d.currentStanding)
    local info = { name = d.name, reaction = d.reaction, label = ns.StandingLabel(d.reaction), value = 0, span = 0 }
    if low and high and cur and high > low then info.value, info.span = cur - low, high - low end
    return info
end

-- Rufgrenze der Fraktion erreicht? (Grenze in db.repLimit, 0 oder nil = keine)
function ns.RepReached(q)
    local limit = q and q.faction and mod.db.repLimit[q.faction]
    if not limit or limit == 0 then return false end
    local info = ns.RepInfo(q)
    return info ~= nil and (info.reaction or 0) >= limit
end

---------------------------------------------------------------------------
-- Belohnung (T3): Waehrung oder feste Gegenstaende aus dem Fenster QUEST_COMPLETE.
-- Bei mehreren Belohnungen zur Wahl merkt sich das Modul die Namen fuer die Einstellungen.
---------------------------------------------------------------------------
local function ReadRewards()
    local list = {}
    local nCur = GetNumRewardCurrencies and GetNumRewardCurrencies() or 0
    local QO = rawget(_G, "C_QuestOffer")
    for i = 1, nCur do
        local e
        if QO and QO.GetQuestRewardCurrencyInfo then
            local ok, info = pcall(QO.GetQuestRewardCurrencyInfo, "reward", i)
            if ok and type(info) == "table" and info.name then
                e = { kind = "currency", id = info.currencyID, name = info.name, icon = info.texture,
                      amount = info.totalRewardAmount or info.baseRewardAmount or 0 }
            end
        end
        if not e and GetQuestCurrencyInfo then
            local name, icon, amount = GetQuestCurrencyInfo("reward", i)
            if name then
                local id = GetQuestCurrencyID and GetQuestCurrencyID("reward", i)
                e = { kind = "currency", id = id, name = name, icon = icon, amount = amount or 0 }
            end
        end
        if e then list[#list + 1] = e end
    end
    for i = 1, (GetNumQuestRewards and GetNumQuestRewards() or 0) do
        local name, icon, amount = GetQuestItemInfo("reward", i)
        local link = GetQuestItemLink and GetQuestItemLink("reward", i)
        local id = link and tonumber(link:match("item:(%d+)"))
        if name then list[#list + 1] = { kind = "item", id = id, name = name, icon = icon, amount = amount or 1 } end
    end
    return list
end

local function ReadChoices()
    local list = {}
    for i = 1, (GetNumQuestChoices and GetNumQuestChoices() or 0) do
        list[i] = (GetQuestItemInfo("choice", i)) or ("#" .. i)
    end
    return list
end

-- Wie viel hat der Charakter von dieser Belohnung? nil = unbekannt
function ns.Owned(r)
    if not (r and r.id) then return nil end
    if r.kind == "currency" then
        local CI = rawget(_G, "C_CurrencyInfo")
        if not (CI and CI.GetCurrencyInfo) then return nil end
        local ok, info = pcall(CI.GetCurrencyInfo, r.id)
        return ok and type(info) == "table" and info.quantity or nil
    end
    return ItemCount(r.id)
end

---------------------------------------------------------------------------
-- Quests im Gespraech oder Gruss des NPC
---------------------------------------------------------------------------
-- Liste { id, title, active, complete, index }: offene Quests zuerst, dann verfuegbare
local function NpcQuests()
    local list = {}
    if ns.ctx == "gossip" and C_GossipInfo then
        for _, info in ipairs(C_GossipInfo.GetActiveQuests and C_GossipInfo.GetActiveQuests() or {}) do
            list[#list + 1] = { id = info.questID, title = info.title, active = true, complete = info.isComplete }
        end
        for _, info in ipairs(C_GossipInfo.GetAvailableQuests and C_GossipInfo.GetAvailableQuests() or {}) do
            list[#list + 1] = { id = info.questID, title = info.title, active = false }
        end
    elseif ns.ctx == "greeting" then
        for i = 1, (GetNumActiveQuests and GetNumActiveQuests() or 0) do
            local title, complete = GetActiveTitle(i)
            local id = GetActiveQuestID and GetActiveQuestID(i)
            list[#list + 1] = { id = id, title = title, active = true, complete = complete, index = i }
        end
        for i = 1, (GetNumAvailableQuests and GetNumAvailableQuests() or 0) do
            local id = GetAvailableQuestInfo and select(5, GetAvailableQuestInfo(i))
            local title = GetAvailableTitle and GetAvailableTitle(i)
            list[#list + 1] = { id = id, title = title, active = false, index = i }
        end
    end
    return list
end

local function FindKnown()
    for _, e in ipairs(NpcQuests()) do
        if Known(e.id) then return e end
    end
    return nil
end

local function Select(e)
    mod:Dbg(("Waehle %d (%s)"):format(e.id, e.active and "offen" or "verfuegbar"))
    if ns.ctx == "gossip" then
        if e.active then C_GossipInfo.SelectActiveQuest(e.id) else C_GossipInfo.SelectAvailableQuest(e.id) end
    else
        if e.active then SelectActiveQuest(e.index) else SelectAvailableQuest(e.index) end
    end
end

-- Welche Quest gehoert zum offenen Fenster? Rueckgabe: { id, title, known } oder nil
function ns.Current()
    local ctx = ns.ctx
    if ctx == "progress" or ctx == "complete" or ctx == "detail" then
        local id = GetQuestID and GetQuestID()
        if not id or id == 0 then return nil end
        if ctx == "detail" and not Known(id) then return nil end
        return { id = id, title = GetTitleText and GetTitleText() or ("#" .. id), known = Known(id) ~= nil }
    elseif ctx == "gossip" or ctx == "greeting" then
        local e = FindKnown()
        if e then return { id = e.id, title = e.title, known = true } end
    end
    return nil
end

---------------------------------------------------------------------------
-- Merken und Vergessen
---------------------------------------------------------------------------
function ns.Remember()
    local cur = ns.Current()
    if not cur or cur.known then return false end
    local q = { title = cur.title, npc = NpcName() or "?", n = 0, items = {} }
    if ns.ctx == "complete" then
        q.rewards = ReadRewards()
        if (GetNumQuestChoices and GetNumQuestChoices() or 0) > 1 then q.choices = ReadChoices() end
    end
    if ns.ctx == "progress" then
        q.items = ReadRequired()
    elseif lastProgress and lastProgress.id == cur.id then
        q.items = lastProgress.items
    end
    mod.db.quests[cur.id] = q
    mod:Print(L.MSG_REMEMBERED:format(q.title))
    mod:Dbg(("Merken %d %s, %d Gegenstaende"):format(cur.id, q.title, #q.items))
    Refresh()
    return true
end

function ns.Forget(id)
    local q = Known(id)
    if not q then return false end
    mod.db.quests[id] = nil
    mod:Print(L.MSG_FORGOTTEN:format(q.title or ("#" .. id)))
    Refresh()
    return true
end

function ns.PrintList()
    local ids = {}
    for id in pairs(mod.db.quests) do ids[#ids + 1] = id end
    if #ids == 0 then mod:Print(L.MSG_LIST_EMPTY) return end
    table.sort(ids)
    mod:Print(L.MSG_LIST_HDR)
    for _, id in ipairs(ids) do
        local q = mod.db.quests[id]
        print(L.MSG_LIST_LINE:format(q.title or "?", id, q.npc or "?", q.n or 0))
    end
end

---------------------------------------------------------------------------
-- Tribute-Taste: solange die Serie auf das naechste Ansprechen wartet, spricht sie das Ziel an
-- (Blizzards Befehl INTERACTTARGET ueber eine Ueberschreibung der Taste, nur ausserhalb des Kampfs)
---------------------------------------------------------------------------
local keyOwner = CreateFrame("Frame")
local armed = false

local function StepKeys()
    if not GetBindingKey then return {} end
    return { GetBindingKey("PEON_TRIBUTE_STEP") }
end

local function Arm()
    if armed or not SetOverrideBinding then return end
    if InCombatLockdown and InCombatLockdown() then return end
    for _, k in ipairs(StepKeys()) do
        SetOverrideBinding(keyOwner, true, k, "INTERACTTARGET")
        armed = true
    end
    if armed then mod:Dbg("Taste spricht das Ziel an") end
end

local function Disarm()
    if not armed then return end
    if InCombatLockdown and InCombatLockdown() then return end
    ClearOverrideBindings(keyOwner)
    armed = false
end
ns.IsArmed = function() return armed end

---------------------------------------------------------------------------
-- Serie: Start, Stopp, Ende
---------------------------------------------------------------------------
local function StopText(reason)
    return L.MSG_STOPPED:format(L["STOP_" .. reason:upper()] or reason)
end

local QUIET = { closed = true, none = true }

local function Finish(reason)
    if not run then return end
    local r = run
    run = nil
    gen = gen + 1
    Disarm()
    mod:Dbg(("Ende nach %d Abgaben, Grund %s"):format(r.count, tostring(reason)))
    -- Ware alle nach mindestens einer Abgabe ist das normale Ende, kein Halt
    if reason == "items" and r.count > 0 then reason = "none" end
    if mod.db.chat and r.count > 0 then
        local parts = { r.count == 1 and L.MSG_DONE1 or L.MSG_DONE:format(r.count) }
        for faction, amount in pairs(r.rep) do parts[#parts + 1] = L.MSG_REP:format(amount, faction) end
        for _, g in ipairs(r.got) do parts[#parts + 1] = L.MSG_GOT:format(g.amount, g.name) end
        if reason and not QUIET[reason] then parts[#parts + 1] = StopText(reason) end
        mod:Print(table.concat(parts, ", "))
    elseif reason and not QUIET[reason] then
        mod:Print(StopText(reason))
    end
    Refresh()
end

function ns.Stop(reason)
    if run then Finish(reason or "user") end
end

function ns.Start()
    if not (mod.db and mod.db.enabled) then return false end
    if run then return true end
    if not ns.ctx then mod:Print(L.MSG_NO_NPC) return false end
    gen = gen + 1
    run = { gen = gen, count = 0, rep = {}, got = {}, npc = NpcName(), wait = 0 }
    mod:Dbg("Start bei " .. tostring(run.npc))
    Refresh()
    ns.Step()
    return true
end

---------------------------------------------------------------------------
-- Ein Schritt je nach offenem Fenster. Rueckgabe: true, wenn etwas getan wurde.
---------------------------------------------------------------------------
local function Halt(reason)
    if run then Finish(reason) else mod:Print(StopText(reason)) end
    return false
end

function ns.Step(fromKey)
    local db = mod.db
    if not (db and db.enabled) then return false end
    if Peon.InCombat and Peon.InCombat() then return Halt("combat") end
    if run and IsShiftKeyDown and IsShiftKeyDown() then return Halt("shift") end
    local ctx = ns.ctx
    if not ctx then
        if fromKey then mod:Print(L.MSG_NO_NPC) end
        return false
    end

    if ctx == "gossip" or ctx == "greeting" then
        local e = FindKnown()
        if not e then return Halt("none") end
        if (e.active and not e.complete) or ns.Possible(e.id) == 0 then return Halt("items") end
        if ns.RepReached(Known(e.id)) then return Halt("rep") end
        Select(e)
        return true
    end

    local id = GetQuestID and GetQuestID()
    local q = Known(id)
    if not q then return false end     -- fremde Quest: nichts anfassen

    if ctx == "detail" then
        if ns.Possible(id) == 0 then return Halt("items") end
        if ns.RepReached(q) then return Halt("rep") end
        mod:Dbg("Annehmen " .. id)
        AcceptQuest()
        return true
    elseif ctx == "progress" then
        if not IsQuestCompletable() then return Halt("items") end
        if ns.RepReached(q) then return Halt("rep") end
        mod:Dbg("Abgeben " .. id)
        CompleteQuest()
        return true
    elseif ctx == "complete" then
        local choices = GetNumQuestChoices and GetNumQuestChoices() or 0
        local choice = 0
        if choices == 1 then
            choice = 1
        elseif choices > 1 then
            if not (q.choice and q.choice <= choices) then return Halt("choice") end
            choice = q.choice
        end
        local rewards = GetNumQuestRewards and GetNumQuestRewards() or 0
        if (rewards > 0 or choices > 0) and FreeSlots() == 0 then return Halt("bags") end
        mod:Dbg(("Belohnung %d, Wahl %d"):format(id, choice))
        -- erst zaehlen, dann abgeben: die naechsten Ereignisse koennen schon waehrend GetQuestReward kommen
        q.n = (q.n or 0) + 1
        if run then
            run.count = run.count + 1; run.last = id
            local got = {}
            for _, r in ipairs(q.rewards or {}) do
                if r.kind == "currency" or (r.kind == "item" and choices <= 1) then got[#got + 1] = r end
            end
            if choices > 1 and q.choices and q.choices[choice] then got[#got + 1] = { name = q.choices[choice], amount = 1 } end
            for _, r in ipairs(got) do
                local e
                for _, x in ipairs(run.got) do if x.name == r.name then e = x end end
                if not e then e = { name = r.name, amount = 0 }; run.got[#run.got + 1] = e end
                e.amount = e.amount + (r.amount or 0)
            end
        end
        lastProgress = nil
        GetQuestReward(choice)
        return true
    end
    return false
end

-- fuer die Tastenbelegung (Bindings.xml). Ohne Serie geht jeder Druck genau einen Schritt weiter.
-- Wartet die Serie auf das naechste Ansprechen, ist die Taste auf "Mit Ziel interagieren" umgelegt.
function PeonTribute_Step()
    ns.Step(true)
end

---------------------------------------------------------------------------
-- Ereignisse
---------------------------------------------------------------------------
local function OnDialog(ctx)
    ns.ctx = ctx
    if ctx == "progress" then
        local id = GetQuestID and GetQuestID()
        local items = ReadRequired()
        lastProgress = { id = id, items = items }
        local q = Known(id)
        if q and #items > 0 then q.items = items end      -- Anforderungen immer frisch halten
    elseif ctx == "complete" then
        local id = GetQuestID and GetQuestID()
        lastComplete = { id = id, t = GetTime() }
        local q = Known(id)
        if q then
            q.rewards = ReadRewards()
            if (GetNumQuestChoices and GetNumQuestChoices() or 0) > 1 then q.choices = ReadChoices() end
        end
    end
    -- anderer NPC: die Serie gehoert zum ersten NPC und endet still
    if run and run.npc and NpcName() and NpcName() ~= run.npc then Finish("none") end
    if run then
        run.waiting = false
        Disarm()
    end
    Refresh()
    if not (mod.db and mod.db.enabled) then return end
    if run then
        ns.Step()
    elseif mod.db.auto and (ctx == "gossip" or ctx == "greeting") and ns.Current()
        and not (IsShiftKeyDown and IsShiftKeyDown()) then
        ns.Start()
    end
end

-- kinds: welche Fenster dieses Ereignis schliesst (GOSSIP_CLOSED kann nach QUEST_PROGRESS kommen)
local function OnClosed(kinds)
    if not kinds[ns.ctx or ""] then return end
    ns.ctx = nil
    Refresh()
    if not run then return end
    -- Die Serie wartet auf das naechste Ansprechen desselben NPC
    run.waiting = true
    run.wait = run.wait + 1
    local g, w = run.gen, run.wait
    C_Timer.After(ARM_DELAY, function()
        if not (run and run.gen == g and run.wait == w and run.waiting) then return end
        Arm()
        if run.count > 0 and not run.hinted then
            run.hinted = true
            local key = StepKeys()[1]
            local keyText = key and L.MSG_NEXT_KEY:format(GetBindingText and GetBindingText(key) or key) or ""
            mod:Print(L.MSG_NEXT:format(run.npc or "NPC", keyText))
        end
    end)
    C_Timer.After(SERIES_IDLE, function()
        if run and run.gen == g and run.wait == w and run.waiting then Finish("closed") end
    end)
end

-- Rufmeldung im Chat in ein Suchmuster umwandeln ("%s" -> Fraktion, "%d" -> Menge)
local repPattern
local function RepPattern()
    if repPattern ~= nil then return repPattern end
    local s = FACTION_STANDING_INCREASED
    if type(s) ~= "string" then repPattern = false return false end
    s = s:gsub("%%%d%$", "%%")                                   -- %1$s -> %s
    s = s:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1")             -- Sonderzeichen schuetzen
    s = s:gsub("%%s", "(.-)"):gsub("%%d", "(%%d+)")
    repPattern = "^" .. s
    return repPattern
end

function ns.OnFactionMsg(msg)
    if type(msg) ~= "string" then return end
    local p = RepPattern()
    if not p then return end
    local faction, amount = msg:match(p)
    if not faction then return end
    amount = tonumber(amount) or 0
    if run then run.rep[faction] = (run.rep[faction] or 0) + amount end
    -- Rufmeldung kurz nach einer Abgabe gehoert zu dieser Quest (spaetere Meldungen, z. B. aus Kaempfen, nicht)
    local recent = lastComplete and GetTime() - lastComplete.t < 5 and lastComplete.id
    local q = Known(run and run.last or recent)
    if q and q.faction ~= faction then q.faction, q.factionID = faction, nil; Refresh() end
end

mod:On("INIT", function()
    if ns.CreateOptions then mod:Call("Options", ns.CreateOptions) end
end)
mod:On("COMBAT_START", function() ns.Stop("combat"); Disarm() end)
mod:On("COMBAT_END", Disarm)
mod:On("CHANGED", function()
    if not mod.db.enabled then ns.Stop("user") end
    Refresh()
end)

mod:RegisterEvent("GOSSIP_SHOW", function() OnDialog("gossip") end)
mod:RegisterEvent("QUEST_GREETING", function() OnDialog("greeting") end)
mod:RegisterEvent("QUEST_DETAIL", function() OnDialog("detail") end)
mod:RegisterEvent("QUEST_PROGRESS", function() OnDialog("progress") end)
mod:RegisterEvent("QUEST_COMPLETE", function() OnDialog("complete") end)
local GOSSIP_KINDS = { gossip = true }
local QUEST_KINDS = { greeting = true, progress = true, complete = true, detail = true }
mod:RegisterEvent("GOSSIP_CLOSED", function() OnClosed(GOSSIP_KINDS) end)
mod:RegisterEvent("QUEST_FINISHED", function() OnClosed(QUEST_KINDS) end)
mod:RegisterEvent("CHAT_MSG_COMBAT_FACTION_CHANGE", function(_, msg) ns.OnFactionMsg(msg) end)
mod:RegisterEvent("BAG_UPDATE_DELAYED", function() if ns.ctx then Refresh() end end)
mod:RegisterEvent("UPDATE_FACTION", function() if ns.ctx then Refresh() end end)
mod:RegisterEvent("CURRENCY_DISPLAY_UPDATE", function() if ns.ctx then Refresh() end end)

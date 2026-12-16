-- Peon_Tribute - Options.lua
-- Optionsseite unter Einstellungen > AddOns > Peon > Tribute (Bausteine aus dem Peon-Kern).
-- Links: Allgemein. Rechts (ab 0.4.0, T4): Liste der gemerkten Quests. Fuer die gewaehlte Quest
-- feste Belohnung, Rufgrenze ihrer Fraktion und Knopf "Vergessen".

local ADDON_NAME, ns = ...
local L = ns.L

-- Rufstufen fuer die Grenze (Reaktion des Spiels: 5 Freundlich bis 8 Ehrfuerchtig)
local LIMITS = { 5, 6, 7, 8 }

function ns.CreateOptions()
    local mod = ns.mod
    if mod.page then return end
    local page = mod:NewOptionsPage({ desc = L.DESC })
    local sel     -- gewaehlte Quest (ID)

    local function Sel() return sel and mod.db.quests[sel] or nil end

    local left = page:Column(16, -60)
    page:Add(left, page:Header(L.HDR_MAIN), 6)
    page:Add(left, page:Check("enabled", L.ENABLED), 20)
    local ctls = {
        page:Add(left, page:Check("auto", L.AUTO, L.AUTO_HINT), 20),
        page:Add(left, page:Check("chat", L.CHAT), 20),
        page:Add(left, page:Check("panel", L.PANEL), 20),
    }

    -- Gemerkte Quests
    local right = page:Column(330, -60)
    page:Add(right, page:Header(L.HDR_QUESTS), 6)
    local listC = page:Add(right, page:List({
        columns = {
            { key = "title", title = L.COL_QUEST, width = 128 },
            { key = "npc",   title = L.COL_NPC,   width = 74 },
            { key = "n",     title = L.COL_N,     width = 50, align = "RIGHT" },
        },
        rows = 6, sortKey = "title", emptyText = L.LIST_EMPTY,
        onClick = function(_, item) sel = item.id; page:Refresh() end,
    }), 8)
    local list = listC.list

    local detail = page:Add(right, page:Text(function()
        local q = Sel()
        if not q then return L.SEL_NONE end
        local ware = {}
        for _, it in ipairs(q.items or {}) do ware[#ware + 1] = ("%d x %s"):format(it.need or 1, it.name or ("#" .. tostring(it.id))) end
        local parts = { L.SEL_WARE:format(#ware > 0 and table.concat(ware, ", ") or "?") }
        local rep = ns.RepInfo(q)
        if rep then
            parts[#parts + 1] = L.SEL_REP:format(rep.name, rep.label)
        else
            parts[#parts + 1] = q.faction and L.SEL_REP:format(q.faction, "?") or L.SEL_REP_UNK
        end
        local r = q.rewards and q.rewards[1]
        if r then parts[#parts + 1] = L.SEL_REWARD:format(r.name or "?", r.amount or 0) end
        return table.concat(parts, "\n")
    end), 10)

    -- feste Belohnung, wenn die Quest mehrere zur Wahl hat (0 = anhalten und selbst waehlen)
    local choiceC = page:Add(right, page:Dropdown("choice", L.CHOICE, function()
        local opts = { { 0, L.CHOICE_NONE } }
        local q = Sel()
        for i, name in ipairs(q and q.choices or {}) do opts[#opts + 1] = { i, name } end
        return opts
    end, L.CHOICE_HINT, {
        get = function() local q = Sel() return q and (q.choice or 0) or nil end,
        set = function(v) local q = Sel() if q then q.choice = (v ~= 0) and v or nil end end,
        empty = function() return Sel() and L.CHOICE_NONE or "" end,
    }), 10)

    -- Rufgrenze der Fraktion (gilt fuer alle Quests dieser Fraktion)
    local limitC = page:Add(right, page:Dropdown("repLimit", L.LIMIT, function()
        local opts = { { 0, L.LIMIT_NONE } }
        for _, r in ipairs(LIMITS) do opts[#opts + 1] = { r, ns.StandingLabel(r) } end
        return opts
    end, L.LIMIT_HINT, {
        get = function()
            local q = Sel()
            if not (q and q.faction) then return nil end
            return mod.db.repLimit[q.faction] or 0
        end,
        set = function(v)
            local q = Sel()
            if not (q and q.faction) then return end
            mod.db.repLimit[q.faction] = (v ~= 0) and v or nil
        end,
        empty = function() return Sel() and L.LIMIT_UNK or "" end,
    }), 10)

    local forgetC = page:Add(right, page:Button(L.BTN_FORGET, function()
        if sel and ns.Forget(sel) then sel = nil; page:Refresh() end
    end, L.FORGET_HINT), 10)
    ns.optionsCtl = { list = list, choice = choiceC, limit = limitC, forget = forgetC, detail = detail,
                      select = function(id) sel = id; page:Refresh() end }

    page:AddResetButton(L.SLASH_HINT, left, right)

    page.onRefresh = function()
        local db = mod.db
        if not db then return end
        for _, c in ipairs(ctls) do c:SetAlpha(db.enabled and 1 or 0.4) end
        -- Liste neu aus den gemerkten Quests
        local rows, pick = {}, nil
        for id, q in pairs(db.quests) do
            local r = { id = id, title = q.title or ("#" .. id), npc = q.npc or "?", n = q.n or 0 }
            rows[#rows + 1] = r
            if id == sel then pick = r end
        end
        if not pick then sel = nil end
        list:SetData(rows)
        if pick then list:Select(pick) end
        local q = Sel()
        choiceC:SetAlpha((q and q.choices and #q.choices > 1) and 1 or 0.4)
        limitC:SetAlpha((q and q.faction) and 1 or 0.4)
        forgetC:SetAlpha(q and 1 or 0.4)
    end

    page:Register()
end

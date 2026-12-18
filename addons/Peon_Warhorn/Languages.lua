-- Peon_Warhorn - Languages.lua
-- Ab 0.8.0 (Wunsch KarloDerBaer, Konzept docs/konzepte/warhorn/Peon_Warhorn_Sprachen.md, S1):
-- Fluestertexte in mehreren Sprachen. Hier stehen die mitgelieferten Woerter fuer Deutsch und Englisch,
-- unabhaengig von der Sprache des Spiels, und die Regeln, welcher Wert gilt:
--   1. eigener Eintrag in PeonWarhornDB.whisper.words[Sprache]
--   2. ist die Sprache die des Spiels: Name aus dem Spiel (Klassen, Aktivitaeten)
--   3. mitgeliefert in Lang.BUILTIN[Sprache]
--   4. Englisch (fuer eigene Sprachen, bis man sie fuellt)
--   5. Name des Spiels
-- Die Namen der Aktivitaeten stammen aus /warhorn aktivitaeten (0.7.1) und der Liste
-- docs/konzepte/warhorn/Peon_Warhorn_Aktivitaeten.md (Schluessel ist die ID der Aktivitaet).

local ADDON_NAME, ns = ...
local L = ns.L
local mod = ns.mod

local Lang = {}
ns.Lang = Lang

Lang.MAX = 5            -- hoechstens so viele Sprachen
Lang.LIST_MAX = 4       -- ab so vielen Aktivitaeten "und n weitere" (wie Search.LIST_MAX)
Lang.FORMS = { "char", "male", "female" }   -- Form der Klasse: passend zum Charakter, immer maennlich, immer weiblich

local ACTS_DE = {
    [796] = "Höhlen des Wehklagens",
    [797] = "Scholomance",
    [799] = "Todesminen",
    [800] = "Burg Shadowfang",
    [801] = "Blackfathom-Tiefe",
    [802] = "Verlies von Stormwind",
    [803] = "Gnomeregan",
    [804] = "Kral von Razorfen",
    [805] = "Scharlachrotes Kloster - Friedhof",
    [806] = "Hügel von Razorfen",
    [807] = "Uldaman",
    [808] = "Zul'Farrak",
    [809] = "Maraudon",
    [810] = "Versunkener Tempel",
    [811] = "Blackrocktiefen",
    [812] = "Untere Blackrockspitze",
    [813] = "Düsterbruch (Ost)",
    [814] = "Düsterbruch (West)",
    [815] = "Düsterbruch (Nord)",
    [816] = "Stratholme (Haupttor)",
    [827] = "Scharlachrotes Kloster - Waffenkammer",
    [828] = "Scharlachrotes Kloster - Kathedrale",
    [829] = "Scharlachrotes Kloster - Bibliothek",
    [837] = "Obere Blackrockspitze",
    [838] = "Onyxias Hort",
    [853] = "Wald von Elwynn",
    [854] = "Westfall",
    [855] = "Dämmerwald",
    [856] = "Dun Morogh",
    [857] = "Loch Modan",
    [858] = "Sumpfland",
    [859] = "Schlingendorntal",
    [860] = "Verwüstete Lande",
    [861] = "Sümpfe des Elends",
    [862] = "Rotkammgebirge",
    [863] = "Brennende Steppe",
    [864] = "Sengende Schlucht",
    [865] = "Ödland",
    [866] = "Arathihochland",
    [867] = "Vorgebirge von Hillsbrad",
    [868] = "Hinterland",
    [869] = "Westliche Pestländer",
    [870] = "Östliche Pestländer",
    [871] = "Tirisfal",
    [872] = "Silberwald",
    [873] = "Alteracgebirge",
    [874] = "Durotar",
    [875] = "Mulgore",
    [876] = "Brachland",
    [877] = "Steinkrallengebirge",
    [878] = "Tausend Nadeln",
    [879] = "Desolace",
    [880] = "Feralas",
    [881] = "Marschen von Dustwallow",
    [882] = "Tanaris",
    [883] = "Un'Goro-Krater",
    [884] = "Silithus",
    [885] = "Teldrassil",
    [886] = "Dunkelküste",
    [887] = "Ashenvale",
    [888] = "Teufelswald",
    [889] = "Azshara",
    [890] = "Winterspring",
    [924] = "Warsongschlucht",
    [930] = "Arathibecken",
    [932] = "Alteractal",
    [1064] = "Benutzerdefiniert",
    [1603] = "Stratholme (Dienstbotentor)",
    [1978] = "Terrasse des Formers",
    [1979] = "Schwarzschlundfeste",
    [1980] = "Gefängnis von Alcaz",
    [1981] = "Ausgrabungsstätte: Sumpfland",
    [1982] = "Ruinen von Lordaeron",
    [1983] = "Dalaran",
    [1984] = "Halle der Thanen",
    [1985] = "Die Versunkene Stadt",
    [1986] = "Feste Krol'dok",
    [1987] = "Hyjalgipfel",
    [1988] = "Die Tiefengrabhügel",
    [1989] = "Flusslande",
    [1990] = "Die Insel Zephras",
    [1991] = "Hyjal",
    [1992] = "Darkspear-Inseln",
}

local ACTS_EN = {
    [796] = "Wailing Caverns",
    [797] = "Scholomance",
    [799] = "The Deadmines",
    [800] = "Shadowfang Keep",
    [801] = "Blackfathom Deeps",
    [802] = "The Stockade",
    [803] = "Gnomeregan",
    [804] = "Razorfen Kraul",
    [805] = "Scarlet Monastery - Graveyard",
    [806] = "Razorfen Downs",
    [807] = "Uldaman",
    [808] = "Zul'Farrak",
    [809] = "Maraudon",
    [810] = "Sunken Temple",
    [811] = "Blackrock Depths",
    [812] = "Lower Blackrock Spire",
    [813] = "Dire Maul (East)",
    [814] = "Dire Maul (West)",
    [815] = "Dire Maul (North)",
    [816] = "Stratholme (Main Gate)",
    [827] = "Scarlet Monastery - Armory",
    [828] = "Scarlet Monastery - Cathedral",
    [829] = "Scarlet Monastery - Library",
    [837] = "Upper Blackrock Spire",
    [838] = "Onyxia's Lair",
    [853] = "Elwynn Forest",
    [854] = "Westfall",
    [855] = "Duskwood",
    [856] = "Dun Morogh",
    [857] = "Loch Modan",
    [858] = "Wetlands",
    [859] = "Stranglethorn Vale",
    [860] = "Blasted Lands",
    [861] = "Swamp of Sorrows",
    [862] = "Redridge Mountains",
    [863] = "Burning Steppes",
    [864] = "Searing Gorge",
    [865] = "Badlands",
    [866] = "Arathi Highlands",
    [867] = "Hillsbrad Foothills",
    [868] = "The Hinterlands",
    [869] = "Western Plaguelands",
    [870] = "Eastern Plaguelands",
    [871] = "Tirisfal Glades",
    [872] = "Silverpine Forest",
    [873] = "Alterac Mountains",
    [874] = "Durotar",
    [875] = "Mulgore",
    [876] = "The Barrens",
    [877] = "Stonetalon Mountains",
    [878] = "Thousand Needles",
    [879] = "Desolace",
    [880] = "Feralas",
    [881] = "Dustwallow Marsh",
    [882] = "Tanaris",
    [883] = "Un'Goro Crater",
    [884] = "Silithus",
    [885] = "Teldrassil",
    [886] = "Darkshore",
    [887] = "Ashenvale",
    [888] = "Felwood",
    [889] = "Azshara",
    [890] = "Winterspring",
    [924] = "Warsong Gulch",
    [930] = "Arathi Basin",
    [932] = "Alterac Valley",
    [1064] = "Custom",
    [1603] = "Stratholme (Service Entrance)",
    [1978] = "Shaper's Terrace",
    [1979] = "Blackmaw Hold",
    [1980] = "Alcaz Prison",
    [1981] = "Excavation Site",
    [1982] = "Ruins of Lordaeron",
    [1983] = "City of Dalaran",
    [1984] = "Hall of Thanes",
    [1985] = "The Drowned City",
    [1986] = "Krol'dok Stronghold",
    [1987] = "Hyjal Summit",
    [1988] = "The Barrow Deeps",
    [1989] = "Riverglades",
    [1990] = "Zephras Isle",
    [1991] = "Mount Hyjal",
    [1992] = "Darkspear Islands",
}

-- Kuerzel gelten fuer Deutsch und Englisch gleich (KarloDerBaer, 17.12.2026)
local SHORT = {
    [796] = "WC",
    [797] = "Scholo",
    [799] = "DM",
    [800] = "SFK",
    [801] = "BFD",
    [802] = "Stocks",
    [803] = "Gnomer",
    [804] = "RFK",
    [805] = "SM GY",
    [806] = "RFD",
    [807] = "Ulda",
    [808] = "ZF",
    [809] = "Mara",
    [810] = "ST",
    [811] = "BRD",
    [812] = "LBRS",
    [813] = "DM East",
    [814] = "DM West",
    [815] = "DM North",
    [816] = "Strat Live",
    [827] = "SM Arms",
    [828] = "SM Cath",
    [829] = "SM Lib",
    [837] = "UBRS",
    [838] = "Ony",
    [853] = "Elwynn",
    [859] = "STV",
    [862] = "Redridge",
    [867] = "Hillsbrad",
    [868] = "Hinterlands",
    [869] = "WPL",
    [870] = "EPL",
    [871] = "Tirisfal",
    [872] = "Silverpine",
    [876] = "Barrens",
    [877] = "Stonetalon",
    [881] = "Dustwallow",
    [883] = "Un'Goro",
    [924] = "WSG",
    [930] = "AB",
    [932] = "AV",
    [1603] = "Strat UD",
    [1991] = "Hyjal",
}

Lang.BUILTIN = {
    de = {
        name = "Deutsch",
        classM = { WARRIOR = "Krieger", PALADIN = "Paladin", HUNTER = "Jäger", ROGUE = "Schurke", PRIEST = "Priester",
                   SHAMAN = "Schamane", MAGE = "Magier", WARLOCK = "Hexenmeister", DRUID = "Druide" },
        classF = { WARRIOR = "Kriegerin", PALADIN = "Paladin", HUNTER = "Jägerin", ROGUE = "Schurkin", PRIEST = "Priesterin",
                   SHAMAN = "Schamanin", MAGE = "Magierin", WARLOCK = "Hexenmeisterin", DRUID = "Druidin" },
        roles = { tank = "Tank", healer = "Heiler", dps = "DD" },
        listAnd = " und ", listMore = "%d weitere", roleSep = "/",
        acts = ACTS_DE, short = SHORT,
        templates = {
            group = "Hallo {name}, ich würde gern als {rolle} mit in {aktivitaet} kommen ({klasse}, Stufe {stufe}).",
            player = "Hallo {name}, wir suchen noch einen {suchrolle} für {aktivitaet}. Lust mitzukommen?",
            quick = "Hi {name}, {rolle} ({klasse}, {stufe}) für {kuerzel}, noch Platz?",
            raid = "Hallo {name}, ich würde mich gern eurem Schlachtzug in {aktivitaet} anschließen. {klasse}, Stufe {stufe}, spiele {rolle}.",
            raidInvite = "Hallo {name}, unser Schlachtzug für {aktivitaet} sucht noch einen {suchrolle}. Hast du Interesse?",
            quest = "Hallo {name}, hast du Lust, in {aktivitaet} zusammen zu questen? Ich bin {klasse}, Stufe {stufe}.",
            bg = "Hallo {name}, wir gehen gleich {kuerzel}. Kommst du mit?",
            full = "Danke {name}, wir sind leider schon voll. Viel Glück bei der Suche!",
            thanks = "Danke für die Gruppe, {name}! Hat Spaß gemacht.",
        },
    },
    en = {
        name = "English",
        classM = { WARRIOR = "Warrior", PALADIN = "Paladin", HUNTER = "Hunter", ROGUE = "Rogue", PRIEST = "Priest",
                   SHAMAN = "Shaman", MAGE = "Mage", WARLOCK = "Warlock", DRUID = "Druid" },
        roles = { tank = "Tank", healer = "Healer", dps = "DPS" },
        listAnd = " and ", listMore = "%d more", roleSep = "/",
        acts = ACTS_EN, short = SHORT,
        templates = {
            group = "Hi {name}, I would like to join for {aktivitaet} as {rolle} ({klasse}, level {stufe}).",
            player = "Hi {name}, we are still looking for a {suchrolle} for {aktivitaet}. Want to join?",
            quick = "Hi {name}, {rolle} ({klasse}, {stufe}) for {kuerzel}, any spot left?",
            raid = "Hi {name}, I would like to join your raid for {aktivitaet}. {klasse}, level {stufe}, playing {rolle}.",
            raidInvite = "Hi {name}, our raid for {aktivitaet} still needs a {suchrolle}. Are you interested?",
            quest = "Hi {name}, want to quest together in {aktivitaet}? I am a {klasse}, level {stufe}.",
            bg = "Hi {name}, we are queuing for {kuerzel} soon. Want to join?",
            full = "Thanks {name}, sorry, we are full already. Good luck with your search!",
            thanks = "Thanks for the group, {name}! That was fun.",
        },
    },
}
-- ab 0.10.0: mitgelieferte Vorlagen in dieser Reihenfolge, Name aus Locales.lua (Sprache des Spiels).
-- Die ersten beiden sind die Standardvorlagen fuer Gruppen und Mitspieler.
Lang.TEMPLATES = {
    { "group", "TPL_GROUP_NAME" }, { "player", "TPL_PLAYER_NAME" }, { "quick", "TPL_QUICK_NAME" },
    { "raid", "TPL_RAID_NAME" }, { "raidInvite", "TPL_RAIDINVITE_NAME" }, { "quest", "TPL_QUEST_NAME" },
    { "bg", "TPL_BG_NAME" }, { "full", "TPL_FULL_NAME" }, { "thanks", "TPL_THANKS_NAME" },
}
Lang.TEMPLATE_SET = 2   -- Stand der mitgelieferten Vorlagen (1 = bis 0.9 nur group und player)

-- Englisch: weibliche Form gleich der maennlichen
Lang.BUILTIN.en.classF = Lang.BUILTIN.en.classM

---------------------------------------------------------------------------
-- Sprachen
---------------------------------------------------------------------------
-- Sprache des Spiels als Kuerzel: deDE -> de, enUS/enGB -> en
function Lang.Game()
    local loc = GetLocale and GetLocale() or "enUS"
    if type(loc) ~= "string" or #loc < 2 then return "en" end
    return loc:sub(1, 2):lower()
end

-- Kuerzel einer Sprache pruefen: nur a-z, 2 bis 5 Zeichen
function Lang.CleanKey(k)
    if type(k) ~= "string" then return nil end
    k = k:lower():gsub("[^a-z]", "")
    if #k < 2 or #k > 5 then return nil end
    return k
end

local function W()
    local db = mod.db
    return db and type(db.whisper) == "table" and db.whisper or {}
end

-- eingeschaltete Sprachen in ihrer Reihenfolge
function Lang.List()
    local l = W().langs
    if type(l) == "table" and #l > 0 then return l end
    return { Lang.Game() }
end

function Lang.Has(lang)
    for _, k in ipairs(Lang.List()) do if k == lang then return true end end
    return false
end

-- Standardsprache (Shift+Doppelklick, Fluesterfenster)
function Lang.Default()
    local d = W().lang
    if type(d) == "string" and Lang.Has(d) then return d end
    return Lang.List()[1]
end

-- zweite Sprache (Alt+Shift+Doppelklick): die erste eingeschaltete, die nicht die Standardsprache ist
function Lang.Second()
    local d = Lang.Default()
    for _, k in ipairs(Lang.List()) do if k ~= d then return k end end
    return d
end

function Lang.Name(lang)
    local b = Lang.BUILTIN[lang]
    if b then return b.name end
    local n = W().langNames
    if type(n) == "table" and type(n[lang]) == "string" and n[lang] ~= "" then return n[lang] end
    return type(lang) == "string" and lang:upper() or "?"
end

-- Standardwerte und Uebernahme alter Einstellungen (aus Whisper.InitDefaults)
function Lang.InitDefaults(w)
    local game = Lang.Game()
    local list, seen = {}, {}
    for _, k in ipairs(type(w.langs) == "table" and w.langs or {}) do
        k = Lang.CleanKey(k)
        if k and not seen[k] and #list < Lang.MAX then seen[k] = true; list[#list + 1] = k end
    end
    if #list == 0 then
        list[1] = game
        if game ~= "en" then list[2] = "en" else list[2] = "de" end
    end
    w.langs = list
    local found = false
    for _, k in ipairs(list) do if k == w.lang then found = true end end
    if not found then w.lang = list[1] end
    if type(w.langNames) ~= "table" then w.langNames = {} end
    if type(w.words) ~= "table" then w.words = {} end
    for k, v in pairs(w.words) do
        if type(k) ~= "string" or type(v) ~= "table" then w.words[k] = nil end
    end
end

---------------------------------------------------------------------------
-- Woerter
---------------------------------------------------------------------------
-- eigene Woerter einer Sprache (anlegen mit create)
function Lang.Own(lang, create)
    local w = W()
    if type(w.words) ~= "table" then
        if not create then return nil end
        w.words = {}
    end
    local t = w.words[lang]
    if type(t) ~= "table" then
        if not create then return nil end
        t = {}
        w.words[lang] = t
    end
    return t
end

local function OwnValue(lang, group, key)
    local o = Lang.Own(lang)
    local g = o and (group and o[group] or o)
    local v = type(g) == "table" and g[key]
    if type(v) == "string" and strtrim(v) ~= "" then return v end
    return nil
end

-- eigenen Wert setzen, leer = mitgelieferter Wert
function Lang.SetOwn(lang, group, key, text)
    if type(lang) ~= "string" then return end
    text = type(text) == "string" and text or ""
    local o = Lang.Own(lang, true)
    local g = o
    if group then
        if type(o[group]) ~= "table" then o[group] = {} end
        g = o[group]
    end
    if strtrim(text) == "" then g[key] = nil else g[key] = text end
end

local function Builtin(lang, group, key)
    local b = Lang.BUILTIN[lang]
    local g = b and b[group]
    local v = type(g) == "table" and g[key]
    if type(v) == "string" and v ~= "" then return v end
    return nil
end

-- Wort einer Rolle (tank, healer, dps)
function Lang.RoleDefault(lang, key)
    local v = Builtin(lang, "roles", key)
    if v then return v end
    if lang == Lang.Game() then
        if key == "dps" then return L.PH_DPS_DEFAULT end
        return L[({ tank = "ROLE_TANK", healer = "ROLE_HEALER", dps = "ROLE_DPS" })[key]] or key
    end
    return Builtin("en", "roles", key) or key
end

function Lang.RoleWord(lang, key)
    local own = OwnValue(lang, "roles", key)
    if own then return strtrim(own) end
    return Lang.RoleDefault(lang, key)
end

-- Fuellwoerter: listAnd, listMore, roleSep
local GAME_WORD = { listAnd = "LIST_AND", listMore = "LIST_MORE" }
function Lang.WordDefault(lang, key)
    local b = Lang.BUILTIN[lang]
    if b and type(b[key]) == "string" then return b[key] end
    if lang == Lang.Game() and GAME_WORD[key] and L[GAME_WORD[key]] then return L[GAME_WORD[key]] end
    return Lang.BUILTIN.en[key]
end

function Lang.Word(lang, key)
    local o = Lang.Own(lang)
    local v = o and o[key]
    if type(v) == "string" and v ~= "" then
        if key ~= "listMore" or v:find("%d", 1, true) then return v end
    end
    return Lang.WordDefault(lang, key)
end

-- Form der Klasse: "char" (passend zum Charakter), "male", "female"
function Lang.ClassForm(lang)
    local o = Lang.Own(lang)
    local f = o and o.classForm
    if f == "male" or f == "female" then return f end
    return "char"
end

function Lang.SetClassForm(lang, form)
    local o = Lang.Own(lang, true)
    o.classForm = (form == "male" or form == "female") and form or nil
end

local function IsFemale()
    return UnitSex and UnitSex("player") == 3 or false
end

-- Klassenname ohne eigenen Eintrag (female: weibliche Form)
function Lang.ClassDefault(lang, token, female)
    local group = female and "classF" or "classM"
    if lang == Lang.Game() then
        local names = rawget(_G, female and "LOCALIZED_CLASS_NAMES_FEMALE" or "LOCALIZED_CLASS_NAMES_MALE")
        local v = type(names) == "table" and names[token]
        if type(v) == "string" and v ~= "" then return v end
    end
    local v = Builtin(lang, group, token) or Builtin("en", group, token)
    if v then return v end
    if ns.Window and ns.Window.ClassName then return ns.Window.ClassName(token) end
    return tostring(token or "?")
end

function Lang.ClassName(lang, token, female)
    local group = female and "classF" or "classM"
    local own = OwnValue(lang, group, token)
    if own then return own end
    return Lang.ClassDefault(lang, token, female)
end

-- Klasse fuer {klasse}: Form nach Einstellung
function Lang.MyClassName(lang, token)
    local form = Lang.ClassForm(lang)
    local female = form == "female" or (form == "char" and IsFemale())
    return Lang.ClassName(lang, token, female)
end

-- Aktivitaeten
local function GameActivityName(id)
    return ns.Search and ns.Search.ActivityName(id) or tostring(id)
end

function Lang.ActivityDefault(lang, id)
    if lang == Lang.Game() then
        local n = GameActivityName(id)
        if n ~= tostring(id) then return n end
    end
    return Builtin(lang, "acts", id) or Builtin("en", "acts", id) or GameActivityName(id)
end

function Lang.ActivityName(lang, id)
    return OwnValue(lang, "acts", id) or Lang.ActivityDefault(lang, id)
end

-- Kuerzel ohne eigenen Eintrag (nil = keins, dann der ausgeschriebene Name)
function Lang.ShortDefault(lang, id)
    return Builtin(lang, "short", id) or Builtin("en", "short", id)
end

function Lang.ActivityShort(lang, id)
    return OwnValue(lang, "short", id) or Lang.ShortDefault(lang, id) or Lang.ActivityName(lang, id)
end

-- mehrere Aktivitaeten als Aufzaehlung ("A, B und C", ab LIST_MAX "und n weitere")
function Lang.ActivityList(lang, ids, short)
    if type(ids) ~= "table" or Peon.IsSecret(ids) then return "" end
    local names = {}
    for _, id in ipairs(ids) do
        if type(id) == "number" and not Peon.IsSecret(id) then
            names[#names + 1] = short and Lang.ActivityShort(lang, id) or Lang.ActivityName(lang, id)
        end
    end
    local n = #names
    if n == 0 then return "" end
    if n == 1 then return names[1] end
    local andWord = Lang.Word(lang, "listAnd")
    if n > Lang.LIST_MAX then
        local first = {}
        for i = 1, Lang.LIST_MAX - 1 do first[i] = names[i] end
        return table.concat(first, ", ") .. andWord .. Lang.Word(lang, "listMore"):format(n - (Lang.LIST_MAX - 1))
    end
    return table.concat(names, ", ", 1, n - 1) .. andWord .. names[n]
end

---------------------------------------------------------------------------
-- ab 0.9.0 (S3): Sprachen verwalten, fuer das Fenster "Platzhalter und Sprachen" (Placeholders.lua)
---------------------------------------------------------------------------
Lang.CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }

local function Langs()
    local w = W()
    if type(w.langs) ~= "table" then w.langs = {} end
    return w.langs
end

-- eigene Sprache: weder mitgeliefert noch die des Spiels (nur diese lassen sich umbenennen und loeschen)
function Lang.IsOwn(lang)
    return type(lang) == "string" and not Lang.BUILTIN[lang] and lang ~= Lang.Game()
end

-- alle bekannten Sprachen: eingeschaltete in ihrer Reihenfolge, dann ausgeschaltete
function Lang.Known()
    local out, seen = {}, {}
    local function Add(k) if type(k) == "string" and not seen[k] then seen[k] = true; out[#out + 1] = k end end
    for _, k in ipairs(Lang.List()) do Add(k) end
    Add(Lang.Game())
    Add("de")
    Add("en")
    local names, keys = W().langNames, {}
    if type(names) == "table" then for k in pairs(names) do keys[#keys + 1] = k end end
    table.sort(keys)
    for _, k in ipairs(keys) do Add(k) end
    return out
end

function Lang.SetDefault(lang)
    if Lang.Has(lang) then W().lang = lang end
end

-- in der Reihenfolge verschieben (dir -1 nach links, 1 nach rechts)
function Lang.Move(lang, dir)
    local l = Langs()
    for i, k in ipairs(l) do
        if k == lang then
            local j = i + dir
            if j >= 1 and j <= #l then l[i], l[j] = l[j], l[i]; return true end
            return false
        end
    end
    return false
end

function Lang.Enable(lang)
    lang = Lang.CleanKey(lang)
    if not lang or Lang.Has(lang) then return false end
    local l = Langs()
    if #l >= Lang.MAX then return false end
    l[#l + 1] = lang
    return true
end

-- ausschalten: die Texte bleiben, die letzte Sprache bleibt immer an
function Lang.Disable(lang)
    local l = Langs()
    if #l <= 1 then return false end
    for i, k in ipairs(l) do
        if k == lang then
            table.remove(l, i)
            if W().lang == lang then W().lang = l[1] end
            return true
        end
    end
    return false
end

-- neue Sprache (Kuerzel a-z, 2 bis 5 Zeichen). Ist sie schon bekannt, wird sie nur eingeschaltet.
function Lang.Add(key, name)
    key = Lang.CleanKey(key)
    if not key or Lang.Has(key) or #Langs() >= Lang.MAX then return nil end
    name = type(name) == "string" and strtrim(name) or ""
    if Lang.IsOwn(key) then
        local names = W().langNames
        if type(names) ~= "table" then names = {}; W().langNames = names end
        if name ~= "" then names[key] = name:sub(1, 20)
        elseif type(names[key]) ~= "string" then names[key] = key:upper() end
    end
    Lang.Enable(key)
    return key
end

function Lang.Rename(lang, name)
    name = type(name) == "string" and strtrim(name) or ""
    if not Lang.IsOwn(lang) or name == "" then return false end
    if type(W().langNames) ~= "table" then W().langNames = {} end
    W().langNames[lang] = name:sub(1, 20)
    return true
end

-- eigene Sprache ganz loeschen: Name, Woerter und alle Texte in dieser Sprache
function Lang.Delete(lang)
    if not Lang.IsOwn(lang) then return false end
    if Lang.Has(lang) and #Langs() <= 1 then return false end
    for i, k in ipairs(Langs()) do if k == lang then table.remove(Langs(), i) break end end
    local w = W()
    if w.lang == lang then w.lang = Langs()[1] end
    if type(w.langNames) == "table" then w.langNames[lang] = nil end
    if type(w.words) == "table" then w.words[lang] = nil end
    for _, list in ipairs({ w.templates, w.vars }) do
        for _, t in ipairs(type(list) == "table" and list or {}) do
            if type(t) == "table" and type(t.texts) == "table" then t.texts[lang] = nil end
        end
    end
    return true
end

-- Bereich einer Sprache auf die Vorgaben zuruecksetzen
Lang.AREA_KEYS = {
    roles = { "roles" },
    classes = { "classM", "classF", "classForm" },
    acts = { "acts", "short" },
    words = { "listAnd", "listMore", "roleSep" },
}
function Lang.ResetArea(lang, area)
    local o = Lang.Own(lang)
    if not o then return end
    for _, k in ipairs(Lang.AREA_KEYS[area] or {}) do o[k] = nil end
end

-- eigener Wert ohne Vorgabe (fuer die Felder im Fenster), "" = keiner
function Lang.OwnText(lang, group, key)
    local o = Lang.Own(lang)
    local g = o and (group and o[group] or o)
    local v = type(g) == "table" and g[key]
    return type(v) == "string" and v or ""
end

-- alle Aktivitaeten einer Kategorie (0 = alle), ohne Filter nach Stufe, in der Reihenfolge des Spiels
function Lang.ActivityIDs(cat)
    local out, seen = {}, {}
    local api = C_LFGList
    local function Add(id) if type(id) == "number" and not Peon.IsSecret(id) and not seen[id] then seen[id] = true; out[#out + 1] = id end end
    local cats = {}
    if cat and cat > 0 then cats = { cat }
    elseif api and type(api.GetAvailableCategories) == "function" then
        local ok, c = pcall(api.GetAvailableCategories)
        if ok and type(c) == "table" and not Peon.IsSecret(c) then cats = c end
    end
    for _, c in ipairs(cats) do
        if api and type(api.GetAvailableActivities) == "function" then
            local ok, ids = pcall(api.GetAvailableActivities, c)
            if ok and type(ids) == "table" and not Peon.IsSecret(ids) then for _, id in ipairs(ids) do Add(id) end end
        end
    end
    -- ohne Spiel (oder ohne Treffer bei "alle"): die mitgelieferte Liste
    if #out == 0 and not (cat and cat > 0) then
        local keys = {}
        for id in pairs(Lang.BUILTIN.en.acts) do keys[#keys + 1] = id end
        table.sort(keys)
        for _, id in ipairs(keys) do Add(id) end
    end
    return out
end

-- fehlt der Aktivitaet in dieser Sprache Name oder Kuerzel?
function Lang.ActivityMissing(lang, id)
    local hasName = OwnValue(lang, "acts", id) or Builtin(lang, "acts", id) or lang == Lang.Game()
    local hasShort = OwnValue(lang, "short", id) or Lang.ShortDefault(lang, id)
    return not (hasName and hasShort)
end

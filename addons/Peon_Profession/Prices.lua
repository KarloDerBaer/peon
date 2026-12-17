-- Peon_Profession - Prices.lua
-- Preise ueber Peon_Broker (Konzept Abschnitt 5). Ohne Broker fallen die Preise weg, der Codex laeuft trotzdem.
-- Ab 0.12.0 ohne Vorrat, Verlauf und Einkaufsliste: Die brauchten nur die entfernten Guides (Reiter Guide, Material,
-- Verlauf). Kosten und Gewinn im Berufsfenster rechnet Craft.lua selbst.

local ADDON_NAME, ns = ...

local P = {}
ns.Prices = P

local function Module(key)
    if not (Peon and Peon.GetModule) then return nil end
    local m = Peon:GetModule(key)
    return type(m) == "table" and m or nil
end

function P.Broker()
    local b = Module("broker")
    if b and type(b.BuyPrice) == "function" then return b end
    return nil
end

-- Kaufpreis je Stueck (Haendler oder AH) und Quelle ("vendor", "ah"), nil ohne Broker oder Preis
function P.Unit(id)
    local b = P.Broker()
    if not b then return nil end
    local ok, p, src = pcall(b.BuyPrice, b, id)
    if ok and type(p) == "number" and not Peon.IsSecret(p) then return p, src end
    return nil
end

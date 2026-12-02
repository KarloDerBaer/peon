-- Peon_Tribute - Options.lua
-- Optionsseite unter Einstellungen > AddOns > Peon > Tribute (Bausteine aus dem Peon-Kern).

local ADDON_NAME, ns = ...
local L = ns.L

function ns.CreateOptions()
    local mod = ns.mod
    if mod.page then return end
    local page = mod:NewOptionsPage({ desc = L.DESC })

    local left = page:Column(16, -60)
    page:Add(left, page:Header(L.HDR_MAIN), 6)
    page:Add(left, page:Check("enabled", L.ENABLED), 20)
    local ctls = {
        page:Add(left, page:Check("auto", L.AUTO, L.AUTO_HINT), 20),
        page:Add(left, page:Check("chat", L.CHAT), 20),
        page:Add(left, page:Check("panel", L.PANEL), 20),
    }

    page:AddResetButton(L.SLASH_HINT, left)

    page.onRefresh = function()
        local db = mod.db
        if not db then return end
        for _, c in ipairs(ctls) do c:SetAlpha(db.enabled and 1 or 0.4) end
    end

    page:Register()
end

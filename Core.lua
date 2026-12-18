local ADDON_NAME, ns = ...
ns.ADDON_NAME = ADDON_NAME
ns.VERSION = "0.1.1"

_G.BINDING_HEADER_HELLOTRACKER = "HelloTracker"
_G["BINDING_NAME_CLICK HelloTrackerCycleButton:LeftButton"] = "Cycle tracking"

local PREFIX = "|cff80ff80HelloTracker|r "

function ns:Print(fmt, ...)
    if select("#", ...) > 0 then
        DEFAULT_CHAT_FRAME:AddMessage(PREFIX .. fmt:format(...))
    else
        DEFAULT_CHAT_FRAME:AddMessage(PREFIX .. tostring(fmt))
    end
end

-- 1.15.x moved Classic Era onto the modern shared UI codebase, where several
-- spell globals moved under C_Spell. Everything version-sensitive is resolved
-- here, once.
ns.API = {}
ns.API.GetSpellName = (C_Spell and C_Spell.GetSpellName)
    or (GetSpellInfo and function(id) return (GetSpellInfo(id)) end)
ns.API.GetSpellTexture = (C_Spell and C_Spell.GetSpellTexture) or GetSpellTexture
ns.API.IsSpellKnown = IsPlayerSpell or IsSpellKnown
-- Era keeps the vanilla single-tracking model: one active tracking spell,
-- read through its minimap texture, and switched off with CancelTrackingBuff.
ns.API.GetTrackingTexture = GetTrackingTexture
ns.API.CancelTrackingBuff = CancelTrackingBuff

ns.eventFrame = CreateFrame("Frame")
ns.eventHandlers = {}

ns.eventFrame:SetScript("OnEvent", function(_, event, ...)
    local handlers = ns.eventHandlers[event]
    if not handlers then return end
    for i = 1, #handlers do
        handlers[i](...)
    end
end)

function ns:On(event, fn)
    if not ns.eventHandlers[event] then
        ns.eventHandlers[event] = {}
        ns.eventFrame:RegisterEvent(event)
    end
    table.insert(ns.eventHandlers[event], fn)
end

ns:On("ADDON_LOADED", function(name)
    if name ~= ADDON_NAME then return end
    ns.Config:Init()
end)

-- A nil in ns.API is invisible until something calls it, so a client change
-- would surface mid-click. Check at login so it's obvious and reportable.
local function CheckAPI()
    local missing = {}
    for _, name in ipairs({ "GetSpellName", "GetSpellTexture", "IsSpellKnown",
            "GetTrackingTexture", "CancelTrackingBuff" }) do
        if type(ns.API[name]) ~= "function" then missing[#missing + 1] = name end
    end
    if #missing > 0 then
        ns:Print("|cffff8080missing client API:|r %s - please report this",
            table.concat(missing, ", "))
    end
end

ns:On("PLAYER_LOGIN", function()
    CheckAPI()
    ns.Tracking:Init()
    ns.Buttons:Init()
    ns.Menu:Init()
    ns.Minimap:Init()
    ns.Config:CreatePanel()
    ns.Tracking:Update()
end)

--------------------------------------------------------------------------
-- Slash commands
--------------------------------------------------------------------------

local function trim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end

local usage = {
    "commands:",
    "  /htr           - open the tracking menu",
    "  /htr list      - list your tracking spells and the cycle",
    "  /htr reminder  - put the reminder button back in its default place",
    "  /htr config    - open the options panel",
    "  /htr reset     - wipe all HelloTracker data and reload",
    "Bind \"Cycle tracking\" under Key Bindings > AddOns, or use /click HelloTrackerCycleButton in a macro.",
}

SLASH_HELLOTRACKER1 = "/htr"
SLASH_HELLOTRACKER2 = "/hellotracker"
SlashCmdList["HELLOTRACKER"] = function(msg)
    msg = trim(msg or "")
    local cmd = (msg:match("^(%S+)") or ""):lower()

    if cmd == "" then
        ns.Menu:Toggle(ns.Minimap:GetButton())
    elseif cmd == "list" then
        local known = ns.Tracking:Known()
        if #known == 0 then
            ns:Print("this character knows no tracking spells")
            return
        end
        local _, current = ns.Tracking:Active()
        local inCycle = {}
        for _, id in ipairs(ns.Tracking:CycleList()) do inCycle[id] = true end
        for _, id in ipairs(known) do
            ns:Print("%s%s%s", ns.Tracking:Name(id),
                id == current and " |cff80ff80(active)|r" or "",
                inCycle[id] and " |cffaaaaaa- in cycle|r" or "")
        end
    elseif cmd == "reminder" then
        ns.Buttons:ResetReminderPosition()
        ns:Print("reminder button moved back to its default place")
    elseif cmd == "config" or cmd == "options" then
        ns.Config:OpenPanel()
    elseif cmd == "reset" then
        HelloTrackerDB = nil
        HelloTrackerCharDB = nil
        ReloadUI()
    else
        for _, line in ipairs(usage) do ns:Print(line) end
    end
end

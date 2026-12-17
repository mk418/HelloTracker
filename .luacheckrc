-- luacheck configuration for HelloTracker (World of Warcraft Classic Era addon).
-- WoW runs on Lua 5.1. From the addon root, run:  luacheck .

std = "lua51"

max_line_length = false
unused_args = false

-- Headless harnesses; they stub the WoW API, so every global is "undefined"
-- by this config's standards. Run them with `lua Tests/<file>` instead.
exclude_files = { "Tests/" }

ignore = {
    "211/ADDON_NAME",  -- `local ADDON_NAME, ns = ...` idiom; name unused in most files
    "432/self",        -- inner callbacks (OnClick/OnDragStart/...) take their own `self`
}

-- True globals this addon owns or mutates. Everything else lives on the `ns`
-- table threaded in via `local ADDON_NAME, ns = ...`.
globals = {
    "HelloTrackerDB",        -- SavedVariables
    "HelloTrackerCharDB",    -- SavedVariablesPerCharacter
    "SlashCmdList",
    "SLASH_HELLOTRACKER1",
    "SLASH_HELLOTRACKER2",
    -- Binding display names are installed through _G
    "_G",
}

-- WoW Classic Era API surface used by the addon.
read_globals = {
    -- Frames / UI
    "CreateFrame",
    "UIParent",
    "Minimap",
    "GameTooltip",
    "GameTooltip_Hide",
    "DEFAULT_CHAT_FRAME",
    "Settings",
    "ReloadUI",
    "InCombatLockdown",
    "GetCursorPosition",
    "GetBindingKey",
    "IsShiftKeyDown",
    "hooksecurefunc",
    -- Spells
    "C_Spell",
    "GetSpellInfo",
    "GetSpellTexture",
    "IsPlayerSpell",
    "IsSpellKnown",
    -- Tracking
    "GetTrackingTexture",
    "CancelTrackingBuff",
    -- Player state
    "UnitIsDeadOrGhost",
    "UnitOnTaxi",
}

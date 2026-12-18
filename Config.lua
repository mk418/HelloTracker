local ADDON_NAME, ns = ...

ns.Config = {}
local Config = ns.Config

local accountDefaults = {
    minimap = { hide = false, angle = 156 },
    -- Show a button that turns tracking back on when it's off
    remindWhenOff = true,
    -- ...and always after tracking was lost to a death, even if the above is off
    remindAfterDeath = true,
    -- Where the reminder button sits; nil means the default spot
    reminderPosition = nil,
}

local charDefaults = {
    -- The tracking spell last on, offered back by the reminder
    last = nil,
    -- Set of spell IDs the cycle keybind steps through; nil means the default
    cycle = nil,
    -- Tracking was on when the character died, and hasn't come back since
    lostToDeath = nil,
}

local function applyDefaults(target, defaults)
    for k, v in pairs(defaults) do
        if target[k] == nil then
            if type(v) == "table" then
                target[k] = {}
                applyDefaults(target[k], v)
            else
                target[k] = v
            end
        elseif type(v) == "table" and type(target[k]) == "table" then
            applyDefaults(target[k], v)
        end
    end
end

function Config:Init()
    HelloTrackerDB = HelloTrackerDB or {}
    HelloTrackerCharDB = HelloTrackerCharDB or {}
    applyDefaults(HelloTrackerDB, accountDefaults)
    applyDefaults(HelloTrackerCharDB, charDefaults)
end

function Config:Get(key)
    return HelloTrackerDB and HelloTrackerDB[key]
end

function Config:Set(key, value)
    HelloTrackerDB = HelloTrackerDB or {}
    HelloTrackerDB[key] = value
end

function Config:GetTable(key)
    HelloTrackerDB = HelloTrackerDB or {}
    HelloTrackerDB[key] = HelloTrackerDB[key] or {}
    return HelloTrackerDB[key]
end

function Config:CreatePanel()
    local panel = CreateFrame("Frame")
    panel.name = "HelloTracker"

    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("HelloTracker")

    local subtitle = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
    subtitle:SetText("Tracking for Classic Era.")

    local anchor = subtitle
    local function CheckBox(label, key, tooltip, onChange)
        local cb = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
        cb:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -8)
        local text = cb.Text or cb.text
        if text then text:SetText(label) end
        if tooltip then
            cb:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:AddLine(label, 1, 1, 1)
                GameTooltip:AddLine(tooltip, 0.8, 0.8, 0.8, true)
                GameTooltip:Show()
            end)
            cb:SetScript("OnLeave", GameTooltip_Hide)
        end
        if key then
            cb:SetScript("OnShow", function(self) self:SetChecked(Config:Get(key) and true or false) end)
            cb:SetScript("OnClick", function(self)
                Config:Set(key, self:GetChecked() and true or false)
                if onChange then onChange(self:GetChecked()) end
            end)
        end
        anchor = cb
        return cb
    end

    local minimapBox = CheckBox("Show minimap button")
    -- The minimap flag is stored inverted (hide), so it gets its own handlers.
    minimapBox:SetScript("OnShow", function(self)
        self:SetChecked(not Config:GetTable("minimap").hide)
    end)
    minimapBox:SetScript("OnClick", function(self)
        Config:GetTable("minimap").hide = not self:GetChecked()
        ns.Minimap:ApplyVisibility()
    end)

    CheckBox("Remind me when tracking is off", "remindWhenOff",
        "Shows a button that turns your last tracking back on. Right-click it to dismiss it until tracking is on again.",
        function() ns.Tracking:Refresh() end)

    CheckBox("Remind me after I die", "remindAfterDeath",
        "Tracking falls off when you die. Shows the button once you're alive again, even if the reminder above is off.",
        function() ns.Tracking:Refresh() end)

    local resetButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    resetButton:SetSize(200, 22)
    resetButton:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 4, -8)
    resetButton:SetText("Reset reminder position")
    resetButton:SetScript("OnClick", function() ns.Buttons:ResetReminderPosition() end)

    local cycleTitle = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    cycleTitle:SetPoint("TOPLEFT", resetButton, "BOTTOMLEFT", -4, -20)
    cycleTitle:SetText("Cycle keybind (this character)")

    local cycleHelp = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    cycleHelp:SetPoint("TOPLEFT", cycleTitle, "BOTTOMLEFT", 0, -6)
    cycleHelp:SetJustifyH("LEFT")
    cycleHelp:SetText("Each press switches to the next checked spell. With none checked, it cycles your gathering spells.")

    -- One box per tracking spell, created up front and laid out on show,
    -- because what the character knows changes as it levels.
    local spellBoxes = {}
    for _, id in ipairs(ns.Tracking.SPELLS) do
        local cb = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
        cb:Hide()
        cb:SetScript("OnClick", function(self)
            ns.Tracking:SetInCycle(id, self:GetChecked())
        end)
        spellBoxes[id] = cb
    end

    local none = panel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    none:SetText("This character knows no tracking spells yet.")

    local help = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    help:SetJustifyH("LEFT")
    help:SetText(
        "Bind \"Cycle tracking\" under Key Bindings > AddOns > HelloTracker,\n" ..
        "or put /click HelloTrackerCycleButton in a macro.\n\n" ..
        "Slash commands:\n" ..
        "  /htr - open the tracking menu\n" ..
        "  /htr list - list your tracking spells and the cycle\n" ..
        "  /htr reset - wipe all HelloTracker data and reload"
    )

    panel:HookScript("OnShow", function()
        local last = cycleHelp
        local known = ns.Tracking:Known()
        for _, cb in pairs(spellBoxes) do cb:Hide() end
        for _, id in ipairs(known) do
            local cb = spellBoxes[id]
            cb:ClearAllPoints()
            cb:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, last == cycleHelp and -6 or 2)
            local text = cb.Text or cb.text
            if text then text:SetText(ns.Tracking:Name(id)) end
            cb:SetChecked(ns.Tracking:IsInCycle(id))
            cb:Show()
            last = cb
        end
        none:SetShown(#known == 0)
        if #known == 0 then
            none:ClearAllPoints()
            none:SetPoint("TOPLEFT", cycleHelp, "BOTTOMLEFT", 0, -8)
            last = none
        end
        help:ClearAllPoints()
        help:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -20)
    end)

    if Settings and Settings.RegisterCanvasLayoutCategory then
        local category = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
        Settings.RegisterAddOnCategory(category)
        self.category = category
    end

    self.panel = panel
end

function Config:OpenPanel()
    if Settings and Settings.OpenToCategory and self.category then
        Settings.OpenToCategory(self.category:GetID())
    end
end

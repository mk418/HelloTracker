local ADDON_NAME, ns = ...

-- The two secure buttons. Casting a tracking spell is a protected action, so
-- every switch goes through a SecureActionButton that the player clicks or
-- presses a key for. Their attributes can only change out of combat; the
-- cycle button carries a secure snippet so it can still advance in combat.

ns.Buttons = {}
local Buttons = ns.Buttons

Buttons.REMINDER_SIZE = 40
Buttons.DEFAULT_POSITION = { point = "TOP", relativePoint = "TOP", x = 0, y = -140 }

local cycle, reminder

--------------------------------------------------------------------------
-- Cycle button
--
-- Invisible and mouse-disabled; it exists as the target of the "Cycle
-- tracking" keybinding and of /click HelloTrackerCycleButton. Out of combat
-- it is re-pointed at whatever is on now, so the next press casts the next
-- spell. In combat the wrapped OnClick advances it on its own.
--------------------------------------------------------------------------

-- The list lives in "cycle1".."cycleN", not "spell1".."spellN": a left click
-- looks up "spell1" before "spell", so that name would always cast the first
-- spell. A key press can also arrive as a down and an up click; only the up
-- one casts, so only that one advances.
local CYCLE_SNIPPET = [=[
    if down then return false end
    local count = self:GetAttribute("count") or 0
    if count == 0 then return false end
    local index = (self:GetAttribute("index") or 0) % count + 1
    self:SetAttribute("index", index)
    self:SetAttribute("spell", self:GetAttribute("cycle" .. index))
]=]

local function BuildCycle()
    cycle = CreateFrame("Button", "HelloTrackerCycleButton", UIParent, "SecureActionButtonTemplate")
    cycle:SetSize(1, 1)
    cycle:SetPoint("CENTER")
    cycle:SetAlpha(0)
    cycle:EnableMouse(false)
    cycle:RegisterForClicks("AnyUp")
    cycle:SetAttribute("useOnKeyDown", false)
    cycle:SetAttribute("type", "spell")

    local handler = CreateFrame("Frame", nil, UIParent, "SecureHandlerBaseTemplate")
    handler:WrapScript(cycle, "OnClick", CYCLE_SNIPPET)

    -- The snippet advances even when the cast fails (global cooldown, out of
    -- range of nothing in particular, a stun). Out of combat, put the index
    -- back on what is really active; a successful cast re-syncs it anyway.
    cycle:SetScript("PostClick", function()
        if not InCombatLockdown() then Buttons:SyncCycle() end
    end)
end

-- The position of the active spell in the cycle, 0 when it isn't there.
function Buttons.CycleIndex(list, current)
    for i, id in ipairs(list) do
        if id == current then return i end
    end
    return 0
end

function Buttons:SyncCycle()
    if not cycle or InCombatLockdown() then return end
    local list = ns.Tracking:CycleList()
    cycle:SetAttribute("count", #list)
    for i, id in ipairs(list) do
        cycle:SetAttribute("cycle" .. i, ns.Tracking:Name(id))
    end
    local _, current = ns.Tracking:Active()
    cycle:SetAttribute("index", Buttons.CycleIndex(list, current))
end

--------------------------------------------------------------------------
-- Reminder button
--
-- Shown when tracking is off and the options ask for a nudge: the spell's
-- icon, pulsing, with its name underneath. Click casts it; right-click
-- dismisses it; shift-drag moves it.
--------------------------------------------------------------------------

local function ApplyReminderPosition()
    reminder:ClearAllPoints()
    local p = ns.Config:Get("reminderPosition") or Buttons.DEFAULT_POSITION
    reminder:SetPoint(p.point, UIParent, p.relativePoint, p.x, p.y)
end

local function BuildReminder()
    reminder = CreateFrame("Button", "HelloTrackerReminderButton", UIParent, "SecureActionButtonTemplate")
    reminder:SetSize(Buttons.REMINDER_SIZE, Buttons.REMINDER_SIZE)
    reminder:SetFrameStrata("MEDIUM")
    reminder:SetClampedToScreen(true)
    reminder:SetMovable(true)
    reminder:RegisterForClicks("AnyUp")
    reminder:RegisterForDrag("LeftButton")
    reminder:SetAttribute("useOnKeyDown", false)
    reminder:Hide()

    local icon = reminder:CreateTexture(nil, "ARTWORK")
    icon:SetAllPoints()
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    reminder.icon = icon

    local glow = reminder:CreateTexture(nil, "OVERLAY")
    glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
    glow:SetBlendMode("ADD")
    glow:SetSize(Buttons.REMINDER_SIZE * 1.8, Buttons.REMINDER_SIZE * 1.8)
    glow:SetPoint("CENTER")

    local pulse = glow:CreateAnimationGroup()
    pulse:SetLooping("BOUNCE")
    local fade = pulse:CreateAnimation("Alpha")
    fade:SetFromAlpha(1)
    fade:SetToAlpha(0.2)
    fade:SetDuration(0.8)
    reminder:SetScript("OnShow", function() pulse:Play() end)
    reminder:SetScript("OnHide", function() pulse:Stop() end)

    reminder:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")

    local label = reminder:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    label:SetPoint("TOP", reminder, "BOTTOM", 0, -4)
    reminder.label = label

    -- Left-click is the secure spell cast; right-click is ours.
    reminder:SetAttribute("type1", "spell")
    reminder:HookScript("OnClick", function(_, button)
        if button == "RightButton" then ns.Tracking:Dismiss() end
    end)

    reminder:SetScript("OnDragStart", function(self)
        if IsShiftKeyDown() and not InCombatLockdown() then self:StartMoving() end
    end)
    reminder:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relativePoint, x, y = self:GetPoint(1)
        ns.Config:Set("reminderPosition", { point = point, relativePoint = relativePoint, x = x, y = y })
    end)

    reminder:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("HelloTracker", 1, 1, 1)
        GameTooltip:AddLine("Tracking is off.", 0.8, 0.8, 0.8)
        if self.spellID then
            GameTooltip:AddLine("Click to track " .. ns.Tracking:Name(self.spellID), 0.5, 1, 0.5)
        end
        GameTooltip:AddLine("Right-click to dismiss", 0.6, 0.6, 0.6)
        GameTooltip:AddLine("Shift-drag to move", 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end)
    reminder:SetScript("OnLeave", GameTooltip_Hide)

    ApplyReminderPosition()
end

function Buttons:ResetReminderPosition()
    ns.Config:Set("reminderPosition", nil)
    if reminder and not InCombatLockdown() then ApplyReminderPosition() end
end

function Buttons:RefreshReminder()
    -- Out of combat only; PLAYER_REGEN_ENABLED catches up afterwards.
    if not reminder or InCombatLockdown() then return end
    local spellID = ns.Tracking:ReminderSpell()
    reminder.spellID = spellID
    if spellID then
        reminder:SetAttribute("spell1", ns.Tracking:Name(spellID))
        reminder.icon:SetTexture(ns.Tracking:Texture(spellID))
        reminder.label:SetText("Track " .. ns.Tracking:Name(spellID))
        reminder:Show()
    else
        reminder:Hide()
    end
end

function Buttons:Refresh()
    if InCombatLockdown() then return end
    self:SyncCycle()
    self:RefreshReminder()
end

function Buttons:Init()
    BuildCycle()
    BuildReminder()
    self:Refresh()
end

-- PLAYER_REGEN_DISABLED arrives just before the lockdown starts, the last
-- moment a secure frame can still be hidden. The reminder has no business on
-- screen mid-fight.
ns:On("PLAYER_REGEN_DISABLED", function()
    if reminder then reminder:Hide() end
end)

ns:On("PLAYER_REGEN_ENABLED", function()
    Buttons:Refresh()
end)

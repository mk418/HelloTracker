local ADDON_NAME, ns = ...

-- The quick-pick menu. Each row is a SecureActionButton that casts its spell,
-- which is why this is a hand-built frame rather than a dropdown: dropdown
-- entries run insecure code and cannot cast. A frame holding secure buttons
-- can't be shown or hidden in combat, so the menu only opens out of combat
-- and closes when combat starts.

ns.Menu = {}
local Menu = ns.Menu

local ROW_HEIGHT = 20
local WIDTH = 190
local PAD = 8
local AUTO_CLOSE = 1.5  -- seconds with the mouse away before it closes

local frame, title, stopRow, emptyText
local rows = {}

local function Close()
    if frame and frame:IsShown() and not InCombatLockdown() then frame:Hide() end
end

local function CreateRow(index)
    local row = CreateFrame("Button", "HelloTrackerMenuRow" .. index, frame, "SecureActionButtonTemplate")
    row:SetSize(WIDTH - PAD * 2, ROW_HEIGHT)
    row:RegisterForClicks("AnyUp")
    row:SetAttribute("useOnKeyDown", false)
    row:SetAttribute("type", "spell")
    row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")

    local icon = row:CreateTexture(nil, "ARTWORK")
    icon:SetSize(16, 16)
    icon:SetPoint("LEFT", 2, 0)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    row.icon = icon

    local text = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    text:SetPoint("LEFT", icon, "RIGHT", 6, 0)
    text:SetPoint("RIGHT", -18, 0)
    text:SetJustifyH("LEFT")
    row.text = text

    local check = row:CreateTexture(nil, "OVERLAY")
    check:SetSize(14, 14)
    check:SetPoint("RIGHT", -2, 0)
    check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    row.check = check

    row:SetScript("PostClick", Close)
    rows[index] = row
    return row
end

local function Build()
    frame = CreateFrame("Frame", "HelloTrackerMenu", UIParent, "BackdropTemplate")
    frame:SetFrameStrata("DIALOG")
    frame:SetClampedToScreen(true)
    frame:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    frame:SetBackdropColor(0.05, 0.05, 0.05, 0.95)
    frame:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
    frame:Hide()

    title = frame:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    title:SetPoint("TOPLEFT", PAD, -PAD)
    title:SetText("Tracking")

    emptyText = frame:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    emptyText:SetText("No tracking spells known")

    stopRow = CreateFrame("Button", nil, frame)
    stopRow:SetSize(WIDTH - PAD * 2, ROW_HEIGHT)
    stopRow:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    local stopText = stopRow:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    stopText:SetPoint("LEFT", 24, 0)
    stopText:SetText("Stop tracking")
    stopRow.text = stopText
    stopRow:SetScript("OnClick", function()
        ns.Tracking:Stop()
        Close()
    end)

    -- Close once the mouse has been away from both the menu and the button
    -- that opened it for a moment, like a dropdown would.
    local away = 0
    frame:SetScript("OnShow", function() away = 0 end)
    frame:SetScript("OnUpdate", function(self, elapsed)
        if self:IsMouseOver() or (self.owner and self.owner:IsMouseOver()) then
            away = 0
        else
            away = away + elapsed
            if away > AUTO_CLOSE then Close() end
        end
    end)
end

-- Lay the rows out for the spells this character knows. Only out of combat:
-- the rows are secure.
local function Layout()
    if not frame or InCombatLockdown() then return end
    local known = ns.Tracking:Known()
    local active, current = ns.Tracking:Active()

    local anchor = title
    for i, id in ipairs(known) do
        local row = rows[i] or CreateRow(i)
        row:SetAttribute("spell", ns.Tracking:Name(id))
        row.icon:SetTexture(ns.Tracking:Texture(id))
        row.text:SetText(ns.Tracking:Name(id))
        row.check:SetShown(id == current)
        row:ClearAllPoints()
        -- Secure rows can't anchor to regions such as the title FontString,
        -- so the first row anchors to the menu frame at the title's offset.
        if anchor == title then
            row:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD, -(PAD + title:GetStringHeight() + 4))
        else
            row:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, 0)
        end
        row:Show()
        anchor = row
    end
    for i = #known + 1, #rows do rows[i]:Hide() end

    emptyText:SetShown(#known == 0)
    if #known == 0 then
        emptyText:ClearAllPoints()
        emptyText:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
        anchor = emptyText
    end

    stopRow:ClearAllPoints()
    stopRow:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -4)
    stopRow:SetShown(active)
    stopRow:EnableMouse(active)

    local height = PAD * 2 + title:GetStringHeight() + 4 + math.max(#known, 1) * ROW_HEIGHT
    if active then height = height + 4 + ROW_HEIGHT end
    frame:SetSize(WIDTH, height)
end

function Menu:Refresh()
    if frame and frame:IsShown() then Layout() end
end

function Menu:Toggle(owner)
    if not frame then return end
    if InCombatLockdown() then
        ns:Print("the tracking menu can't open in combat - use the cycle keybind")
        return
    end
    if frame:IsShown() then
        frame:Hide()
        return
    end
    frame.owner = owner
    frame:ClearAllPoints()
    -- Always anchor to UIParent, never to the owner: the secure rows hang off
    -- this frame, and a protected frame's anchor chain must not run through
    -- the minimap button and the Blizzard minimap frames behind it.
    if owner and owner:IsVisible() and owner:GetLeft() then
        local s = owner:GetEffectiveScale() / UIParent:GetEffectiveScale()
        frame:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT",
            owner:GetLeft() * s + 8, owner:GetBottom() * s + 8)
    else
        local x, y = GetCursorPosition()
        local scale = UIParent:GetEffectiveScale()
        frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / scale, y / scale)
    end
    Layout()
    frame:Show()
end

function Menu:Init()
    Build()
end

-- The last moment a frame with secure children can still be hidden.
ns:On("PLAYER_REGEN_DISABLED", function()
    if frame then frame:Hide() end
end)

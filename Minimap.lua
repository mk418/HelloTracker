local ADDON_NAME, ns = ...

ns.Minimap = {}
local Minimap_ = ns.Minimap

-- Where HelloUI puts Blizzard's tracking icon on the rim (the LFG eye at about
-- 137 degrees, plus HelloUI's 19). The button takes over that spot.
local DEFAULT_ANGLE = 156
-- For a character that knows no tracking spell at all.
local NONE_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"

local button

-- Blizzard's own tracking icon. MiniMapTracking on 1.15.x; the other name is
-- what older clients and some addons use.
local function BlizzardTracking()
    return _G["MiniMapTracking"] or _G["MiniMapTrackingFrame"]
end

-- While the button is shown it replaces Blizzard's tracking icon, so that icon
-- stays hidden. Blizzard and HelloUI both call Show on it when tracking
-- changes, which is why this hides it again from its OnShow.
local hooked
local function SyncBlizzardTracking()
    local f = BlizzardTracking()
    if not (f and button) then return end
    if not hooked then
        hooked = true
        f:HookScript("OnShow", function(self)
            if button:IsShown() then self:Hide() end
        end)
    end
    if button:IsShown() then
        f:Hide()
    elseif ns.API.GetTrackingTexture() then
        f:Show()
    end
end

local function Store()
    return ns.Config:GetTable("minimap")
end

local function UpdatePosition()
    local angle = math.rad(Store().angle or DEFAULT_ANGLE)
    -- Anchor just outside the minimap edge, computed from the live minimap
    -- width so it adapts if another addon resizes the minimap.
    local r = Minimap:GetWidth() / 2 + 5
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * r, math.sin(angle) * r)
end

local function DraggingUpdate()
    local mx, my = Minimap:GetCenter()
    local px, py = GetCursorPosition()
    local scale = Minimap:GetEffectiveScale()
    px, py = px / scale, py / scale
    Store().angle = math.deg(math.atan2(py - my, px - mx))
    UpdatePosition()
end

local function CycleText()
    local names = {}
    for _, id in ipairs(ns.Tracking:CycleList()) do names[#names + 1] = ns.Tracking:Name(id) end
    return table.concat(names, " > ")
end

function Minimap_:Init()
    button = CreateFrame("Button", "HelloTrackerMinimapButton", Minimap)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(8)
    button:SetSize(31, 31)
    button:RegisterForClicks("AnyUp")
    button:RegisterForDrag("LeftButton")
    button:SetMovable(true)
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local overlay = button:CreateTexture(nil, "OVERLAY")
    overlay:SetSize(53, 53)
    overlay:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    overlay:SetPoint("TOPLEFT")

    local bg = button:CreateTexture(nil, "BACKGROUND")
    bg:SetSize(20, 20)
    bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    bg:SetPoint("TOPLEFT", 7, -5)

    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetSize(17, 17)
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    icon:SetPoint("TOPLEFT", 7, -6)
    button.icon = icon

    button:SetScript("OnDragStart", function(self)
        self:LockHighlight()
        self:SetScript("OnUpdate", DraggingUpdate)
    end)
    button:SetScript("OnDragStop", function(self)
        self:UnlockHighlight()
        self:SetScript("OnUpdate", nil)
    end)

    button:SetScript("OnClick", function(self, click)
        if click == "RightButton" then
            ns.Config:OpenPanel()
        else
            ns.Menu:Toggle(self)
        end
    end)

    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("HelloTracker", 1, 1, 1)
        local active, current = ns.Tracking:Active()
        local now = (current and ns.Tracking:Name(current)) or (active and "on")
            or (#ns.Tracking:Known() == 0 and "none known") or "off"
        GameTooltip:AddDoubleLine("Tracking", now, 0.7, 0.7, 0.7,
            active and 0.5 or 1, active and 1 or 0.5, 0.5)
        local cycle = CycleText()
        if cycle ~= "" then
            GameTooltip:AddDoubleLine("Cycle", cycle, 0.7, 0.7, 0.7, 1, 1, 1)
            local key = GetBindingKey("CLICK HelloTrackerCycleButton:LeftButton")
            GameTooltip:AddDoubleLine("Cycle key", key or "not bound", 0.7, 0.7, 0.7,
                1, key and 1 or 0.5, key and 1 or 0.5)
        end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Click for the tracking menu", 0.6, 0.6, 0.6)
        GameTooltip:AddLine("Right-click for options", 0.6, 0.6, 0.6)
        GameTooltip:AddLine("Drag to move", 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", GameTooltip_Hide)

    UpdatePosition()
    self:ApplyVisibility()
    self:Refresh()
end

function Minimap_:Refresh()
    if not button then return end
    local active, current = ns.Tracking:Active()
    -- With tracking off, show the spell the cycle key would turn on: the first
    -- in the cycle. Greyed out below, like any inactive state.
    local nextSpell = not active and ns.Tracking:CycleList()[1]
    local texture = (current and ns.Tracking:Texture(current))
        or (active and ns.API.GetTrackingTexture())
        or (nextSpell and ns.Tracking:Texture(nextSpell)) or NONE_ICON
    button.icon:SetTexture(texture)
    button.icon:SetDesaturated(not active)
end

function Minimap_:ApplyVisibility()
    if not button then return end
    button:SetShown(not Store().hide)
    SyncBlizzardTracking()
end

function Minimap_:GetButton()
    return button
end

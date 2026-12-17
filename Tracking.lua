local ADDON_NAME, ns = ...

ns.Tracking = {}
local Tracking = ns.Tracking

-- Every tracking spell Classic Era has, in menu order: gathering first, then
-- the class senses, then the hunter tracks.
Tracking.SPELLS = {
    2383,   -- Find Herbs (Herbalism)
    2580,   -- Find Minerals (Mining)
    2481,   -- Find Treasure (dwarf racial)
    5502,   -- Sense Undead (paladin)
    5500,   -- Sense Demons (warlock)
    1494,   -- Track Beasts (hunter)
    19883,  -- Track Humanoids (hunter)
    19884,  -- Track Undead (hunter)
    19885,  -- Track Hidden (hunter)
    19880,  -- Track Elementals (hunter)
    19878,  -- Track Demons (hunter)
    19882,  -- Track Giants (hunter)
    19879,  -- Track Dragonkin (hunter)
    5225,   -- Track Humanoids (druid, cat form)
}

-- What the cycle keybind steps through until the player picks otherwise.
Tracking.GATHERING = { [2383] = true, [2580] = true, [2481] = true }

local isTrackingSpell = {}
for _, id in ipairs(Tracking.SPELLS) do isTrackingSpell[id] = true end

-- Session state. lastCast is what the player last switched to this session;
-- dismissed silences the "tracking is off" reminder until tracking comes back.
Tracking.lastCast = nil
Tracking.dismissed = false
Tracking.wasActive = false

local function Char() return HelloTrackerCharDB end

function Tracking:IsTrackingSpell(id)
    return isTrackingSpell[id] == true
end

function Tracking:IsKnown(id)
    return id ~= nil and ns.API.IsSpellKnown(id) and true or false
end

function Tracking:Name(id)
    return ns.API.GetSpellName(id) or ("spell " .. tostring(id))
end

function Tracking:Texture(id)
    return ns.API.GetSpellTexture(id)
end

function Tracking:Known()
    local known = {}
    for _, id in ipairs(self.SPELLS) do
        if self:IsKnown(id) then known[#known + 1] = id end
    end
    return known
end

-- Returns whether any tracking is on, and which spell it is when that can be
-- told. The client only exposes the active tracking's texture, so it is
-- matched against the known spells' icons. If the two ever come back in
-- different forms (file ID against path), the last spell we saw cast is the
-- best remaining answer.
function Tracking:Active()
    local texture = ns.API.GetTrackingTexture()
    if not texture then return false, nil end
    for _, id in ipairs(self:Known()) do
        local spellTexture = self:Texture(id)
        if spellTexture ~= nil and (spellTexture == texture
                or tostring(spellTexture):lower() == tostring(texture):lower()) then
            return true, id
        end
    end
    local fallback = self.lastCast or Char().last
    if self:IsKnown(fallback) then return true, fallback end
    return true, nil
end

-- The spells the cycle keybind steps through, in menu order. The player's
-- choice is a set, not a list, so the order never needs managing. With
-- nothing chosen, or nothing chosen that this character knows, the cycle is
-- the gathering spells; failing those, every tracking spell known.
function Tracking:CycleList()
    local chosen = Char().cycle
    local list = {}
    if chosen then
        for _, id in ipairs(self:Known()) do
            if chosen[id] then list[#list + 1] = id end
        end
        if #list > 0 then return list end
    end
    local known = self:Known()
    for _, id in ipairs(known) do
        if self.GATHERING[id] then list[#list + 1] = id end
    end
    if #list > 0 then return list end
    return known
end

function Tracking:IsInCycle(id)
    for _, cycleID in ipairs(self:CycleList()) do
        if cycleID == id then return true end
    end
    return false
end

-- Turning a spell on or off in the cycle. The stored set starts as a copy of
-- the current (perhaps default) cycle, so the first click changes only the
-- spell clicked.
function Tracking:SetInCycle(id, include)
    local char = Char()
    if not char.cycle then
        char.cycle = {}
        for _, cycleID in ipairs(self:CycleList()) do char.cycle[cycleID] = true end
    end
    char.cycle[id] = include and true or nil
    self:Update()
end

-- The spell the reminder offers: the one the character last had on, or else
-- the first in the cycle.
function Tracking:RestoreSpell()
    local last = Char().last
    if self:IsKnown(last) then return last end
    return self:CycleList()[1]
end

-- Pure decision, so the headless test can check it without a client.
--   state.active, .dead, .onTaxi, .spell, .lostToDeath, .dismissed
--   options.remindWhenOff, .remindAfterDeath
function Tracking.ShouldRemind(state, options)
    if state.active or state.dead or state.onTaxi or not state.spell then return false end
    if state.dismissed then return false end
    if state.lostToDeath and options.remindAfterDeath then return true end
    return options.remindWhenOff and true or false
end

function Tracking:ReminderSpell()
    local active = self:Active()
    local spell = self:RestoreSpell()
    local remind = Tracking.ShouldRemind({
        active = active,
        dead = UnitIsDeadOrGhost("player"),
        onTaxi = UnitOnTaxi("player"),
        spell = spell,
        lostToDeath = Char().lostToDeath,
        dismissed = self.dismissed,
    }, {
        remindWhenOff = ns.Config:Get("remindWhenOff"),
        remindAfterDeath = ns.Config:Get("remindAfterDeath"),
    })
    return remind and spell or nil
end

-- Silence the reminder until tracking is on again or the character dies.
function Tracking:Dismiss()
    self.dismissed = true
    Char().lostToDeath = nil
    self:Refresh()
end

function Tracking:Stop()
    self.dismissed = true
    ns.API.CancelTrackingBuff()
end

-- Redraw everything that shows tracking state, without re-reading it.
function Tracking:Refresh()
    if ns.Buttons.Refresh then ns.Buttons:Refresh() end
    if ns.Minimap.Refresh then ns.Minimap:Refresh() end
    if ns.Menu.Refresh then ns.Menu:Refresh() end
end

-- Re-read the client's tracking state and remember what's on.
function Tracking:Update()
    local active, id = self:Active()
    if active then
        if id then Char().last = id end
        Char().lostToDeath = nil
        self.dismissed = false
    end
    self.wasActive = active
    self:Refresh()
end

function Tracking:Init()
    -- Blizzard's own tracking icon turns tracking off with a right-click,
    -- through this same function. Either way it's deliberate, so it should
    -- not prompt a reminder.
    if type(CancelTrackingBuff) == "function" then
        hooksecurefunc("CancelTrackingBuff", function() Tracking.dismissed = true end)
    end
end

ns:On("MINIMAP_UPDATE_TRACKING", function() Tracking:Update() end)

ns:On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, spellID)
    if unit ~= "player" or not isTrackingSpell[spellID] then return end
    Tracking.lastCast = spellID
    HelloTrackerCharDB.last = spellID
    Tracking:Update()
end)

-- Tracking falls off on death. Remember that it did, so the reminder can
-- offer it back once the character is alive again.
ns:On("PLAYER_DEAD", function()
    if Tracking.wasActive or Tracking:Active() then
        HelloTrackerCharDB.lostToDeath = true
        Tracking.dismissed = false
    end
    Tracking:Refresh()
end)

for _, event in ipairs({ "PLAYER_ALIVE", "PLAYER_UNGHOST", "SPELLS_CHANGED",
        "PLAYER_ENTERING_WORLD", "PLAYER_CONTROL_GAINED" }) do
    ns:On(event, function() Tracking:Update() end)
end

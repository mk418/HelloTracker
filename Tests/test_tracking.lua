-- Offline harness for HelloTracker's tracking logic: which spells are known,
-- which one is on, what the cycle steps through, and when the reminder shows.
-- Runs the real Core.lua, Config.lua, Tracking.lua and Buttons.lua against a
-- stubbed client.

-- Usage, from the addon root:  lua Tests/test_tracking.lua
local ADDON = (arg[0]:match("^(.*)/Tests/[^/]+$")) or "."

local checks, failures = 0, 0
local function expect(label, actual, wanted)
    checks = checks + 1
    if actual ~= wanted then
        failures = failures + 1
        print(("FAIL  %s: got %s, wanted %s"):format(label, tostring(actual), tostring(wanted)))
    else
        print("ok    " .. label)
    end
end

--------------------------------------------------------------------------
-- Simulated client
--------------------------------------------------------------------------

local SPELLS = {
    [2383] = { name = "Find Herbs", texture = 133939 },
    [2580] = { name = "Find Minerals", texture = 136025 },
    [2481] = { name = "Find Treasure", texture = 135725 },
    [1494] = { name = "Track Beasts", texture = 132328 },
    [19883] = { name = "Track Humanoids", texture = 135942 },
}

local world
local function reset()
    world = { known = {}, tracking = nil, dead = false, taxi = false, combat = false, events = {} }
end
reset()

local function frameStub()
    local f = { attributes = {}, shown = false, scripts = {} }
    return setmetatable(f, { __index = function(t, k)
        if k == "SetAttribute" then return function(self, a, v) self.attributes[a] = v end end
        if k == "GetAttribute" then return function(self, a) return self.attributes[a] end end
        if k == "SetScript" or k == "HookScript" then
            return function(self, s, fn) self.scripts[s] = fn end
        end
        if k == "RegisterEvent" then return function(_, e) world.events[e] = true end end
        if k == "Show" then return function(self) self.shown = true end end
        if k == "Hide" then return function(self) self.shown = false end end
        if k == "IsShown" then return function(self) return self.shown end end
        if k == "CreateTexture" or k == "CreateFontString" or k == "CreateAnimationGroup"
                or k == "CreateAnimation" then
            return function() return frameStub() end
        end
        return function() end
    end })
end

local frames = {}
function CreateFrame(_, name)
    local f = frameStub()
    if name then frames[name] = f end
    return f
end
UIParent = frameStub()
DEFAULT_CHAT_FRAME = { AddMessage = function() end }
C_Spell = {
    GetSpellName = function(id) return SPELLS[id] and SPELLS[id].name end,
    GetSpellTexture = function(id) return SPELLS[id] and SPELLS[id].texture end,
}
function IsPlayerSpell(id) return world.known[id] == true end
function GetTrackingTexture() return world.tracking and SPELLS[world.tracking].texture end
function CancelTrackingBuff() world.tracking = nil end
function hooksecurefunc(name, fn)
    local original = _G[name]
    _G[name] = function(...) local r = original(...); fn(...); return r end
end
function InCombatLockdown() return world.combat end
function UnitIsDeadOrGhost() return world.dead end
function UnitOnTaxi() return world.taxi end
function IsShiftKeyDown() return false end
SlashCmdList = {}

local ns = {}
for _, file in ipairs({ "Core.lua", "Config.lua", "Tracking.lua", "Buttons.lua" }) do
    assert(loadfile(ADDON .. "/" .. file))("HelloTracker", ns)
end
-- Menu and minimap need real frames; the logic under test only calls Refresh.
ns.Menu = {}
ns.Minimap = {}

local function fire(event, ...)
    for _, fn in ipairs(ns.eventHandlers[event] or {}) do fn(...) end
end

local function login(known, tracking)
    reset()
    for _, id in ipairs(known) do world.known[id] = true end
    world.tracking = tracking
    HelloTrackerDB, HelloTrackerCharDB = nil, nil
    ns.Tracking.lastCast, ns.Tracking.dismissed, ns.Tracking.wasActive = nil, false, false
    fire("ADDON_LOADED", "HelloTracker")
    ns.Tracking:Init()
    ns.Buttons:Init()
    ns.Tracking:Update()
end

local function cast(id)
    world.tracking = id
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", id)
    fire("MINIMAP_UPDATE_TRACKING")
end

local cycle = function() return frames.HelloTrackerCycleButton end
local reminder = function() return frames.HelloTrackerReminderButton end

--------------------------------------------------------------------------
-- Known spells and the active one
--------------------------------------------------------------------------

login({ 2580, 2383 }, nil)
local known = ns.Tracking:Known()
expect("known spells come in menu order", table.concat(known, ","), "2383,2580")
expect("nothing active at login", (ns.Tracking:Active()), false)

cast(2580)
local active, id = ns.Tracking:Active()
expect("active after cast", active, true)
expect("active spell matched by texture", id, 2580)
expect("last tracking remembered", HelloTrackerCharDB.last, 2580)

-- A texture the addon can't match still counts as on, and falls back to the
-- last spell seen cast.
SPELLS[2580].texture = "Interface\\Icons\\Spell_Nature_Earthquake"
world.tracking = 2580
local oldTex = GetTrackingTexture
GetTrackingTexture = function() return 136025 end
ns.API.GetTrackingTexture = GetTrackingTexture
active, id = ns.Tracking:Active()
expect("unmatched texture still active", active, true)
expect("unmatched texture falls back to last cast", id, 2580)
SPELLS[2580].texture = 136025
GetTrackingTexture = oldTex
ns.API.GetTrackingTexture = oldTex

--------------------------------------------------------------------------
-- Cycle
--------------------------------------------------------------------------

login({ 2383, 2580, 1494, 19883 }, nil)
expect("default cycle is the gathering spells",
    table.concat(ns.Tracking:CycleList(), ","), "2383,2580")

login({ 1494, 19883 }, nil)
expect("no gathering: cycle is every known spell",
    table.concat(ns.Tracking:CycleList(), ","), "1494,19883")

login({ 2383, 2580, 1494 }, 2383)
expect("cycle button count", cycle():GetAttribute("count"), 2)
expect("cycle button cycle1", cycle():GetAttribute("cycle1"), "Find Herbs")
expect("cycle button leaves spell1 unset", cycle():GetAttribute("spell1"), nil)
expect("cycle index points at the active spell", cycle():GetAttribute("index"), 1)

ns.Tracking:SetInCycle(1494, true)
expect("adding a spell keeps the defaults",
    table.concat(ns.Tracking:CycleList(), ","), "2383,2580,1494")
expect("cycle button follows", cycle():GetAttribute("count"), 3)
ns.Tracking:SetInCycle(2383, false)
ns.Tracking:SetInCycle(2580, false)
expect("removing spells", table.concat(ns.Tracking:CycleList(), ","), "1494")
ns.Tracking:SetInCycle(1494, false)
expect("empty choice falls back to default",
    table.concat(ns.Tracking:CycleList(), ","), "2383,2580")

expect("index for missing spell", ns.Buttons.CycleIndex({ 1, 2 }, 3), 0)
expect("index for present spell", ns.Buttons.CycleIndex({ 1, 2 }, 2), 2)

-- The secure snippet's arithmetic, mirrored: from index i of n, the next is.
local function nextIndex(i, n) return i % n + 1 end
expect("cycle wraps", nextIndex(2, 2), 1)
expect("cycle starts at first when nothing in it is on", nextIndex(0, 2), 1)

--------------------------------------------------------------------------
-- Reminder decision
--------------------------------------------------------------------------

local on = { remindWhenOff = true, remindAfterDeath = true }
local deathOnly = { remindWhenOff = false, remindAfterDeath = true }
local remind = ns.Tracking.ShouldRemind
expect("remind when off", remind({ spell = 1 }, on), true)
expect("no remind while active", remind({ active = true, spell = 1 }, on), false)
expect("no remind while dead", remind({ dead = true, spell = 1 }, on), false)
expect("no remind on a taxi", remind({ onTaxi = true, spell = 1 }, on), false)
expect("no remind without a spell", remind({}, on), false)
expect("no remind once dismissed", remind({ spell = 1, dismissed = true }, on), false)
expect("death-only: quiet when simply off", remind({ spell = 1 }, deathOnly), false)
expect("death-only: reminds after death", remind({ spell = 1, lostToDeath = true }, deathOnly), true)

--------------------------------------------------------------------------
-- Reminder flow
--------------------------------------------------------------------------

login({ 2383, 2580 }, nil)
expect("fresh login, tracking off: reminder shows", reminder().shown, true)
expect("reminder offers first cycle spell", reminder():GetAttribute("spell1"), "Find Herbs")

cast(2580)
expect("tracking on: reminder hides", reminder().shown, false)

-- Death with tracking on, with the general reminder switched off.
HelloTrackerDB.remindWhenOff = false
world.dead = true
world.tracking = nil
fire("PLAYER_DEAD")
fire("MINIMAP_UPDATE_TRACKING")
expect("death remembered", HelloTrackerCharDB.lostToDeath, true)
expect("no reminder while dead", reminder().shown, false)
world.dead = false
fire("PLAYER_UNGHOST")
expect("reminder after resurrect", reminder().shown, true)
expect("reminder offers what was on", reminder():GetAttribute("spell1"), "Find Minerals")
cast(2580)
expect("restored: death flag cleared", HelloTrackerCharDB.lostToDeath, nil)
expect("restored: reminder hides", reminder().shown, false)

-- Turning tracking off deliberately doesn't nag.
HelloTrackerDB.remindWhenOff = true
ns.Tracking:Stop()
fire("MINIMAP_UPDATE_TRACKING")
expect("stopped on purpose: no reminder", reminder().shown, false)
CancelTrackingBuff()
expect("Blizzard cancel is also deliberate", ns.Tracking.dismissed, true)

-- Right-click dismiss.
login({ 2383 }, nil)
expect("reminder up", reminder().shown, true)
reminder().scripts.OnClick(reminder(), "RightButton")
expect("right-click dismisses", reminder().shown, false)

-- Combat: the reminder hides as combat starts and catches up after.
login({ 2383 }, nil)
fire("PLAYER_REGEN_DISABLED")
world.combat = true
expect("hidden in combat", reminder().shown, false)
fire("MINIMAP_UPDATE_TRACKING")
expect("stays hidden through updates in combat", reminder().shown, false)
world.combat = false
fire("PLAYER_REGEN_ENABLED")
expect("back after combat", reminder().shown, true)

print(("\n%d checks, %d failures"):format(checks, failures))
os.exit(failures == 0 and 0 or 1)

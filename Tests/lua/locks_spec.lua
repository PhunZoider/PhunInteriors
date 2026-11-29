-- Whether a way into a vehicle is open, and leads to the room.
--
-- What this CANNOT see is whether the part, door and window calls answer the
-- way vanilla's own Lua reads them on a real vehicle. What it can see is the
-- rule: each way in asks only its own lock, the rear needs a room with a
-- back and the cab one with a cab exit, and the things a single "is the
-- vehicle locked" test got wrong -- the trunk Lock Doors never locks, every
-- window, a doorless seat, the OTHER door, VehicleEasyUse -- are not ways in.
--
-- Which way somebody is at is Core.entryRoute's answer, from where they
-- stand, and boarding_spec covers it. Here routes are handed in directly,
-- and planEntry is driven with entryRoute and the boarding point stubbed.

local root = os.getenv("PI_ROOT") or "."
local stubs = dofile(root .. "/Tests/lua/stubs.lua")
stubs.install(root)

require "PhunInteriors/registry"
require "PhunInteriors/boarding"
local Core = PhunInteriors
Core.logLn = function() end
Core.debugLn = function() end
Core.settings.EntryNeedsUnlocked = true

local r = stubs.reporter()
local check = r.check

Core.rooms["test.cab"] = {cab = true, rear = true}
Core.rooms["test.van"] = {cab = false, rear = true}
Core.rooms["test.boat"] = {cab = true, rear = false}
Core.rooms["test.nothing"] = {cab = false, rear = false}
local CAB, VAN, BOAT = {"test.cab"}, {"test.van"}, {"test.boat"}

-- A part is {id, door = {locked, open}, window = {open, destroyed}, missing,
-- seat, childWindow}. A door with a seat is that seat's passenger door, which
-- is what vanilla's Lock Doors locks; one without is a trunk or the like.
-- childWindow names the window set in that door, as a car script parents
-- WindowFrontLeft to DoorFrontLeft.
local function fakeVehicle(parts, opts)
    opts = opts or {}
    local v = {}
    local function wrap(p)
        return {
            getId = function() return p.id end,
            getInventoryItem = function() return not p.missing and {} or nil end,
            getDoor = function()
                return p.door and {
                    isLocked = function() return p.door.locked end,
                    isOpen = function() return p.door.open end
                } or nil
            end,
            getWindow = function()
                return p.window and {
                    isOpen = function() return p.window.open end,
                    isDestroyed = function() return p.window.destroyed end
                } or nil
            end,
            getChildWindow = function()
                for _, q in ipairs(parts) do
                    if p.childWindow and q.id == p.childWindow then
                        return wrap(q)
                    end
                end
                return nil
            end
        }
    end
    function v:getPartCount() return #parts end
    function v:getPartByIndex(i)
        local p = parts[i + 1]
        return p and wrap(p) or nil
    end
    function v:getPartById(id)
        for _, p in ipairs(parts) do
            if p.id == id then
                return wrap(p)
            end
        end
        return nil
    end
    local seats = opts.seats or 0
    for _, p in ipairs(parts) do
        if p.seat then
            seats = math.max(seats, p.seat + 1)
        end
    end
    function v:getMaxPassengers() return seats end
    function v:getPassengerDoor(seat)
        for _, p in ipairs(parts) do
            if p.seat == seat and p.door then
                return wrap(p)
            end
        end
        return nil
    end
    -- A seat with a door can be reached from outside; a doorless one only
    -- when opts.outside names it, the way Base.Van's rear seats cannot be.
    function v:getPassengerPosition(seat, which)
        if which ~= "outside" then
            return {}
        end
        for _, p in ipairs(parts) do
            if p.seat == seat then
                return {}
            end
        end
        return opts.outside and opts.outside[seat] and {} or nil
    end
    function v:isSeatInstalled() return true end
    function v:getKeyId() return 77 end
    function v:isKeyIsOnDoor() return opts.keyOnDoor == true end
    function v:getScriptName() return "Base.Test" end
    -- The middle of the vehicle is the origin.
    function v:getX() return 0 end
    function v:getY() return 0 end
    -- The rear area sits behind the vehicle, at (0, 4).
    function v:getAreaCenter(id)
        if id == "TruckBed" then
            return {getX = function() return 0 end, getY = function() return 4 end}
        end
        return nil
    end
    return v
end

local function person(keys, x, y)
    return {
        getVehicle = function() return nil end,
        getX = function() return x or 0 end,
        getY = function() return y or 0 end,
        getInventory = function()
            return {haveThisKeyId = function(_, id) return keys and keys[id] == true end}
        end
    }
end

-- Every lock shut: both front doors, each with its window, and the trunk.
local function lockedCar()
    return {
        {id = "DoorFrontLeft", seat = 0, door = {locked = true}, childWindow = "WindowFrontLeft"},
        {id = "DoorFrontRight", seat = 1, door = {locked = true}, childWindow = "WindowFrontRight"},
        {id = "TrunkDoor", door = {locked = true}},
        {id = "WindowFrontLeft", window = {}},
        {id = "WindowFrontRight", window = {}},
        {id = "Windshield", window = {}}
    }
end
local DFL, DFR, TRUNK, WFL, _, SHIELD = 1, 2, 3, 4, 5, 6

local stranger = person()
local function allows(parts, kind, seat, rooms, who, opts)
    return Core.routeAllows(fakeVehicle(parts, opts), who or stranger, {kind = kind, seat = seat}, rooms)
end
local function refuses(parts, kind, seat, rooms, who, opts)
    return (allows(parts, kind, seat, rooms, who, opts)) == false
end

-- At the back --------------------------------------------------------------

local ok, why = allows(lockedCar(), "rear", nil, VAN)
check("rear: a locked trunk keeps a stranger out", ok, false)
check("and says the back is locked", why, "IGUI_PhunInteriors_TrunkLocked")
check("rear: the key opens it", allows(lockedCar(), "rear", nil, VAN, person({[77] = true})), true)
check("rear: the wrong key does not", refuses(lockedCar(), "rear", nil, VAN, person({[5] = true})), true)
check("rear: the key in the door opens it", allows(lockedCar(), "rear", nil, VAN, nil, {keyOnDoor = true}), true)

local car = lockedCar()
car[TRUNK].door.locked = false
check("rear: an unlocked trunk lets you in", allows(car, "rear", nil, VAN), true)
car = lockedCar()
car[TRUNK].door.open = true
check("rear: an open trunk lets you in", allows(car, "rear", nil, VAN), true)
car = lockedCar()
car[TRUNK].missing = true
check("rear: a missing trunk lid lets you in", allows(car, "rear", nil, VAN), true)

-- The first report: Lock Doors leaves the trunk alone, so the doors are not
-- what the back asks.
car = lockedCar()
car[DFL].door.locked = false
check("rear: an unlocked cab door does not open the trunk", refuses(car, "rear", nil, VAN), true)
car = lockedCar()
car[SHIELD].window.destroyed = true
check("rear: nor does a smashed windshield", refuses(car, "rear", nil, CAB), true)

check("rear: a vehicle with no rear door is open",
    allows({{id = "DoorFrontLeft", seat = 0, door = {locked = true}}}, "rear", nil, VAN), true)
check("rear: DoorRear is the trunk too", refuses({
    {id = "DoorFrontLeft", seat = 0, door = {locked = false}},
    {id = "DoorRear", door = {locked = true}}
}, "rear", nil, VAN), true)

car = lockedCar()
car[TRUNK].door.locked = false
ok, why = allows(car, "rear", nil, BOAT)
check("rear: a room with no back cannot be entered from it, open or not", ok, false)
check("and says so", why, "IGUI_PhunInteriors_NoRearEntry")

-- At a cab door ------------------------------------------------------------

car = lockedCar()
car[DFL].door.locked = false
check("cab: the unlocked door you are at lets you in", allows(car, "cab", 0, CAB), true)
-- The report this whole design answers: the OTHER door was unlocked.
check("cab: the door you are NOT at being unlocked does not", refuses(car, "cab", 1, CAB), true)

ok, why = allows(car, "cab", 0, VAN)
check("cab: an open door into a room with no cab exit is refused", ok, false)
check("and the player is sent round the back", why, "IGUI_PhunInteriors_BoardAtRear")

ok, why = allows(lockedCar(), "cab", 0, CAB)
check("cab: a locked door keeps a stranger out", ok, false)
check("and says it is locked", why, "IGUI_PhunInteriors_VehicleLocked")
check("cab: the key opens it", allows(lockedCar(), "cab", 0, CAB, person({[77] = true})), true)

car = lockedCar()
car[DFL].door.open = true
check("cab: an open door lets you in", allows(car, "cab", 0, CAB), true)
car = lockedCar()
car[DFL].missing = true
check("cab: a missing door lets you in", allows(car, "cab", 0, CAB), true)
car = lockedCar()
car[WFL].window.destroyed = true
check("cab: that door's own smashed window lets you reach in", allows(car, "cab", 0, CAB), true)
check("cab: but not the other door's", refuses(car, "cab", 1, CAB), true)
car = lockedCar()
car[WFL].window.open = true
check("cab: an open one too", allows(car, "cab", 0, CAB), true)
car = lockedCar()
car[WFL].missing = true
check("cab: and a missing one", allows(car, "cab", 0, CAB), true)
car = lockedCar()
car[SHIELD].window.destroyed = true
car[SHIELD].missing = true
check("cab: a smashed or missing windshield is not a way in", refuses(car, "cab", 0, CAB), true)

check("cab: a doorless seat reachable from outside is open",
    allows(lockedCar(), "cab", 2, CAB, nil, {seats = 3, outside = {[2] = true}}), true)
check("cab: a doorless seat with no outside position is not",
    refuses(lockedCar(), "cab", 2, CAB, nil, {seats = 3}), true)

-- At a side door -----------------------------------------------------------

check("door: a locked side door keeps a stranger out", refuses(lockedCar(), "door", 0, VAN), true)
car = lockedCar()
car[DFL].door.locked = false
check("door: unlocked, it lets you in whatever the room's exits", allows(car, "door", 0, VAN), true)
check("door: even with no back", allows(car, "door", 0, BOAT), true)
car = lockedCar()
car[TRUNK].door.locked = false
check("door: the trunk does not open a side door", refuses(car, "door", 0, VAN), true)

-- Already in a seat --------------------------------------------------------

-- A seat and the interior are the same vehicle, so a seated player goes in
-- whatever exits the room has. Requiring `cab` here shut drivers out of the
-- prison bus, every camper and the VW buses (reported 2026-11-29).
check("seat: a plain van can be gone through from a seat, locks or no locks",
    Core.routeAllows(fakeVehicle(lockedCar()), stranger, {kind = "seat"}, VAN), true)
check("seat: so can a room with a cab exit",
    Core.routeAllows(fakeVehicle(lockedCar()), stranger, {kind = "seat"}, CAB), true)
check("seat: and a room with no back",
    Core.routeAllows(fakeVehicle(lockedCar()), stranger, {kind = "seat"}, BOAT), true)

-- Nowhere in particular ----------------------------------------------------

check("anywhere: everything locked keeps a stranger out", refuses(lockedCar(), "anywhere", nil, CAB), true)
car = lockedCar()
car[TRUNK].door.locked = false
check("anywhere: an unlocked trunk is a way in", allows(car, "anywhere", nil, VAN), true)
check("anywhere: but not into a room with no back", refuses(car, "anywhere", nil, BOAT), true)
car = lockedCar()
car[DFR].door.locked = false
check("anywhere: an unlocked door is a way in", allows(car, "anywhere", nil, VAN), true)
check("anywhere: a trailer with no doors is never locked", allows({{id = "TrailerTrunk"}}, "anywhere", nil, VAN), true)

-- Settings -----------------------------------------------------------------

SandboxVars = {VehicleEasyUse = true}
check("VehicleEasyUse is not a way in", refuses(lockedCar(), "rear", nil, VAN), true)
SandboxVars = nil

Core.settings.EntryNeedsUnlocked = false
check("with the setting off the locks are not asked", allows(lockedCar(), "rear", nil, VAN), true)
check("but a room with no back is still not entered from it", refuses(lockedCar(), "rear", nil, BOAT), true)
check("nor a plain van from the cab", refuses(lockedCar(), "cab", 0, VAN), true)
Core.settings.EntryNeedsUnlocked = true

-- Planning the walk --------------------------------------------------------
-- The vehicle is boarded at the rear, whose area is at (0, 4); its doors are
-- seat 0 at (-2, -1) and seat 1 at (2, -1), a little ahead of the middle at
-- the origin, as a step van's are.

local savedRoute, savedFor, savedDoors = Core.entryRoute, Core.boardingFor, Core.vehicleDoors
local REAR = {area = "TruckBed"}
local at = nil
Core.entryRoute = function()
    if at then
        return at
    end
    return nil, REAR
end
Core.boardingFor = function() return REAR end
Core.vehicleDoors = function()
    return {{seat = 0, x = -2, y = -1}, {seat = 1, x = 2, y = -1}}
end
local function describe(plan)
    return plan and (plan.kind .. "/" .. tostring(plan.seat) .. "/" .. tostring(plan.walk)) or "none"
end

-- The choice is vanilla's: the nearest way in the room has, walked to, and
-- the lock tried on arrival. So a lock never changes WHERE you go.

-- Standing at the trunk: that is the way, locked or not.
at = {kind = "rear", point = REAR}
car = lockedCar()
car[DFL].door.locked = false
check("plan: at a locked trunk, the trunk is still the way, walked to and tried there",
    describe(Core.planEntry(fakeVehicle(car), person(nil, 0, 4), CAB)), "rear/nil/true")
check("and routeAllows then refuses it there, naming the trunk part",
    select(3, Core.routeAllows(fakeVehicle(car), person(nil, 0, 4), at, CAB)):getId(), "TrunkDoor")

at = {kind = "cab", seat = 1, point = REAR}
check("plan: at a cab door of a cab room, that door is the way, still walked to",
    describe(Core.planEntry(fakeVehicle(lockedCar()), person(nil, 2, -1), CAB)), "cab/1/true")
check("plan: at a cab door of a plain van, the trunk is walked to instead",
    describe(Core.planEntry(fakeVehicle(lockedCar()), person(nil, 2, -1), VAN)), "rear/nil/true")
at = nil

-- At no way in: the nearest the room has, whatever its lock.
check("plan: behind the vehicle, the trunk is walked to though it is locked",
    describe(Core.planEntry(fakeVehicle(lockedCar()), person(nil, 0, 7), CAB)), "rear/nil/true")
check("plan: beside a front door of a cab room, that door, though it is locked",
    describe(Core.planEntry(fakeVehicle(lockedCar()), person(nil, -4, -1), CAB)), "cab/0/true")
car = lockedCar()
car[DFR].door.locked = false
check("plan: and the far door being open does not draw you to it",
    describe(Core.planEntry(fakeVehicle(car), person(nil, -4, -1), CAB)), "cab/0/true")
check("plan: a plain van's front doors are never a way in, so the trunk is walked to",
    describe(Core.planEntry(fakeVehicle(car), person(nil, 4, -1), VAN)), "rear/nil/true")

-- The second report: by the back half of a step van's side, the cab door
-- MEASURES nearer than the rear area past the bumper, and you were walked
-- forward past the trunk. Which half you are by decides.
check("plan: by the back half of the side, the trunk, though the cab door measures nearer",
    describe(Core.planEntry(fakeVehicle(lockedCar()), person(nil, 2, 1.5), CAB)), "rear/nil/true")
check("plan: by the front half, the cab door",
    describe(Core.planEntry(fakeVehicle(lockedCar()), person(nil, 2, -0.5), CAB)), "cab/1/true")

-- The third: at the bonnet both front doors are as near as each other, and
-- which one you were walked to was a coin toss. An open one wins a near tie.
car = lockedCar()
car[DFR].door.locked = false
check("plan: at the bonnet, the open front door of two equally near",
    describe(Core.planEntry(fakeVehicle(car), person(nil, 0, -3), CAB)), "cab/1/true")
car = lockedCar()
car[DFL].door.locked = false
check("plan: whichever side it is on",
    describe(Core.planEntry(fakeVehicle(car), person(nil, 0, -3), CAB)), "cab/0/true")
check("plan: both locked, the nearer, to be refused there",
    describe(Core.planEntry(fakeVehicle(lockedCar()), person(nil, 0.3, -3), CAB)), "cab/1/true")

local none
none, why = Core.planEntry(fakeVehicle(lockedCar()), person(nil, 0, 7), {"test.nothing"})
check("plan: a room with neither a back nor a cab has no way in", describe(none), "none")
check("and says the back", why, "IGUI_PhunInteriors_NoRearEntry")

-- A side door vehicle walks to its nearest door and asks that one lock.
local SIDE = {door = true}
Core.entryRoute = function() return nil, SIDE end
Core.boardingFor = function() return SIDE end
car = lockedCar()
car[DFR].door.locked = false
check("plan: a side door vehicle goes to the nearest door",
    describe(Core.planEntry(fakeVehicle(car), person(nil, 3, 0), BOAT)), "door/1/true")

Core.entryRoute, Core.boardingFor, Core.vehicleDoors = savedRoute, savedFor, savedDoors

os.exit(r.finish("locks") == 0 and 0 or 1)

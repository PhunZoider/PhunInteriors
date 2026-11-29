require "PhunInteriors/core"
local Core = PhunInteriors

-- ---------------------------------------------------------------------------
-- Where you have to stand to get in.
--
-- The vehicle already says where its doors are: every seat's `position
-- outside` is an offset in the vehicle's own frame, and every `area` is a
-- rectangle in it. Both turn with the vehicle, which is why this never names
-- a compass direction -- a caravan's door is only on its east side while it
-- is parked facing north. So a boarding point is always one of those two
-- things, and never a number of ours.
--
--   "TruckBed", "SeatRearRight", ...   a named area: stand in it
--   "door"                             any seat's outside position: stand by
--                                      it, the way ISEnterVehicle requires
--
-- Resolved in this order, and each step only if the vehicle declares it:
--
--   1. what Core.registerBoarding says for this script
--   2. the rear -- TruckBed, then TrunkDoor, the same list Client.groundBeside
--      uses for a rear exit, so a van is entered and left by its back doors
--   3. "door"
--   4. nothing, which means anywhere next to the vehicle, as before
--
-- Step 1 exists because step 2 cannot be derived correctly for everything.
-- Every side-door vehicle bound on this map declares a TruckBed area: the
-- KI5 caravans, the 63Type2Van, both RVs. So the rear is a wrong answer that
-- looks deliberate for exactly the vehicles a side door matters on, and only
-- the author can say so.
--
-- Per SCRIPT, not per binding, because it is a fact about the vehicle alone.
-- A binding is per room and names every vehicle that overflows into that
-- room, so an `entry` on one would apply to vans that merely fall back into a
-- caravan's room -- and one vehicle named by two bindings could be given two
-- answers.
--
-- Shared, and there is one copy. The client walks to the point this names and
-- the server refuses anybody who is not at it; two copies of "where the door
-- is" would disagree about exactly the vehicles that matter.
-- ---------------------------------------------------------------------------

-- The rear, best first. Mirrors AREAS_FOR.rear in client_main.lua.
local REAR = {"TruckBed", "TrunkDoor"}

-- ISEnterVehicle:start refuses a character more than 2 from the seat's
-- outside position, so that is the distance a door means. The extra half is
-- for the server's copy of the position, which can trail the client's.
local DOOR_REACH = 2.5
-- How far outside an area's rectangle still counts as standing at it.
local AREA_SLACK = 1.0

--- Say where a script is boarded. `map` is {[script] = "AreaName" | "door"}.
--
-- A later call for the same script replaces the earlier one, the way a
-- binding re-registered under its own id does.
function Core.registerBoarding(map)
    if type(map) ~= "table" then
        Core.logLn("registerBoarding needs a table of script = boarding point")
        return
    end
    for script, point in pairs(map) do
        if type(script) == "string" and type(point) == "string" and point ~= "" then
            Core.boarding[string.lower(script)] = point
        else
            Core.logLn("registerBoarding ignored " .. tostring(script) .. " = " .. tostring(point))
        end
    end
end

local function hasArea(vehicle, area)
    return vehicle.getAreaCenter and vehicle:getAreaCenter(area) ~= nil
end

--- Every seat that has a door, as {seat, x, y}. Empty for a vehicle with none.
--
-- A seat with no outside position is one an author closed off with an empty
-- `position outside {}` block -- see Core.seatIsEnterable -- so it is not a
-- door. Occupied seats still count: somebody sitting in the passenger seat of
-- an RV does not move its door.
-- One vector reused rather than one per call, as vanilla's own
-- distanceToPassengerPosition does. Made on first use, not at load.
local WORLD_POS

function Core.vehicleDoors(vehicle)
    local out = {}
    if not vehicle.getMaxPassengers then
        return out
    end
    WORLD_POS = WORLD_POS or Vector3f.new()
    for seat = 0, vehicle:getMaxPassengers() - 1 do
        local position = vehicle:getPassengerPosition(seat, "outside")
        if position then
            local world = vehicle:getWorldPos(position:getOffset(), WORLD_POS)
            if world then
                table.insert(out, {
                    seat = seat,
                    x = world:x(),
                    y = world:y()
                })
            end
        end
    end
    return out
end

--- Where this vehicle is boarded: {area = id}, {door = true}, or nil.
--
-- Nil means nowhere in particular, which is what every vehicle got before
-- this existed, and it is also the answer when the setting is off.
function Core.boardingFor(vehicle)
    if not vehicle or not Core.settings.EntryAtBoardingPoint then
        return nil
    end
    local script = vehicle.getScript and vehicle:getScript()
    local full = script and string.lower(tostring(script:getFullName())) or nil

    local stated = full and Core.boarding[full]
    if stated == "door" then
        if #Core.vehicleDoors(vehicle) > 0 then
            return {
                door = true
            }
        end
    elseif stated then
        if hasArea(vehicle, stated) then
            return {
                area = stated
            }
        end
    end
    if stated then
        -- Falls through rather than refusing: a misspelt area in a table
        -- somebody else wrote should cost precision, not the vehicle.
        Core.debugLn("boarding: " .. tostring(full) .. " names '" .. stated ..
                         "', which it does not declare; using the default")
    end

    for _, area in ipairs(REAR) do
        if hasArea(vehicle, area) then
            return {
                area = area
            }
        end
    end
    if #Core.vehicleDoors(vehicle) > 0 then
        return {
            door = true
        }
    end
    return nil
end

--- Is this character within `slack` of the named area?
--
-- Measured from the area's centre against a circle round its rectangle, so
-- it needs no heading and no local frame. Deliberately NOT getAreaDist: from
-- the bytecode that is |lx + |x - w/2|| + |lz + |y - h/2||, a Manhattan
-- distance to one corner of the area rather than to the rectangle, so a
-- player at the other rear corner of a trailer read as well over a tile away
-- while standing at its back. w and h are the script's own numbers, the ones
-- isInArea compares the local position against.
function Core.nearArea(vehicle, areaId, character, slack)
    local centre = vehicle:getAreaCenter(areaId)
    if not centre then
        return false
    end
    local script = vehicle:getScript()
    local area = script and script:getAreaById(areaId)
    local reach = slack
    if area then
        local hw, hh = (area:getW() or 0) / 2, (area:getH() or 0) / 2
        reach = reach + math.sqrt(hw * hw + hh * hh)
    end
    local dx, dy = character:getX() - centre:getX(), character:getY() - centre:getY()
    return dx * dx + dy * dy <= reach * reach
end

--- Is this character standing where the vehicle is boarded?
-- Returns true, or false plus the boarding point it wanted.
--
-- Somebody already aboard is always there: moving from a seat into the
-- interior is an internal move, which is the rule Core.vehicleMotionAllows
-- is built on.
function Core.atBoardingPoint(vehicle, character)
    if character:getVehicle() == vehicle then
        return true
    end
    local point = Core.boardingFor(vehicle)
    if not point then
        return true
    end
    if point.area then
        -- isInArea is what vanilla's own server side trunk access gates on
        -- (Vehicles.ContainerAccess). It is exact, and pathToVehicleArea stops
        -- "close enough" to its target, so on a thin area -- the livestock
        -- trailer's TruckBed is 0.8 x 0.44 -- the walk routinely ends just
        -- outside it and needs the slack.
        if vehicle:isInArea(point.area, character) then
            return true
        end
        if Core.nearArea(vehicle, point.area, character, AREA_SLACK) then
            return true
        end
        return false, point
    end
    local cx, cy = character:getX(), character:getY()
    for _, door in ipairs(Core.vehicleDoors(vehicle)) do
        local dx, dy = door.x - cx, door.y - cy
        if dx * dx + dy * dy <= DOOR_REACH * DOOR_REACH then
            return true
        end
    end
    return false, point
end

--- What to tell somebody who is not at the boarding point.
--
-- Two messages rather than the area's name, because an area id is script
-- vocabulary -- nobody playing knows what "SeatRearRight" means -- and the
-- rear is the only one with a plain English name that is always true.
function Core.boardingRefusal(point)
    for _, area in ipairs(REAR) do
        if point and point.area == area then
            return "IGUI_PhunInteriors_BoardAtRear"
        end
    end
    return "IGUI_PhunInteriors_BoardAtDoor"
end

-- ---------------------------------------------------------------------------
-- Which way in, and whether it is open.
--
-- Getting into the interior is getting into the vehicle by one particular
-- way, so the question is always "where are you, and is that way open":
--
--   rear      standing at the rear boarding point (TruckBed, TrunkDoor). The
--             trunk has to be open to you, and the room has to have a way out
--             at the back (`rear`, on unless a room says otherwise).
--   door      standing at a boarding point that is NOT the rear: the side door
--             of a camper, a caravan, an RV, a VW bus. That door has to be
--             open to you, and nothing is asked of the room, because the
--             room's own door is that door.
--   cab       standing at a seat's door of a vehicle boarded at the rear. You
--             are getting in through the cab, so that seat has to be open to
--             you and the room has to have a cab exit.
--   seat      already sitting in it. Past the locks by definition, and asks
--             nothing of the room either: a seat and the interior are the same
--             vehicle, so moving between them is an internal move. Requiring a
--             cab exit here was tried on 2026-11-28 and shut the driver out of
--             nearly every room on the map -- the prison bus, every camper,
--             the VW buses and most vans have no `cab` -- reported the next
--             day as a regression.
--   anywhere  the vehicle has no boarding point (EntryAtBoardingPoint off, or
--             it declares nothing). Any open way in will do.
--
-- "Open to you" is vanilla's: holding the key, or the key left in the door,
-- opens everything. Otherwise a door is open when it is missing, open or
-- unlocked, or when its OWN window is missing, open or smashed so you can
-- reach in -- that last one read out of BaseVehicle.canUnlockDoor, which is
-- what ISVehicleMenu.onEnterAux's ISUnlockVehicleDoor ends in.
--
-- This replaced a single "is the vehicle locked" test, and every way that
-- went wrong was a lock somewhere else on the vehicle answering for the one
-- in front of you (all reported 2026-11-28): the trunk, which Lock Doors never
-- locks; any window, a cracked windshield included; a seat with no door; and
-- the other door of a car whose near door was locked. And VehicleEasyUse,
-- which vanilla reads only when a door is created, to spawn it unlocked, so it
-- is no exemption here either.
-- ---------------------------------------------------------------------------

-- The rear door, by the names vanilla's own TruckBed access and its trunk lock
-- toggle look for, in their order.
local TRUNK_DOORS = {"TrunkDoor", "DoorRear", "TrunkDoorOpened"}

local function isRear(point)
    for _, area in ipairs(REAR) do
        if point and point.area == area then
            return true
        end
    end
    return false
end

--- Is a door part one somebody can get through without a key?
-- Returns the reason, for the debug line, or nil. The part must have a door.
local function doorPasses(part)
    local door = part:getDoor()
    local id = part:getId()
    if not part:getInventoryItem() then
        return id .. " is missing"
    end
    if door:isOpen() then
        return id .. " is open"
    end
    if not door:isLocked() then
        return id .. " is unlocked"
    end
    local child = part.getChildWindow and part:getChildWindow()
    if child then
        local window = child:getWindow()
        if not child:getInventoryItem() then
            return id .. "'s window is missing"
        end
        if window and window:isOpen() then
            return id .. "'s window is open"
        end
        if window and window:isDestroyed() then
            return id .. "'s window is smashed"
        end
    end
    return nil
end

--- Could a stranger get through the back without the key? Returns why, or nil.
--
-- A vehicle with no rear door at all -- a pickup bed, a flatbed -- has
-- nothing to lock, so it is open.
--- The rear door part, or nil.
local function trunkPart(vehicle)
    for _, id in ipairs(TRUNK_DOORS) do
        local part = vehicle.getPartById and vehicle:getPartById(id)
        if part and part:getDoor() then
            return part
        end
    end
    return nil
end

local function rearOpen(vehicle)
    for _, id in ipairs(TRUNK_DOORS) do
        local part = vehicle.getPartById and vehicle:getPartById(id)
        if part and part:getDoor() then
            return doorPasses(part)
        end
    end
    return "it has no rear door"
end

--- Could a stranger get into this seat from outside without the key?
-- Returns why, or nil.
--
-- A seat with no door of its own counts only when it can be reached from
-- outside, which is having an `outside` position: vanilla's VanSeats rear
-- seats have neither (see Core.seatIsEnterable). A motorbike or a doorless
-- jeep has one.
local function seatOpen(vehicle, seat)
    if not seat then
        return nil
    end
    local part = vehicle:getPassengerDoor(seat)
    if part and part:getDoor() then
        return doorPasses(part)
    end
    if vehicle:getPassengerPosition(seat, "outside") and (not vehicle.isSeatInstalled or vehicle:isSeatInstalled(seat)) then
        return "seat " .. seat .. " has no door"
    end
    return nil
end

local function anySeatOpen(vehicle)
    local seats = vehicle.getMaxPassengers and vehicle:getMaxPassengers() or 0
    for seat = 0, seats - 1 do
        local why = seatOpen(vehicle, seat)
        if why then
            return why
        end
    end
    return nil
end

--- Does any of these rooms have this way out? `rear` is on unless a room
--- says `rear = false`; `cab` is off unless it says `cab = true`.
local function roomsHave(roomIds, field)
    for _, id in ipairs(roomIds or {}) do
        local room = Core.rooms[id]
        if room then
            if field == "cab" and room.cab then
                return true
            end
            if field == "rear" and room.rear ~= false then
                return true
            end
        end
    end
    return false
end

--- The seat whose door is nearest a point, and how far, or nil.
local function seatNearest(vehicle, x, y)
    local best, bestDistance
    for _, door in ipairs(Core.vehicleDoors(vehicle)) do
        local dx, dy = door.x - x, door.y - y
        local distance = dx * dx + dy * dy
        if not bestDistance or distance < bestDistance then
            best, bestDistance = door.seat, distance
        end
    end
    return best, bestDistance and math.sqrt(bestDistance)
end

--- The door nearest this character, or nil. What the walk heads for.
function Core.nearestVehicleDoor(vehicle, character)
    return (seatNearest(vehicle, character:getX(), character:getY()))
end

--- Which way in is this character at? A route table, or nil plus the
--- boarding point for Core.boardingRefusal.
--
-- A route is {kind = "seat" | "rear" | "door" | "cab" | "anywhere", seat,
-- point}; see the block above for what each kind means. Read from where the
-- character is standing, so the server answers it from its own copy of the
-- position when the request lands.
function Core.entryRoute(vehicle, character)
    if character:getVehicle() == vehicle then
        return {
            kind = "seat"
        }
    end
    local point = Core.boardingFor(vehicle)
    if not point then
        return {
            kind = "anywhere"
        }
    end
    if Core.atBoardingPoint(vehicle, character) then
        if isRear(point) then
            return {
                kind = "rear",
                point = point
            }
        end
        return {
            kind = "door",
            point = point,
            seat = Core.nearestVehicleDoor(vehicle, character)
        }
    end
    if isRear(point) then
        local seat, distance = seatNearest(vehicle, character:getX(), character:getY())
        if seat and distance <= DOOR_REACH then
            return {
                kind = "cab",
                seat = seat,
                point = point
            }
        end
    end
    return nil, point
end

--- May this character take this route in? True, or false plus a translation
--- key and, when a lock is what refused, the door part that is locked, so the
--- caller can play its IsLocked sound the way ISUnlockVehicleDoor:stop does.
--
-- `roomIds` is the room or rooms the entry could lead to: the one the vehicle
-- holds when the server knows it, otherwise every room it could be given,
-- which is what nil means. The client never knows the lease, so it asks the
-- wider question and is at worst more lenient than the server.
--
-- EntryNeedsUnlocked turns off the locks and nothing else: which way out a
-- room has is a fact about the room, not a setting. `quiet` skips the debug
-- line, for planEntry asking which of two tied doors is open.
function Core.routeAllows(vehicle, character, route, roomIds, quiet)
    local rooms = roomIds or Core.roomsForVehicle(vehicle)
    local kind = route and route.kind

    if kind == "seat" then
        return true
    end
    if kind == "rear" and not roomsHave(rooms, "rear") then
        return false, "IGUI_PhunInteriors_NoRearEntry"
    end
    if kind == "cab" and not roomsHave(rooms, "cab") then
        return false, "IGUI_PhunInteriors_BoardAtRear"
    end

    -- Every lock decision is logged at debug, allowed or refused, naming the
    -- way in and why. "It let me in" and "it would not let me in" are
    -- otherwise reports with nothing to go on, and the cause has three times
    -- been a lock nobody was looking at -- or the key in the tester's pocket.
    local function say(verdict, why)
        if quiet then
            return
        end
        Core.debugLn("lock: " .. tostring(vehicle.getScriptName and vehicle:getScriptName()) .. " " .. verdict ..
                         " by the " .. tostring(kind) .. (route.seat and (" (seat " .. route.seat .. ")") or "") .. ": " ..
                         why)
    end
    local function open(why)
        say("let a player in", why)
        return true
    end
    local function shut(key, why, part)
        say("refused a player", why)
        return false, key, part
    end

    if not Core.settings.EntryNeedsUnlocked then
        return true
    end
    if vehicle.isKeyIsOnDoor and vehicle:isKeyIsOnDoor() then
        return open("the key is in the door")
    end
    local inventory = character:getInventory()
    if inventory and inventory:haveThisKeyId(vehicle:getKeyId()) then
        return open("they carry the key")
    end

    local why
    if kind == "rear" then
        why = rearOpen(vehicle)
        if why then
            return open(why)
        end
        local part = trunkPart(vehicle)
        return shut("IGUI_PhunInteriors_TrunkLocked", tostring(part and part:getId()) .. " is locked", part)
    end
    if kind == "door" or kind == "cab" then
        why = seatOpen(vehicle, route.seat)
        if why then
            return open(why)
        end
        local part = route.seat and vehicle:getPassengerDoor(route.seat)
        return shut("IGUI_PhunInteriors_VehicleLocked", tostring(part and part:getId()) .. " is locked", part)
    end
    -- anywhere
    why = (roomsHave(rooms, "rear") and rearOpen(vehicle)) or anySeatOpen(vehicle)
    if why then
        return open(why)
    end
    return shut("IGUI_PhunInteriors_VehicleLocked", "every way in is locked")
end

--- Which way in should this character take? For the client, which has to
--- choose where to walk before anybody is standing anywhere.
--
-- Returns a route, with `walk = true` for every way in reached on foot,
-- or nil plus a translation key.
--
-- This is vanilla's order for getting into a seat: pick the way in, walk to
-- it, and only then try the door (ISVehicleMenu.onEnterAux queues the walk,
-- then ISUnlockVehicleDoor, which fails AT the door). So a lock does not
-- decide which way you go; PhunInteriorsEnterAction:start tests it on
-- arrival, and the server again when the request lands.
--
-- What decides it, for a vehicle boarded at the rear whose room has both a
-- back and a cab exit, is which HALF of the vehicle you are standing by:
-- behind its middle is the trunk, in front of it the cab. Not the raw
-- distance to each, because the two are measured to different kinds of
-- point -- a seat's door sits beside the middle of the body, the rear area
-- past the bumper -- so from the back half of a step van's side the cab door
-- measured nearer and you were walked forward past the trunk you were
-- standing by (reported 2026-11-28).
--
-- Among doors, the nearest -- and when two are within a square of each other,
-- as both front doors are to somebody standing at the bonnet, an open one
-- rather than a coin toss. That is the only place a lock is looked at, and it
-- never sends you past a clearly nearer door.
--
-- Already seated, or a vehicle with no boarding point, there is no walk, so
-- the whole answer, locks included, is given at once.
local TIE = 1.0

function Core.planEntry(vehicle, character, roomIds)
    local rooms = roomIds or Core.roomsForVehicle(vehicle)
    local here, point = Core.entryRoute(vehicle, character)
    if here and (here.kind == "seat" or here.kind == "anywhere") then
        local ok, why = Core.routeAllows(vehicle, character, here, rooms)
        if ok then
            return here
        end
        return nil, why
    end
    point = point or (here and here.point) or Core.boardingFor(vehicle)
    if not point then
        return nil, "IGUI_PhunInteriors_VehicleLocked"
    end

    local cx, cy = character:getX(), character:getY()

    -- The nearest of these routes, an open one breaking a near tie.
    local function nearestOf(routes)
        local scored = {}
        for _, entry in ipairs(routes) do
            local dx, dy = entry.x - cx, entry.y - cy
            table.insert(scored, {
                route = entry.route,
                d = math.sqrt(dx * dx + dy * dy)
            })
        end
        if #scored == 0 then
            return nil
        end
        table.sort(scored, function(a, b)
            return a.d < b.d
        end)
        for _, entry in ipairs(scored) do
            if entry.d > scored[1].d + TIE then
                break
            end
            if Core.routeAllows(vehicle, character, entry.route, rooms, true) then
                return entry.route
            end
        end
        return scored[1].route
    end

    local function doorRoutes(kind)
        local out = {}
        for _, door in ipairs(Core.vehicleDoors(vehicle)) do
            table.insert(out, {
                route = {
                    kind = kind,
                    seat = door.seat,
                    point = point,
                    walk = true
                },
                x = door.x,
                y = door.y
            })
        end
        return out
    end

    local best
    if isRear(point) then
        local centre = vehicle:getAreaCenter(point.area)
        local rear = roomsHave(rooms, "rear") and centre and {
            kind = "rear",
            point = point,
            walk = true
        }
        local cabs = roomsHave(rooms, "cab") and doorRoutes("cab") or {}
        if rear and #cabs > 0 then
            -- Which half: the player's offset from the vehicle's middle,
            -- along the line from the middle to the rear area.
            local mx, my = vehicle:getX(), vehicle:getY()
            local ax, ay = centre:getX() - mx, centre:getY() - my
            if (cx - mx) * ax + (cy - my) * ay >= 0 then
                best = rear
            else
                best = nearestOf(cabs)
            end
        else
            best = rear or nearestOf(cabs)
        end
    elseif point.area then
        local centre = vehicle:getAreaCenter(point.area)
        if centre then
            best = {
                kind = "door",
                point = point,
                seat = seatNearest(vehicle, centre:getX(), centre:getY()),
                walk = true
            }
        end
    else
        best = nearestOf(doorRoutes("door"))
    end

    if best then
        return best
    end
    -- No way in this vehicle offers leads to the room: a rear-boarded vehicle
    -- whose room has neither a back nor a cab. routeAllows says which.
    local _, why = Core.routeAllows(vehicle, character, {
        kind = "rear",
        point = point
    }, rooms)
    return nil, why or Core.boardingRefusal(point)
end

return Core

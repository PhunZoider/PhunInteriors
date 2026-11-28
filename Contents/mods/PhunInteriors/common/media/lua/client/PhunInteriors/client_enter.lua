if isServer() then
    return
end
require "PhunInteriors/client_main"
local Core = PhunInteriors
local Client = Core.client

-- ---------------------------------------------------------------------------
-- Getting in takes time and can be interrupted, so the interior is not an
-- escape hatch you can reach mid chase. The server still re-checks everything
-- when the action completes; this is the felt cost, not the enforcement.
-- ---------------------------------------------------------------------------

PhunInteriorsEnterAction = ISBaseTimedAction:derive("PhunInteriorsEnterAction")

--- Out of any vehicle, or already aboard the one we are climbing into.
--
-- It used to demand getVehicle() == nil, which meant a seated player could
-- only ever get here after ISExitVehicle had run. That action's isValid is
-- vehicle:isStopped(), so in a *moving* vehicle it never ran, this never
-- became valid, and the queue dropped both -- silently. Entering the back of a
-- van somebody else was towing was impossible, and looked like a broken menu.
function PhunInteriorsEnterAction:isValid()
    if not self.vehicle then
        return false
    end
    local current = self.character:getVehicle()
    return current == nil or current == self.vehicle
end

--- Seated players skip all the facing work: they cannot turn, so waiting on
--- shouldBeTurning would never finish.
function PhunInteriorsEnterAction:isAboard()
    return self.character:getVehicle() ~= nil
end

function PhunInteriorsEnterAction:waitToStart()
    if self:isAboard() then
        return false
    end
    self.character:faceThisObject(self.vehicle)
    return self.character:shouldBeTurning()
end

function PhunInteriorsEnterAction:update()
    if self:isAboard() then
        return
    end
    self.character:faceThisObject(self.vehicle)
end

function PhunInteriorsEnterAction:start()
    -- The walk is over, so this is where the door is tried, which is
    -- vanilla's order: ISVehicleMenu.onEnterAux walks to the seat and then
    -- ISUnlockVehicleDoor:start fails at the door with forceStop. Asked of
    -- wherever the character actually ended up, with the same two functions
    -- the server uses, so a refusal here is the one the server would give.
    -- Somebody seated was answered in full by beginEnter and is not asked.
    if not self:isAboard() then
        local route, point = Core.entryRoute(self.vehicle, self.character)
        local ok, why, part
        if route then
            ok, why, part = Core.routeAllows(self.vehicle, self.character, route)
        else
            ok, why = false, Core.boardingRefusal(point)
        end
        if not ok then
            if part and self.vehicle.playPartSound then
                self.vehicle:playPartSound(part, self.character, "IsLocked")
            end
            Client.notify({text = why, warning = true}, self.character)
            self:forceStop()
            return
        end
    end
    -- Loot is a standing animation and there is no seated equivalent worth
    -- borrowing, so somebody moving through from a seat just takes the time.
    if not self:isAboard() then
        self:setActionAnim("Loot")
    end
end

function PhunInteriorsEnterAction:stop()
    ISBaseTimedAction.stop(self)
end

function PhunInteriorsEnterAction:perform()
    -- Which door to put them back at on the way out. Somebody still in a seat
    -- comes back to that seat's door; for anyone on foot this is measured now
    -- rather than in beginEnter, because by now any ISExitVehicle has run and
    -- they are standing where they will actually be.
    local standSeat = self.seat
    if not standSeat or standSeat < 0 then
        standSeat = Client.nearestDoor(self.vehicle, self.character)
    end
    Client.requestEnter(self.vehicle, self.seat, standSeat, self.character)
    ISBaseTimedAction.perform(self)
end

function PhunInteriorsEnterAction:new(character, vehicle, seat)
    local o = ISBaseTimedAction.new(self, character)
    o.character = character
    o.vehicle = vehicle
    o.seat = seat or -1
    o.stopOnWalk = true
    o.stopOnRun = true
    o.stopOnAim = true

    local seconds = tonumber(Core.settings.EntryDelay) or 0
    -- maxTime is in ticks; roughly 60 per second at normal speed
    o.maxTime = seconds > 0 and (seconds * 60) or 1
    -- Vanilla honours the TimedActionInstant admin power everywhere; without
    -- this the entry delay ignores it, which makes testing painful.
    if character:isTimedActionInstant() then
        o.maxTime = 1
    end
    return o
end

--- Walk to the way in Core.planEntry chose, if we are not there already.
--
-- Vanilla's own pathing, to vanilla's own targets: pathToVehicleArea is how
-- ISVehicleMenu walks somebody to a trunk, and pathToVehicleSeat is how it
-- walks them to a door before ISEnterVehicle. The server reads the route off
-- where the player ends up (Core.entryRoute), so skipping this walk gets a
-- refusal rather than a way in.
--
-- A failed path clears the queue, entry action included, which is what
-- vanilla's trunk does too; the note is the only thing we add.
local function queueWalkTo(player, vehicle, plan)
    if not plan.walk then
        return
    end
    local walk
    if plan.kind == "cab" or (plan.kind == "door" and plan.seat and not (plan.point and plan.point.area)) then
        walk = ISPathFindAction:pathToVehicleSeat(player, vehicle, plan.seat)
    elseif plan.point and plan.point.area then
        walk = ISPathFindAction:pathToVehicleArea(player, vehicle, plan.point.area)
    else
        return
    end
    walk:setOnFail(function()
        Client.notify({text = "IGUI_PhunInteriors_BoardingUnreachable", warning = true}, player)
    end)
    ISTimedActionQueue.add(walk)
end

--- Queue the walk-to plus the entry action.
function Client.beginEnter(vehicle, player)
    if not player or not vehicle then
        return
    end

    -- Refuse here what can be refused without walking: a moving vehicle, a
    -- seat in a room with no way through from the cab, a room this vehicle
    -- offers no way into. planEntry picks the way in -- the one you are at,
    -- else the nearest the room has -- and the lock on it is tried when you
    -- get there, in PhunInteriorsEnterAction:start, as vanilla tries a door.
    -- The server is still the authority and re-checks all of it in
    -- Transit.canEnter.
    local allowed, why = Core.vehicleMotionAllows(vehicle, player)
    local plan
    if allowed then
        plan, why = Core.planEntry(vehicle, player)
        allowed = plan ~= nil
    end
    if not allowed then
        Client.notify({text = why, warning = true}, player)
        return
    end

    -- Capture the seat *here*, before anything leaves it. By the time the
    -- request reaches the server getSeat already returns -1, so this is the
    -- only moment it can be read.
    local seat = -1
    local current = player:getVehicle()

    if current == vehicle then
        -- Already aboard, so there is nothing to climb out of: moving from a
        -- seat into the interior is an internal move, the mirror of coming
        -- back out into a free seat. Client.teleport calls vehicle:exit() when
        -- the server says go, which is what actually vacates the seat.
        --
        -- Queueing ISExitVehicle here instead is what made entering a moving
        -- vehicle impossible -- its isValid is vehicle:isStopped().
        seat = vehicle:getSeat(player)
    elseif current then
        -- A different vehicle, which does have to be left properly. Vanilla
        -- only ever leaves a seat through ISExitVehicle; calling exit() from a
        -- menu skips the animation and the seat bookkeeping.
        ISTimedActionQueue.add(ISExitVehicle:new(player))
    end

    if current ~= vehicle then
        queueWalkTo(player, vehicle, plan)
    end

    ISTimedActionQueue.add(PhunInteriorsEnterAction:new(player, vehicle, seat))
end

-- ---------------------------------------------------------------------------
-- Going into a placed world object -- a tent, a bound fixture.
--
-- The same shape as a vehicle: walk to it, then a timed action with the same
-- entry delay, cancelled by walking, running or aiming, and only then the
-- request. It used to send the request straight from the menu, so "Go
-- inside" on a tent twenty squares away put you in its room on the spot,
-- with no walk and no delay (reported 2026-11-28).
--
-- The walk is vanilla's own for a world object, luautils.walkAdj, to a free
-- square beside the one clicked. A multi-tile object is any of its tiles, so
-- that is the near side of the tent rather than its anchor corner.
-- ---------------------------------------------------------------------------

PhunInteriorsEnterObjectAction = ISBaseTimedAction:derive("PhunInteriorsEnterObjectAction")

function PhunInteriorsEnterObjectAction:isValid()
    return self.square ~= nil and self.character:getVehicle() == nil
end

function PhunInteriorsEnterObjectAction:waitToStart()
    self.character:faceLocation(self.square:getX(), self.square:getY())
    return self.character:shouldBeTurning()
end

function PhunInteriorsEnterObjectAction:update()
    self.character:faceLocation(self.square:getX(), self.square:getY())
end

function PhunInteriorsEnterObjectAction:start()
    self:setActionAnim("Loot")
end

function PhunInteriorsEnterObjectAction:stop()
    ISBaseTimedAction.stop(self)
end

function PhunInteriorsEnterObjectAction:perform()
    Client.requestEnterObject(self.square, self.character)
    ISBaseTimedAction.perform(self)
end

function PhunInteriorsEnterObjectAction:new(character, square)
    local o = ISBaseTimedAction.new(self, character)
    o.character = character
    o.square = square
    o.stopOnWalk = true
    o.stopOnRun = true
    o.stopOnAim = true
    local seconds = tonumber(Core.settings.EntryDelay) or 0
    o.maxTime = seconds > 0 and (seconds * 60) or 1
    if character:isTimedActionInstant() then
        o.maxTime = 1
    end
    return o
end

--- Walk beside this object's square, then go in.
function Client.beginEnterObject(square, player)
    if not square or not player then
        return
    end
    if player:getVehicle() then
        ISTimedActionQueue.add(ISExitVehicle:new(player))
    end
    -- walkAdj clears the queue unless told to keep it, which would drop the
    -- exit just queued; it is false when there is no free square to stand on.
    if not luautils.walkAdj(player, square, player:getVehicle() ~= nil) then
        Client.notify({text = "IGUI_PhunInteriors_BoardingUnreachable", warning = true}, player)
        return
    end
    ISTimedActionQueue.add(PhunInteriorsEnterObjectAction:new(player, square))
end

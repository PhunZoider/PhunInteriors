if isClient() then
    return
end
require "PhunInteriors/registry"
require "PhunInteriors/tools"
local Core = PhunInteriors
local Transit = require "PhunInteriors/transit"
local Commands = {}

-- How far from a world object's clicked square somebody may be to go in.
-- walkAdj leaves them within 1.6 of its middle; the rest is for the server's
-- copy of their position trailing the client's.
local OBJECT_REACH = 3

--- Find the vehicle a client claims to be interacting with, without trusting
--- the client about which vehicle that is.
local function nearPlayer(player, x, y)
    local dx, dy = x - player:getX(), y - player:getY()
    return (dx * dx + dy * dy) <= 100
end

local function resolveVehicle(player, args)
    -- The id the client picked, first. getVehicleById is the direction vanilla
    -- proves (VehicleCommands resolves a client's getId() that way about thirty
    -- times), and it is the one route that does not go through a square. The
    -- square test refuses a vehicle with no physics controller, which is an
    -- unhitched KI5 caravan on its jack: entry said "there is no vehicle here"
    -- until the player sat in it and gave it a controller back. Still checked
    -- for distance, so the id is never taken on trust.
    local id = args and tonumber(args.id)
    local byId = id and getVehicleById(id)
    if byId and nearPlayer(player, byId:getX(), byId:getY()) then
        return byId
    end

    local vehicle = player:getVehicle() or player:getUseableVehicle()
    if vehicle then
        return vehicle
    end

    if not args or not args.x then
        return nil
    end

    -- The client sent a position. Accept it only if it is close enough to the
    -- player to be plausible.
    if not nearPlayer(player, args.x, args.y) then
        Core.debugLn("rejected an enter request for a vehicle too far from the player")
        return nil
    end

    local z = math.floor(args.z or 0)
    local square = getCell():getGridSquare(args.x, args.y, z)
    return (square and square:getVehicleContainer()) or Core.loadedVehicleNear(args.x, args.y, z, 3)
end

Commands[Core.commands.playerSetup] = function(player, args)
    -- A player who logs in already standing in a room needs their occupancy
    -- rebuilt before the leash sees them and ejects them.
    --
    -- And if there is no lease to rebuild it from, they are in a room that is
    -- nobody's -- reclaimed while they were away, or released out from under
    -- them. Recover cannot help with that; rescueStranded puts them back where
    -- they went in, which is the one thing still known about them.
    --
    -- A respawn sends this too, because a new character is a new IsoPlayer and
    -- the client's own setup runs only once. Without it a character respawned
    -- into a room claimed as their safehouse had no occupancy, so no leash and
    -- no "Step outside", until a relog sent the first one again. Whatever the
    -- dead character held is ended first: the new one is wherever the respawn
    -- put them, and recover asks that question from scratch.
    --
    -- Unless that was off the floor of a claimed room, which vanilla does to any
    -- long one; see Transit.settleSafehouseRespawn.
    --
    -- Asked at the position the client reports, because the server's own copy
    -- may not have caught up. Taking it on trust costs nothing: it only ever
    -- decides whether somebody is in a room their own lease or claim covers,
    -- and a client already says where its own player is.
    local respawned = args and args.respawned
    if respawned then
        Transit.endVisitOnDeath(player)
        local at = nil
        if type(args.x) == "number" and type(args.y) == "number" and type(args.z) == "number" then
            at = {x = args.x, y = args.y, z = args.z}
        end
        local placed = Transit.recoverRespawn(player, at)
        Core.logLn(string.format("%s respawned; client reports %s,%s,%s, server sees %s,%s,%s; %s",
            tostring(Core.playerKey(player)), tostring(args.x), tostring(args.y), tostring(args.z),
            tostring(player:getX()), tostring(player:getY()), tostring(player:getZ()),
            placed and "they are in a room" or "they are not in a room"))
    end
    if not Core.occupants[Core.playerKey(player)] then
        if not Transit.recover(player) then
            Transit.rescueStranded(player)
        end
    end

    -- Then tell them, because the client has no other way to find out. It
    -- only learns it is inside from a teleport, and reconnecting is the one
    -- path into a room that does not involve one.
    -- What the editor changed. A client boots the shipped registry only, so
    -- without this an editor-made binding is invisible to it. Not again on a
    -- respawn: the client's lua, and the overrides it was sent, survive death.
    if not respawned then
        require("PhunInteriors/admin").pushOverrides(player)

        -- Rooms the map does not have. Everybody when that is all of them,
        -- admins when it is some; see MapCheck.alert.
        require("PhunInteriors/mapcheck").alert(player)
    end

    local occupancy = Core.occupants[Core.playerKey(player)]
    Core.respond(player, Core.commands.state, {
        inside = occupancy ~= nil,
        noExit = occupancy and occupancy.noExit or nil
    })
end

Commands[Core.commands.enter] = function(player, args)
    local vehicle = resolveVehicle(player, args)
    if not vehicle then
        Core.respond(player, Core.commands.notify, {
            text = "IGUI_PhunInteriors_NoVehicle",
            warning = true
        })
        return
    end
    Transit.enter(player, vehicle, args and args.seat, args and args.standSeat)
end

-- "Put me inside the thing standing here."
--
-- The message carries a square and nothing else, so there is no identity in it
-- to take on trust: the server reads the object off the square itself, exactly
-- as the vehicle path reads a vehicle off a position. The plausibility check is
-- the same too -- a client naming a square on the other side of the map is
-- either broken or lying, and neither is worth serving.
Commands[Core.commands.enterObject] = function(player, args)
    if not args or not args.x then
        return
    end

    -- Beside it, the way the client's walkAdj leaves them: within 1.6 of the
    -- clicked square's middle, plus slack for the server's copy of the
    -- position. It was 10 squares, which let a client that skipped the walk
    -- go in from across a field.
    local dx, dy = args.x + 0.5 - player:getX(), args.y + 0.5 - player:getY()
    if (dx * dx + dy * dy) > OBJECT_REACH * OBJECT_REACH then
        Core.debugLn(string.format("refused an object entry from %.1f squares away", math.sqrt(dx * dx + dy * dy)))
        Core.respond(player, Core.commands.notify, {
            text = "IGUI_PhunInteriors_BoardingUnreachable",
            warning = true
        })
        return
    end

    local object, anchor = Core.boundObjectAt(args.x, args.y, args.z or 0)
    if not object then
        Core.respond(player, Core.commands.notify, {
            text = "IGUI_PhunInteriors_NoVehicle",
            warning = true
        })
        return
    end

    Transit.enterObject(player, object, anchor)
end

Commands[Core.commands.leave] = function(player, args)
    -- No `via`. Asking to leave through the menu is not walking out of any
    -- particular side, so there is no edge to attribute it to and it lands
    -- beside the vehicle, which is what it always did.
    Transit.requestLeave(player, (args and args.reason) or "menu")
end

-- "This vehicle just moved, go and look at it." Carries an id and no
-- coordinates, so there is nothing here worth validating: the id either
-- resolves to a loaded vehicle holding one of our leases or it does not, and
-- the position is read from the vehicle rather than from the message.
Commands[Core.commands.updatePosition] = function(player, args)
    Transit.notePosition(tonumber(args and args.id))
end

-- The player has landed back outside and is naming the vehicle they found.
-- Checked against the lease in Transit.arrived, never taken at face value.
Commands[Core.commands.arrived] = function(player, args)
    Transit.arrived(player, tonumber(args and args.id), args and args.seated)
end

-- The player was sent out and the destination never loaded. See
-- Transit.notLanded, which only trusts the position for the lease they left.
Commands[Core.commands.notLanded] = function(player, args)
    local at = nil
    if args and type(args.x) == "number" and type(args.y) == "number" and type(args.z) == "number" then
        at = {x = args.x, y = args.y, z = args.z}
    end
    Transit.notLanded(player, at)
end

-- The player has landed INSIDE a room. Only a flag: the leash still has to see
-- them inside the box itself before the grace ends, so a report that arrives
-- ahead of the position update, or one that is simply false, changes nothing.
Commands[Core.commands.landed] = function(player, args)
    local occupancy = Transit.occupancyOf(player)
    if occupancy then
        occupancy.landed = true
    end
end

-- An admin is about to remove a vehicle. Nothing is released on the strength of
-- this; the server watches the vehicle and acts only if it really goes.
Commands[Core.commands.vehicleRemoving] = function(player, args)
    require("PhunInteriors/removal").watch(player, tonumber(args and args.id))
end

-- Put a rain reservoir on the roof of the room the player is in. The message
-- names the kit and nothing else: the room comes off the occupancy, and the
-- kit is looked up in the player's own inventory, so there is nothing in it to
-- take on trust.
Commands[Core.commands.installReservoir] = function(player, args)
    require("PhunInteriors/rainwater").install(player, tonumber(args and args.id))
end

Commands[Core.commands.author] = function(player, args)
    if not Core.tools.isAdmin(player) then
        Core.logLn("rejected an author command from " .. tostring(Core.playerKey(player)))
        return
    end

    local author = require "PhunInteriors/author"
    local result = author.run(args and args.action, args or {})

    Core.respond(player, Core.commands.adminResult, {
        action = args and args.action,
        result = result
    })
end

Commands[Core.commands.admin] = function(player, args)
    if not Core.tools.isAdmin(player) then
        Core.logLn("rejected an admin command from " .. tostring(Core.playerKey(player)))
        return
    end

    local admin = require "PhunInteriors/admin"
    local action = args and args.action
    local result = admin.run(action, args or {}, player)

    Core.respond(player, Core.commands.adminResult, {
        action = action,
        result = result
    })
end

--- The same gate every admin command uses. The window is an entry point,
--- never a bypass: each of these is re-checked here whatever the client's UI
--- decided to show.
local function refuse(player, what)
    if Core.tools.isAdmin(player) then
        return false
    end
    Core.logLn("rejected " .. what .. " from " .. tostring(Core.playerKey(player)))
    return true
end

-- The admin room list: ask, and be sent the whole state back rather than a
-- diff of it. The window is only open while somebody is looking at it, so a
-- full refresh costs less than keeping two copies honest.
--
-- Rooms WITHOUT their slots. It used to carry every slot of every room, which
-- was 120 of them on a two room map and is 960 across 81 rooms now -- all but
-- one room's worth drawn by nothing until a row is selected.
Commands[Core.commands.rooms] = function(player, args)
    if refuse(player, "a room query") then
        return
    end

    local admin = require "PhunInteriors/admin"
    local state = admin.roomState(player)
    -- Bindings ride along with the list rather than having a fetch of their
    -- own. There are a few dozen of them, they are small, and the editor shows
    -- them beside the rooms -- so a second round trip would buy nothing but a
    -- window that can be half refreshed.
    state.bindings = admin.bindingState()
    Core.respond(player, Core.commands.roomsResult, state)
end

-- One room's slots, fetched when its row is selected.
Commands[Core.commands.roomSlots] = function(player, args)
    if refuse(player, "a slot query") then
        return
    end

    local admin = require "PhunInteriors/admin"
    Core.respond(player, Core.commands.roomSlotsResult,
        admin.roomDetail(player, args and args.room))
end

-- An edit. Routed through Admin.run rather than straight at the override layer
-- so that the console path and the window path are the same code -- including
-- the validation, which is the half that matters.
Commands[Core.commands.editRoom] = function(player, args)
    if refuse(player, "a room edit") then
        return
    end

    local admin = require "PhunInteriors/admin"
    local result = admin.run("editRoom", args or {}, player)
    Core.respond(player, Core.commands.adminResult, {
        action = "editRoom",
        result = result
    })
end

Commands[Core.commands.editBinding] = function(player, args)
    if refuse(player, "a binding edit") then
        return
    end

    local admin = require "PhunInteriors/admin"
    local result = admin.run("editBinding", args or {}, player)
    Core.respond(player, Core.commands.adminResult, {
        action = "editBinding",
        result = result
    })
end

return Commands

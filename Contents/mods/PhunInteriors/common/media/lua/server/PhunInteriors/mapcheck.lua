if isClient() then
    return
end
require "PhunInteriors/registry"
require "PhunInteriors/tools"
local Site = require "PhunInteriors/site"
local Core = PhunInteriors
local MapCheck = {}
Core.modules.mapcheck = MapCheck

-- ---------------------------------------------------------------------------
-- Whether the world actually has the rooms the registry points at.
--
-- A room is coordinates, and those only mean something if a map put a room
-- there. Three ways that goes wrong, all of which used to surface as late as
-- placeInside's isValidSquare test, after the entry action and after a slot
-- had been leased, with "no free room" as the reason:
--
--   * the map is not installed, or not in the server's Map= list;
--   * it is installed but the world predates it, so its cells are not in this
--     world's meta grid;
--   * another map shipping the same cell won, and has no room there.
--
-- isValidSquare cannot tell any of those apart from a working map once some
-- other map extends the grid past our block: it is a bounds test and nothing
-- else. So the test is the one the map itself answers -- does the meta grid
-- hold a room def over this slot's floor. countRoomsIntersecting reads the
-- lotheaders, which are loaded for every cell at boot, so it answers with the
-- room's chunk unloaded, which it always is when somebody asks to go in.
--
-- What this cannot see is a save that loaded our cells as bare ground before
-- the map was enabled (Docs/existing-save.md): the room defs are there, the
-- saved chunks are woods. Only loading the chunk can tell, and nobody is near
-- it at boot.
--
-- An answer the engine would not give -- no grid yet, a call that threw -- is
-- "present" and is not remembered. Refusing every room on a probe that failed
-- would be this mod breaking itself on a guess.
-- ---------------------------------------------------------------------------

-- The folder this world should list. The Kentucky one unless the world is
-- Real USA's, which takes a shifted copy of its own; see site.lua.
function MapCheck.dir()
    local dirs = Site.lotDirectories()
    if dirs and dirs[Site.REAL_USA_WORLD] then
        return Site.REAL_USA
    end
    return Site.KENTUCKY
end

-- "x,y,z,w,h" of a slot's floor -> true/false. Keyed by geometry rather than
-- room and index, so an editor move is a different key and is asked afresh.
local known = {}

local function grid()
    local world = getWorld and getWorld()
    return world and world.getMetaGrid and world:getMetaGrid() or nil
end

local listChecked, listProblem

--- The first thing wrong with this world's Map= as far as our map goes, or
--- nil. Asked once the list can be read and remembered after that, since a
--- world's map list cannot change while it runs.
function MapCheck.listProblem()
    if listChecked then
        return listProblem
    end
    if not Site.lotDirectories() then
        return nil
    end
    listChecked = true
    listProblem = Site.problems()[1]
    return listProblem
end

--- Which message a player refused for a missing room should get: the wrong
--- map list when that is the cause, so they can tell an admin what to fix.
function MapCheck.missingKey()
    if MapCheck.listProblem() then
        return "IGUI_PhunInteriors_MapListRefused"
    end
    return "IGUI_PhunInteriors_RoomNotInWorld"
end

--- Does the map have a room over this slot? True when it cannot tell.
--
-- False for EVERY slot while Map= is wrong (Site.problems). The room test
-- below cannot see that case: with Real USA ahead of `phuninteriors`, Real USA
-- wins our cells and its houses answer "a room is here", so a tenant would be
-- ported into a stranger's building and it would become their room. With ours
-- ahead, the rooms are real, but whatever is put in them is stranded the day
-- the server switches to the right map. So nobody goes in until it is fixed.
-- Leases are kept, as for a missing Map= line, and leaving never asks this.
-- No admin exemption: an admin port would cache the wrong cell just the same.
function MapCheck.slotOnMap(roomId, index)
    if MapCheck.listProblem() then
        return false
    end
    local room = Core.rooms[roomId]
    local floor = room and Core.slotFloor(room, index)
    if not floor then
        return true
    end
    local w, h = floor.x2 - floor.x1 + 1, floor.y2 - floor.y1 + 1
    local key = string.format("%d,%d,%d,%d,%d", floor.x1, floor.y1, floor.z or 0, w, h)
    if known[key] ~= nil then
        return known[key]
    end
    local metaGrid = grid()
    if not metaGrid then
        return true
    end
    local ok, count = pcall(function()
        return metaGrid:countRoomsIntersecting(floor.x1, floor.y1, w, h)
    end)
    if not ok or type(count) ~= "number" then
        return true
    end
    known[key] = count > 0
    return known[key]
end

--- Does any slot of this room exist on the map?
function MapCheck.roomOnMap(roomId)
    local room = Core.rooms[roomId]
    if not room then
        return false
    end
    for _, index in ipairs(room.indices or {}) do
        if MapCheck.slotOnMap(roomId, index) then
            return true
        end
    end
    return false
end

--- Whether either copy of our map is in this world's map list. Nil when
--- unknown.
function MapCheck.installed()
    local dirs = Site.lotDirectories()
    if not dirs then
        return nil
    end
    return (dirs[Site.KENTUCKY] or dirs[Site.REAL_USA]) and true or false
end

--- Every registered slot, sorted into present and missing.
-- Returns {slots, missing, cells = {"88,46" = {rooms}}, rooms = {id = missing count}}
function MapCheck.survey()
    local result = {
        slots = 0,
        missing = 0,
        cells = {},
        rooms = {}
    }
    for roomId, room in pairs(Core.rooms) do
        for _, index in ipairs(room.indices or {}) do
            result.slots = result.slots + 1
            if not MapCheck.slotOnMap(roomId, index) then
                result.missing = result.missing + 1
                result.rooms[roomId] = (result.rooms[roomId] or 0) + 1
                local o = Core.slotOrigin(room, index)
                local cell = string.format("%d,%d", math.floor(o.x / 256), math.floor(o.y / 256))
                result.cells[cell] = result.cells[cell] or {}
                result.cells[cell][roomId] = true
            end
        end
    end
    return result
end

local last
local problems = {}

--- Log what is missing, once, after the world's map data is final.
--
-- OnLoadedMapZones on a server and in single player: OnInitGlobalModData is
-- earlier than the save's meta grid load. Silent when every slot is there.
function MapCheck.report()
    last = MapCheck.survey()
    local installed = MapCheck.installed()
    local dir = MapCheck.dir()
    if installed == false then
        if dir == Site.REAL_USA then
            Core.logLn("WARNING: this is a Real USA world and the " .. dir .. " map is not in its map list." ..
                           " Every room this mod ships is refused until it is: enable the PhunInteriors - Real" ..
                           " USA mod and add " .. dir .. " to Map=.")
        else
            Core.logLn("WARNING: the " .. dir .. " map is not in this world's map list. Every room this mod" ..
                           " ships is refused until it is: add it to Map= ahead of Muldraugh, KY, e.g. " ..
                           dir .. ";Muldraugh, KY")
        end
    end
    -- A wrong list, as against a missing one. Logged every boot, because a
    -- server running like this is damaging somebody else's map, not only ours.
    problems = Site.problems()
    for _, problem in ipairs(problems) do
        Core.logLn("WARNING: " .. problem.text)
    end
    -- Every slot reads as missing while the list is wrong, which is the list's
    -- doing and not the map's, so the per cell dump below would only bury the
    -- one line that says what to fix.
    if MapCheck.listProblem() then
        Core.logLn("WARNING: every room is refused until Map= is fixed. Nobody already inside is held there.")
        return last
    end
    if last.missing == 0 then
        Core.debugLn(string.format("map: all %d registered slot(s) have a room on the map", last.slots))
        return last
    end
    Core.logLn(string.format("WARNING: %d of %d registered slot(s) have no room on the map, and entry to them" ..
                                 " is refused.", last.missing, last.slots))
    local cells = {}
    for cell in pairs(last.cells) do
        table.insert(cells, cell)
    end
    table.sort(cells)
    for _, cell in ipairs(cells) do
        local rooms = {}
        for roomId in pairs(last.cells[cell]) do
            table.insert(rooms, roomId)
        end
        table.sort(rooms)
        Core.logLn("  cell " .. cell .. ": " .. table.concat(rooms, ", "))
    end
    if installed then
        Core.logLn("  The map is installed, so this world most likely predates those cells, or another map" ..
                       " ships the same cells and won. See Docs/existing-save.md.")
    end
    return last
end

--- Tell a player who has just logged in, when there is something to tell.
--
-- Everybody hears it when nothing at all is reachable, because otherwise every
-- player finds out one refused vehicle at a time. Only admins hear about a
-- partial gap: an ordinary player is told at the vehicle, if they ever reach
-- one of the missing rooms, and can do nothing about it before then.
function MapCheck.alert(player)
    if not last then
        MapCheck.report()
    end
    -- A wrong list refuses every room, so everybody hears it, as for a map
    -- that is missing outright: admins what to fix, everybody else that the
    -- interiors are off and why, rather than finding out one vehicle at a time.
    if problems[1] or MapCheck.listProblem() then
        Core.respond(player, Core.commands.notify, {
            text = Core.tools.isAdmin(player) and "IGUI_PhunInteriors_MapListWrong" or
                "IGUI_PhunInteriors_MapListRefused",
            warning = true
        })
        return
    end
    if last.missing == 0 then
        return
    end
    local key
    if last.missing >= last.slots then
        key = "IGUI_PhunInteriors_MapMissingAll"
    elseif Core.tools.isAdmin(player) then
        key = "IGUI_PhunInteriors_MapMissingSome"
    end
    if key then
        Core.respond(player, Core.commands.notify, {
            text = key,
            warning = true
        })
    end
end

-- For a spec: forget every remembered answer.
function MapCheck.reset()
    known = {}
    last = nil
    problems = {}
    listChecked, listProblem = nil, nil
end

return MapCheck

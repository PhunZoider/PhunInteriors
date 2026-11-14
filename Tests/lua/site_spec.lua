-- Site: which copy of the map a world loaded, and the rooms moving with it.
--
-- Both directions are a player stood somewhere wrong. A Kentucky location
-- left unshifted in a Real USA world is a lease on somebody's house in
-- Oregon; a location shifted in Kentucky, or shifted twice, is a lease on
-- ground no map has.
local ROOT = os.getenv("PI_ROOT") or "."
local stubs = dofile(ROOT .. "/Tests/lua/stubs.lua")
stubs.install(ROOT)

require "PhunInteriors/core"
require "PhunInteriors/registry"
local Core = PhunInteriors
Core.logLn = function()
end
Core.debugLn = function()
end
Core.warnLn = function()
end
local Site = require "PhunInteriors/site"
local MapCheck = require "PhunInteriors/mapcheck"

local report = stubs.reporter()
local check = report.check

local DY = Site.SHIFT_CELLS * 256

-- The world's Map= with lots= chains walked, as a Java ArrayList would hand
-- it over. Nil removes the global, as before a world exists in the tests.
local function world(names)
    Site.reset()
    MapCheck.reset()
    if not names then
        getLotDirectories = nil
        return
    end
    getLotDirectories = function()
        return {
            size = function()
                return #names
            end,
            get = function(_, i)
                return names[i + 1]
            end
        }
    end
end

local KY = {"phuninteriors", "Muldraugh, KY"}
local USA = {"phuninteriors_rusa", "Real USA Country"}

-- Nothing readable: no shift, and nothing to complain about.
world(nil)
check("no list: no site", Site.current(), nil)
check("no list: no shift", select(2, Site.shift()), 0)
check("no list: no problems", #Site.problems(), 0)

-- Kentucky.
world(KY)
check("kentucky: its folder", Site.current(), "phuninteriors")
local x, y = Site.relocate(22543, 12419)
check("kentucky: a room stays put", y, 12419)
check("kentucky: nothing wrong", #Site.problems(), 0)

-- Real USA, set up right.
world(USA)
check("real usa: its folder", Site.current(), "phuninteriors_rusa")
x, y = Site.relocate(22543, 12419)
check("real usa: a room moves south", y, 12419 + DY)
check("real usa: and not sideways", x, 22543)
check("real usa: nothing wrong", #Site.problems(), 0)

-- The block's edges are inclusive, and only the block moves.
local b = Site.BLOCK
check("north-west corner moves", select(2, Site.relocate(b.x1, b.y1)), b.y1 + DY)
check("south-east corner moves", select(2, Site.relocate(b.x2, b.y2)), b.y2 + DY)
check("a square west of it does not", select(2, Site.relocate(b.x1 - 1, b.y1)), b.y1)
check("a square south of it does not", select(2, Site.relocate(b.x1, b.y2 + 1)), b.y2 + 1)
check("somewhere else entirely does not", select(2, Site.relocate(1000, 1000)), 1000)
check("an already shifted point is not moved again", select(2, Site.relocate(22543, 12419 + DY)), 12419 + DY)

-- A list that throws -- the main menu with two worlds installed -- is unknown,
-- and unknown must not stick once the list can be read.
Site.reset()
getLotDirectories = function()
    error("GameMap is DEFAULT but there are multiple worlds to choose from")
end
check("a throwing list is unknown", Site.current(), nil)
check("and moves nothing", select(2, Site.relocate(22543, 12419)), 12419)
local names = USA
getLotDirectories = function()
    return {
        size = function()
            return #names
        end,
        get = function(_, i)
            return names[i + 1]
        end
    }
end
check("unknown was not cached", Site.current(), "phuninteriors_rusa")

-- The three wrong lists, one complaint each.
world({"phuninteriors", "Muldraugh, KY", "Real USA Country"})
local p = Site.problems()
check("kentucky map in a real usa world: one problem", #p, 1)
check("and it is the admin key", p[1] and p[1].key, "IGUI_PhunInteriors_MapListWrong")
check("and it names the fix", p[1] and p[1].text:find("phuninteriors_rusa", 1, true) ~= nil, true)
check("kentucky map in a real usa world: not shifted", Site.current(), "phuninteriors")

world({"phuninteriors", "Muldraugh, KY", "phuninteriors_rusa", "Real USA Country"})
p = Site.problems()
check("both listed: one problem", #p, 1)
check("both listed: says list only one", p[1] and p[1].text:find("both", 1, true) ~= nil, true)
check("both listed in real usa: shifted", Site.current(), "phuninteriors_rusa")

world({"phuninteriors_rusa", "Real USA Country", "Muldraugh, KY"})
p = Site.problems()
check("real usa map with kentucky loaded: one problem", #p, 1)
check("and it names the fix", p[1] and p[1].text:find("Use phuninteriors instead", 1, true) ~= nil, true)

-- The registry: placed where this world put the map, defined where it was
-- written.
world(USA)
Core.registerRoom("test.site.inblock", {
    size = {w = 3, h = 4},
    locations = {
        [0] = {22543, 12419, 0},
        -- an admin edit made in a Real USA world, already in its coordinates
        [1] = {22568, 12419 + DY, 0}
    }
})
Core.registerRoom("test.site.elsewhere", {
    size = {w = 3, h = 4},
    locations = {[0] = {1000, 1000, 0}}
})
local inblock = Core.rooms["test.site.inblock"]
check("registered slot moves with the map", inblock.slots[0].y, 12419 + DY)
check("x is untouched", inblock.slots[0].x, 22543)
check("an edit already in Real USA coordinates stays", inblock.slots[1].y, 12419 + DY)
check("slot origin agrees", Core.slotOrigin(inblock, 0).y, 12419 + DY)
check("the raw definition keeps Kentucky numbers", Core.roomDefs["test.site.inblock"].locations[0][2], 12419)
check("a room outside the block stays put", Core.rooms["test.site.elsewhere"].slots[0].y, 1000)

world(KY)
Core.registerRoom("test.site.inblock", {
    size = {w = 3, h = 4},
    locations = {[0] = {22543, 12419, 0}}
})
check("in kentucky it does not move", Core.rooms["test.site.inblock"].slots[0].y, 12419)

-- The map check: either folder counts as installed, and a wrong list is told
-- to an admin at login and to nobody else.
function getWorld()
    return {
        getMetaGrid = function()
            return {
                countRoomsIntersecting = function()
                    return 1
                end
            }
        end
    }
end
world(USA)
check("real usa copy counts as installed", MapCheck.installed(), true)
check("and is the folder to ask for", MapCheck.dir(), "phuninteriors_rusa")
world(KY)
check("kentucky copy counts as installed", MapCheck.installed(), true)
check("and is the folder to ask for", MapCheck.dir(), "phuninteriors")
world({"Real USA Country"})
check("neither listed is not installed", MapCheck.installed(), false)
check("and real usa asks for its own copy", MapCheck.dir(), "phuninteriors_rusa")

local told = {}
Core.isLocal = false
function sendServerCommand(player, module, command, args)
    told[player.name] = args.text
end
local function player(name, level)
    return {
        name = name,
        getOnlineID = function()
            return 1
        end,
        getAccessLevel = function()
            return level
        end
    }
end

local WRONG = {"phuninteriors", "Muldraugh, KY", "Real USA Country"}

world(WRONG)
MapCheck.report()
MapCheck.alert(player("ada", "Admin"))
MapCheck.alert(player("pat", "None"))
check("a wrong list is told to an admin as what to fix", told.ada, "IGUI_PhunInteriors_MapListWrong")
check("and to everybody else as interiors being off", told.pat, "IGUI_PhunInteriors_MapListRefused")

-- Entry while the list is wrong. countRoomsIntersecting answers 1 above, which
-- is exactly the trap: with Real USA winning our cells, its houses are rooms,
-- so the map test alone would let somebody in.
local Slots = require "PhunInteriors/slots"
Core.registerRoom("test.site.van", {
    size = {w = 3, h = 4},
    locations = {[0] = {22543, 12419, 0}, [1] = {22568, 12419, 0}}
})
Core.registerVehicles({id = "test.site.v", rooms = {"test.site.van"}, scripts = {"Base.SiteVan"}})
local van = {
    getScript = function()
        return {
            getFullName = function()
                return "Base.SiteVan"
            end,
            getName = function()
                return "SiteVan"
            end
        }
    end
}

world(KY)
local held = Slots.acquire("held", van)
check("a right list leases a room", held and held.room, "test.site.van")

world(WRONG)
check("a wrong list refuses every slot", MapCheck.slotOnMap("test.site.van", 1), false)
check("however the map answers", MapCheck.roomOnMap("test.site.van"), false)
check("a new holder is told why", select(2, Slots.acquire("fresh", van)), "IGUI_PhunInteriors_MapListRefused")
check("and gets no lease", Slots.find("fresh"), nil)
check("an existing holder is told why", select(2, Slots.acquire("held", van)), "IGUI_PhunInteriors_MapListRefused")
check("and keeps the lease", Slots.find("held") and Slots.find("held").room, "test.site.van")
local none, why = Slots.acquireIn("admin:ada", "test.site.van", nil)
check("an admin port is refused too", none, nil)
check("in plain English", why ~= nil and why:find("Map=", 1, true) ~= nil, true)
Slots.store().assignments["admin:ada"] = {room = "test.site.van", index = 1, lastSeen = 0}
none = Slots.acquireIn("admin:ada", "test.site.van", 1)
check("even one re-entering a slot it holds", none, nil)

world(KY)
check("fixed, the map answers again", MapCheck.slotOnMap("test.site.van", 1), true)
check("and the kept lease comes back", Slots.acquire("held", van) and Slots.find("held").room, "test.site.van")
check("a missing room is told as missing again", MapCheck.missingKey(), "IGUI_PhunInteriors_RoomNotInWorld")

world(USA)
told = {}
MapCheck.report()
MapCheck.alert(player("ada", "Admin"))
check("a right list tells nobody", told.ada, nil)

os.exit(report.finish("site") == 0 and 0 or 1)

-- compat_staywithme: telling a Stay With Me companion's zombie body from a
-- zombie.
--
-- The failure this guards is a companion refusing a player entry as "zombies
-- too close", so the checks that matter are that each marker is recognised,
-- that the mod's own API is believed, and that a plain zombie still counts.
local ROOT = os.getenv("PI_ROOT") or "."
local stubs = dofile(ROOT .. "/Tests/lua/stubs.lua")
stubs.install(ROOT)

local report = stubs.reporter()
local check = report.check

local installed = true
function getActivatedMods()
    return {
        contains = function(_, id)
            return installed and id == "Bridge"
        end
    }
end

local function zed(data, variable)
    return {
        getModData = function()
            return data
        end,
        getVariableBoolean = function(_, name)
            return name == "NotAloneBody" and variable == true
        end
    }
end

local Swm = require "PhunInteriors/compat_staywithme"

check("modData flag is a companion", Swm.isNpc(zed({notAloneBody = true})), true)
check("animation variable is a companion", Swm.isNpc(zed({}, true)), true)
check("a plain zombie is not", Swm.isNpc(zed({})), false)
check("a zombie with no modData is not", Swm.isNpc(zed(nil)), false)

-- The mod's own answer counts even with neither marker on the body, which is
-- what its server records add.
local plain = zed({})
BridgeCompat = {
    isOurBody = function(z)
        return z == plain
    end
}
check("BridgeCompat.isOurBody is believed", Swm.isNpc(plain), true)
check("BridgeCompat saying no leaves a zombie a zombie", Swm.isNpc(zed({})), false)

-- An API that throws falls back to the markers rather than failing.
BridgeCompat = {
    isOurBody = function()
        error("boom")
    end
}
check("a throwing API still reads the marker", Swm.isNpc(zed({notAloneBody = true})), true)
check("a throwing API does not make a zombie a companion", Swm.isNpc(zed({})), false)
BridgeCompat = nil

-- Without the mod nothing is a companion, whatever a body happens to carry.
-- A fresh copy, because the answer is cached.
installed = false
local Off = dofile(ROOT .. "/Contents/mods/PhunInteriors/common/media/lua/shared/PhunInteriors/compat_staywithme.lua")
check("mod absent: flags ignored", Off.isNpc(zed({notAloneBody = true})), false)

os.exit(report.finish("staywithme") == 0 and 0 or 1)

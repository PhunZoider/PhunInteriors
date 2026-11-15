-- Mvm.refuses: whether a Minidoracat Vehicle Manager claim keeps this player
-- out of a vehicle's interior.
--
-- The fake API below mirrors the real server side contract in
-- MinidoracatVehicleManager_OwnershipSystem.lua: canUse(actor, vehicle,
-- action, context) returns true, "UNCLAIMED" for a vehicle nobody claimed,
-- true plus OWNER / MEMBER / FACTION / PUBLIC / ADMIN when allowed, and false
-- plus a reason code otherwise.
local ROOT = os.getenv("PI_ROOT") or "."
local stubs = dofile(ROOT .. "/Tests/lua/stubs.lua")
stubs.install(ROOT)

require "PhunInteriors/core"
local Core = PhunInteriors
local logged = 0
Core.logLn = function()
    logged = logged + 1
end
Core.debugLn = function()
end

local Mvm = require "PhunInteriors/mvm"
local report = stubs.reporter()
local check = report.check

local claims = {}
local cargoShared = {}
local locked = {}
local asked = {}
local function fakeApi()
    return {
        apiVersion = 1,
        canUse = function(actor, vehicle, action, context)
            asked[#asked + 1] = {
                action = action,
                mod = context and context.mod
            }
            local owner = claims[vehicle.id]
            if not owner then
                return true, "UNCLAIMED"
            end
            if locked[vehicle.id] then
                return false, "RENT_LOCKED"
            end
            if actor.name == owner then
                return true, "OWNER"
            end
            if cargoShared[vehicle.id] == action then
                return true, "PUBLIC"
            end
            return false, "NOT_AUTHORIZED"
        end
    }
end

local function vehicle(id)
    return {
        id = id
    }
end

local function player(name)
    return {
        name = name,
        getUsername = function()
            return name
        end
    }
end

local owner = player("owner")
local stranger = player("stranger")

MinidoracatVehicleManagerAPI = nil
check("without the mod nothing is refused", Mvm.refuses(stranger, vehicle(1)), false)

MinidoracatVehicleManagerAPI = {}
check("a table with no canUse is not the mod", Mvm.refuses(stranger, vehicle(1)), false)

MinidoracatVehicleManagerAPI = fakeApi()
claims[1] = "owner"

check("an unclaimed vehicle is not refused", Mvm.refuses(stranger, vehicle(2)), false)

local claimed = vehicle(1)
local refused, why = Mvm.refuses(stranger, claimed)
check("a stranger is refused a claimed vehicle", refused, true)
check("with our claimed message", why, "IGUI_PhunInteriors_VehicleClaimed")
check("the owner is let in", Mvm.refuses(owner, claimed), false)

asked = {}
Mvm.refuses(stranger, claimed)
check("it asks for CARGO, the trunk's action", asked[1] and asked[1].action, "CARGO")
check("and names us for the admin bypass audit", asked[1] and asked[1].mod, "PhunInteriors")

cargoShared[1] = "PASSENGER"
check("passenger sharing does not open the room", Mvm.refuses(stranger, claimed), true)
cargoShared[1] = "CARGO"
check("cargo sharing opens the room", Mvm.refuses(stranger, claimed), false)
cargoShared[1] = nil

locked[1] = true
refused, why = Mvm.refuses(owner, claimed)
check("a rent lock keeps even the owner out", refused, true)
check("with MVM's own message", why, "IGUI_MVM_Reason_RENT_LOCKED")
locked[1] = nil

MinidoracatVehicleManagerAPI.canUse = function()
    return false, "NOT_READY"
end
refused, why = Mvm.refuses(owner, claimed)
check("a ledger still loading refuses, as the trunk does", refused, true)
check("with MVM's own message", why, "IGUI_MVM_Reason_NOT_READY")

MinidoracatVehicleManagerAPI.canUse = function()
    error("ledger exploded")
end
logged = 0
check("an error inside the mod fails open", Mvm.refuses(stranger, claimed), false)
check("and is logged", logged, 1)

MinidoracatVehicleManagerAPI = nil
os.exit(report.finish("mvm") == 0 and 0 or 1)

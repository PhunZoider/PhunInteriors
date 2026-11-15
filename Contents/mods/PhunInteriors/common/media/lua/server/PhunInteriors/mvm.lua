if isClient() then
    return
end
local Core = PhunInteriors
local Mvm = {}
Core.modules.mvm = Mvm

-- ---------------------------------------------------------------------------
-- Compatibility: Minidoracat Vehicle Manager for B42 (Workshop 3813972279,
-- mod id MinidoracatVehicleManagerFor42).
--
-- The same hole AVCS has (see avcs.lua): MVM guards a claimed vehicle by
-- wrapping vanilla's timed actions and client commands, and walking into the
-- interior is neither, so a stranger could step into a claimed van's room.
--
-- MVM publishes an API for exactly this, MinidoracatVehicleManagerAPI.canUse
-- (actor, vehicle, actionCode, context). OwnershipSystem.lua replaces the
-- shared stub with the authoritative version server side; the client copy
-- answers from a projection cache and is only for greying out menus, which is
-- why this file is server side only.
--
-- The room is the vehicle's cargo space, so the action is CARGO: the one MVM
-- itself asks for a trunk, a rear door and animals in a trailer. canUse
-- already answers owner, member grants, faction, public sharing, the rent
-- lock (which locks even the owner out) and an admin with override switched
-- on, so no exemption of ours is written here, for the tent lock's reason.
-- An unclaimed vehicle answers true, "UNCLAIMED".
--
-- context.mod names us in MVM's ADMIN_BYPASS audit line, which is what that
-- field is for. canUse does write a DENY line on a refusal; MVM aggregates
-- those per minute, so a player retrying the door does not flood its log.
--
-- A soft hook. The API is a global it defines at load, looked up at call
-- time, and its absence means "no claims". Only entry is gated: leaving is
-- always allowed.
-- ---------------------------------------------------------------------------

local ACTION = "CARGO"
local CONTEXT = {
    mod = "PhunInteriors"
}

-- MVM's own messages for the refusals that are not "somebody else owns it".
-- They ship in every language MVM does, and MVM is on the client too, so a
-- tenant hears exactly what MVM tells them at the trunk. Anything not listed
-- is a stranger's claim and gets ours.
local OWN_MESSAGE = {
    RENT_LOCKED = true,
    FACTION_PAUSED = true,
    QUARANTINED = true,
    NOT_READY = true,
    RECOVERY_REQUIRED = true
}

--- The MVM API table when that mod is running, else nil.
function Mvm.active()
    local api = MinidoracatVehicleManagerAPI
    if type(api) ~= "table" or type(api.canUse) ~= "function" then
        return nil
    end
    return api
end

--- Whether a claim keeps this player out of this vehicle's interior.
--
-- Returns false, or true plus a translation key.
--
-- Fails OPEN on an error inside MVM, and says so in the log: a soft hook
-- whose failure locked every vehicle room on the server would be the worse
-- fault. A NOT_READY answer is not an error -- it is MVM's own refusal while
-- its ledger loads, the same one its trunk gives -- so it refuses.
function Mvm.refuses(player, vehicle)
    local api = Mvm.active()
    if not api or not player or not vehicle then
        return false
    end

    local ok, allowed, reason = pcall(api.canUse, player, vehicle, ACTION, CONTEXT)
    if not ok then
        Core.logLn("Vehicle Manager permission check failed, letting the entry through: " .. tostring(allowed))
        return false
    end
    if allowed then
        return false
    end

    reason = tostring(reason)
    Core.debugLn("Vehicle Manager refused " .. tostring(player:getUsername()) .. " the room: " .. reason)
    if OWN_MESSAGE[reason] then
        return true, "IGUI_MVM_Reason_" .. reason
    end
    return true, "IGUI_PhunInteriors_VehicleClaimed"
end

return Mvm

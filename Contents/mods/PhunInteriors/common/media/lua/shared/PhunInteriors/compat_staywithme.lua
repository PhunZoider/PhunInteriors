-- Compatibility: Stay With Me (workshop 3800989007, mod id Bridge).
--
-- Its companion is a zombie body driven as a person, the same shape as
-- Project A-Life (see compat_alife.lua), so our zombie sweep in transit.lua
-- would count it: a companion standing beside you would refuse entry as
-- "zombies too close", and the exit shove would push it about.
--
-- Read out of the mod rather than guessed. Its server marks a companion body
-- in markHuman (BridgeServer.lua) with modData notAloneBody = true and the
-- animation variable NotAloneBody, and the client's humanize does the same
-- modData write, so the flag is there in single player and on a dedicated
-- server alike. It also publishes BridgeCompat.isOurBody(z), which adds its
-- own server records on top, so that is asked first and the markers are only
-- the fallback for a version that renames or drops it.
--
-- "Bridge" is a generic id, which is why nothing here is believed unless that
-- mod is actually enabled. Never run in game.
local M = {}

local active

function M.active()
    if active == nil then
        local mods = getActivatedMods and getActivatedMods()
        active = mods ~= nil and (mods:contains("Bridge") or mods:contains("\\Bridge")) or false
    end
    return active
end

--- True when this zombie is really a Stay With Me companion.
function M.isNpc(zed)
    if not M.active() then
        return false
    end
    local api = BridgeCompat
    if type(api) == "table" and type(api.isOurBody) == "function" then
        local ok, ours = pcall(api.isOurBody, zed)
        if ok and ours == true then
            return true
        end
    end
    local data = zed.getModData and zed:getModData()
    if data and data.notAloneBody == true then
        return true
    end
    if zed.getVariableBoolean then
        local ok, marked = pcall(zed.getVariableBoolean, zed, "NotAloneBody")
        return ok and marked == true
    end
    return false
end

return M

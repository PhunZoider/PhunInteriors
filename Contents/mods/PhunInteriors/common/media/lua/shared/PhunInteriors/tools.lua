require "PhunInteriors/core"
local Core = PhunInteriors

-- ---------------------------------------------------------------------------
-- Local utility surface.
--
-- These three were previously borrowed from PhunLib. PhunLib is deprecated and
-- this mod carries no hard dependency, so they are folded in here, matching
-- what PhunServer2 and PhunZones2 already do.
--
-- Keep this file to things that genuinely have no vanilla equivalent. It is
-- not a dumping ground.
-- ---------------------------------------------------------------------------

local tools = {}
Core.tools = tools

-- Wrapper for getOnlinePlayers that normalises SP, coop host and dedicated.
-- In SP getOnlinePlayers is not the answer; on a
-- client we only ever care about the local split-screen players.
function tools.onlinePlayers(all)

    local onlinePlayers

    if Core.isLocal then
        onlinePlayers = ArrayList.new()
        -- Every split screen player, never getPlayer(): that is one of them,
        -- whichever the engine updated last, and the rest went uncontained.
        for i = 0, getNumActivePlayers() - 1 do
            local p = getSpecificPlayer(i)
            if p then
                onlinePlayers:add(p)
            end
        end
    elseif all ~= false and isClient() then
        onlinePlayers = ArrayList.new()
        for i = 0, getOnlinePlayers():size() - 1 do
            local player = getOnlinePlayers():get(i)
            if player:isLocalPlayer() then
                onlinePlayers:add(player)
            end
        end
    else
        onlinePlayers = getOnlinePlayers()
    end

    return onlinePlayers
end

-- PZ's Lua sandbox does not expose next(), so an emptiness test has to go
-- through pairs. Same gap PhunMart2 hit in restockTypes.
function tools.isEmpty(t)
    if not t then
        return true
    end
    for _ in pairs(t) do
        return false
    end
    return true
end

-- A copy nothing else holds a reference into.
--
-- The override layer needs one for a reason worth stating: it snapshots the
-- definition a room was registered with, so that reverting can rebuild from
-- it. A shallow copy would share `locations`, `spawn` and `requires` with the
-- live room, so the first edit would write through into the snapshot and the
-- "shipped" value an admin reverts to would be the edited one. That failure is
-- invisible -- revert appears to work and simply changes nothing.
--
-- Metatables are deliberately not carried. Everything copied here is plain
-- data out of a registry table or a decoded JSON document; a copy that kept a
-- metatable would be copying behaviour, which is not what any caller means.
function tools.deepCopy(value)
    if type(value) ~= "table" then
        return value
    end
    local out = {}
    for key, item in pairs(value) do
        out[key] = tools.deepCopy(item)
    end
    return out
end

-- Structural equality, used to decide whether an edit actually changed
-- anything. Saving an override identical to the shipped value is how a file
-- fills up with entries that do nothing and a room reads as "customised" when
-- it is stock, so the editor diffs against the snapshot and drops what matches.
function tools.deepEquals(a, b)
    if a == b then
        return true
    end
    if type(a) ~= "table" or type(b) ~= "table" then
        return false
    end
    for key, item in pairs(a) do
        if not tools.deepEquals(item, b[key]) then
            return false
        end
    end
    -- Both directions: the loop above is satisfied by `a` being a subset of
    -- `b`, so a key present only in `b` would compare equal.
    for key in pairs(b) do
        if a[key] == nil then
            return false
        end
    end
    return true
end

-- Case insensitive by default. Returns nil when the player is not online,
-- which every caller here treats as "skip", never as an error.
function tools.getPlayerByUsername(name, caseSensitive)
    if not name then
        return nil
    end
    local online = tools.onlinePlayers()
    if not online then
        return nil
    end
    local text = caseSensitive and name or string.lower(name)
    for i = 0, online:size() - 1 do
        local player = online:get(i)
        if player then
            local username = player:getUsername()
            if username then
                if (caseSensitive and username == name) or (not caseSensitive and string.lower(username) == text) then
                    return player
                end
            end
        end
    end
    return nil
end

-- Admin test for a *specific* player, because this is called server side to
-- vet an incoming command. The family's tools.isAdmin() asks about the local
-- machine, which is the wrong question on a dedicated server.
--
-- In single player there is no access level to speak of and it is the host's
-- own world, so the local player is allowed.
function tools.isAdmin(player)
    if Core.isLocal then
        return true
    end
    if player and player.getAccessLevel then
        local level = player:getAccessLevel()
        return level == "Admin" or level == "Moderator" or level == "admin" or level == "moderator"
    end
    return (isAdmin and isAdmin()) or (isDebugEnabled and isDebugEnabled()) or false
end

-- ---------------------------------------------------------------------------
-- FILE STORAGE
-- 42.23 gives every mod its own folder, Zomboid/mod_storage/<modid>/, reached
-- through getModStorage(). Reads there fall back to the old Zomboid/Lua file
-- when the new one does not exist yet, so a file written by an older build
-- still loads; writes only ever go to the new folder. Older builds have no
-- getModStorage and keep using the Zomboid/Lua globals. Everything that
-- touches a file goes through these helpers so one copy of the mod runs on
-- both.
--
-- getModStorage() picks the mod from the Lua file that calls it, which is
-- this one, so it must be called from here and not passed in from elsewhere.
--
-- Moving files over: that fallback is the only way a mod can read Zomboid/Lua
-- on 42.23, and nothing promises it outlives the move. So on 42.23 a file is
-- copied into mod storage the first time any helper here touches it, and the
-- files a mod names in migrateStorage at startup are copied whether touched
-- or not. The names copied are kept in MIGRATED_LIST so each is copied once.
-- The Zomboid/Lua copy is left where it was, as the way back for anyone
-- returning to an older build.
-- ---------------------------------------------------------------------------
local MOD_ID = "phuninteriors"
local MIGRATED_LIST = "storage_migrated.txt"

-- What this session has already checked, and what earlier sessions copied.
local storageSession = {
    seen = {},
    migrated = nil
}

local function modStorage()
    if getModStorage == nil then
        return nil
    end
    return getModStorage()
end

local function storageLines(reader)
    local lines = {}
    local line = reader:readLine()
    while line do
        lines[#lines + 1] = line
        line = reader:readLine()
    end
    reader:close()
    return lines
end

local function migratedNames(storage)
    if storageSession.migrated == nil then
        storageSession.migrated = {}
        local reader = storage:reader(MIGRATED_LIST)
        if reader then
            for _, name in ipairs(storageLines(reader)) do
                if name ~= "" then
                    storageSession.migrated[name] = true
                end
            end
        end
    end
    return storageSession.migrated
end

local function recordMigrated(storage, filename)
    local names = migratedNames(storage)
    names[filename] = true
    local list = {}
    for name in pairs(names) do
        list[#list + 1] = name
    end
    table.sort(list)
    local writer = storage:writer(MIGRATED_LIST)
    if writer then
        writer:write(table.concat(list, "\n") .. "\n")
        writer:close()
    end
end

-- Copy one file into mod storage, once. `keepContents` is false for a file
-- about to be replaced, where copying it first would be wasted work.
local function migrate(storage, filename, keepContents)
    if storageSession.seen[filename] or filename == MIGRATED_LIST then
        return
    end
    storageSession.seen[filename] = true
    if migratedNames(storage)[filename] or not storage:exists(filename) then
        return
    end
    if keepContents then
        -- Read in full before the writer opens: opening it empties the file.
        -- The reader takes the mod storage copy if there is one and the
        -- Zomboid/Lua one if not, so what is written is what the mod would
        -- have read either way.
        local reader = storage:reader(filename)
        if not reader then
            storageSession.seen[filename] = nil
            return
        end
        local text = table.concat(storageLines(reader), "\n")
        local writer = storage:writer(filename)
        if not writer then
            storageSession.seen[filename] = nil
            return
        end
        writer:write(text)
        writer:close()
        print("[" .. MOD_ID .. "] " .. filename .. " is now kept in " .. tools.storagePath(filename) ..
                  "; any copy in Zomboid/Lua is no longer read")
    end
    recordMigrated(storage, filename)
end

function tools.usesModStorage()
    return getModStorage ~= nil
end

-- Copy the named files into mod storage now, rather than on first use. Call it
-- at startup with every file the mod reads. Does nothing before 42.23.
function tools.migrateStorage(filenames)
    local storage = modStorage()
    if not storage then
        return
    end
    for _, filename in ipairs(filenames) do
        migrate(storage, filename, true)
    end
end

-- Forget what this session has checked. Tests use it to stand in for a restart.
function tools.resetStorageSession()
    storageSession.seen = {}
    storageSession.migrated = nil
end

-- Where a file is written, for messages people will act on.
function tools.storagePath(filename)
    if tools.usesModStorage() then
        return "Zomboid/mod_storage/" .. MOD_ID .. "/" .. filename
    end
    return "Zomboid/Lua/" .. filename
end

-- Where a file is looked for, for messages about reading one.
function tools.storageReadPaths(filename)
    if tools.usesModStorage() then
        return tools.storagePath(filename) .. " (or Zomboid/Lua/" .. filename .. ")"
    end
    return tools.storagePath(filename)
end

-- A writer, or nil. Replaces the file's contents unless `append` is true.
function tools.storageWriter(filename, append)
    local storage = modStorage()
    if storage then
        migrate(storage, filename, append == true)
        if append then
            return storage:appender(filename)
        end
        return storage:writer(filename)
    end
    return getFileWriter(filename, true, append == true)
end

-- A reader with readLine/close, or nil when the file does not exist.
function tools.storageReader(filename, createIfNotExists)
    local storage = modStorage()
    if not storage then
        return getFileReader(filename, createIfNotExists == true)
    end
    migrate(storage, filename, true)
    if createIfNotExists and not storage:exists(filename) then
        local w = storage:writer(filename)
        if w then
            w:close()
        end
    end
    return storage:reader(filename)
end

function tools.storageExists(filename)
    local storage = modStorage()
    if storage then
        migrate(storage, filename, true)
        return storage:exists(filename)
    end
    local reader = getFileReader(filename, false)
    if reader then
        reader:close()
        return true
    end
    return false
end

return tools

local RESOURCE = GetCurrentResourceName()
local SERVER = IsDuplicityVersion()

local LIB = "gg_lib"
local LIB_VERSION = "1.1.1"
local LIB_DOWNLOAD = "https://github.com/GGStudioCFX/gg_lib/releases"
local DISCORD = "https://discord.gg/SdGaVsdYuT"
local WARN_EVERY = 60000

local function versionOf(text)
    local major, minor, patch = tostring(text or ""):match("(%d+)%.(%d+)%.(%d+)")

    if not major then return nil end

    return { tonumber(major), tonumber(minor), tonumber(patch) }
end

local function olderThan(have, need)
    for i = 1, 3 do
        if have[i] ~= need[i] then return have[i] < need[i] end
    end

    return false
end

local function libTooOld()
    local version = GetResourceMetadata(LIB, "version", 0)
    local have = versionOf(version)

    if have and not olderThan(have, versionOf(LIB_VERSION)) then return nil end

    return version or "(no version)"
end

local function warn(version)
    print("^3==========================================^0")
    print(("^1[%s] gg_lib %s is installed, and the casino needs gg_lib %s or newer.^0"):format(RESOURCE, version, LIB_VERSION))
    print(("^3[%s] Download the new gg_lib from %s and replace the whole gg_lib folder.^0"):format(RESOURCE, LIB_DOWNLOAD))
    print(("^3[%s] Then restart the server. Until then the casino is off.^0"):format(RESOURCE))
    print(("^3[%s] GG Studio Discord: %s^0"):format(RESOURCE, DISCORD))
    print("^3==========================================^0")
end

local function run(entry)
    local owner, file = entry:match("^@([^/]+)/(.+)$")

    if not owner then owner, file = RESOURCE, entry end

    local code = LoadResourceFile(owner, file)

    if not code then
        print(("^1[%s] Failed to load script %s.^0"):format(RESOURCE, entry))
        return
    end

    local chunk, err = load(code, ("@%s/%s"):format(owner, file), "t", _ENV)

    if not chunk then
        print(("^1SCRIPT ERROR: %s^0"):format(err))
        return
    end

    local ok, failure = xpcall(chunk, debug.traceback)

    if not ok then print(("^1SCRIPT ERROR: %s^0"):format(failure)) end
end

local function runAll(key)
    for index = 0, GetNumResourceMetadata(RESOURCE, key) - 1 do
        run(GetResourceMetadata(RESOURCE, key, index))
    end
end

local old = libTooOld()

if not old then
    runAll("casino_shared_script")
    runAll(SERVER and "casino_server_script" or "casino_client_script")
elseif SERVER then
    CreateThread(function()
        while true do
            warn(old)
            Wait(WARN_EVERY)
        end
    end)
end

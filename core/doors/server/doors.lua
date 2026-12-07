casino = casino or {}
casino.doors = casino.doors or {}

local D = casino.doors
local B = casino.builder
local BZ = casino.business

local RES = GetCurrentResourceName()

D.SETTING = "settings.casino.doors"
D.METADATA = "gg_casino_doors"
D.PREFIX = "gg_casino:"
D.KINDS = { public = true, staff = true, vault = true }

local KVP = "gg_casino:doors"
local GONE = "gone"
local NAME_MAX = 50
local NEAR = 0.5
local BOOT_MS = 8000
local SETTLE_MS = 3000
local RELOAD_GAP_MS = 60000
local RELOAD_MAX = 3
local EMPTY_CHECK_MS = 60000

local OPTIONAL = { "maxDistance", "autolock", "doorRate", "lockSound", "unlockSound", "items", "characters", "passcode" }
local FLAGS = { "lockpick", "hideUi", "auto" }

local function started(resource)
    return type(resource) == "string" and resource ~= "" and GetResourceState(resource) == "started"
end

function D.on()
    local s = cfg and cfg.settings and cfg.settings.casino

    return not (type(s) == "table" and s.doors == false)
end

local function bridge()
    return gg.doorlock and gg.doorlock.resource and type(gg.doorlock.createDoor) == "function"
        and type(gg.doorlock.shapeOf) == "function" and gg.doorlock or nil
end

local function word(value)
    return type(value) == "string" and value:match("^[%w_%-]+$") and value or nil
end

function D.nameOf(short, id)
    local name = ("%s%s:%s"):format(D.PREFIX, short, id)

    if #name <= NAME_MAX then return name end

    return ("%s%08x"):format(D.PREFIX, GetHashKey(short .. ":" .. id) & 0xFFFFFFFF)
end

local SKIP = { id = true, live = true, name = true }

local function alike(a, b, top)
    if type(a) == "number" and type(b) == "number" then return math.abs(a - b) <= 0.02 end
    if type(a) ~= "table" or type(b) ~= "table" then return a == b end

    for key, value in pairs(a) do
        if not (top and SKIP[key]) and not alike(value, b[key]) then return false end
    end

    for key in pairs(b) do
        if not (top and SKIP[key]) and a[key] == nil then return false end
    end

    return true
end

D.alike = function(a, b) return alike(a, b, true) end

local function xyzOf(value)
    local kind = type(value)

    if kind ~= "table" and kind ~= "vector3" and kind ~= "vector4" then return nil end

    return tonumber(value.x), tonumber(value.y), tonumber(value.z)
end

local function distance(a, b)
    local ax, ay, az = xyzOf(a)
    local bx, by, bz = xyzOf(b)

    if not ax or not ay or not az or not bx or not by or not bz then return math.huge end

    local dx, dy, dz = ax - bx, ay - by, az - bz

    return math.sqrt(dx * dx + dy * dy + dz * dz)
end

local written = nil

local function writtenAll()
    if written then return written end

    local ok, value = pcall(json.decode, GetResourceKvpString(KVP) or "{}")

    written = ok and type(value) == "table" and value or {}

    return written
end

local function remember(name, shape)
    local all = writtenAll()

    if shape ~= GONE and type(shape) == "table" then
        local keep = {}

        for key, value in pairs(shape) do
            if not SKIP[key] then keep[key] = value end
        end

        shape = keep
    end

    all[name] = shape
    SetResourceKvp(KVP, json.encode(all))
end

local function decode(raw)
    local ok, value = pcall(json.decode, raw or "")

    return ok and type(value) == "table" and value or nil
end

local function leafOf(leaf)
    if type(leaf) ~= "table" or type(leaf.model) ~= "string" or type(leaf.coords) ~= "table" then return nil end

    local c = leaf.coords
    local x, y, z = tonumber(c[1] or c.x), tonumber(c[2] or c.y), tonumber(c[3] or c.z)

    if not x or not y or not z then return nil end

    return { model = leaf.model, coords = { x = x, y = y, z = z }, heading = tonumber(leaf.heading) or 0.0 }
end

function D.parse(raw, from)
    local set = type(raw) == "table" and raw or decode(raw)

    if not set then return nil, ("%s is not a door list"):format(from) end

    local short = word(set.short) or (type(set.resource) == "string" and word(set.resource:gsub("^gg_mlo_", ""))) or nil

    if not short then return nil, ("%s: short must be letters, digits, _ or -"):format(from) end

    local out, seen, bad = { resource = set.resource, short = short, doors = {}, skipped = set.skipped }, {}, {}

    for index, door in ipairs(type(set.doors) == "table" and set.doors or {}) do
        local id = type(door) == "table" and word(door.id)
        local kind = type(door) == "table" and (door.kind or "staff")
        local def = id and { name = D.nameOf(short, id) } or nil

        if def and type(door.doors) == "table" then
            local a, b = leafOf(door.doors[1]), leafOf(door.doors[2])

            def.doors = a and b and #door.doors == 2 and { a, b } or nil

            if not def.doors then def = nil end
        elseif def then
            local leaf = leafOf(door)

            if leaf then def.model, def.coords, def.heading = leaf.model, leaf.coords, leaf.heading else def = nil end
        end

        if not def or not D.KINDS[kind] or seen[id] then
            bad[#bad + 1] = ("#%d %s"):format(index, tostring(id or "?"))
        else
            seen[id] = true

            for _, key in ipairs(OPTIONAL) do
                if door[key] ~= nil then def[key] = door[key] end
            end

            for _, key in ipairs(FLAGS) do
                if door[key] == true then def[key] = true end
            end

            out.doors[#out.doors + 1] = { id = id, kind = kind, label = door.label, def = def }
        end
    end

    if #bad > 0 then gg.print.warn(("Casino doors: %s: left out door(s) without an id, a kind, a model or coords: %s"):format(from, table.concat(bad, ", "))) end

    return out
end

local own = nil

local function ownSets()
    if own then return own end

    own = {}

    for _, s in ipairs(B.SHIPPED or {}) do
        local path = ("data/doors/%s.json"):format(tostring(s.building))
        local raw = s.building and LoadResourceFile(RES, path)

        if raw and raw ~= "" then
            local set, why = D.parse(raw, path)

            if set then own[s.building] = { set = set, id = s.id } else gg.print.warn(("Casino doors: %s"):format(why)) end
        end
    end

    return own
end

function D.sets()
    local list, byId = B.casinos()
    local venues = B.venues()
    local out, taken = {}, {}

    local function ownerOf(resource)
        local best = nil

        for _, c in ipairs(list) do
            local ok, building = pcall(B.buildingOf, c, venues)

            if ok and building == resource then
                if c.job then return c end

                best = best or c
            end
        end

        return best
    end

    for shipped, entry in pairs(ownSets()) do
        local resource = shipped

        if not started(resource) and byId[entry.id] then
            local ok, found = pcall(B.buildingOf, byId[entry.id], venues)

            resource = ok and found and venues[found] and found or nil
        end

        if started(resource) and not taken[resource] then
            taken[resource] = true
            out[#out + 1] = { resource = resource, set = entry.set, owner = ownerOf(resource) }
        end
    end

    for index = 0, GetNumResources() - 1 do
        local resource = GetResourceByFindIndex(index)
        local path = resource and not taken[resource] and started(resource) and GetResourceMetadata(resource, D.METADATA, 0)

        if path and path ~= "" then
            local set, why = D.parse(LoadResourceFile(resource, path) or "", ("%s/%s"):format(resource, path))

            if set then
                taken[resource] = true
                out[#out + 1] = { resource = resource, set = set, owner = ownerOf(resource) }
            else
                gg.print.warn(("Casino doors: %s"):format(why))
            end
        end
    end

    table.sort(out, function(a, b) return a.resource < b.resource end)
    return out
end

local function bossOf(c)
    local ok, grade = pcall(BZ.bossGradeOf, c)

    grade = ok and tonumber(grade) or tonumber(c.boss) or BZ.BOSS_GRADE or 4

    return math.max(0, math.floor(grade))
end

function D.defOf(door, owner)
    local def = {}

    for key, value in pairs(door.def) do def[key] = value end

    def.locked = door.kind ~= "public"
    def.groups = owner and owner.job and { [owner.job] = door.kind == "vault" and bossOf(owner) or 0 } or nil

    return def
end

function D.offDefOf(door)
    local def = {}

    for key, value in pairs(door.def) do def[key] = value end

    def.locked = false
    def.groups, def.items, def.characters, def.passcode, def.autolock = nil, nil, nil, nil, nil
    def.hideUi = true

    return def
end

local function changesOf(def)
    local changes = {}

    for key, value in pairs(def) do changes[key] = value end

    changes.name = nil

    for _, key in ipairs(OPTIONAL) do
        if changes[key] == nil then changes[key] = false end
    end

    for _, key in ipairs(FLAGS) do
        if changes[key] == nil then changes[key] = false end
    end

    if changes.groups == nil then changes.groups = false end

    return changes
end

local state = { running = false, again = false, reloads = 0, lastReload = nil, waiting = false, watching = false, told = {} }

local function tell(name, what, line)
    if state.told[name] == what then return end

    state.told[name] = what

    if line then gg.print.log(line) end
end

local function readable()
    if type(MySQL) ~= "table" or not started("oxmysql") then return false end

    local ok = pcall(MySQL.scalar.await, "SELECT COUNT(*) FROM `ox_doorlock`")

    return ok
end

local function reload(why)
    local dl = bridge()

    if not dl then return false end

    local now = GetGameTimer()

    if state.reloads >= RELOAD_MAX then
        state.waiting = false
        gg.print.warn(("Casino doors: ox_doorlock was already started again %d times this run: the doors saved for it come at the next restart."):format(RELOAD_MAX))

        return false
    end

    if state.lastReload and now - state.lastReload < RELOAD_GAP_MS then return false end

    local ok, said = dl.loadSaved()

    if ok then
        if said ~= "nothing waiting" then
            state.reloads = state.reloads + 1
            state.lastReload = now
            gg.print.log(("Casino doors: %s (%s), so it holds the doors saved for it."):format(tostring(said), why))
        end

        state.waiting = false

        return true
    end

    state.waiting = tostring(said):find("player%(s%) on the server") ~= nil

    gg.print.log(("Casino doors: the doors are saved in ox_doorlock's table and come when it starts again: %s. %s"):format(tostring(said),
        state.waiting and "It is started again the next time nobody is on the server, or at the next restart." or "They come at the next restart."))

    return false
end

local function watchEmpty()
    if state.watching then return end

    state.watching = true

    CreateThread(function()
        while state.waiting and bridge() do
            Wait(EMPTY_CHECK_MS)

            if state.waiting and GetNumPlayerIndices() == 0 then reload("the server is empty") end
        end

        state.watching = false
    end)
end

local function syncSet(entry, all, live, report)
    local dl = bridge()
    local set, owner = entry.set, entry.owner
    local byName = {}

    for _, door in ipairs(all) do
        if door.name then byName[door.name] = door end
    end

    for _, door in ipairs(live) do
        if door.name and not byName[door.name] then byName[door.name] = door end
    end

    local counts = { made = 0, changed = 0, kept = 0, edited = 0, gone = 0, other = 0, failed = 0, saved = 0, absent = 0 }
    local lines = {}
    local added = { public = {}, staff = {}, vault = {} }
    local off = report.off == true

    for _, door in ipairs(set.doors) do
        local def = off and D.offDefOf(door) or D.defOf(door, owner)
        local name = def.name
        local want, why = dl.shapeOf(def)
        local have = byName[name]
        local last = writtenAll()[name]

        if off and want and not have then
            counts.absent = counts.absent + 1
        elseif not want then
            counts.failed = counts.failed + 1
            lines[#lines + 1] = ("%s: %s"):format(name, tostring(why))
        elseif have then
            if alike(have, want, true) then
                counts.kept = counts.kept + 1

                if last == nil or last == GONE or not alike(last, want, true) then remember(name, want) end
            elseif type(last) == "table" and alike(have, last, true) then
                local ok, how = dl.editDoor(have.id or name, changesOf(def))

                if ok then
                    counts.changed = counts.changed + 1

                    if how == "saved" then counts.saved = counts.saved + 1 end

                    remember(name, want)
                    state.told[name] = nil
                else
                    counts.failed = counts.failed + 1
                    lines[#lines + 1] = ("%s: %s"):format(name, tostring(how))
                end
            else
                counts.edited = counts.edited + 1
                tell(name, "edited", ("Casino doors: %s was changed in /doorlock, so it is left as it is."):format(name))
            end
        elseif (last == GONE or type(last) == "table") and not report.restore then
            counts.gone = counts.gone + 1

            if last ~= GONE then remember(name, GONE) end

            tell(name, "gone", ("Casino doors: %s was taken out of ox_doorlock, so it is not made again (casinodoors restore brings it back)."):format(name))
        else
            local other = nil

            for _, door2 in ipairs(all) do
                if door2.name ~= name and distance(door2.coords, want.coords) <= NEAR then other = door2 break end
            end

            if not other then
                for _, door2 in ipairs(live) do
                    if door2.name ~= name and distance(door2.coords, want.coords) <= NEAR then other = door2 break end
                end
            end

            if other then
                counts.other = counts.other + 1
                tell(name, "other", ("Casino doors: %s is left out: the server's own door %s (#%s) already locks it."):format(name, tostring(other.name), tostring(other.id)))
            else
                local id, how, existing = dl.createDoor(def)

                if id then
                    counts.made = counts.made + 1

                    if how == "saved" then counts.saved = counts.saved + 1 end

                    local kindList = added[door.kind] or added.staff

                    kindList[#kindList + 1] = door.id

                    remember(name, want)
                    state.told[name] = nil
                elseif how == "exists" then
                    counts.kept = counts.kept + 1
                    tell(name, "exists", ("Casino doors: %s is already there (#%s)."):format(name, tostring(existing)))
                else
                    counts.failed = counts.failed + 1
                    lines[#lines + 1] = ("%s: %s"):format(name, tostring(how))
                end
            end
        end
    end

    report.saved = report.saved + counts.saved

    local who = off and "Lock The Casinos' Doors is Off"
        or owner and owner.job and ("%s, job %s"):format(owner.name, owner.job)
        or owner and ("%s, no job: its locked doors open only through /doorlock"):format(owner.name)
        or "no casino row: its locked doors open only through /doorlock"

    local summary = off
        and ("%d doors: %d unlocked and taken off the job, %d already so"):format(#set.doors, counts.changed, counts.kept)
        or ("%d doors: %d made, %d changed, %d as they were"):format(#set.doors, counts.made, counts.changed, counts.kept)

    if counts.absent > 0 then summary = summary .. (", %d not in ox_doorlock (not made while Off)"):format(counts.absent) end
    if counts.edited > 0 then summary = summary .. (", %d changed in /doorlock (left)"):format(counts.edited) end
    if counts.gone > 0 then summary = summary .. (", %d taken out (left out)"):format(counts.gone) end
    if counts.other > 0 then summary = summary .. (", %d locked by the server's own doors"):format(counts.other) end
    if counts.failed > 0 then summary = summary .. (", %d failed"):format(counts.failed) end

    local key = summary .. who

    if counts.made > 0 or counts.changed > 0 or counts.failed > 0 or report.boot or state.told[entry.resource] ~= key then
        state.told[entry.resource] = key
        gg.print.log(("Casino doors: %s (%s): %s."):format(entry.resource, who, summary))
    end

    if counts.made > 0 then
        local parts = {}

        for _, kind in ipairs({ "public", "staff", "vault" }) do
            local ids = added[kind]

            if #ids > 0 then
                local said = kind == "public" and "unlocked" or kind == "vault" and "locked to the boss grade" or "locked"

                parts[#parts + 1] = ("%s: %s"):format(said, table.concat(ids, ", "))
            end
        end

        gg.print.log(("Casino doors: %s: added to %s: %s. A door the server already locks at the same spot is left to its own lock; Lock The Casinos' Doors Off (General) unlocks these again."):format(
            entry.resource, tostring(dl.resource), table.concat(parts, "; ")))
    end

    for _, line in ipairs(lines) do gg.print.warn(("Casino doors: %s"):format(line)) end

    report.sets[#report.sets + 1] = { resource = entry.resource, owner = owner and owner.id or nil, job = owner and owner.job or nil, counts = counts }
end

function D.sync(boot)
    local off = not D.on()
    local report = { sets = {}, saved = 0, boot = boot == true, restore = state.restore == true and not off, off = off }

    state.restore = false

    local function skip(why, line)
        report.skipped = why

        if boot and line then gg.print.log(("Casino doors: %s"):format(line)) end

        return report
    end

    local dl = bridge()

    if not dl and off then return skip("off", "Lock The Casinos' Doors is Off: no door is made.") end

    if not dl then return skip("no door lock", "no door lock is running (ox_doorlock), so the casinos' doors are not locked.") end
    if not started(dl.resource) then return skip(("%s is not started"):format(tostring(dl.resource)), ("%s is not started."):format(tostring(dl.resource))) end

    local features = dl.features()

    if not features.create then
        report.skipped = "cannot make doors"
        tell("_features", "none", "Casino doors: this door lock cannot be handed doors (no createDoor, and its table cannot be reached): set them up in /doorlock (data/doors/<building>.json lists each one).")

        return report
    end

    if not readable() then
        report.skipped = "table not readable"
        tell("_table", "unreadable", "Casino doors: ox_doorlock's table cannot be read yet; looked at again when it is up.")

        return report
    end

    state.told._table = nil

    local sets = D.sets()

    if #sets == 0 then return skip("no buildings", "none of the casinos' buildings with doors is running.") end

    local all = dl.saved() or {}
    local live = dl.getDoors() or {}

    for _, entry in ipairs(sets) do
        local ok, err = pcall(syncSet, entry, all, live, report)

        if not ok then gg.print.error(("Casino doors: %s: %s"):format(entry.resource, tostring(err))) end
    end

    if report.saved > 0 or state.waiting then
        state.waiting = true

        if not reload(("%d door(s) saved"):format(report.saved)) and state.waiting then watchEmpty() end
    end

    return report
end

local function run(boot)
    if state.running then state.again = true return end

    state.running = true

    repeat
        state.again = false

        local ok, err = pcall(D.sync, boot)

        if not ok then gg.print.error(("Casino doors: %s"):format(tostring(err))) end

        boot = false
    until not state.again

    state.running = false
end

local booted = false
local pending = false

local function later(ms)
    if not booted or pending then return end

    pending = true

    SetTimeout(ms or SETTLE_MS, function()
        pending = false
        run(false)
    end)
end

D.soon = function() later(SETTLE_MS) end

local function matters(resource)
    if resource == "ox_doorlock" then return true end
    if own and own[resource] then return true end

    for _, key in ipairs({ D.METADATA, "gg_casino_venue" }) do
        local value = GetResourceMetadata(resource, key, 0)

        if value and value ~= "" then return true end
    end

    return false
end

AddEventHandler("onResourceStart", function(resource)
    if resource ~= RES and booted and matters(resource) then later(SETTLE_MS) end
end)

AddEventHandler("ox_doorlock:loaded", function()
    if booted then later(SETTLE_MS) end
end)

settings.onChange(function(changed)
    for _, path in ipairs(type(changed) == "table" and changed or {}) do
        if path == B.PATH or path == D.SETTING then return later(SETTLE_MS) end
    end
end)

CreateThread(function()
    functions.WaitForSchema(30000)
    Wait(BOOT_MS)

    booted = true
    run(true)
end)

RegisterCommand("casinodoors", function(source, args)
    local function say(line)
        if source == 0 then print(line) else TriggerClientEvent("chat:addMessage", source, { args = { "casino doors", line } }) end
    end

    if args[1] == "restore" and not D.on() then
        return say("Lock The Casinos' Doors is Off (General), so no door is made: turn it On first.")
    end

    if args[1] == "restore" then
        state.restore = true
        state.told = {}
        say("The casinos' doors taken out of ox_doorlock are made again now: the console has a line for each building.")

        return CreateThread(function() run(false) end)
    end

    state.told = {}
    say("Looking at the casinos' doors: the console has a line for each building.")

    CreateThread(function() run(true) end)
end, true)

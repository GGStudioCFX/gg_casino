casino = casino or {}
casino.owners = casino.owners or {}

local O = casino.owners
local S = casino.seats

O.people = O.people or {}

local PE = O.people

PE.RANK = { attendant = 1, manager = 2, owner = 3 }
PE.HIRES = { "manager", "attendant" }
PE.DAYS = { 1, 7, 30, 0 }
PE.DOORS = { open = true, list = true }
PE.REACH = 10.0
PE.MOST = { staff = 20, guest = 50, barred = 100 }

local RANK = PE.RANK

local doors = {}
local people = {}
local tied = {}
local loaded = false

local function clip(text, most)
    return tostring(text or ""):gsub("[%c]", " "):gsub("[<>]", ""):sub(1, most)
end

local function index()
    tied = {}

    for house, list in pairs(people) do
        for identifier, entry in pairs(list) do
            if entry.kind == "barred" then
                for _, id in ipairs(entry.ids or {}) do
                    tied[house] = tied[house] or {}
                    tied[house][id] = identifier
                end
            end
        end
    end
end

CreateThread(function()
    if functions.WaitForSchema then functions.WaitForSchema(30000) end

    while not O.ready() do Wait(500) end

    local okDoors, rows = pcall(MySQL.query.await, "SELECT id, door FROM gg_studio_casino_owned WHERE door <> 'open'")

    for _, row in ipairs(okDoors and rows or {}) do
        if row.door == "list" then doors[tonumber(row.id)] = "list" end
    end

    local okPeople, list = pcall(MySQL.query.await, "SELECT house, identifier, kind, name, by_name, at, ends_at, ids FROM gg_studio_casino_owned_people")
    local LO = casino.lockout

    for _, row in ipairs(okPeople and list or {}) do
        local house = tonumber(row.house)

        if house and type(row.identifier) == "string" then
            people[house] = people[house] or {}
            people[house][row.identifier] = {
                kind = row.kind, name = row.name or "", by = row.by_name or "", at = tonumber(row.at) or 0, ends = tonumber(row.ends_at) or 0,
                ids = row.kind == "barred" and LO and LO.storedIds(row.ids) or nil,
            }
        end
    end

    index()

    if not okDoors or not okPeople then gg.print.error("Player casinos: could not read the guest lists and bars") end

    loaded = true
end)

function PE.ready()
    return loaded
end

function PE.doorOf(id)
    return doors[tonumber(id)] or "open"
end

local function entryOf(house, identifier)
    local list = people[house]
    local entry = list and identifier and list[identifier]

    if not entry then return nil end

    if entry.kind == "barred" and entry.ends > 0 and entry.ends <= os.time() then
        list[identifier] = nil
        pcall(MySQL.update, "DELETE FROM gg_studio_casino_owned_people WHERE house = ? AND identifier = ?", { house, identifier })

        return nil
    end

    return entry
end

function PE.barred(id, identifier)
    local entry = entryOf(tonumber(id), identifier)

    return entry and entry.kind == "barred" and entry or nil
end

function PE.barredOn(source, id)
    id = tonumber(id)

    local identifier = source and functions.Identifier(source)
    local entry = identifier and PE.barred(id, identifier)

    if entry then return entry, identifier end

    local LO = casino.lockout

    if not (id and tied[id] and next(tied[id]) ~= nil and LO) then return nil end

    for _, each in ipairs(LO.idsOf(source)) do
        local other = tied[id] and tied[id][each]
        local hit = other and PE.barred(id, other)

        if hit then return hit, other end
    end

    return nil
end

function PE.barsOf(identifier, ids)
    local out = {}

    for house in pairs(people) do
        local entry, via = PE.barred(house, identifier), nil

        if not entry then
            for _, each in ipairs(ids or {}) do
                local other = tied[house] and tied[house][each]

                entry = other and other ~= identifier and PE.barred(house, other) or nil

                if entry then
                    via = entry.name ~= "" and entry.name or other

                    break
                end
            end
        end

        if entry then
            local found = O.get(house)

            out[#out + 1] = { casino = found and found.name or tostring(house), ends = entry.ends, reason = "", by = entry.by, at = entry.at, via = via }
        end
    end

    return out
end

function PE.guest(id, identifier)
    local entry = entryOf(tonumber(id), identifier)

    return entry ~= nil and entry.kind == "guest"
end

function PE.refuses(source, place)
    local id = O.houseOf(place)

    if not id then return nil end

    local identifier = functions.Identifier(source)

    if not identifier or O.roleOf(id, identifier) then return nil end

    local why

    if PE.barredOn(source, id) then
        why = "owners_door_barred"
    elseif doors[id] == "list" and not PE.guest(id, identifier) then
        why = "owners_door_list"
    end

    if not why then return nil end
    if casino.builder and casino.builder.allowed and casino.builder.allowed(source) then return nil end

    local house = O.get(id)

    return why, house and house.name or ""
end

S.guards = S.guards or {}

table.insert(S.guards, function(source, place)
    return PE.refuses(source, place)
end)

local function onNow()
    local out = {}

    for _, player in ipairs(GetPlayers()) do
        local source = tonumber(player)
        local identifier = source and functions.Identifier(source)

        if identifier then out[identifier] = source end
    end

    return out
end

local function sourceOf(identifier)
    return onNow()[identifier]
end

local function countOf(house, kind)
    local n = 0

    local who = {}

    for identifier in pairs(people[house] or {}) do who[#who + 1] = identifier end

    for _, identifier in ipairs(who) do
        local entry = entryOf(house, identifier)

        if entry and entry.kind == kind then n = n + 1 end
    end

    return n
end

local function staffCount(house)
    local n = 0

    for _, role in pairs(house.staff) do
        if RANK[role] then n = n + 1 end
    end

    return n
end

function PE.hiresFor(role)
    local out = {}

    for _, each in ipairs(PE.HIRES) do
        if RANK[each] < (RANK[role] or 0) then out[#out + 1] = each end
    end

    return out
end

local function nearOf(source, house, now)
    local out = {}
    local at = functions.PedCoords(source)
    local bucket = GetPlayerRoutingBucket(source) or 0

    if not at then return out end

    for identifier, other in pairs(now) do
        if other ~= source and (GetPlayerRoutingBucket(other) or 0) == bucket and functions.Near(other, at, PE.REACH) then
            local entry = entryOf(house.id, identifier)

            out[#out + 1] = {
                server = other, name = functions.PlayerName(other), staff = O.roleOf(house.id, identifier) ~= nil or nil,
                guest = entry and entry.kind == "guest" or nil, barred = entry and entry.kind == "barred" or nil,
                close = O.invites and O.invites.near(source, other) or nil,
            }
        end
    end

    table.sort(out, function(a, b) return a.server < b.server end)
    return out
end

local function hideIds(lists)
    local keys, n = {}, 0

    for _, rows in ipairs(lists) do
        for _, row in ipairs(rows) do
            if row.id ~= nil then
                local key = keys[row.id]

                if not key then
                    n = n + 1
                    key = ("p%d"):format(n)
                    keys[row.id] = key
                end

                row.id = key
            end
        end
    end
end

function PE.view(source, id)
    local identifier = functions.Identifier(source)
    local house = O.get(id)

    if not identifier or not house then return nil, "phone_owner_gone" end

    local role = O.roleOf(house.id, identifier)

    if not role then return nil, "phone_owner_not_yours" end

    local rank = RANK[role]
    local now = onNow()
    local clock = os.time()
    local list, guests, barred = {}, {}, {}

    local function row(who, entry, extra)
        local server = now[who]
        local out = {
            id = who, name = server and functions.PlayerName(server) or entry and entry.name or "", on = server ~= nil, server = server,
            at = entry and entry.at or nil, by = entry and entry.by ~= "" and entry.by or nil, me = who == identifier or nil,
        }

        for key, value in pairs(extra or {}) do out[key] = value end

        return out
    end

    list[1] = row(house.owner, entryOf(house.id, house.owner), { role = "owner" })

    for who, each in pairs(house.staff) do
        if RANK[each] and who ~= house.owner then
            list[#list + 1] = row(who, entryOf(house.id, who), { role = each, may = rank >= 2 and RANK[each] < rank and who ~= identifier or nil })
        end
    end

    table.sort(list, function(a, b)
        if a.role ~= b.role then return RANK[a.role] > RANK[b.role] end
        if a.on ~= b.on then return a.on end

        return tostring(a.name):lower() < tostring(b.name):lower()
    end)

    local known = {}

    for who in pairs(people[house.id] or {}) do known[#known + 1] = who end

    for _, who in ipairs(known) do
        local entry = entryOf(house.id, who)

        if entry and entry.kind == "guest" then
            guests[#guests + 1] = row(who, entry)
        elseif entry and entry.kind == "barred" then
            barred[#barred + 1] = row(who, entry, { left = entry.ends > 0 and math.max(0, entry.ends - clock) or 0 })
        end
    end

    local newest = function(a, b) return (a.at or 0) > (b.at or 0) end

    table.sort(guests, newest)
    table.sort(barred, newest)

    local manage = rank >= 2

    if not manage then hideIds({ list, guests, barred }) end

    return {
        ok = true, house = house.id, name = house.name, role = role, door = PE.doorOf(house.id), now = clock,
        can = { staff = manage, door = manage }, roles = manage and PE.hiresFor(role) or {}, days = PE.DAYS, most = PE.MOST,
        list = list, guests = guests, barred = barred, near = manage and nearOf(source, house, now) or {},
    }
end

local function over(source, id)
    local identifier = functions.Identifier(source)
    local house = O.get(id)

    if not identifier or not house then return nil, "phone_owner_gone" end
    if not loaded then return nil, "phone_err_off" end

    local role = O.roleOf(house.id, identifier)

    if not role then return nil, "phone_owner_not_yours" end
    if RANK[role] < 2 then return nil, "owners_people_manager_only" end

    return house, role, identifier
end

local function targetOf(source, target)
    target = tonumber(target)

    if not target or not functions.Online(target) then return nil, "business_staff_offline" end

    local identifier = functions.Identifier(target)

    if not identifier then return nil, "business_staff_offline" end
    if target == source then return nil, "business_staff_self" end

    return identifier, clip(functions.PlayerName(target) or "?", 64), target
end

local function roleWord(role)
    return lang:get("phone_owner_role_" .. tostring(role))
end

local function writeStaff(house, staff)
    local ok, err = pcall(MySQL.update.await, "UPDATE gg_studio_casino_owned SET staff = ? WHERE id = ?", { json.encode(staff), house.id })

    if not ok then gg.print.error(("Player casinos: could not write casino %d's staff: %s"):format(house.id, tostring(err))) end

    return ok
end

local function writePerson(house, identifier, entry)
    local ok, err

    if entry then
        ok, err = pcall(MySQL.update.await, [[
            INSERT INTO gg_studio_casino_owned_people (house, identifier, kind, name, by_name, at, ends_at, ids) VALUES (?, ?, ?, ?, ?, ?, ?, ?)
            ON DUPLICATE KEY UPDATE kind = VALUES(kind), name = VALUES(name), by_name = VALUES(by_name), at = VALUES(at), ends_at = VALUES(ends_at),
                ids = VALUES(ids)
        ]], { house, identifier, entry.kind, entry.name, entry.by, entry.at, entry.ends or 0, json.encode(entry.ids or {}) })
    else
        ok, err = pcall(MySQL.update.await, "DELETE FROM gg_studio_casino_owned_people WHERE house = ? AND identifier = ?", { house, identifier })
    end

    if not ok then
        gg.print.error(("Player casinos: could not write casino %d's people: %s"):format(house, tostring(err)))

        return false
    end

    people[house] = people[house] or {}
    people[house][identifier] = entry
    index()

    return true
end

local function copy(staff)
    local out = {}

    for key, value in pairs(staff) do out[key] = value end

    return out
end

local function sameStaff(a, b)
    for key, value in pairs(a) do
        if b[key] ~= value then return false end
    end

    for key in pairs(b) do
        if a[key] == nil then return false end
    end

    return true
end

local function changeStaff(house, who, role)
    local staff = copy(house.staff)

    staff[who] = role

    if not writeStaff(house, staff) then return false end

    local now = copy(house.staff)

    now[who] = role
    house.staff = now

    if not sameStaff(now, staff) then writeStaff(house, now) end

    return true
end

local function note(house, source, kind, detail)
    if O.activity then O.activity.note(house.id, source, kind, 0, detail) end
end

local function sendMine(target)
    if target then TriggerClientEvent("gg_casino:owners:mine", target, O.housesOf(functions.Identifier(target))) end
end

local function standUp(target, house)
    local where = target and S.of and S.of(target)
    local place = where and casino.places.get(where.id)

    if place and O.houseOf(place) == house.id then S.leave(target) end
end

function PE.hire(source, id, target, role, dry)
    local house, mine = over(source, id)

    if not house then return nil, mine end
    if not RANK[role] or role == "owner" then return nil, "phone_err_choice" end
    if RANK[role] >= RANK[mine] then return nil, "owners_people_rank" end

    local who, name, other = targetOf(source, target)

    if not who then return nil, name end

    if not (O.invites and O.invites.near(source, other, PE.REACH)) then return nil, "business_staff_far" end
    if O.roleOf(house.id, who) then return nil, "business_list_already" end
    if PE.barred(house.id, who) then return nil, "owners_people_barred_first" end
    if staffCount(house) >= PE.MOST.staff then return nil, "owners_people_full" end
    if dry then return { place = house.name } end
    if not changeStaff(house, who, role) then return nil, "business_list_failed" end

    writePerson(house.id, who, { kind = "staff", name = name, by = clip(functions.PlayerName(source), 64), at = os.time(), ends = 0 })
    note(house, source, "hired", ("%s · %s"):format(name, roleWord(role)))
    functions.Notify(other, "owners_people_hired_you", "success", house.name, roleWord(role))
    sendMine(other)

    return PE.view(source, house.id)
end

function PE.setRole(source, id, who, role)
    local house, mine, identifier = over(source, id)

    if not house then return nil, mine end
    if not RANK[role] or role == "owner" then return nil, "phone_err_choice" end

    local now = house.staff[who]

    if not RANK[now] or who == house.owner then return nil, "business_list_gone" end
    if who == identifier then return nil, "business_staff_self" end
    if RANK[now] >= RANK[mine] or RANK[role] >= RANK[mine] then return nil, "owners_people_rank" end
    if now == role then return PE.view(source, house.id) end
    if not changeStaff(house, who, role) then return nil, "business_list_failed" end

    local entry = entryOf(house.id, who)
    local target = sourceOf(who)
    local name = target and functions.PlayerName(target) or entry and entry.name or ""

    note(house, source, "role", ("%s · %s"):format(name, roleWord(role)))

    if target then
        functions.Notify(target, "owners_people_role_you", "info", house.name, roleWord(role))
        sendMine(target)
    end

    return PE.view(source, house.id)
end

function PE.fire(source, id, who)
    local house, mine, identifier = over(source, id)

    if not house then return nil, mine end

    local now = house.staff[who]

    if not RANK[now] or who == house.owner then return nil, "business_list_gone" end
    if who == identifier then return nil, "business_staff_self" end
    if RANK[now] >= RANK[mine] then return nil, "owners_people_rank" end
    if not changeStaff(house, who, nil) then return nil, "business_list_failed" end

    local entry = entryOf(house.id, who)
    local target = sourceOf(who)
    local name = target and functions.PlayerName(target) or entry and entry.name or ""

    if entry and entry.kind == "staff" then writePerson(house.id, who, nil) end

    note(house, source, "fired", name)

    if target then
        functions.Notify(target, "owners_people_fired_you", "error", house.name)
        sendMine(target)
    end

    return PE.view(source, house.id)
end

function PE.setDoor(source, id, mode)
    local house, mine = over(source, id)

    if not house then return nil, mine end
    if not PE.DOORS[mode] then return nil, "phone_err_choice" end
    if PE.doorOf(house.id) == mode then return PE.view(source, house.id) end

    local ok = pcall(MySQL.update.await, "UPDATE gg_studio_casino_owned SET door = ? WHERE id = ?", { mode, house.id })

    if not ok then return nil, "business_list_failed" end

    doors[house.id] = mode == "list" and "list" or nil

    note(house, source, "door", lang:get(mode == "list" and "owners_door_word_list" or "owners_door_word_open"))

    return PE.view(source, house.id)
end

function PE.guestAdd(source, id, target)
    local house, mine = over(source, id)

    if not house then return nil, mine end

    local who, name, other = targetOf(source, target)

    if not who then return nil, name end
    if O.roleOf(house.id, who) then return nil, "owners_people_is_staff" end

    local entry = entryOf(house.id, who)

    if entry and entry.kind == "guest" then return nil, "business_list_already" end
    if entry and entry.kind == "barred" then return nil, "owners_people_barred_first" end
    if countOf(house.id, "guest") >= PE.MOST.guest then return nil, "owners_people_full" end

    if not writePerson(house.id, who, { kind = "guest", name = name, by = clip(functions.PlayerName(source), 64), at = os.time(), ends = 0 }) then
        return nil, "business_list_failed"
    end

    note(house, source, "guest_add", name)
    functions.Notify(other, "owners_people_guest_you", "success", house.name)

    return PE.view(source, house.id)
end

function PE.guestRemove(source, id, who)
    local house, mine = over(source, id)

    if not house then return nil, mine end

    local entry = entryOf(house.id, who)

    if not entry or entry.kind ~= "guest" then return nil, "business_list_gone" end
    if not writePerson(house.id, who, nil) then return nil, "business_list_failed" end

    note(house, source, "guest_remove", entry.name)

    return PE.view(source, house.id)
end

local function daysOf(days)
    days = math.tointeger(tonumber(days))

    for _, each in ipairs(PE.DAYS) do
        if each == days then return days end
    end

    return nil
end

local barWho

local function passes(target, house)
    local identifier = target and functions.Identifier(target)

    if identifier and O.roleOf(house.id, identifier) then return true end

    return casino.builder and casino.builder.allowed and casino.builder.allowed(target) == true or false
end

function PE.bar(source, id, target, days)
    local house, mine, identifier = over(source, id)

    if not house then return nil, mine end

    days = daysOf(days)

    if not days then return nil, "phone_err_choice" end

    local who, name, other = targetOf(source, target)

    if not who then return nil, name end

    return barWho(source, house, identifier, who, name, other, days)
end

function PE.barWin(source, id, at, placeId, days)
    local house, mine, identifier = over(source, id)

    if not house then return nil, mine end

    days = daysOf(days)

    if not days then return nil, "phone_err_choice" end

    if not O.ledger then return nil, "business_list_gone" end

    local who, name = O.ledger.winner(house.id, at, placeId)

    if not who then return nil, "business_list_gone" end

    return barWho(source, house, identifier, who, clip(name or "?", 64), sourceOf(who), days)
end

function PE.barPlayer(source, id, rowId, days)
    local house, mine, identifier = over(source, id)

    if not house then return nil, mine end

    days = daysOf(days)

    if not days then return nil, "phone_err_choice" end

    local GS = casino.gamblers
    local who, name

    if GS then who, name = GS.at(rowId, "own:" .. house.id) end
    if not who then return nil, "business_list_gone" end

    return barWho(source, house, identifier, who, clip(name or "?", 64), sourceOf(who), days)
end

function barWho(source, house, identifier, who, name, other, days)
    if who == identifier then return nil, "business_staff_self" end
    if O.roleOf(house.id, who) then return nil, "owners_people_fire_first" end
    if other and casino.builder and casino.builder.allowed and casino.builder.allowed(other) then return nil, "casino_ban_admin" end

    local entry = entryOf(house.id, who)

    if not (entry and entry.kind == "barred") and countOf(house.id, "barred") >= PE.MOST.barred then return nil, "owners_people_full" end

    local now = os.time()
    local ends = days > 0 and now + days * 86400 or 0
    local by = clip(functions.PlayerName(source), 64)
    local LO = casino.lockout
    local ids = LO and LO.idsFor(who) or {}

    if not writePerson(house.id, who, { kind = "barred", name = name, by = by, at = now, ends = ends, ids = ids }) then
        return nil, "business_list_failed"
    end

    local long = days == 1 and lang:get("owners_bar_day_one") or days > 0 and lang:get("owners_bar_days", days) or lang:get("owners_bar_forever")

    note(house, source, "barred", ("%s · %s"):format(name, long))

    for _, target in ipairs(LO and LO.onlineUnder(who, ids) or { other }) do
        if not passes(target, house) then
            standUp(target, house)
            functions.Notify(target, "owners_people_barred_you", "error", house.name)
        end
    end

    if casino.webhook and casino.webhook.keep then casino.webhook.keep("bar", by, house.name, "", days * 1440, who) end

    return PE.view(source, house.id)
end

function PE.unbar(source, id, who)
    local house, mine = over(source, id)

    if not house then return nil, mine end

    local entry = entryOf(house.id, who)

    if not entry or entry.kind ~= "barred" then return nil, "business_list_gone" end
    if not writePerson(house.id, who, nil) then return nil, "business_list_failed" end

    note(house, source, "unbarred", entry.name)

    local LO = casino.lockout

    for _, target in ipairs(LO and LO.onlineUnder(who, entry.ids or {}) or { sourceOf(who) }) do
        if not passes(target, house) and not PE.barredOn(target, house.id) then functions.Notify(target, "owners_people_unbarred_you", "success", house.name) end
    end

    if casino.webhook and casino.webhook.keep then casino.webhook.keep("unbar", clip(functions.PlayerName(source), 64), house.name, "", nil, who) end

    return PE.view(source, house.id)
end

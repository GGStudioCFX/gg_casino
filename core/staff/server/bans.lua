casino = casino or {}

casino.bans = casino.bans or {}

local BAN = casino.bans
local BN = casino.bouncer
local P = casino.places
local S = casino.seats

BAN.DURATIONS = { 60, 1440, 10080, 0 }
BAN.LOOK = 15.0

BAN.OLD_RANK = 2
BAN.SCRIPT_RANK = 3

BAN.CAN_EVERY = 5000
BAN.SWEEP_EVERY = 30000

local list = {}
local tied = {}
local loaded = false

local function key(id)
    return id ~= nil and tostring(id) or nil
end

local function index()
    tied = {}

    for c, rows in pairs(list) do
        for identifier, entry in pairs(rows) do
            for _, id in ipairs(entry.ids or {}) do
                tied[c] = tied[c] or {}
                tied[c][id] = identifier
            end
        end
    end
end

local function addRank()
    local looked, has = pcall(MySQL.scalar.await, [[
        SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS
        WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'gg_studio_casino_bans' AND COLUMN_NAME = 'by_rank'
    ]])

    if not looked or (tonumber(has) or 0) > 0 then return end

    local added, why = pcall(MySQL.query.await, "ALTER TABLE `gg_studio_casino_bans` ADD COLUMN `by_rank` INT NOT NULL DEFAULT 0")

    if not added then gg.print.error(("Casino bans: could not add by_rank: %s"):format(tostring(why))) end
end

local function load()
    if functions.WaitForSchema then functions.WaitForSchema(30000) end

    addRank()

    local rows = MySQL.query.await("SELECT id, casino, identifier, name, reason, by_name, ends_at, created_at, ids, by_rank FROM gg_studio_casino_bans") or {}
    local now = os.time()
    local LO = casino.lockout

    list = {}

    for _, row in ipairs(rows) do
        local ends = math.floor(tonumber(row.ends_at) or 0)

        if ends == 0 or ends > now then
            local c = key(row.casino)

            list[c] = list[c] or {}
            list[c][row.identifier] = {
                id = math.floor(tonumber(row.id) or 0), name = row.name or "", reason = row.reason or "", by = row.by_name or "",
                ends = ends, at = math.floor(tonumber(row.created_at) or 0), ids = LO and LO.storedIds(row.ids) or {},
                rank = math.floor(tonumber(row.by_rank) or 0),
            }
        end
    end

    index()
    loaded = true
end

CreateThread(function()
    local ok, err = pcall(load)

    if not ok then gg.print.error(("Casino bans: %s"):format(tostring(err))) end
end)

local function sourceOf(identifier)
    for _, id in ipairs(GetPlayers()) do
        local source = tonumber(id)

        if functions.Identifier(source) == identifier then return source end
    end

    return nil
end

local function underOf(identifier, ids)
    local LO = casino.lockout

    return LO and LO.onlineUnder(identifier, ids or {}) or { sourceOf(identifier) }
end

function BAN.of(identifier, casinoId)
    local c = key(casinoId)
    local entry = c and identifier and list[c] and list[c][identifier]

    if not entry then return nil end

    if entry.ends > 0 and entry.ends <= os.time() then
        list[c][identifier] = nil
        index()
        MySQL.update("DELETE FROM gg_studio_casino_bans WHERE id = ?", { entry.id })

        for _, target in ipairs(underOf(identifier, entry.ids)) do TriggerClientEvent("gg_casino:door:forget", target) end

        return nil
    end

    return entry
end

function BAN.rankNeeded(entry)
    local rank = entry and math.floor(tonumber(entry.rank) or 0) or 0

    return rank > 0 and rank or BAN.OLD_RANK
end

local function barOf(source, casinoId)
    local c = key(casinoId)
    local identifier = source and functions.Identifier(source)
    local entry = identifier and BAN.of(identifier, c)

    if entry then return entry, identifier end
    if not (source and c and tied[c] and next(tied[c]) ~= nil and casino.lockout) then return nil end

    for _, id in ipairs(casino.lockout.idsOf(source)) do
        local other = tied[c] and tied[c][id]
        local hit = other and BAN.of(other, c)

        if hit then return hit, other end
    end

    return nil
end

function BAN.on(source, casinoId)
    local entry, identifier = barOf(source, casinoId)

    if entry and source and source ~= 0 and casino.builder and casino.builder.allowed and casino.builder.allowed(source) then return nil end

    return entry, identifier
end

function BAN.detailOf(entry)
    local text = entry.ends > 0 and lang:get("casino_ban_until", os.date("%Y-%m-%d %H:%M", entry.ends)) or lang:get("casino_ban_for_good")

    if entry.reason ~= "" then text = text .. " " .. lang:get("casino_ban_reason_is", entry.reason) end

    return text
end

function BAN.casinoOf(place)
    local BZ = casino.business

    return place and BZ and BZ.rowOf and BZ.rowOf(place) or nil
end

function BAN.casinoAt(source)
    local BZ = casino.business
    local at = functions.PedCoords(source)

    if not at or not (BZ and BZ.rowAt) then return nil end

    return BZ.rowAt(at.x, at.y, at.z, GetPlayerRoutingBucket(source) or 0)
end

function BAN.manages(source, c)
    if casino.builder.allowed(source) then return true end
    if not c or not c.work then return false end

    return casino.business.roleIn(source, c) ~= nil
end

local RANK = { member = 1, owner = 2 }

function BAN.rankOf(source, c)
    if casino.builder.allowed(source) then return 3 end
    if not c or not c.work or not casino.business then return 0 end

    return RANK[casino.business.roleIn(source, c) or ""] or 0
end

function BAN.works(source, c)
    if casino.builder.allowed(source) then return true end

    return c ~= nil and c.work == true and casino.business.roleIn(source, c) ~= nil
end

function BAN.refuses(source, place)
    local c = BAN.casinoOf(place)

    if c and BAN.on(source, c.id) then return "casino_banned", c.name end

    local least = type(place.data) == "table" and BN.cleanLeast(place.data.least) or ""
    local tier = least ~= "" and BN.tierOf(least)

    if tier and tier.points > 0 and not BAN.works(source, c) then
        local row = functions.ProfileOf(source)
        local points = row and tonumber(row.points) or 0

        if points < tier.points then return "casino_members_only", tier.label end
    end

    return nil
end

S.guards = S.guards or {}

table.insert(S.guards, function(source, place)
    return BAN.refuses(source, place)
end)

local function standUp(source, c)
    local where = S.of(source)
    local place = where and P.get(where.id)
    local at = place and BAN.casinoOf(place)

    if at and key(at.id) == key(c.id) then S.leave(source) end
end

function BAN.add(c, identifier, name, minutes, reason, by, rank)
    if not loaded then return false, "not loaded yet" end
    if not c or type(identifier) ~= "string" or identifier == "" then return false, "no such player" end

    minutes = math.max(0, math.floor(tonumber(minutes) or 0))
    rank = math.floor(tonumber(rank) or BAN.SCRIPT_RANK)

    local now = os.time()
    local ends = minutes > 0 and now + minutes * 60 or 0
    local cid = key(c.id)

    local was = BAN.of(identifier, cid)

    if was and BAN.rankNeeded(was) > rank then return false, "rank" end

    name = tostring(name or ""):sub(1, 100)
    reason = tostring(reason or ""):sub(1, 200)
    by = tostring(by or ""):sub(1, 100)

    local LO = casino.lockout
    local ids = LO and LO.idsFor(identifier) or {}

    MySQL.insert.await([[
        INSERT INTO gg_studio_casino_bans (casino, identifier, name, reason, by_name, ends_at, created_at, ids, by_rank)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
        ON DUPLICATE KEY UPDATE name = VALUES(name), reason = VALUES(reason), by_name = VALUES(by_name),
            ends_at = VALUES(ends_at), created_at = VALUES(created_at), ids = VALUES(ids), by_rank = VALUES(by_rank)
    ]], { cid, identifier, name, reason, by, ends, now, json.encode(ids), rank })

    local row = MySQL.single.await("SELECT id FROM gg_studio_casino_bans WHERE casino = ? AND identifier = ?", { cid, identifier })
    local entry = { id = row and math.floor(tonumber(row.id) or 0) or 0, name = name, reason = reason, by = by, ends = ends, at = now, ids = ids, rank = rank }

    list[cid] = list[cid] or {}
    list[cid][identifier] = entry
    index()

    local text = lang:get("casino_ban_told", lang:get("casino_banned_you", c.name), BAN.detailOf(entry))

    for _, target in ipairs(LO and LO.onlineUnder(identifier, ids) or { sourceOf(identifier) }) do
        standUp(target, c)
        TriggerClientEvent("gg_casino:client:notice", target, { text = text, status = "error" })
        TriggerClientEvent("gg_casino:door:forget", target)
    end

    if casino.webhook then casino.webhook.post("bar", by, name ~= "" and name or identifier, c.name, reason, minutes, identifier) end

    return true
end

function BAN.lift(c, identifier, by)
    local cid = c and key(c.id)
    local entry = cid and list[cid] and list[cid][identifier]

    if not entry then return false end

    local LO = casino.lockout
    local under = LO and LO.onlineUnder(identifier, entry.ids or {}) or { sourceOf(identifier) }

    list[cid][identifier] = nil
    index()
    MySQL.update.await("DELETE FROM gg_studio_casino_bans WHERE casino = ? AND identifier = ?", { cid, identifier })

    for _, target in ipairs(under) do TriggerClientEvent("gg_casino:door:forget", target) end

    if casino.webhook then casino.webhook.post("unbar", tostring(by or ""), entry.name ~= "" and entry.name or identifier, c.name, entry.reason, nil, identifier) end

    return true, under
end

local function tellLifted(c, under)
    for _, target in ipairs(under or {}) do
        if not BAN.on(target, c.id) then functions.Notify(target, "casino_unbanned_you", "success", c.name) end
    end
end

function BAN.barsOf(identifier, ids)
    local out = {}
    local B = casino.builder
    local byId = {}

    if B and B.casinos then
        local _, all = B.casinos()

        byId = all or {}
    end

    for c in pairs(list) do
        local entry, via = BAN.of(identifier, c), nil

        if not entry then
            for _, id in ipairs(ids or {}) do
                local other = tied[c] and tied[c][id]

                entry = other and other ~= identifier and BAN.of(other, c) or nil

                if entry then
                    via = entry.name ~= "" and entry.name or other

                    break
                end
            end
        end

        if entry then
            out[#out + 1] = { casino = byId[c] and byId[c].name or c, ends = entry.ends, reason = entry.reason, by = entry.by, at = entry.at, via = via }
        end
    end

    table.sort(out, function(a, b) return a.at > b.at end)
    return out
end

function BAN.list(c)
    local out = {}
    local cid = c and key(c.id)

    for identifier in pairs(cid and list[cid] or {}) do
        local entry = BAN.of(identifier, cid)

        if entry then
            out[#out + 1] = { id = entry.id, identifier = identifier, name = entry.name, reason = entry.reason, by = entry.by, ends = entry.ends, at = entry.at, rank = entry.rank }
        end
    end

    table.sort(out, function(a, b) return a.at > b.at end)
    return out
end

local function liftRankKey()
    return lang.strings and lang.strings.casino_ban_lift_rank and "casino_ban_lift_rank" or "casino_ban_rank"
end

local function nearTarget(source, target)
    target = tonumber(target)

    if not target or target == source or not GetPlayerName(target) then return nil end
    if (GetPlayerRoutingBucket(target) or 0) ~= (GetPlayerRoutingBucket(source) or 0) then return nil end
    if functions.Distance(functions.PedCoords(source), functions.PedCoords(target)) > BAN.LOOK then return nil end

    return target
end

local runs = {}

local function canOf(source)
    local c = BAN.casinoAt(source)

    return c ~= nil and BAN.manages(source, c), c
end

gg.rpc.handle("bans:can", function(source)
    local can, c = canOf(source)

    runs[source] = can

    return can, c and c.id or nil
end)

RegisterNetEvent("gg_casino:bans:away", function()
    runs[source] = nil
end)

AddEventHandler("playerDropped", function()
    runs[source] = nil
end)

local function sweep()
    local now = os.time()
    local ended = {}

    for c, rows in pairs(list) do
        for identifier, entry in pairs(rows) do
            if entry.ends > 0 and entry.ends <= now then ended[#ended + 1] = { c, identifier } end
        end
    end

    for _, each in ipairs(ended) do BAN.of(each[2], each[1]) end
end

CreateThread(function()
    local swept = GetGameTimer()

    while true do
        Wait(BAN.CAN_EVERY)

        for source, was in pairs(runs) do
            if GetPlayerName(source) then
                local ok, can = pcall(canOf, source)

                if ok and can ~= was then
                    runs[source] = can
                    TriggerClientEvent("gg_casino:bans:can", source, can)
                end
            else
                runs[source] = nil
            end
        end

        if loaded and GetGameTimer() - swept >= BAN.SWEEP_EVERY then
            swept = GetGameTimer()

            local ok, err = pcall(sweep)

            if not ok then gg.print.error(("Casino bans: %s"):format(tostring(err))) end
        end
    end
end)

local function viewOf(c, target)
    local identifier = target and functions.Identifier(target)
    local barred = {}
    local now = os.time()

    for _, entry in ipairs(BAN.list(c)) do
        barred[#barred + 1] = { id = entry.id, name = entry.name, by = entry.by, left = entry.ends > 0 and math.max(0, entry.ends - now) or 0 }
    end

    return {
        ok = true, casino = c.name,
        target = target and { src = target, name = functions.PlayerName(target), barred = identifier and BAN.on(target, c.id) ~= nil } or nil,
        barred = barred, durations = BAN.DURATIONS,
    }
end

gg.rpc.handle("bans:panel", function(source, target)
    local c = BAN.casinoAt(source)

    if not c or not BAN.manages(source, c) then return { ok = false, why = lang:get("casino_ban_not_yours") } end

    return viewOf(c, nearTarget(source, target))
end)

gg.rpc.handle("bans:add", function(source, target, minutes)
    local c = BAN.casinoAt(source)

    if not c or not BAN.manages(source, c) then return { ok = false, why = lang:get("casino_ban_not_yours") } end

    target = nearTarget(source, target)

    if not target then return { ok = false, why = lang:get("casino_ban_gone") } end

    if casino.builder.allowed(target) then return { ok = false, why = lang:get("casino_ban_admin") } end

    local mine = BAN.rankOf(source, c)

    if BAN.rankOf(target, c) >= mine then return { ok = false, why = lang:get("casino_ban_rank") } end

    local wanted = math.floor(tonumber(minutes) or -1)
    local ok = false

    for _, each in ipairs(BAN.DURATIONS) do
        if each == wanted then ok = true end
    end

    if not ok then return { ok = false, why = lang:get("casino_ban_failed") } end

    local done, why = BAN.add(c, functions.Identifier(target), functions.PlayerName(target), wanted, "", functions.PlayerName(source), mine)

    if not done then return { ok = false, why = lang:get(why == "rank" and liftRankKey() or "casino_ban_failed") } end

    local out = viewOf(c, target)

    out.text = lang:get("casino_ban_done", functions.PlayerName(target), c.name)

    return out
end)

gg.rpc.handle("bans:lift", function(source, id, target)
    local c = BAN.casinoAt(source)

    if not c or not BAN.manages(source, c) then return { ok = false, why = lang:get("casino_ban_not_yours") } end

    id = math.floor(tonumber(id) or 0)

    for _, entry in ipairs(BAN.list(c)) do
        if entry.id == id then
            if BAN.rankOf(source, c) < BAN.rankNeeded(entry) then return { ok = false, why = lang:get(liftRankKey()) } end

            local _, under = BAN.lift(c, entry.identifier, functions.PlayerName(source))

            tellLifted(c, under)

            local out = viewOf(c, nearTarget(source, target))

            out.text = lang:get("casino_ban_lifted", entry.name ~= "" and entry.name or "?", c.name)

            return out
        end
    end

    return { ok = false, why = lang:get("casino_ban_gone") }
end)

BAN.TABLET_DAYS = { 1, 7, 30, 0 }

local TABLET_REACH = 10.0

local function tabletCasino(source, house, admin)
    local BZ = casino.business

    if not (BZ and BZ.pick) then return nil, "phone_owner_not_yours" end

    local c, account, role = BZ.pick(source, house, admin)

    if not c or not account or not (BZ.DOOR or BZ.MONEY)[role or ""] then return nil, "phone_owner_not_yours" end

    return c, account, role
end

local function rankAway(c, account, identifier)
    local ok, row = pcall(MySQL.single.await,
        "SELECT role FROM gg_studio_casino_business_roles WHERE account = ? AND identifier = ? AND role <> 'unjob'", { account.id, identifier })
    local rank = ok and row and RANK[row.role] or 0

    if rank > 0 or not c.job then return rank end

    local okSeen, seen = pcall(MySQL.single.await,
        "SELECT grade FROM gg_studio_casino_business_staff WHERE account = ? AND identifier = ?", { account.id, identifier })

    if not okSeen or not seen then return 0 end

    local boss = casino.business.bossGradeOf and casino.business.bossGradeOf(c)

    return boss and (tonumber(seen.grade) or 0) >= boss and 2 or 1
end

local function nearTo(source, c)
    local out = {}
    local at = functions.PedCoords(source)
    local bucket = GetPlayerRoutingBucket(source) or 0

    if not at then return out end

    for _, id in ipairs(GetPlayers()) do
        local other = tonumber(id)
        local identifier = other ~= source and functions.Identifier(other)

        if identifier and (GetPlayerRoutingBucket(other) or 0) == bucket and functions.Near(other, at, TABLET_REACH) then
            out[#out + 1] = { server = other, name = functions.PlayerName(other), barred = BAN.on(other, c.id) ~= nil or nil }
        end
    end

    table.sort(out, function(a, b) return a.server < b.server end)
    return out
end

function BAN.tabletView(source, house, admin)
    local c, account, role = tabletCasino(source, house, admin)

    if not c then return nil, account end

    local now = os.time()
    local barred = {}

    for _, entry in ipairs(BAN.list(c)) do
        local other = sourceOf(entry.identifier)

        barred[#barred + 1] = {
            id = entry.id, name = entry.name, by = entry.by ~= "" and entry.by or nil, at = entry.at, on = other ~= nil, server = other,
            left = entry.ends > 0 and math.max(0, entry.ends - now) or 0,
        }
    end

    return {
        ok = true, house = -account.id, name = c.name, role = role, now = now, days = BAN.TABLET_DAYS, can = { staff = true },
        barred = barred, near = nearTo(source, c),
    }
end

function BAN.tabletAdd(source, house, admin, target, win, days, gambler)
    local c, account = tabletCasino(source, house, admin)

    if not c then return nil, account end

    local known = false

    for _, each in ipairs(BAN.TABLET_DAYS) do
        if each == days then known = true end
    end

    if not known then return nil, "phone_err_choice" end

    local identifier, name, other

    if win then
        local L = casino.owners and casino.owners.ledger

        if not L then return nil, "business_list_gone" end

        identifier, name = L.winner(-account.id, win.at, win.place)

        if not identifier then return nil, "business_list_gone" end

        other = sourceOf(identifier)
    elseif gambler then
        local GS = casino.gamblers

        if GS then identifier, name = GS.at(gambler, tostring(c.id)) end
        if not identifier then return nil, "business_list_gone" end

        other = sourceOf(identifier)
    else
        other = tonumber(target)

        if not other or not functions.Online(other) then return nil, "business_staff_offline" end

        identifier, name = functions.Identifier(other), functions.PlayerName(other)

        if not identifier then return nil, "business_staff_offline" end
    end

    if other == source or identifier == functions.Identifier(source) then return nil, "business_staff_self" end

    local mine = admin and 3 or BAN.rankOf(source, c)

    if other then
        if casino.builder.allowed(other) then return nil, "casino_ban_admin" end
        if BAN.rankOf(other, c) >= mine then return nil, "casino_ban_rank" end
    elseif rankAway(c, account, identifier) >= mine then
        return nil, "casino_ban_rank"
    end

    local done, why = BAN.add(c, identifier, name or "", days * 1440, "", functions.PlayerName(source), mine)

    if not done then return nil, why == "rank" and liftRankKey() or "casino_ban_failed" end

    return BAN.tabletView(source, house, admin)
end

function BAN.tabletLift(source, house, admin, id)
    local c, account = tabletCasino(source, house, admin)

    if not c then return nil, account end

    for _, entry in ipairs(BAN.list(c)) do
        if entry.id == id then
            local mine = admin and BAN.SCRIPT_RANK or BAN.rankOf(source, c)

            if mine < BAN.rankNeeded(entry) then return nil, liftRankKey() end

            local _, under = BAN.lift(c, entry.identifier, functions.PlayerName(source))

            tellLifted(c, under)

            return BAN.tabletView(source, house, admin)
        end
    end

    return nil, "business_list_gone"
end

P.hooks = P.hooks or {}
P.hooks.bouncer = P.hooks.bouncer or {}
P.hooks.bouncer.public = function(place)
    if type(place.data) == "table" and place.data.alone == true then return { alone = true } end

    return nil
end

gg.rpc.handle("bouncer:pass", function(source, placeId)
    local place = P.get(tonumber(placeId))

    if not place or place.kind ~= "bouncer" then return { ok = true } end
    if (place.bucket or 0) ~= (GetPlayerRoutingBucket(source) or 0) then return { ok = true } end
    if not functions.Near(source, place, BN.REACH + 4.0) then return { ok = true } end

    local shut, opens = casino.builder.closedText(place)

    if shut and not BAN.works(source, BAN.casinoOf(place)) then return { ok = false, why = lang:get(shut, opens) } end

    local why, arg = BAN.refuses(source, place)

    if why == "casino_banned" then
        local entry = BAN.on(source, BAN.casinoOf(place).id)

        return { ok = false, why = lang:get("casino_ban_told", lang:get("bouncer_banned", arg), entry and BAN.detailOf(entry) or "") }
    end

    if why then return { ok = false, why = lang:get(why == "casino_members_only" and "bouncer_members_only" or "bouncer_banned", arg) } end

    return { ok = true }
end)

local function rowNamed(which)
    local B = casino.builder
    local rows, byId = B.casinos()

    if byId[tostring(which)] then return byId[tostring(which)] end

    local name = tostring(which or ""):lower()

    for _, c in ipairs(rows) do
        if c.name:lower() == name then return c end
    end

    return nil
end

local function whoIs(target)
    if type(target) == "number" or tonumber(target) and GetPlayerName(tonumber(target)) then
        local source = tonumber(target)

        return functions.Identifier(source), functions.PlayerName(source)
    end

    return type(target) == "string" and target or nil, nil
end

exports("BanFromCasino", function(target, which, minutes, reason)
    local c = rowNamed(which)

    if not c then return false, "no such casino" end

    local identifier, name = whoIs(target)

    if not identifier then return false, "no such player" end

    return BAN.add(c, identifier, name or identifier, minutes, reason, GetInvokingResource() or "")
end)

exports("UnbanFromCasino", function(target, which)
    local c = rowNamed(which)
    local identifier = whoIs(target)

    if not (c and identifier) then return false end

    local done, under = BAN.lift(c, identifier, GetInvokingResource() or "")

    if done then tellLifted(c, under) end

    return done == true
end)

exports("IsBannedFromCasino", function(target, which)
    local c = rowNamed(which)
    local identifier = whoIs(target)
    local online = tonumber(target) and GetPlayerName(tonumber(target)) and tonumber(target)
    local entry = c and (online and BAN.on(online, c.id) or identifier and BAN.of(identifier, c.id))

    return entry ~= nil, entry and entry.ends or nil
end)

casino = casino or {}

casino.lockout = casino.lockout or {}

local LO = casino.lockout
local S = casino.seats

LO.DAYS = { 1, 7, 30, 180, 0 }

local TIED_KINDS = { license = true, license2 = true, fivem = true, discord = true, steam = true, xbl = true, live = true }

local list = {}
local tied = {}
local loaded = false

local function index()
    tied = {}

    for identifier, entry in pairs(list) do
        for _, id in ipairs(entry.ids) do tied[id] = identifier end
    end
end

local function idsFrom(stored)
    local out, seen = {}, {}

    for _, id in ipairs(type(stored) == "table" and stored or {}) do
        local kind = type(id) == "string" and id:match("^([%w_]+):.") or nil

        if kind and TIED_KINDS[kind] and not seen[id] and #id <= 100 then seen[id], out[#out + 1] = true, id end
    end

    table.sort(out)

    return out
end

local function decoded(text)
    local ok, value = pcall(json.decode, type(text) == "string" and text or "")

    return ok and type(value) == "table" and value or {}
end

local function load()
    if functions.WaitForSchema then functions.WaitForSchema(30000) end

    local now = os.time()

    MySQL.update.await("DELETE FROM gg_studio_casino_lockouts WHERE ends_at > 0 AND ends_at <= ?", { now })

    local rows = MySQL.query.await("SELECT id, identifier, name, reason, by_name, ends_at, created_at, ids, by_self FROM gg_studio_casino_lockouts") or {}

    list = {}

    for _, row in ipairs(rows) do
        local ends = math.floor(tonumber(row.ends_at) or 0)

        if ends == 0 or ends > now then
            list[row.identifier] = {
                id = math.floor(tonumber(row.id) or 0), name = row.name or "", reason = row.reason or "", by = row.by_name or "",
                ends = ends, at = math.floor(tonumber(row.created_at) or 0), ids = idsFrom(decoded(row.ids)),
                self = tonumber(row.by_self) == 1 or row.by_self == true,
            }
        end
    end

    index()
    loaded = true
end

CreateThread(function()
    local ok, err = pcall(load)

    if not ok then gg.print.error(("Gambling lockouts: %s"):format(tostring(err))) end
end)

function LO.of(identifier)
    local entry = type(identifier) == "string" and list[identifier] or nil

    if not entry then return nil end

    if entry.ends > 0 and entry.ends <= os.time() then
        list[identifier] = nil
        index()
        MySQL.update("DELETE FROM gg_studio_casino_lockouts WHERE identifier = ?", { identifier })

        return nil
    end

    return entry
end

function LO.idsOf(source)
    local found = {}

    for _, id in ipairs(source and GetPlayerIdentifiers(source) or {}) do found[#found + 1] = tostring(id) end

    return idsFrom(found)
end

function LO.tiedTo(ids)
    for _, id in ipairs(type(ids) == "table" and ids or {}) do
        local identifier = tied[id]
        local entry = identifier and LO.of(identifier)

        if entry then return entry, identifier end
    end

    return nil
end

function LO.refuses(source)
    local identifier = source and functions.Identifier(source)

    if identifier and LO.of(identifier) then return "gambling_locked_out" end
    if source and next(tied) ~= nil and LO.tiedTo(LO.idsOf(source)) then return "gambling_locked_out" end

    return nil
end

function functions.CanPlay(source, game)
    local why = LO.refuses(source)

    if why then return false, why end

    if open and open.canPlay then return open.canPlay(source, game) end

    return true
end

S.guards = S.guards or {}

table.insert(S.guards, function(source)
    return LO.refuses(source)
end)

local function sourceOf(identifier)
    for _, id in ipairs(GetPlayers()) do
        local source = tonumber(id)

        if functions.Identifier(source) == identifier then return source end
    end

    return nil
end

local function idsFor(identifier)
    local source = sourceOf(identifier)

    if source then return LO.idsOf(source) end

    local ok, row = pcall(MySQL.single.await, "SELECT license, ids FROM gg_studio_casino WHERE identifier = ?", { identifier })
    local found = {}

    if ok and row then
        found[1] = row.license

        for kind, value in pairs(decoded(row.ids)) do
            if type(kind) == "string" and (type(value) == "string" or type(value) == "number") then found[#found + 1] = kind .. ":" .. tostring(value) end
        end
    end

    return idsFrom(found)
end

local function onlineUnder(identifier, ids)
    local want, out = {}, {}

    for _, id in ipairs(ids) do want[id] = true end

    for _, sid in ipairs(GetPlayers()) do
        local source = tonumber(sid)
        local hit = source ~= nil and functions.Identifier(source) == identifier

        if source and not hit and next(want) ~= nil then
            for _, id in ipairs(LO.idsOf(source)) do
                if want[id] then hit = true break end
            end
        end

        if hit then out[#out + 1] = source end
    end

    return out
end

LO.idsFor = idsFor
LO.onlineUnder = onlineUnder

function LO.storedIds(text)
    return idsFrom(decoded(text))
end

local function standUp(source)
    local where = S.of(source)

    if not where then return end

    TriggerClientEvent("gg_casino:seats:taken", source, where.id, false)
    S.leave(source)
end

local function daysOf(days)
    days = math.floor(tonumber(days) or -1)

    for _, d in ipairs(LO.DAYS) do
        if d == days then return d end
    end

    return nil
end

function LO.add(identifier, name, days, reason, by, self)
    if not loaded then return false, "not loaded yet" end
    if type(identifier) ~= "string" or identifier == "" then return false, "no such player" end

    days = daysOf(days)

    if not days then return false, "no such length" end

    local now = os.time()
    local ends = days > 0 and now + days * 86400 or 0

    name = tostring(name or ""):sub(1, 100)
    reason = tostring(reason or ""):sub(1, 200)
    by = tostring(by or ""):sub(1, 100)

    local ids = idsFor(identifier)

    self = self == true

    MySQL.insert.await([[
        INSERT INTO gg_studio_casino_lockouts (identifier, name, reason, by_name, ends_at, created_at, ids, by_self)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?)
        ON DUPLICATE KEY UPDATE name = VALUES(name), reason = VALUES(reason), by_name = VALUES(by_name),
            ends_at = VALUES(ends_at), created_at = VALUES(created_at), ids = VALUES(ids), by_self = VALUES(by_self)
    ]], { identifier, name, reason, by, ends, now, json.encode(ids), self and 1 or 0 })

    local row = MySQL.single.await("SELECT id FROM gg_studio_casino_lockouts WHERE identifier = ?", { identifier })

    list[identifier] = {
        id = row and math.floor(tonumber(row.id) or 0) or 0, name = name, reason = reason, by = by, ends = ends, at = now, ids = ids, self = self,
    }
    index()

    for _, target in ipairs(onlineUnder(identifier, ids)) do
        standUp(target)

        if days == 0 then
            functions.Notify(target, "gambling_lock_forever", "info")
        elseif days == 1 then
            functions.Notify(target, "gambling_lock_day_one", "info")
        else
            functions.Notify(target, "gambling_lock_days", "info", days)
        end
    end

    if casino.webhook then casino.webhook.post(self and "self" or "lockout", self and name or by, name ~= "" and name or identifier, nil, reason, days * 1440, identifier) end

    return true
end

function LO.lift(identifier, by)
    if type(identifier) ~= "string" or not list[identifier] then return false end

    local entry = list[identifier]
    local under = onlineUnder(identifier, entry.ids)

    if casino.webhook then casino.webhook.post("lift", tostring(by or ""), entry.name ~= "" and entry.name or identifier, nil, entry.reason, nil, identifier) end

    list[identifier] = nil
    index()
    MySQL.update.await("DELETE FROM gg_studio_casino_lockouts WHERE identifier = ?", { identifier })

    for _, target in ipairs(under) do
        if not LO.refuses(target) then functions.Notify(target, "gambling_lifted_you", "success") end
    end

    return true
end

function LO.list()
    local out = {}

    for identifier in pairs(list) do
        local entry = LO.of(identifier)

        if entry then
            out[#out + 1] = {
                id = entry.id, identifier = identifier, name = entry.name, reason = entry.reason, by = entry.by, ends = entry.ends, at = entry.at,
                ids = entry.ids, self = entry.self,
            }
        end
    end

    table.sort(out, function(a, b) return a.at > b.at end)
    return out
end

function LO.breakOf(source)
    local identifier = source and functions.Identifier(source)
    local entry = identifier and LO.of(identifier)

    if not entry and source and next(tied) ~= nil then entry = LO.tiedTo(LO.idsOf(source)) end
    if not entry then return { on = false } end

    return { on = true, left = entry.ends > 0 and math.max(0, entry.ends - os.time()) or 0, self = entry.self == true }
end

function LO.selfAdd(source, days)
    local identifier = source and functions.Identifier(source)

    if not identifier then return false, "phone_err_refused" end

    days = daysOf(days)

    if not days then return false, "phone_err_choice" end

    local was = LO.of(identifier)

    if not was and next(tied) ~= nil then was = LO.tiedTo(LO.idsOf(source)) end

    if was and (was.ends == 0 or (days > 0 and os.time() + days * 86400 <= was.ends)) then return false, "phone_break_longer" end

    local done = LO.add(identifier, functions.PlayerName(source) or "", days, "", "self", true)

    return done == true, not done and "phone_err_refused" or nil
end

CreateThread(function()
    local P = casino.phone

    if not (P and P.on) then return end

    P.on("break", "read", function(source)
        return { ok = true, brk = LO.breakOf(source), days = LO.DAYS }
    end)

    P.on("break_take", "account", function(source, args)
        local done, why = LO.selfAdd(source, args.days)

        if not done then return P.no(why) end

        return { ok = true, brk = LO.breakOf(source), days = LO.DAYS }
    end)
end)

local function whoIs(target)
    local source = tonumber(target)

    if source and functions.Online and functions.Online(source) then
        return functions.Identifier(source), functions.PlayerName(source) or ""
    end

    if type(target) == "string" and target ~= "" then
        local entry = list[target]

        return target, entry and entry.name or ""
    end

    return nil
end

exports("LockOutOfGambling", function(target, days, reason)
    local identifier, name = whoIs(target)

    if not identifier then return false, "no such player" end

    return LO.add(identifier, name, days, reason, GetInvokingResource() or "")
end)

exports("LiftGamblingLockout", function(target)
    local identifier = whoIs(target)

    return identifier ~= nil and LO.lift(identifier) or false
end)

exports("IsLockedOutOfGambling", function(target)
    local source = tonumber(target)

    if source and functions.Online and functions.Online(source) then return LO.refuses(source) ~= nil end

    local identifier = whoIs(target)

    return identifier ~= nil and LO.of(identifier) ~= nil
end)

casino = casino or {}

casino.payouts = casino.payouts or {}

local PO = casino.payouts

local RESOURCE = GetCurrentResourceName()
local TRIES = 5
local OWED = "owed_cash"

local SQL = {
    split = [[
        UPDATE gg_studio_casino
        SET held = held + ?, cashed = ?, cashed_day = ?
        WHERE identifier = ? AND IF(cashed_day = ?, cashed, 0) = ?
    ]],
    hold = "UPDATE gg_studio_casino SET held = held + ? WHERE identifier = ?",
    undo = [[
        UPDATE gg_studio_casino
        SET held = GREATEST(0, held - ?), cashed = IF(cashed_day = ?, GREATEST(0, cashed - ?), cashed)
        WHERE identifier = ?
    ]],
    collect = [[
        UPDATE gg_studio_casino
        SET held = held - ?, cashed = ?, cashed_day = ?
        WHERE identifier = ? AND held >= ? AND IF(cashed_day = ?, cashed, 0) = ?
    ]],
    uncollect = [[
        UPDATE gg_studio_casino
        SET held = held + ?, cashed = IF(cashed_day = ?, GREATEST(0, cashed - ?), cashed)
        WHERE identifier = ?
    ]],
    release = "UPDATE gg_studio_casino SET held = held - ? WHERE identifier = ? AND held >= ?",
    clear = "UPDATE gg_studio_casino SET held = 0 WHERE identifier = ?",
    reset = "UPDATE gg_studio_casino SET bought = 0, cashed = 0 WHERE identifier = ?",
    read = "SELECT * FROM gg_studio_casino WHERE identifier = ?",
}

local stakes = {}

local function whole(value)
    return math.max(0, math.floor(tonumber(value) or 0))
end

local function free()
    return casino.chips ~= nil and casino.chips.free ~= nil and casino.chips.free() == true
end

local function stopping()
    return PO.stopping == true or GetResourceState(RESOURCE) == "stopping"
end

local function add(source, account, dollars, reason)
    if dollars < 1 then return true end

    local ok, paid = pcall(gg.framework.AddMoney, source, account, dollars, reason)

    return ok and paid ~= false
end

local function changed(result)
    return (tonumber(result) or 0) > 0
end

local function logged(source, identifier, dollars, now, kept, account, reason)
    if casino.log then pcall(casino.log.payout, source, identifier, dollars, now, kept, account, reason) end

    local CO = casino.owners and casino.owners.cashout

    if not CO or not CO.paidOut then return end

    local ok, err = pcall(CO.paidOut, source, identifier, dollars, now, kept, account, reason)

    if not ok then gg.print.error(("Payout log: %s"):format(tostring(err))) end
end

local function cashedOn(row, day)
    return row and whole(row.cashed_day) == day and whole(row.cashed) or 0
end

function PO.limit()
    if free() then return 0 end

    local cage = cfg and cfg.settings and cfg.settings.cage

    return whole(cage and cage.daily_cashout)
end

local function today()
    return casino.limits.today()
end

function PO.read(identifier)
    if type(identifier) ~= "string" then return nil end

    return MySQL.single.await(SQL.read, { identifier })
end

function PO.heldOf(row)
    local held = whole(row and row.held)
    local limit = PO.limit()

    if limit == 0 then return held, held end

    return held, math.min(held, math.max(0, limit - cashedOn(row, today())))
end

local function split(identifier, dollars, limit)
    local counted, day = casino.limits.count("cashed", identifier, dollars)

    if counted then return dollars, day end

    for _ = 1, TRIES do
        local row = functions.Profile(identifier)

        if not row then return nil end

        local done = cashedOn(row, day)
        local fit = math.min(dollars, math.max(0, limit - done))

        if changed(MySQL.update.await(SQL.split, { dollars - fit, done + fit, day, identifier, day, done })) then return fit, day end
    end

    if changed(MySQL.update.await(SQL.hold, { dollars, identifier })) then return 0, day end

    return nil
end

local function tell(source, held)
    if held < 1 or not source or not functions.Online(source) then return end

    functions.Notify(source, "payout_held", "info", lang.money(held), lang.money(PO.limit()))
end

local function oweNow(identifier, dollars)
    casino.saves.add(identifier, OWED, "dollars", dollars, true)
end

function PO.pay(source, identifier, dollars, account, reason, opts)
    dollars = whole(dollars)
    opts = opts or {}

    local mark = type(opts.mark) == "table" and opts.mark or {}

    mark.account = account

    if dollars < 1 then
        mark.paid = true

        return true, 0, 0
    end

    local counted = opts.counted == nil and dollars or math.min(dollars, whole(opts.counted))
    local limit = PO.limit()

    if limit == 0 or type(identifier) ~= "string" or counted < 1 then
        local tallied, day = false, nil

        if opts.tally and limit == 0 and counted > 0 and type(identifier) == "string" and not free() and not stopping() then
            tallied, day = casino.limits.count("cashed", identifier, counted)
        end

        mark.due = dollars

        if not add(source, account, dollars, reason) then
            if tallied then casino.limits.undo("cashed", identifier, counted, day) end

            mark.due = nil

            return false, 0, 0
        end

        mark.paid = true

        logged(source, identifier, dollars, dollars, 0, account, reason)

        return true, dollars, 0
    end

    if stopping() then
        if not add(source, account, dollars - counted, reason) then return false, 0, 0 end

        oweNow(identifier, counted)
        mark.paid = true

        return true, dollars - counted, 0
    end

    local fit, day = split(identifier, counted, limit)

    if fit == nil then fit, day = counted, nil end

    local now, kept = dollars - counted + fit, counted - fit

    mark.due = now

    if not add(source, account, now, reason) then
        if day then MySQL.update.await(SQL.undo, { kept, day, fit, identifier }) end

        mark.due = nil

        return false, 0, 0
    end

    mark.paid = true

    if not opts.quiet then tell(source, kept) end

    logged(source, identifier, dollars, now, kept, account, reason)

    return true, now, kept
end

function PO.give(source, account, dollars, reason, opts)
    return PO.pay(source, functions.Identifier(source), dollars, account, reason, opts)
end

function PO.stake(source, dollars)
    if source == nil then return end

    local thread = coroutine.running()
    local mine = stakes[source]

    if dollars ~= nil then
        if not mine then
            mine = setmetatable({}, { __mode = "k" })
            stakes[source] = mine
        end

        mine[thread] = { left = whole(dollars) }
    elseif mine then
        mine[thread] = nil

        if next(mine) == nil then stakes[source] = nil end
    end
end

function PO.table(source, account, dollars, reason)
    dollars = whole(dollars)

    local mine = stakes[source]
    local scope = mine and mine[coroutine.running()]
    local back = scope and math.min(dollars, scope.left) or dollars

    if scope then scope.left = scope.left - back end

    local ok = PO.pay(source, functions.Identifier(source), dollars, account, reason, { counted = dollars - back })

    if not ok and scope then scope.left = scope.left + back end

    return ok
end

function PO.collect(source, identifier, account, reason)
    if type(identifier) ~= "string" then return nil, "none" end

    local limit = PO.limit()
    local day = today()

    for _ = 1, TRIES do
        local row = PO.read(identifier)
        local held = whole(row and row.held)

        if held < 1 then return nil, "none" end

        local done = cashedOn(row, day)
        local fit = limit == 0 and held or math.min(held, math.max(0, limit - done))

        if fit < 1 then return nil, "day" end

        if changed(MySQL.update.await(SQL.collect, { fit, done + fit, day, identifier, fit, day, done })) then
            if not add(source, account, fit, reason or "casino-cage") then
                MySQL.update.await(SQL.uncollect, { fit, day, fit, identifier })

                return nil, "failed"
            end

            return fit, held - fit
        end
    end

    return nil, "busy"
end

function PO.release(source, identifier, account, reason)
    local held = whole((PO.read(identifier) or {}).held)

    if held < 1 then return 0 end
    if not changed(MySQL.update.await(SQL.release, { held, identifier, held })) then return nil end

    if not add(source, account, held, reason) then
        MySQL.update.await(SQL.hold, { held, identifier })

        return nil
    end

    return held
end

function PO.clear(identifier)
    local held = whole((PO.read(identifier) or {}).held)

    if held > 0 then MySQL.update.await(SQL.clear, { identifier }) end

    return held
end

function PO.resetDay(identifier)
    MySQL.update.await(SQL.reset, { identifier })
end

AddEventHandler("onResourceStop", function(resource)
    if resource == RESOURCE then PO.stopping = true end
end)

AddEventHandler("onResourceStart", function(resource)
    if resource == RESOURCE then PO.stopping = nil end
end)

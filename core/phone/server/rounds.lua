casino = casino or {}

local P = casino.phone
local O = casino.originals
local W = P.wallet
local S = P.seeds

local R = {}
P.rounds = R

local HISTORY = 30

local live = {}
local rings = {}
local profiled = {}
local whose = {}

function R.get(source, game)
    return live[source] and live[source][game]
end

local function put(round)
    live[round.source] = live[round.source] or {}
    live[round.source][round.game] = round
end

local function clear(round)
    local mine = live[round.source]

    if not mine then return end

    if mine[round.game] == round then mine[round.game] = nil end
    if next(mine) == nil then live[round.source] = nil end
end

function R.of(source)
    return live[source] or {}
end

function R.onSeed(source)
    for game in pairs(live[source] or {}) do
        if game ~= "crash" then return true end
    end

    return false
end

function R.begin(source, game, stake, params, seedless)
    local def = P.GAMES[game]
    local identifier = functions.Identifier(source)

    if not def or not identifier then return nil, P.no("phone_err_refused") end
    if R.get(source, game) then return nil, P.no("phone_err_open") end

    local amount = P.stake(stake)

    if not amount then return nil, P.no("phone_err_stake") end

    local _, allowed, reason = pcall(functions.CanPlay, source, def.id)

    if allowed == false then return nil, P.no(reason or "phone_err_closed") end

    local round = {
        id = casino.rng.roundId(), game = game, source = source, identifier = identifier, stake = amount,
        params = params or {}, edge = P.edge(), steps = 0, worth = 1.0, top = def.top, at = os.time(),
    }

    put(round)

    whose[source] = identifier

    if not profiled[identifier] and not casino.chips.free() then
        profiled[identifier] = true

        pcall(functions.ProfileOf, source)
    end

    if not W.take(identifier, amount) then
        clear(round)

        return nil, P.no("phone_err_funds")
    end

    round.staked = true

    if not seedless then round.draw, round.nonce, round.commit, round.client, round.cents = S.draw(identifier) end

    return round
end

function R.keep(round)
    round.kept = true

    W.hold(round.id, round.identifier, round.game, round.stake)
end

local function ringOf(identifier)
    local ring = rings[identifier]

    if ring then return ring end

    ring = {}
    rings[identifier] = ring

    if casino.chips.free() then return ring end

    local ok, rows = pcall(MySQL.query.await, [[
        SELECT game, round, stake, payout, detail, created_at FROM gg_studio_casino_log
        WHERE identifier = ? AND game LIKE 'phone\_%' ORDER BY id DESC LIMIT ?
    ]], { identifier, HISTORY })

    for _, row in ipairs(ok and type(rows) == "table" and rows or {}) do
        local fine, detail = pcall(json.decode, row.detail or "")
        local data = fine and type(detail) == "table" and detail or {}

        ring[#ring + 1] = {
            id = row.round, game = (tostring(row.game):gsub("^phone_", "")), stake = row.stake, payout = row.payout,
            x = data.x, at = row.created_at, nonce = data.nonce, commit = data.commit, client = data.client,
            edge = data.edge, params = data.params,
            duel = data.duel, kind = data.kind, clients = data.clients, stakes = data.stakes, side = data.side,
            seed = data.commit ~= R.airborne and data.seed or nil,
        }
    end

    return ring
end

function R.history(identifier)
    return ringOf(identifier)
end

function R.note(identifier, row)
    local ring = rings[identifier]

    if not ring then return end

    table.insert(ring, 1, row)

    while #ring > HISTORY do table.remove(ring) end
end

function R.reveal(identifiers, commit, seed)
    for identifier in pairs(identifiers) do
        for _, row in ipairs(rings[identifier] or {}) do
            if row.commit == commit then row.seed = seed end
        end
    end
end

local function remember(round, payout, x)
    local row = {
        id = round.id, game = round.game, stake = round.stake, payout = payout, x = x, at = os.time(),
        nonce = round.nonce, commit = round.commit, client = round.client, edge = round.edge, params = round.params,
        seed = round.flightSeed and round.commit ~= R.airborne and round.flightSeed or nil,
    }

    local ring = rings[round.identifier]

    if ring then
        table.insert(ring, 1, row)

        while #ring > HISTORY do table.remove(ring) end
    end

    return row
end

local function bigWin(round, payout)
    local line = tonumber((cfg.settings.cage or {}).big_win) or 0

    if line <= 0 or payout < line or casino.chips.free() then return end

    pcall(function()
        exports.gg_lib:ggAction("casino.bigwin", {
            source = round.source, name = functions.PlayerName(round.source), identifier = round.identifier,
            game = P.GAMES[round.game].id, stake = round.stake, payout = payout, round = round.id,
        })
    end)
end

local function centsOf(round)
    if not round.cents and round.flightSeed and round.client and round.nonce then
        round.cents = S.cents(round.flightSeed, round.client, round.nonce)
    end

    return round.cents
end

function R.pay(round, worth)
    if round.top then worth = math.min(worth, round.top) end

    return O.payRound(round.stake, worth, centsOf(round))
end

function R.shown(round, worth)
    if round.top then worth = math.min(worth, round.top) end

    return O.payOf(round.stake, worth)
end

function R.whole(round, value)
    return O.wholeOf(value, centsOf(round))
end

function R.finish(round, payout, extra)
    if round.done then return nil end

    round.done = true

    clear(round)

    local x = O.hundredths(payout / round.stake)
    local entry = {
        game = P.GAMES[round.game].id, place = 0, round = round.id, stake = round.stake, payout = payout, noPoints = true,
        detail = {
            x = x, nonce = round.nonce, commit = round.commit, client = round.client, edge = round.edge, params = round.params,
            seed = round.flightSeed,
        },
    }

    local ok, settled = pcall(functions.Settle, round.identifier, entry)

    if not ok then
        gg.print.error(("Phone round %s: %s"):format(round.id, tostring(settled)))

        W.owe(round.id, round.identifier, round.game, round.stake, payout, true)
    elseif settled then
        if payout > 0 and not W.give(round.identifier, payout) then
            W.owe(round.id, round.identifier, round.game, round.stake, payout, false)
        elseif round.kept then
            W.drop(round.id)
        end

        pcall(open.onSettle, round.source, entry)
        bigWin(round, payout)

        if P.played then pcall(P.played, round.identifier, round.game, round.stake, payout, x) end
    end

    local reply = extra or {}

    reply.ok, reply.ended, reply.game = true, true, round.game
    reply.stake, reply.payout, reply.x, reply.won = round.stake, payout, x, payout > round.stake
    reply.row = remember(round, payout, x)

    if not reply.left and (payout > 0 or not round.kept) then reply.balance = W.read(round.identifier) end

    return reply
end

function R.refund(round, unseen)
    if round.done then return nil end

    round.done = true

    clear(round)

    if not W.give(round.identifier, round.stake) then
        W.owe(round.id, round.identifier, round.game, round.stake, round.stake, false)
    elseif round.kept then
        W.drop(round.id)
    end

    return { ok = true, ended = true, refunded = true, game = round.game, stake = round.stake, balance = not unseen and W.read(round.identifier) or nil }
end

local function leftPay(round)
    if round.close then return round.close(round) end

    return R.pay(round, round.worth)
end

function R.settleLeft(round)
    if round.steps < 1 then return R.refund(round, true) end

    return R.finish(round, leftPay(round), { left = true })
end

function R.dropped(source)
    local list = {}

    for _, round in pairs(live[source] or {}) do
        if round.game ~= "crash" then list[#list + 1] = round end
    end

    for _, round in ipairs(list) do R.settleLeft(round) end

    local identifier = list[1] and list[1].identifier or whose[source] or functions.Identifier(source)
        or (P.accounts and P.accounts.whose(source))

    whose[source] = nil

    if identifier then
        rings[identifier], profiled[identifier] = nil, nil

        S.forget(identifier)
    end
end

function R.stopped()
    for _, mine in pairs(live) do
        for _, round in pairs(mine) do
            if round.game ~= "crash" and round.staked and not round.done then
                local played = round.steps > 0

                W.oweNow(round.id, round.identifier, round.game, round.stake, played and leftPay(round) or round.stake, played)
            end
        end
    end
end

function R.recover()
    if casino.chips.free() then return end

    for _, row in ipairs(W.left()) do
        local stake = math.floor(tonumber(row.stake) or 0)
        local payout = row.payout ~= nil and math.floor(tonumber(row.payout) or 0) or stake
        local owed, kept = true, false

        if tonumber(row.played) == 1 then
            local def = P.GAMES[row.game]
            local ok, settled = pcall(functions.Settle, row.identifier, {
                game = def and def.id or ("phone_" .. row.game), place = 0, round = row.round, stake = stake, payout = payout, noPoints = true,
                detail = { recovered = true, x = O.hundredths(payout / math.max(1, stake)) },
            })

            if not ok then gg.print.error(("Phone round %s: %s"):format(tostring(row.round), tostring(settled))) end

            owed, kept = ok and settled == true, not ok

            if owed then W.owe(row.round, row.identifier, row.game, stake, payout, false) end
        end

        if owed then
            W.settle(row.identifier, payout, row.round)
        elseif not kept then
            W.drop(row.round)
        end
    end
end

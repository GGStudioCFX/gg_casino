casino = casino or {}

local P = casino.phone
local O = casino.originals
local R = P.rounds
local W = P.wallet
local S = P.seeds

local sheets = {}

local function sheetsAt(edge)
    local key = tostring(edge)

    if sheets[key] then return sheets[key] end

    local all = {}

    for game, make in pairs(P.SHEETS) do all[game] = make(edge) end

    sheets[key] = all

    return all
end

local function openRounds(source)
    local rounds = {}

    for game, round in pairs(R.of(source)) do
        local view = P.VIEWS[game]

        if view and round.staked then
            local shown = view(round)

            shown.live, shown.game, shown.id, shown.stake, shown.steps = true, game, round.id, round.stake, round.steps
            shown.worth = O.hundredths(math.min(round.worth, round.top or round.worth))
            shown.pay = R.shown(round, round.worth)
            shown.commit, shown.client, shown.nonce = round.commit, round.client, round.nonce

            rounds[game] = shown
        end
    end

    return rounds
end

P.on("open", "read", function(source)
    local identifier = functions.Identifier(source)

    if not identifier then return P.no("phone_err_refused") end

    local balance = W.read(identifier)

    if balance == nil then return P.no("phone_err_wallet_read") end

    local reply = {
        ok = true, free = casino.chips.free(), balance = balance, bank = W.bankOf(source), cash = W.cashOf(source),
        account = P.accounts.view(identifier, source), least = P.MIN_BET, most = P.maxBet(), edge = P.edge(), sheets = sheetsAt(P.edge()),
        fair = S.view(identifier), history = R.history(identifier), rounds = openRounds(source),
    }

    return reply
end)

P.on("history", "read", function(source)
    local identifier = functions.Identifier(source)

    if not identifier then return P.no("phone_err_refused") end

    return { ok = true, history = R.history(identifier) }
end)

P.on("balance", "read", function(source)
    local identifier = functions.Identifier(source)

    if not identifier then return P.no("phone_err_refused") end

    local balance = W.read(identifier)

    if balance == nil then return P.no("phone_err_wallet_read") end

    return { ok = true, free = casino.chips.free(), balance = balance, bank = W.bankOf(source), cash = W.cashOf(source) }
end)

P.on("fair_rotate", "fair", function(source, args)
    local identifier = functions.Identifier(source)

    if not identifier then return P.no("phone_err_refused") end
    if R.onSeed(source) then return P.no("phone_err_round_open") end

    local client

    if args.client ~= nil then
        client = S.clean(args.client)

        if not client then return P.no("phone_err_client_seed") end
    end

    if not S.rotate(identifier, client, function() return R.onSeed(source) end) then return P.no("phone_err_round_open") end

    return { ok = true, fair = S.view(identifier) }
end)

P.on("fair_verify", "fair", function(_, args)
    local result = S.replay(args.game, args.seed, args.client, args.nonce, args.params)

    if not result then return P.no("phone_err_verify") end

    result.ok = true

    return result
end)

local function answer(source, seq, reply)
    TriggerClientEvent("gg_casino:phone:reply", source, seq, reply)
end

RegisterNetEvent("gg_casino:phone:act", function(seq, action, args)
    local src = source

    if type(seq) ~= "number" then return end

    local entry = type(action) == "string" and P.ACT[action]

    if not entry then return answer(src, seq, P.no("phone_err_refused")) end
    if not P.enabled() or not W.ready() then return answer(src, seq, P.no("phone_err_off")) end
    if not P.allow(src) then return answer(src, seq, P.no("phone_err_slow")) end
    if not P.hold(src, entry.group) then return answer(src, seq, P.no("phone_err_slow")) end

    local ok, reply = pcall(entry.run, src, type(args) == "table" and args or {})

    P.release(src, entry.group)

    if not ok then
        gg.print.error(("Phone %s: %s"):format(action, tostring(reply)))

        reply = P.no("phone_err_refused")
    end

    answer(src, seq, reply or P.no("phone_err_refused"))
end)

local DROP_WAIT_MS = 5000

AddEventHandler("playerDropped", function()
    local src = source

    CreateThread(function()
        local gives = GetGameTimer() + DROP_WAIT_MS

        while P.busy(src) and GetGameTimer() < gives do Wait(50) end

        pcall(P.crash.dropped, src)
        pcall(P.duels.dropped, src)
        pcall(R.dropped, src)
        pcall(P.feed.dropped, src)
        pcall(P.cashier.dropped, src)
        pcall(P.accounts.dropped, src)

        P.forget(src)
    end)
end)

AddEventHandler("onResourceStop", function(name)
    if name ~= GetCurrentResourceName() then return end

    pcall(P.crash.stopped)
    pcall(R.stopped)
    pcall(P.duels.stopped)
    pcall(P.cashier.stopped)
end)

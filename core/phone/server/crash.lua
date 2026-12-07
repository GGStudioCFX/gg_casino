casino = casino or {}

local P = casino.phone
local O = casino.originals
local F = casino.fair
local R = P.rounds
local W = P.wallet

local C = {}
P.crash = C

local BET_MS = 6000
local END_MS = 3000
local LEASE_MS = 40000
local LIST = 30
local RECENT = 16
local CLIENT = "blastpad"
local TELL_MS = 300
local KVP_COUNT = "gg_casino:blastpad:flight"

local watchers = {}
local flight
local running = false
local count = GetResourceKvpInt(KVP_COUNT)
local recent = {}
local telling = false
local keys = 0
local settling = {}

local function tell(action, data)
    local sent = {}

    for source in pairs(watchers) do
        sent[source] = true

        P.push(source, action, data)
    end

    for source in pairs(flight and flight.players or {}) do
        if not sent[source] then P.push(source, action, data) end
    end
end

local function rows()
    local list = {}

    for index, row in ipairs(flight.rows) do
        if index > LIST then break end

        list[index] = { key = row.key, name = row.name, stake = row.stake, x = row.x }
    end

    return list, #flight.rows
end

local function tellBets()
    if telling then return end

    telling = true

    SetTimeout(TELL_MS, function()
        telling = false

        if not flight then return end

        local list, total = rows()

        tell("crash_list", { n = flight.n, rows = list, total = total })
    end)
end

function C.view()
    local view = { recent = recent }

    if not flight then
        view.phase = "idle"

        return view
    end

    local ms = GetGameTimer() - flight.at

    view.phase, view.n, view.commit = flight.phase, flight.n, flight.commit
    view.ms = math.floor(ms)
    view.rate = O.CRASH_RATE
    view.left = flight.phase == "bets" and math.max(0, BET_MS - view.ms) or nil
    view.rows, view.total = rows()

    return view
end

function C.mine(source)
    local round = flight and flight.bets[source]

    if not round or round.out then return nil end

    return { stake = round.stake, auto = round.auto, id = round.id }
end

local function dropRow(round)
    for index, row in ipairs(flight.rows) do
        if row == round.row then
            table.remove(flight.rows, index)

            break
        end
    end
end

local function take(round, x, left)
    if round.out then return nil end

    round.out = true
    round.steps, round.worth = 1, x

    local payout = R.pay(round, x)
    local at = O.hundredths(payout / round.stake)
    local this = round.flight

    round.row.x = at

    if this.bets[round.source] == round then this.bets[round.source] = nil end

    tell("crash_out", { n = this.n, key = round.row.key, x = at, stake = round.stake })

    return payout, { x_out = at, left = left, cashed = true }
end

local function out(round, x, left)
    local payout, extra = take(round, x, left)

    if not payout then return nil end

    return R.finish(round, payout, extra)
end

local function settleLater(round, payout, extra)
    settling[round] = payout

    CreateThread(function()
        local ok, reply = pcall(R.finish, round, payout, extra)

        settling[round] = nil

        if not ok then
            gg.print.error(("Blast Pad round %s: %s"):format(round.id, tostring(reply)))
        elseif reply then
            P.push(round.source, "crash_result", reply)
        end
    end)
end

local function height()
    if not flight or flight.phase ~= "fly" then return nil end

    local ms = GetGameTimer() - flight.at

    if ms >= flight.ms then return nil end

    return O.hundredths(O.crashAt(ms))
end

local function capOf(round, x)
    if round.auto then x = math.min(x, round.auto) end

    return math.min(x, round.top)
end

local function openBets()
    count = count + 1

    SetResourceKvpInt(KVP_COUNT, count)

    local seed = F.seed()
    local edge = P.edge()
    local raw = O.crashPoint(F.stream(seed, CLIENT, count)(), edge)
    local point = math.min(raw, P.TOP)

    flight = {
        n = count, seed = seed, commit = F.commit(seed), edge = edge, raw = raw, point = point,
        phase = "bets", at = GetGameTimer(), ms = O.crashMs(point), bets = {}, players = {}, rows = {}, flew = {},
    }

    R.airborne = flight.commit

    tell("crash_bets", { n = flight.n, commit = flight.commit, left = BET_MS })
end

local function autos()
    local list = {}

    for _, round in pairs(flight.bets) do
        if round.auto and round.auto <= flight.point then list[#list + 1] = round end
    end

    table.sort(list, function(a, b) return a.auto < b.auto end)
    return list
end

local function sleepUntil(ms)
    local left = ms - (GetGameTimer() - flight.at)

    if left > 0 then Wait(math.ceil(left)) end
end

local function fly()
    flight.phase = "fly"
    flight.at = GetGameTimer()

    local list, total = rows()

    tell("crash_fly", { n = flight.n, rate = O.CRASH_RATE, rows = list, total = total })

    for _, round in ipairs(autos()) do
        sleepUntil(O.crashMs(round.auto))

        local payout, extra = take(round, round.auto)

        if payout then settleLater(round, payout, extra) end
    end

    sleepUntil(flight.ms)

    flight.phase = "end"

    local reachedTop = flight.raw >= P.TOP
    local left, settle = {}, {}

    for _, round in pairs(flight.bets) do left[#left + 1] = round end

    for _, round in ipairs(left) do
        if reachedTop then
            local payout, extra = take(round, P.TOP)

            if payout then settle[#settle + 1] = { round, payout, extra } end
        elseif not round.out then
            round.out = true
            flight.bets[round.source] = nil
            settle[#settle + 1] = { round, 0, { bust = true } }
        end
    end

    R.airborne = nil
    R.reveal(flight.flew, flight.commit, flight.seed)

    table.insert(recent, 1, { n = flight.n, point = flight.point, seed = flight.seed, commit = flight.commit, edge = flight.edge })

    while #recent > RECENT do table.remove(recent) end

    tell("crash_end", {
        n = flight.n, point = flight.point, raw = flight.raw, seed = flight.seed, commit = flight.commit,
        edge = flight.edge, reached = reachedTop, recent = recent,
    })

    for _, entry in ipairs(settle) do settleLater(entry[1], entry[2], entry[3]) end
end

local function wanted()
    local now = GetGameTimer()

    for source, at in pairs(watchers) do
        if now - at > LEASE_MS then watchers[source] = nil end
    end

    return next(watchers) ~= nil
end

local function run()
    while wanted() do
        openBets()

        Wait(BET_MS)

        fly()

        Wait(END_MS)
    end

    flight = nil
    running = false
end

local function start()
    if running then return end

    running = true

    CreateThread(run)
end

P.SHEETS.crash = function()
    return { rate = O.CRASH_RATE, top = P.TOP, bets = BET_MS, least = 1.01 }
end

P.on("crash_open", "crash_look", function(source)
    watchers[source] = GetGameTimer()

    start()

    local view = C.view()

    view.ok = true
    view.mine = C.mine(source)

    return view
end)

P.on("crash_close", "crash_look", function(source)
    watchers[source] = nil

    return { ok = true }
end)

P.on("crash_bet", "crash", function(source, args)
    local this = flight

    if not this or this.phase ~= "bets" then return P.no("phone_err_bets_closed") end
    if this.bets[source] then return P.no("phone_err_open") end

    local auto

    if args.auto ~= nil then
        auto = P.hundredth(args.auto, 1.01, P.TOP)

        if not auto then return P.no("phone_err_auto") end
    end

    local round, refused = R.begin(source, "crash", args.stake, { auto = auto }, true)

    if not round then return refused end

    round.auto, round.nonce, round.commit, round.client = auto, this.n, this.commit, CLIENT
    round.flightSeed, round.flight = this.seed, this

    R.keep(round)

    if flight ~= this or this.phase ~= "bets" then
        R.refund(round, true)

        return P.no("phone_err_bets_closed")
    end

    keys = keys + 1

    round.row = { key = keys, who = round.identifier, name = P.accounts.publicName(round.identifier), stake = round.stake }

    this.bets[source] = round
    this.players[source] = true
    this.flew[round.identifier] = true
    this.rows[#this.rows + 1] = round.row

    tellBets()

    return { ok = true, game = "crash", id = round.id, stake = round.stake, auto = auto, n = this.n, balance = W.read(round.identifier) }
end)

P.on("crash_cancel", "crash", function(source)
    local round = flight and flight.bets[source]

    if not round or round.out then return P.no("phone_err_no_round") end
    if flight.phase ~= "bets" then return P.no("phone_err_bets_closed") end

    round.out = true
    flight.bets[source] = nil

    dropRow(round)
    tellBets()

    return R.refund(round) or P.no("phone_err_no_round")
end)

P.on("crash_cash", "crash", function(source)
    local round = flight and flight.bets[source]

    if not round or round.out then return P.no("phone_err_no_round") end

    local x = height()

    if not x then return P.no("phone_err_too_late") end

    return out(round, capOf(round, x)) or P.no("phone_err_no_round")
end)

function C.dropped(source)
    watchers[source] = nil

    local round = flight and flight.bets[source]

    if not round or round.out then return end

    if flight.phase == "bets" then
        round.out = true
        flight.bets[source] = nil

        dropRow(round)
        tellBets()
        R.refund(round, true)
    else
        local x = height()

        if x then out(round, capOf(round, x), true) end
    end
end

function C.rename(identifier, name)
    if not flight then return end

    local moved = false

    for _, row in ipairs(flight.rows) do
        if row.who == identifier then
            row.name = name
            moved = true
        end
    end

    if moved then tellBets() end
end

function C.stopped()
    for round, payout in pairs(settling) do
        if not round.done then W.oweNow(round.id, round.identifier, "crash", round.stake, payout, true) end
    end

    if not flight then return end

    for _, round in pairs(flight.bets) do
        if not round.out then
            if flight.phase == "bets" then
                W.oweNow(round.id, round.identifier, "crash", round.stake, round.stake, false)
            else
                local x = height()

                W.oweNow(round.id, round.identifier, "crash", round.stake, x and R.pay(round, capOf(round, x)) or 0, true)
            end
        end
    end
end

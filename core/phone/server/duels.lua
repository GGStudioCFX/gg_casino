casino = casino or {}

local P = casino.phone
local O = casino.originals
local F = casino.fair
local W = P.wallet
local S = P.seeds
local R = P.rounds
local A = P.accounts
local FD = P.feed
local Q = P.maths

local D = {}
P.duels = D

D.KINDS = {
    flip    = { game = "duel_flip", seats = 2 },
    dice    = { game = "duel_dice", seats = 2 },
    jackpot = { game = "jackpot",   seats = 10 },
}
D.KIND_LIST = { "flip", "dice", "jackpot" }

D.EXPIRE_MS = 10 * 60 * 1000
D.HOUSE_MS = 20000
D.JACKPOT_MS = 30000
D.SEP = "+"
D.HOUSE = "house"

local MOST_LOBBIES = 60
local MOST_OPEN = 3
local CREATE_GAP_MS = 2000
local FLUSH_MS = 1000
local LEASE_MS = 40000
local RECENT = 20
local DICE_TRIES = 64

local lobbies = {}
local order = {}
local recent = {}
local watchers = {}
local making = {}
local profiled = {}
local settling = {}
local flushing, recentMoved = false, false

D.books = { cut = 0, house = 0, played = 0 }

local function free()
    return casino.chips.free()
end

local function other(side)
    return side == "heads" and "tails" or "heads"
end

local DRAW = {}

function DRAW.flip(next, args)
    local coin = Q.flipCoin(next)

    return { coin = coin }, coin == args.side and 1 or 2
end

function DRAW.dice(next)
    local rolls = {}

    for _ = 1, DICE_TRIES do
        local a, b = F.int(next, 1, 100), F.int(next, 1, 100)

        rolls[#rolls + 1] = { a, b }

        if a ~= b then return { rolls = rolls }, a > b and 1 or 2 end
    end

    return { rolls = rolls }, nil
end

function DRAW.jackpot(next, args)
    local total = 0

    for _, stake in ipairs(args.stakes) do total = total + stake end

    local ticket = F.int(next, 1, total)
    local left = ticket

    for index, stake in ipairs(args.stakes) do
        left = left - stake

        if left <= 0 then return { ticket = ticket, total = total }, index end
    end

    return { ticket = ticket, total = total }, nil
end

local function stakesOf(duel)
    local list = {}

    for index, seat in ipairs(duel.seats) do list[index] = seat.stake end

    return list
end

local function clientsOf(duel)
    local list = {}

    for index, seat in ipairs(duel.seats) do list[index] = seat.client end

    return list
end

function D.cents(seed, clients)
    return F.stream(seed, table.concat(clients, D.SEP) .. "#cut", 1)()
end

function D.replay(kind, seed, clients, stakes, side)
    if not D.KINDS[kind] then return nil end
    if type(seed) ~= "string" or #seed ~= 64 or seed:find("%X") then return nil end
    if type(clients) ~= "table" or #clients < 2 or #clients > D.KINDS[kind].seats then return nil end

    for _, client in ipairs(clients) do
        if not S.clean(client) then return nil end
    end

    local args = {}

    if kind == "flip" then
        args.side = P.oneOf(side, Q.FLIP_SIDES)

        if not args.side then return nil end
    elseif kind == "jackpot" then
        if type(stakes) ~= "table" or #stakes ~= #clients then return nil end

        args.stakes = {}

        for index, stake in ipairs(stakes) do
            args.stakes[index] = P.whole(stake, 1, 1000000000)

            if not args.stakes[index] then return nil end
        end
    end

    local result, winner = DRAW[kind](F.stream(seed, table.concat(clients, D.SEP), 1), args)

    result.winner, result.hash = winner, F.commit(seed)
    result.cents = D.cents(seed, clients)

    return result
end

local function potOf(duel)
    local pot = 0

    for _, seat in ipairs(duel.seats) do pot = pot + seat.stake end

    return pot
end

local function inDuel(duel, identifier)
    if duel.joining[identifier] then return true end

    for _, seat in ipairs(duel.seats) do
        if seat.identifier == identifier then return true end
    end

    return false
end

local function openFor(identifier)
    local count = making[identifier] or 0

    for _, duel in pairs(lobbies) do
        if inDuel(duel, identifier) then count = count + 1 end
    end

    return count
end

local function mineOf(identifier)
    local mine

    for _, id in ipairs(order) do
        if inDuel(lobbies[id], identifier) then
            mine = mine or {}
            mine[#mine + 1] = id
        end
    end

    return mine
end

local function profile(source, identifier)
    if profiled[identifier] or free() then return end

    profiled[identifier] = true

    pcall(functions.ProfileOf, source)
end

function D.view(duel)
    local now = GetGameTimer()
    local seats = {}

    for index, seat in ipairs(duel.seats) do
        seats[index] = { name = seat.name, house = seat.house or nil, stake = seat.stake, side = seat.side }
    end

    local open = duel.state == "open"

    return {
        id = duel.id, kind = duel.kind, state = duel.state, stake = duel.stake, side = duel.side, commit = duel.commit,
        cut = duel.cut, seats = seats, most = D.KINDS[duel.kind].seats, pot = potOf(duel), at = duel.created,
        left = open and math.max(0, duel.expires - now) or nil,
        ends = duel.state == "timer" and math.max(0, duel.ends - now) or nil,
        house = open and #duel.seats == 1 and math.max(0, duel.houseAt - now) or nil,
    }
end

local function endView(duel)
    local view = D.view(duel)

    view.seed, view.clients, view.result, view.winner = duel.seed, duel.clients or clientsOf(duel), duel.result, duel.winner
    view.prize, view.taken, view.ended = duel.prize, duel.taken, duel.ended

    return view
end

local function listView()
    local list = {}

    for index = #order, 1, -1 do list[#list + 1] = D.view(lobbies[order[index]]) end

    return list
end

local function watching()
    local now = GetGameTimer()

    for source, watcher in pairs(watchers) do
        if now - watcher.at > LEASE_MS then watchers[source] = nil end
    end

    return next(watchers) ~= nil
end

local function flush()
    flushing = false

    if not watching() then
        recentMoved = false

        return
    end

    local list = listView()
    local ended = recentMoved and recent or nil

    recentMoved = false

    for source, watcher in pairs(watchers) do
        P.push(source, "duel_lobbies", { lobbies = list, recent = ended, mine = mineOf(watcher.who) })
    end
end

local function changed()
    if flushing or not watching() then return end

    flushing = true

    SetTimeout(FLUSH_MS, flush)
end

local function tell(seat, action, data, skip)
    if seat.source and seat.source ~= skip and not seat.house then P.push(seat.source, action, data) end
end

local function unlist(duel)
    lobbies[duel.id] = nil

    for index, id in ipairs(order) do
        if id == duel.id then
            table.remove(order, index)

            break
        end
    end

    changed()
end

local function giveBack(duel, seat)
    if seat.house then return end

    if not W.settle(seat.identifier, seat.stake, seat.round) then
        W.owe(seat.round, seat.identifier, D.KINDS[duel.kind].game, seat.stake, seat.stake, false)
    end
end

local function shut(duel, state)
    duel.state = state
    duel.ended = os.time()

    unlist(duel)
end

local function refund(duel, actor)
    for _, seat in ipairs(duel.seats) do giveBack(duel, seat) end

    local shown = endView(duel)

    for _, seat in ipairs(duel.seats) do
        if not seat.house then tell(seat, "duel_update", { duel = shown, refunded = true, balance = W.read(seat.identifier) }, actor) end
    end

    return shown
end

local function close(duel, state, actor)
    shut(duel, state)

    return refund(duel, actor)
end

local function settle(duel, seat, index)
    local def = D.KINDS[duel.kind]
    local x = O.hundredths(seat.paid / seat.stake)
    local detail = {
        x = x, duel = duel.id, kind = duel.kind, seat = index, commit = duel.commit, seed = duel.seed, clients = duel.clients,
        stakes = stakesOf(duel), side = duel.side, nonce = 1, cut = duel.cut,
    }
    local entry = {
        game = "phone_" .. def.game, place = 0, round = seat.round, stake = seat.stake, payout = seat.paid, noPoints = true,
        detail = detail,
    }

    local ok, settled = pcall(functions.Settle, seat.identifier, entry)

    if not ok then
        gg.print.error(("Phone duel %s: %s"):format(duel.id, tostring(settled)))

        W.owe(seat.round, seat.identifier, def.game, seat.stake, seat.paid, true)
    elseif settled then
        seat.step = "logged"

        if not W.settle(seat.identifier, seat.paid, seat.round) then
            W.owe(seat.round, seat.identifier, def.game, seat.stake, seat.paid, false)
        end

        if seat.source then pcall(open.onSettle, seat.source, entry) end
    else
        W.drop(seat.round)
    end

    seat.step = "done"

    A.record(seat.identifier, seat.stake, seat.paid)

    R.note(seat.identifier, {
        id = seat.round, game = def.game, stake = seat.stake, payout = seat.paid, x = x, at = os.time(), duel = duel.id,
        kind = duel.kind, commit = duel.commit, seed = duel.seed, client = seat.client, clients = duel.clients,
        stakes = detail.stakes, side = duel.side, nonce = 1,
    })
end

local function resolve(duel, actor)
    duel.state = "done"

    unlist(duel)

    duel.clients = clientsOf(duel)

    local result, winner = DRAW[duel.kind](F.stream(duel.seed, table.concat(duel.clients, D.SEP), 1), { side = duel.side, stakes = stakesOf(duel) })

    duel.result = result

    if not winner then return close(duel, "void", actor) end

    local pot = potOf(duel)
    local cut = math.min(pot, O.wholeOf(pot * duel.cut / 100, D.cents(duel.seed, duel.clients)))

    duel.winner, duel.pot, duel.taken, duel.prize, duel.ended = winner, pot, cut, pot - cut, os.time()

    for index, seat in ipairs(duel.seats) do seat.paid = index == winner and duel.prize or 0 end

    D.books.cut, D.books.played = D.books.cut + cut, D.books.played + 1

    settling[duel] = true

    for index, seat in ipairs(duel.seats) do
        if seat.house then
            D.books.house = D.books.house + seat.paid - seat.stake
        else
            settle(duel, seat, index)
        end
    end

    settling[duel] = nil

    local shown = endView(duel)

    table.insert(recent, 1, shown)

    while #recent > RECENT do table.remove(recent) end

    recentMoved = true

    local win = duel.seats[winner]
    local lose = #duel.seats == 2 and duel.seats[3 - winner] or nil

    FD.add({
        who = win.identifier, named = true, name = win.name, house = win.house, game = D.KINDS[duel.kind].game,
        bet = win.stake, pay = win.paid, x = O.hundredths(win.paid / win.stake),
        vs = lose and lose.name, vsWho = lose and lose.identifier, vsHouse = lose and lose.house,
        players = #duel.seats > 2 and #duel.seats or nil,
    })

    for index, seat in ipairs(duel.seats) do
        if not seat.house then
            tell(seat, "duel_result", { duel = shown, seat = index, paid = seat.paid, balance = W.read(seat.identifier) }, actor)
        end
    end

    changed()

    return shown
end

local function expire(duel)
    if duel.state ~= "open" or #duel.seats > 1 then return end

    if duel.pending > 0 then return SetTimeout(1000, function() expire(duel) end) end

    close(duel, "expired")
end

local function draw(duel)
    if duel.state ~= "timer" then return end

    if duel.pending > 0 then return SetTimeout(250, function() draw(duel) end) end

    resolve(duel)
end

local function count(duel)
    duel.state = "timer"
    duel.ends = GetGameTimer() + D.JACKPOT_MS

    SetTimeout(D.JACKPOT_MS, function() draw(duel) end)
end

P.on("duels_open", "duel_look", function(source)
    local identifier = functions.Identifier(source)

    if not identifier then return P.no("phone_err_refused") end

    watchers[source] = { at = GetGameTimer(), who = identifier }

    return {
        ok = true, lobbies = listView(), recent = recent, mine = mineOf(identifier), kinds = D.KIND_LIST,
        cut = P.duelCut(), least = P.MIN_BET, most = P.maxBet(), house = D.HOUSE_MS, expire = D.EXPIRE_MS,
        jackpot = D.JACKPOT_MS, seats = { flip = 2, dice = 2, jackpot = D.KINDS.jackpot.seats }, lease = 15000,
        fair = { sep = D.SEP, nonce = 1, house = D.HOUSE },
    }
end)

P.on("duels_close", "duel_look", function(source)
    watchers[source] = nil

    return { ok = true }
end)

P.on("duel_create", "duel", function(source, args)
    local identifier = functions.Identifier(source)

    if not identifier then return P.no("phone_err_refused") end

    local kind = type(args.kind) == "string" and D.KINDS[args.kind] and args.kind

    if not kind then return P.no("phone_err_choice") end

    local def = D.KINDS[kind]
    local side

    if kind == "flip" then
        side = P.oneOf(args.side, Q.FLIP_SIDES)

        if not side then return P.no("phone_err_choice") end
    end

    local stake = P.stake(args.stake)

    if not stake then return P.no("phone_err_stake") end
    if #order >= MOST_LOBBIES then return P.no("phone_err_duel_busy") end
    if openFor(identifier) >= MOST_OPEN then return P.no("phone_err_duel_many") end

    local _, allowed, reason = pcall(functions.CanPlay, source, "phone_" .. def.game)

    if allowed == false then return P.no(reason or "phone_err_closed") end
    if not P.gap(source, "duel_create", CREATE_GAP_MS) then return P.no("phone_err_slow") end

    making[identifier] = (making[identifier] or 0) + 1

    profile(source, identifier)

    local seed = F.seed()
    local client = S.of(identifier).client
    local id = "d" .. casino.rng.roundId()
    local round = id .. "-1"
    local took = W.take(identifier, stake)

    if took then W.hold(round, identifier, def.game, stake) end

    making[identifier] = making[identifier] - 1

    if making[identifier] <= 0 then making[identifier] = nil end

    if not took then return P.no("phone_err_funds") end

    local now = GetGameTimer()
    local duel = {
        id = id, kind = kind, state = "open", stake = stake, side = side, seed = seed, commit = F.commit(seed),
        cut = P.duelCut(), created = os.time(), at = now, expires = now + D.EXPIRE_MS, houseAt = now + D.HOUSE_MS,
        seats = {}, joining = {}, pending = 0, nextSeat = 1,
    }

    duel.seats[1] = {
        source = source, identifier = identifier, name = A.publicName(identifier), stake = stake, side = side,
        client = client, round = round,
    }

    lobbies[id] = duel
    order[#order + 1] = id

    SetTimeout(D.EXPIRE_MS, function() expire(duel) end)
    changed()

    return { ok = true, duel = D.view(duel), balance = W.read(identifier) }
end)

local function lobbyOf(args)
    return type(args.id) == "string" and lobbies[args.id] or nil
end

P.on("duel_join", "duel", function(source, args)
    local identifier = functions.Identifier(source)

    if not identifier then return P.no("phone_err_refused") end

    local duel = lobbyOf(args)

    if not duel or (duel.state ~= "open" and duel.state ~= "timer") then return P.no("phone_err_duel_gone") end

    local def = D.KINDS[duel.kind]

    if inDuel(duel, identifier) then return P.no("phone_err_duel_own") end
    if #duel.seats + duel.pending >= def.seats then return P.no("phone_err_duel_full") end
    if openFor(identifier) >= MOST_OPEN then return P.no("phone_err_duel_many") end

    local stake = duel.stake

    if duel.kind == "jackpot" then
        stake = P.stake(args.stake)

        if not stake then return P.no("phone_err_stake") end
    end

    local _, allowed, reason = pcall(functions.CanPlay, source, "phone_" .. def.game)

    if allowed == false then return P.no(reason or "phone_err_closed") end

    duel.pending = duel.pending + 1
    duel.joining[identifier] = true
    duel.nextSeat = duel.nextSeat + 1

    local round = duel.id .. "-" .. duel.nextSeat

    profile(source, identifier)

    local client = S.of(identifier).client
    local took = W.take(identifier, stake)

    if took then W.hold(round, identifier, def.game, stake) end

    duel.pending = duel.pending - 1
    duel.joining[identifier] = nil

    if not took then return P.no("phone_err_funds") end

    local seat = {
        source = source, identifier = identifier, name = A.publicName(identifier), stake = stake,
        side = duel.side and other(duel.side), client = client, round = round,
    }

    duel.seats[#duel.seats + 1] = seat

    if def.seats == 2 then
        local shown = resolve(duel, source)

        return { ok = true, duel = shown, seat = #duel.seats, paid = seat.paid or 0, refunded = shown.state == "void" or nil, balance = W.read(identifier) }
    end

    if duel.state == "open" then count(duel) end

    local shown = D.view(duel)

    for _, sat in ipairs(duel.seats) do tell(sat, "duel_update", { duel = shown, joined = seat.name or false }, source) end

    changed()

    return { ok = true, duel = shown, balance = W.read(identifier) }
end)

local function own(source, args)
    local identifier = functions.Identifier(source)

    if not identifier then return nil, P.no("phone_err_refused") end

    local duel = lobbyOf(args)

    if not duel then return nil, P.no("phone_err_duel_gone") end
    if duel.seats[1].identifier ~= identifier then return nil, P.no("phone_err_duel_not_yours") end
    if duel.state ~= "open" or #duel.seats > 1 or duel.pending > 0 then return nil, P.no("phone_err_duel_taken") end

    return duel, nil, identifier
end

P.on("duel_cancel", "duel", function(source, args)
    local duel, refused, identifier = own(source, args)

    if not duel then return refused end

    local shown = close(duel, "cancelled", source)

    return { ok = true, duel = shown, refunded = true, balance = W.read(identifier) }
end)

P.on("duel_house", "duel", function(source, args)
    local duel, refused, identifier = own(source, args)

    if not duel then return refused end

    local wait = duel.houseAt - GetGameTimer()

    if wait > 0 then
        refused = P.no("phone_err_house_wait")
        refused.wait = wait

        return refused
    end

    local first = duel.seats[1]

    duel.seats[2] = { house = true, name = nil, stake = first.stake, side = duel.side and other(duel.side), client = D.HOUSE }

    if D.KINDS[duel.kind].seats == 2 then
        local shown = resolve(duel, source)

        return { ok = true, duel = shown, seat = 1, paid = first.paid or 0, refunded = shown.state == "void" or nil, balance = W.read(identifier) }
    end

    count(duel)
    changed()

    return { ok = true, duel = D.view(duel), balance = W.read(identifier) }
end)

P.on("duel_verify", "fair", function(_, args)
    local result = D.replay(args.kind, args.seed, args.clients, args.stakes, args.side)

    if not result then return P.no("phone_err_verify") end

    result.ok = true

    return result
end)

function D.rename(identifier, name)
    local moved = false

    for _, duel in pairs(lobbies) do
        for _, seat in ipairs(duel.seats) do
            if seat.identifier == identifier then
                seat.name = name
                moved = true
            end
        end
    end

    if moved then changed() end
end

function D.dropped(source)
    watchers[source] = nil

    local gone = {}

    for _, duel in pairs(lobbies) do
        local first = duel.seats[1]

        if first.source == source and duel.state == "open" and #duel.seats == 1 and duel.pending == 0 then gone[#gone + 1] = duel end

        for _, seat in ipairs(duel.seats) do
            if seat.source == source then seat.source = nil end
        end
    end

    for _, duel in ipairs(gone) do shut(duel, "cancelled") end
    for _, duel in ipairs(gone) do refund(duel) end
end

function D.stopped()
    for duel in pairs(settling) do
        for _, seat in ipairs(duel.seats) do
            if not seat.house and seat.step ~= "done" then W.markNow(seat.round, seat.paid, seat.step ~= "logged") end
        end
    end
end

function D.lobby(id)
    return lobbies[id]
end

function D.count()
    return #order
end

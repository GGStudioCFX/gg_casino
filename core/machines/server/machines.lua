casino = casino or {}

local MS = casino.machines
local P = casino.places
local F = casino.fair
local E = casino.slotEngine
local MM = casino.machineMoney

local AWAIT_MS = 8000
local AHEAD_MS = 1000
local NEAR = 90.0
local PAID_MS = 2500
local CHASE_STEP = 450
local QUEUE_MS = 1500
local GOLD = { 255, 196, 70 }

local sessions = {}
local shown = {}
local levels = {}
local live = {}
local stale = {}
local setUp = {}
local handpays = {}
local asked = {}
local bagged = {}
local watching = {}
local trickled = {}
local W = MS.WATCH

local function autoOf(kind)
    local def = E and E.games[kind] or {}
    local cabinet = def.cabinet and MS.CABINETS[def.cabinet]

    return MM.autoOn() and not def.noAuto and not (cabinet and (cabinet.lever == true or cabinet.noAuto == true))
end

local function tell(source, key, status, ...)
    functions.Notify(source, key, status or "error", ...)
end

-- Every player's position, read at most once per CROWD_MS: a busy floor sends many machine messages a second and each
-- one used to read every player's ped again. Callers only read the list.
local CROWD_MS = 250
local crowdAt, crowdList = 0, nil

local function crowdNow()
    local now = GetGameTimer()

    if crowdList and now - crowdAt < CROWD_MS then return crowdList end

    local out = {}

    for _, player in ipairs(GetPlayers()) do
        local id = tonumber(player)

        out[#out + 1] = { id = id, at = functions.PedCoords(id) }
    end

    crowdAt, crowdList = now, out

    return out
end

local function anyNear(crowd, place)
    for _, player in ipairs(crowd) do
        if functions.Distance(player.at, place) <= NEAR then return true end
    end

    return false
end

local function nearIn(crowd, place)
    local out = {}

    for _, player in ipairs(crowd) do
        if functions.Distance(player.at, place) <= NEAR then out[#out + 1] = player.id end
    end

    return out
end

local function near(place)
    return nearIn(crowdNow(), place)
end

local function toNear(place, event, ...)
    for _, id in ipairs(near(place)) do TriggerClientEvent(event, id, ...) end
end

local WATCHED = { credits = true, notice = true, menu = true, help = true, press = true, auto = true, turbo = true }
local AT_ONCE = { bill = true, ticket = true, card = true, cashout = true }

local function playerAt(placeId, seat)
    for source, session in pairs(sessions) do
        if session.id == placeId and session.seat == seat then return source end
    end

    return nil
end

local function toWatchers(placeId, seat, message, player)
    for id in pairs(watching[placeId] or {}) do
        if id ~= player then TriggerClientEvent("gg_casino:machines:page", id, placeId, seat, message) end
    end
end

local function trickle(placeId, seat, message, player)
    local key = placeId .. ":" .. seat
    local t = trickled[key] or { at = -math.huge }
    local now = GetGameTimer()

    trickled[key] = t

    if AT_ONCE[message.from] or (t.held == nil and now - t.at >= W.trickle) then
        t.at, t.held = now, nil

        return toWatchers(placeId, seat, message, player)
    end

    local waiting = t.held ~= nil

    t.held = message

    if waiting then return end

    SetTimeout(math.max(0, W.trickle - (now - t.at)), function()
        local held = t.held

        t.held = nil

        if not held or trickled[key] ~= t or playerAt(placeId, seat) ~= player then return end

        t.at = GetGameTimer()
        toWatchers(placeId, seat, held, player)
    end)
end

function MS.page(placeId, seat, message)
    local place = P.get(placeId)

    if not place then return end

    seat = seat or 1

    local player = WATCHED[message.t] and playerAt(place.id, seat)

    if not player then
        if message.t == "credits" then trickled[place.id .. ":" .. seat] = nil end

        return toNear(place, "gg_casino:machines:page", place.id, seat, message)
    end

    TriggerClientEvent("gg_casino:machines:page", player, place.id, seat, message)

    if message.t == "credits" then return trickle(place.id, seat, message, player) end

    toWatchers(place.id, seat, message, player)
end

local function notice(placeId, seat, key, ...)
    MS.page(placeId, seat, { t = "notice", key = key, text = lang:get(key, ...) })
end

local function sayTo(run, key, status, ...)
    local where = casino.seats.of(run.source)

    if where and where.id == run.place.id and where.seat == run.seat then return notice(run.place.id, run.seat, key, ...) end
    if functions.Online(run.source) then tell(run.source, key, status, ...) end
end

function MS.betsOf(game, denom, cap, lower, owned)
    local def = E and E.games[game]
    local tuned = cfg.games and cfg.games[game]
    local least = tuned and tuned.minBet
    local out = {}

    if owned and least then
        local cat = casino.games and casino.games.get and casino.games.get(game)
        local floor = cat and cat.limits and tonumber(cat.limits.min)

        if floor and least <= floor then least = 1 end
    end

    local levels = {}

    for _, entry in ipairs(def and E.levels(def) or {}) do
        if entry.level >= 1 or owned or (tuned and entry.bet >= least) then levels[#levels + 1] = entry end
    end

    for _, entry in ipairs(levels) do
        if not tuned or (entry.bet >= least and entry.bet <= tuned.maxBet) then out[#out + 1] = { level = entry.level, bet = entry.bet } end
    end

    cap = tonumber(cap)

    local units = math.max(1, math.floor(tonumber(def and def.UNITS) or 1))

    if cap and out[1] then
        local under = {}

        for _, entry in ipairs(out) do
            if entry.bet * units <= cap then under[#under + 1] = entry end
        end

        if #under == 0 and tonumber(lower) then
            local most = tuned and tonumber(tuned.maxBet) or math.huge
            local smallest = nil

            for _, entry in ipairs(levels) do
                local level, bet = entry.level, entry.bet

                if bet <= most then
                    if bet * units <= cap and bet <= lower and (not under[1] or bet > under[1].bet) then
                        under[1] = { level = level, bet = bet }
                    end

                    if not smallest or bet < smallest.bet then smallest = { level = level, bet = bet } end
                end
            end

            if not under[1] and smallest and smallest.bet < out[1].bet then under[1] = smallest end
        end

        out = #under > 0 and under or { out[1] }
    end

    denom = math.floor(tonumber(denom) or 1)

    if denom > 1 then
        local stepped = {}

        for _, entry in ipairs(out) do
            if entry.bet % denom == 0 then stepped[#stepped + 1] = entry end
        end

        if #stepped > 0 then return stepped end
    end

    return out
end

local function capOf(place)
    local O = casino.owners

    if O and O.betCapOf then return O.betCapOf(place) end

    return O and O.capOf and O.capOf(place) or nil
end

function MS.ownedOf(place)
    local O = casino.owners

    if O and O.houseOf and O.houseOf(place) then return true end

    local BZ = casino.business

    return BZ ~= nil and BZ.runs ~= nil and BZ.runs(place) == true
end

function MS.betsAt(place, denom)
    local CO = casino.owners and casino.owners.cashout

    return MS.betsOf(place.kind, denom, capOf(place), CO and CO.capOf and CO.capOf(place) or nil, MS.ownedOf(place))
end

function MS.mostAt(place)
    local tuned = cfg.games and cfg.games[place.kind]
    local most = tuned and tonumber(tuned.maxBet) or math.huge
    local cap = tonumber(capOf(place))

    return cap and math.min(most, cap) or most
end

local function betAt(place, level, denom)
    for _, entry in ipairs(MS.betsAt(place, denom)) do
        if entry.level == level then return entry.bet end
    end

    return nil
end

local function saveKey(game, placeId, level)
    return ("%s:%d:%d"):format(game, placeId, level)
end

local function keepKey(game, placeId)
    return ("%s:%d"):format(game, placeId)
end

local function bankOf(place)
    local bank = place.data and tonumber(place.data.bank)

    return bank and math.floor(bank) or nil
end

local venueStores = {}

local function venueOf(place)
    local house = casino.owners and casino.owners.houseOf and casino.owners.houseOf(place)

    if house then return "p" .. house end

    local BZ = casino.business
    local c = BZ and BZ.of and BZ.of(place)

    return c and c.id and ("w" .. c.id) or nil
end

function MS.metersAt(place)
    local M = casino.meters
    local venue = venueOf(place)

    if not venue then return M end

    local store = venueStores[venue]

    if store then return store end

    local tag = venue .. "|"

    store = {
        venue  = venue,
        define = function(key, def) return M.define(tag .. key, def) end,
        get    = function(key) return M.get(tag .. key) end,
        feed   = function(key, bet) return M.feed(tag .. key, bet) end,
        hit    = function(key) return M.hit(tag .. key) end,
        add    = function(key, amount) return M.add(tag .. key, amount) end,
        flush  = M.flush,
        all    = function(prefix)
            local out = {}

            for key, value in pairs(M.all(tag .. (prefix or ""))) do out[key:sub(#tag + 1)] = value end

            return out
        end,
    }
    venueStores[venue] = store

    return store
end

local shadows = setmetatable({}, { __mode = "k" })

function MS.metersFor(store, paid)
    if paid then return store end

    local shadow = shadows[store]

    if not shadow then
        shadow = setmetatable({
            feed = function(key) return store.get(key), false end,
            hit  = function(key) return store.get(key) end,
            add  = function(key) return store.get(key) end,
        }, { __index = store })
        shadows[store] = shadow
    end

    return shadow
end

local function ctxOf(place, seat, level, identifier, session, draw)
    local game = place.kind
    local defs = E.games[game]
    local bet = (defs and defs.bets[level]) or 0
    local key = saveKey(game, place.id, level)
    local bank = bankOf(place)
    local offered = MS.betsAt(place, session and session.denom)
    local top = offered[#offered] and offered[#offered].level or nil

    local ctx = {
        next       = draw or function() return 0.0 end,
        bet        = bet,
        level      = level,
        machine    = place.id,
        bank       = bank,
        identifier = identifier,
        save       = identifier and casino.saves.get(identifier, key) or {},
        keep       = defs and defs.keep and identifier and casino.saves.get(identifier, keepKey(game, place.id)) or nil,
        session    = session and session.sitting or {},
        meters     = MS.metersAt(place),
        top        = top,
        seat       = seat,
        data       = type(place.data) == "table" and place.data or nil,
    }

    local ready = ("%s:%d:%s:%s"):format(game, place.id, tostring(bank), tostring(top))

    if not setUp[ready] and defs and defs.setup then
        setUp[ready] = true
        ctx.game = game
        defs.setup(ctx)
    end

    return ctx, key
end

local function stateOf(place, seat, level, identifier, session)
    if not E or not E.games[place.kind] then return {} end

    local ok, state = pcall(E.state, place.kind, (ctxOf(place, seat, level, identifier, session)))

    if not ok then
        gg.print.error(("Machine %d state: %s"):format(place.id, tostring(state)))

        return {}
    end

    return state or {}
end

local function meterOf(place, level, denom)
    return { level = level or 1, bets = MS.betsAt(place, denom), denom = denom }
end

local sentText = {}

local function sentOf(state, level, denom)
    return json.encode({ state, level or 1, denom or false })
end

local function show(place, seat, state, level, denom, crowd)
    shown[place.id] = shown[place.id] or {}
    shown[place.id][seat] = state
    levels[place.id] = levels[place.id] or {}
    levels[place.id][seat] = level or 1
    sentText[place.id .. ":" .. seat] = sentOf(state, level, denom)

    local meter = meterOf(place, level, denom)

    if crowd then
        for _, id in ipairs(nearIn(crowd, place)) do TriggerClientEvent("gg_casino:machines:state", id, place.id, seat, state, meter) end

        return
    end

    toNear(place, "gg_casino:machines:state", place.id, seat, state, meter)
end

local function floorOf(session)
    local out = {
        { t = "credits", value = MM.value(session.source) },
        { t = "turbo", on = session.turbo == true },
        { t = "auto", left = session.auto or 0 },
    }

    if session.menu then
        out[#out + 1] = { t = "menu", open = session.menu, page = session.help, choices = session.choices }

        if session.menu == "help" then out[#out + 1] = { t = "help", page = session.help } end
    end

    if session.handpay then out[#out + 1] = { t = "handpay", amount = session.handpay, phase = "wait" } end

    return out
end

local function page(session, message)
    MS.page(session.id, session.seat, message)
end

local function setMenu(session, menu)
    session.menu = menu or nil
    session.choices = menu and menu ~= "help" and MS.menuOf(menu, session.layout, MM.denoms()) or nil

    if menu == "help" then session.help = MS.HELP_FIRST end

    page(session, { t = "menu", open = menu or false, page = menu == "help" and session.help or nil, choices = session.choices })

    if menu == "help" then page(session, { t = "help", page = session.help }) end
end

local function closeMenu(session)
    if not session.menu then return end

    local was = session.menu

    session.menu, session.choices = nil, nil
    page(session, { t = "menu", open = false })

    if was == "help" then page(session, { t = "help", page = 0 }) end
end

local function setAuto(session, left)
    session.auto = math.max(0, math.floor(tonumber(left) or 0))
    page(session, { t = "auto", left = session.auto })
end

local function watchPass()
    local played = {}

    for _, session in pairs(sessions) do
        played[session.id] = played[session.id] or {}
        played[session.id][#played[session.id] + 1] = session
    end

    local crowd = next(played) and crowdNow() or {}

    for placeId, list in pairs(played) do
        local place = P.get(placeId)
        local before = watching[placeId] or {}
        local now = place and MS.watchersOf(crowd, place, before, function(id) return P.shownTo(place, id) end) or nil

        for id in pairs(now or {}) do
            if not before[id] then
                for _, session in ipairs(list) do
                    if session.source ~= id then
                        for _, message in ipairs(floorOf(session)) do
                            TriggerClientEvent("gg_casino:machines:page", id, placeId, session.seat, message)
                        end
                    end
                end
            end
        end

        watching[placeId] = now
    end

    for placeId in pairs(watching) do
        if not played[placeId] then watching[placeId] = nil end
    end
end

MS.watchPass = watchPass
CreateThread(function()
    while true do
        Wait(W.tick)

        if next(sessions) or next(watching) then
            local ok, err = pcall(watchPass)

            if not ok then gg.print.error(("Machine watchers: %s"):format(tostring(err))) end
        end
    end
end)

local finishHand

local function playing(session)
    local run = session and session.run

    if not run then return nil end

    return function() return not run.settled and run.session.run == run end
end

local function step(what, fn, ...)
    local ok, a, b = pcall(fn, ...)

    if not ok then
        gg.print.error(("Sitting down: %s failed: %s"):format(what, tostring(a)))

        return nil
    end

    return a, b
end

local hooks = {
    sat = function(source, where)
        local place = P.get(where.id)

        if not place then return end

        local identifier = functions.Identifier(source)
        local seed = F.seed()
        local look = MS.lookOf(place.kind, place.data, place.model)
        local denoms = MM.denoms()
        local denom = denoms[1] or 1
        local bets = MS.betsAt(place, denom)
        local level = bets[1] and bets[1].level or 1

        sessions[source] = {
            id = place.id, seat = where.seat, game = place.kind, seed = seed, commit = F.commit(seed), nonce = 0,
            identifier = identifier, sitting = {}, level = level, source = source,
            layout = look.vegas and "deck" or "strip", denom = denom, auto = 0, turbo = false,
        }

        local meter = MM.open(source, place, where.seat, identifier)

        if identifier then step("owed cash", MM.payOwed, source, identifier) end

        if not meter.house then step("the club card", MM.cardIn, source) end
        local sitting = sessions[source]

        if not meter.house then step("the player's slips", MM.slipsIn, source, place) end
        if sessions[source] ~= sitting then return end

        local state = step("the machine's state", stateOf, place, where.seat, level, identifier, sessions[source]) or {}

        TriggerClientEvent("gg_casino:machines:seated", source, place.id, where.seat, {
            commit = sessions[source].commit, bets = bets, level = level, state = state,
            credits = MM.value(source), layout = sessions[source].layout, denoms = denoms, denom = denom,
            handpay = MM.handpayAt(), auto = autoOf(place.kind),
        })

        step("the screen", show, place, where.seat, state, level, denom)

        for _, message in ipairs(step("the floor's meters", floorOf, sessions[source]) or {}) do page(sessions[source], message) end

        local counted = meter.house ~= nil or (casino.business ~= nil and casino.business.runs(place))
        local short = counted and step("the casino's float", casino.owners.short, place) == true

        if counted then page(sessions[source], casino.owners.oosPage(short, place)) end

        if short then
            notice(place.id, where.seat, "machine_house_short")
        else
            notice(place.id, where.seat, MM.value(source) > 0 and "machine_ready" or (meter.house and "machine_insert_bill" or "machine_no_credits"))
        end
    end,

    left = function(source, where)
        local session = sessions[source]

        sessions[source] = nil

        if session then finishHand(session, function(chips) MM.add(source, chips, "win") end) end

        MM.close(source, playing(session))

        local place = P.get(where.id)

        if place then
            show(place, where.seat, stateOf(place, where.seat, 1, nil, nil), 1)

            local counted = (place.data and place.data.house) or (casino.business ~= nil and casino.business.runs(place))
            local oos = counted and casino.owners.oosPage(casino.owners.short(place), place) or { t = "oos", on = false }

            for _, message in ipairs({ { t = "credits", value = 0 }, { t = "auto", left = 0 }, { t = "turbo", on = false }, { t = "menu", open = false }, oos }) do
                MS.page(place.id, where.seat, message)
            end
        end
    end,

    forfeit = function(source)
        return MS.forfeit(source)
    end,
}

for _, game in ipairs(MS.ORDER) do
    casino.seats.hooks[game] = hooks
end

function MS.bankMembers(bank)
    local out = {}

    if not bank then return out end

    for _, place in pairs(P.all()) do
        if MS.isMachine(place.kind) and bankOf(place) == bank then out[#out + 1] = place end
    end

    table.sort(out, function(a, b)
        local x, y = tonumber(a.data.bankIndex) or a.id, tonumber(b.data.bankIndex) or b.id

        if x ~= y then return x < y end

        return a.id < b.id
    end)

    return out
end

local function signsOf(bank)
    local out = {}

    for _, place in pairs(P.all()) do
        local sign = place.kind == "bank_pod"

        if sign and place.data and tonumber(place.data.bank) == bank then out[#out + 1] = place end
    end

    return out
end

local function bankLights(place, round, kind, colour, dur, amount)
    local bank = bankOf(place)

    if not bank then return end

    local members = MS.bankMembers(bank)
    local mine = 0

    for i, member in ipairs(members) do
        if member.id == place.id then mine = i end
    end

    for i, member in ipairs(members) do
        local seats = P.KINDS[member.kind].seats or 1

        if kind ~= "chase" then
            for seat = 1, seats do
                MS.page(member.id, seat, { t = "bank", effect = "strobe", from = 0, colour = GOLD, dur = dur })
            end
        elseif member.id ~= place.id then
            local away = math.abs(i - mine)
            local dir = i > mine and 1 or -1

            SetTimeout(away * CHASE_STEP, function()
                for seat = 1, seats do
                    MS.page(member.id, seat, { t = "bank", effect = "chase", from = 0, colour = colour, dur = 1500, dir = dir })
                end

                SetTimeout(1500, function()
                    for seat = 1, seats do
                        MS.page(member.id, seat, { t = "bank", effect = "dim", from = 0, dur = math.max(0, dur - 1500 - away * CHASE_STEP) })
                    end
                end)
            end)
        end
    end

    if kind ~= "chase" then
        for _, sign in ipairs(signsOf(bank)) do
            toNear(sign, "gg_casino:machines:bankHit", sign.id, {
                effect = "strobe", colour = GOLD, dur = dur, amount = amount, label = round.jackpot, game = round.game, machine = place.id,
            })
        end
    end
end

local function scheduleChase(place, round, shift)
    if not bankOf(place) or not (round.tier == "mega" or round.tier == "epic") then return end

    for _, event in ipairs(round.timeline) do
        if event.t == "big" then
            local colour = MS.GAMES[place.kind] and MS.GAMES[place.kind].colour

            SetTimeout(math.max(0, (tonumber(event.at) or 0) + shift), function()
                bankLights(place, round, "chase", colour, tonumber(event.dur) or 9000)
            end)

            return
        end
    end
end

function MS.placeBank(game, at, n, arrange, look, opts)
    opts = opts or {}

    local function dataOf(fields)
        local data = {}

        for key, value in pairs(type(opts.data) == "table" and opts.data or {}) do data[key] = value end
        for key, value in pairs(fields) do data[key] = value end

        return data
    end

    if not MS.isMachine(game) then return nil, "no such game" end

    local key, model, fields
    local want = type(look) == "table" and look or {}
    local def = MS.GAMES[game]
    local crest = want.family == "crest" and def.cabinet == "crest" and def.body

    look = MS.lookOf(game, want, crest or nil)
    key = look.family

    if look.vegas then
        model = MS.bodiesOf(look)[1]
        fields = { family = look.family, trim = look.trim, stool = look.stool, topper = look.topper }
    else
        model = crest or def.body
        fields = { family = look.family }
    end

    if not (MS.FAMILIES[key] or MS.FOOT[key]) then return nil, "no cabinet to bank" end

    local bank = 0

    for _, place in pairs(P.all()) do
        local id = place.data and tonumber(place.data.bank)

        if id and id > bank then bank = math.floor(id) end
    end

    bank = bank + 1

    local spots, sign = MS.bankLayout(n, arrange, key)
    local h = math.rad(tonumber(at.heading) or 0.0)
    local cos, sin = math.cos(h), math.sin(h)
    local placed = {}

    local function world(spot)
        return { x = at.x + spot.x * cos - spot.y * sin, y = at.y + spot.x * sin + spot.y * cos, z = at.z, heading = ((at.heading or 0.0) + spot.h) % 360.0 }
    end

    local kinds = type(opts.kinds) == "table" and opts.kinds or {}

    local function gameAt(index)
        local other = kinds[index]

        if type(other) ~= "string" or other == game or not MS.isMachine(other) then return game end
        if MS.lookOf(other, look).family ~= key then return game end

        return other
    end

    for i, spot in ipairs(spots) do
        local each = {}
        local kind = gameAt(spot.index or i)

        for name, value in pairs(fields) do each[name] = value end

        each.bank, each.bankIndex, each.bankSize, each.row, each.spacer = bank, spot.index, #spots, spot.row, spot.spacer
        each.pod = (sign and sign.pod) or nil

        local place = P.add(kind, world(spot), {
            model = model and P.fits(kind, model) and model or nil, owner = opts.owner, bucket = opts.bucket,
            data = dataOf(each),
        })

        if place then placed[#placed + 1] = place end
    end

    local shroud = sign and sign.pod and MS.podModel(key)

    if shroud then
        local place = P.add("bank_pod", world(sign), {
            model = shroud, owner = opts.owner, bucket = opts.bucket,
            data = dataOf({ bank = bank, game = game, family = key }),
        })

        if place then placed[#placed + 1] = place end
    end

    return bank, placed
end

local function bigWin(source, run)
    local cage = cfg.settings.cage or {}
    local worth = run.round.win * MM.valueAt(run.place.id)

    local LOG = casino.log

    if not LOG then return end

    if run.round.jackpot and E.BANK[run.round.jackpot] and run.round.win > 0 then
        LOG.money("casino.jackpot", source, {
            identifier = run.identifier, casino = LOG.casinoOf(run.place), game = run.round.game, jackpot = run.round.jackpot,
            stake = run.bet, payout = run.round.win, round = run.round.id,
        })
    end

    if run.round.win > 0 and (tonumber(cage.big_win) or 0) > 0 and worth >= tonumber(cage.big_win) then
        LOG.money("casino.bigwin", source, {
            identifier = run.identifier, casino = LOG.casinoOf(run.place),
            game = run.round.game, stake = run.bet, payout = run.round.win, round = run.round.id,
        })
    end
end

local function credit(source, identifier, place, seat, amount, from)
    local meter = MM.of(source)

    if meter and meter.place == place.id and meter.seat == seat and meter.identifier == identifier then
        return MM.add(source, amount, from or "win")
    end

    if MM.join(identifier, place.id, amount) then return true end

    return MM.payOut(source, identifier, amount, place.kind, place.id) ~= "none"
end

local function handPay(run)
    local round, place, session = run.round, run.place, run.session
    local amount = run.due or round.win

    handpays[run] = true

    if sessions[run.source] == session then
        session.handpay = amount
        setAuto(session, 0)
    end

    MS.page(place.id, run.seat, { t = "handpay", amount = amount, phase = "wait" })
    bankLights(place, round, "strobe", GOLD, MS.HANDPAY_MS, amount)

    Wait(MS.HANDPAY_MS)

    if not handpays[run] then return end

    handpays[run] = nil

    local how = MM.payOut(run.source, run.identifier, amount, place.kind, place.id)

    if how == "none" then sayTo(run, "machine_pay_failed", "error") end

    MS.page(place.id, run.seat, { t = "handpay", amount = amount, phase = "paid" })

    if sessions[run.source] ~= session and functions.Online(run.source) then tell(run.source, "machine_handpay_paid", "success", amount) end

    Wait(PAID_MS)

    if sessions[run.source] == session then session.handpay = nil end

    MS.page(place.id, run.seat, { t = "handpay", amount = amount, phase = false })
end

local function settle(run)
    local round, place = run.round, run.place

    if run.settled then return end

    run.settled = true

    local meterHit = round.jackpot and E.BANK[round.jackpot] or false

    local due = run.forfeit and 0 or round.win - (run.paid or 0)

    if run.forfeit then run.handpayDue = nil end

    run.due = due

    if due > 0 then
        if run.handpayDue or MS.isHandpay(due, meterHit, MM.handpayAt()) then
            run.handpay = true
        elseif not credit(run.source, run.identifier, place, run.seat, due, "win") then
            sayTo(run, "machine_pay_failed", "error")
        end
    end

    if run.identifier then
        local payout = run.forfeit and (run.paid or 0) or round.win

        functions.Settle(run.identifier, {
            round  = round.id,
            game   = round.game,
            place  = place.id,
            stake  = run.bet,
            payout = payout,
            detail = {
                level = round.level, tier = round.tier, jackpot = round.jackpot, seat = run.seat, commit = run.commit, nonce = run.nonce, handpay = run.handpay,
                balls = run.balls and #run.balls or nil, forfeit = run.forfeit or nil,
            },
        })

        if not run.forfeit then bigWin(run.source, run) end

        if not run.forfeit and place.data and place.data.house and casino.owners.noteWin and not casino.chips.free() then
            pcall(casino.owners.noteWin, run.source, place, run.bet, round.win)
        end

        if open and open.onSettle then
            pcall(open.onSettle, run.source, { game = round.game, place = place.id, round = round.id, stake = run.bet, payout = payout })
        end
    end

    if run.handpay then handPay(run) end
end

local function handOf(session)
    local def = session and E and E.games[session.game]

    return def and def.open and def.open(session.sitting) or nil
end

finishHand = function(session, pay)
    local def = E and E.games[session.game]

    if not (def and def.finish and handOf(session)) then return end

    local amount, name, cards, hand = def.finish(session.sitting)

    if amount > 0 then pay(amount) end

    if not session.identifier then return end

    local round = hand.round or casino.rng.roundId()

    functions.Settle(session.identifier, {
        round  = round,
        game   = session.game,
        place  = session.id,
        stake  = hand.stake or 0,
        payout = amount,
        detail = { level = hand.level, hand = name, cards = cards, seat = session.seat, commit = session.commit, nonce = hand.nonce, unattended = true },
    })

    if open and open.onSettle then
        pcall(open.onSettle, session.source, { game = session.game, place = session.id, round = round, stake = hand.stake or 0, payout = amount })
    end
end

local spinNext

local function stepBy(source, session, ms)
    local hand = handOf(session)

    SetTimeout(ms, function()
        while sessions[source] == session and session.run do Wait(50) end

        if sessions[source] == session and hand and handOf(session) == hand then MS.spin(source, session.id, session.level) end
    end)
end

local REACH_MS = 250
local reach = { at = 0, crowd = nil }

local function sendRound(run, value)
    local now = GetGameTimer()

    if not reach.crowd or now - reach.at >= REACH_MS then reach.crowd, reach.at = crowdNow(), now end

    local place, by, own = run.place, run.source, false

    for _, player in ipairs(reach.crowd) do
        if player.id == by or (functions.Distance(player.at, place) <= P.FAR and P.shownTo(place, player.id)) then
            TriggerClientEvent("gg_casino:machines:round", player.id, by, value)

            if player.id == by then own = true end
        end
    end

    if not own and functions.Online(by) then TriggerClientEvent("gg_casino:machines:round", by, by, value) end
end

local STUB_MS = 1000

local function releasedOf(run)
    if not run.add then return run.released end

    local now = GetGameTimer() - run.started - run.shift
    local list = {}

    for index, ball in ipairs(run.released) do
        local gone = ball.id == "ball" and (tonumber(ball.at) or 0) + (tonumber(ball.land) or 0) + STUB_MS <= now

        list[index] = gone and { id = "ball", n = ball.n, at = ball.at, land = ball.land } or ball
    end

    return list
end

local function wholeOf(run)
    return { id = run.place.id, seat = run.seat, rid = run.round.id, round = run.round, released = releasedOf(run) }
end

function MS.roundOf(source)
    local run = bagged[source]

    return run and wholeOf(run) or nil
end

local function toBag(run)
    local fresh = bagged[run.source] ~= run or run.sent == nil

    bagged[run.source] = run

    if fresh then
        run.sent = #run.released

        return sendRound(run, wholeOf(run))
    end

    local from = run.sent
    local add = {}

    for index = from + 1, #run.released do add[#add + 1] = run.released[index] end

    run.sent = #run.released

    if #add > 0 then sendRound(run, { id = run.place.id, seat = run.seat, rid = run.round.id, from = from, released = add }) end
end

local function offBag(run, skipped)
    if bagged[run.source] ~= run then return end

    bagged[run.source] = nil

    if run.forfeit then
        sendRound(run, { id = run.place.id, seat = run.seat, rid = run.round.id, void = true })
    elseif skipped then
        sendRound(run, { id = run.place.id, seat = run.seat, rid = run.round.id, skip = true })
    end

    sendRound(run, false)
end

local function landBalls(run)
    local now = GetGameTimer()
    local session, place = run.session, run.place
    local def = E.games[place.kind]
    local seated = sessions[run.source] == session

    for _, ball in ipairs(run.balls) do
        if not ball.done and now >= run.started + run.shift + ball.at + ball.land then
            ball.done = true

            if seated and def.landed then def.landed(session.sitting, ball) end

            if ball.amount > 0 and seated and not run.settled then
                if MS.isHandpay(ball.amount, false, MM.handpayAt()) then
                    run.handpayDue = true
                    setAuto(session, 0)
                else
                    run.paid = run.paid + ball.amount

                    if not credit(run.source, run.identifier, place, run.seat, ball.amount, "win") then sayTo(run, "machine_pay_failed", "error") end
                end
            end

            if seated and (session.auto or 0) > 0 and ball.amount >= def.add.stop * run.round.bet then setAuto(session, 0) end
        end
    end
end

local function playOut(run)
    local round, place = run.round, run.place
    local shift = 0

    local function waitFor(at)
        while GetGameTimer() < run.started + at + shift and not run.forfeit do Wait(50) end
    end

    for _, event in ipairs(round.timeline) do
        if run.forfeit then break end

        if event.t == "await" then
            waitFor(event.at)

            local held = GetGameTimer()

            run.awaiting = event

            if run.ahead and held - run.ahead <= AHEAD_MS then run.pressed = run.ahead end

            run.ahead = nil

            while not run.pressed and not run.forfeit and GetGameTimer() - held < AWAIT_MS do Wait(50) end

            local let = math.max(held, math.min(GetGameTimer(), tonumber(run.pressed) or GetGameTimer()))

            run.pressed, run.awaiting = false, nil
            shift = shift + (let - held)
            run.shift = shift
            run.released[#run.released + 1] = { id = event.id or "drop", n = event.n, at = event.at }

            toBag(run)
        end
    end

    local skipFrom = tonumber(round.skipFrom) or round.dur
    local skipped = false

    while GetGameTimer() < run.started + round.dur + shift do
        if run.forfeit then break end

        if run.skipped and GetGameTimer() >= run.started + skipFrom + shift then
            skipped = true

            break
        end

        if run.add then landBalls(run) end

        Wait(50)
    end

    if run.add and not run.forfeit then landBalls(run) end

    offBag(run, skipped)

    local seats = live[place.id]

    if seats and seats[run.seat] == run then seats[run.seat] = nil end

    stale[place.id] = true
    if run.session.run == run then run.session.run = nil end

    if not round.deal then
        local ok, err = pcall(settle, run)

        if not ok then gg.print.error(("Machine %d round %s did not settle: %s"):format(place.id, tostring(round.id), tostring(err))) end
    end

    local session = run.session

    if session.recap and not session.run and sessions[run.source] == session then MS.rebet(run.source, session) end

    if run.add or sessions[run.source] ~= session or (session.auto or 0) < 1 then return end

    local why = run.handpay and "feature" or MS.autoStop(round, round.bet, MM.value(run.source))

    if why then
        setAuto(session, 0)

        if why == "credits" then
            notice(place.id, session.seat, "machine_auto_short")
            TriggerClientEvent("gg_casino:machines:refused", run.source, place.id, "machine_auto_short")
        end

        return
    end

    Wait(MS.AUTO.gap)

    if sessions[run.source] == session and (session.auto or 0) > 0 and not session.run then
        spinNext(run.source, place.id, session)

        if not session.run then setAuto(session, 0) end
    end
end

function MS.forfeit(source)
    local session = sessions[source]
    local run = session and session.run

    if not run or run.settled or run.forfeit or run.round.deal then return false end

    run.forfeit = true
    setAuto(session, 0)

    return true
end

local function refuse(source, placeId, key, why)
    local where = casino.seats.of(source)

    if key and where and where.id == placeId then notice(placeId, where.seat, key) end

    TriggerClientEvent("gg_casino:machines:refused", source, placeId, key)
end

local function noCredits(source)
    local meter = MM.of(source)

    return meter and meter.house and "machine_insert_bill" or "machine_no_credits"
end

local function houseShort(source, session, cost)
    if not MM.short(source, cost) then return false end

    if (session.auto or 0) > 0 then setAuto(session, 0) end

    local B = casino.builder
    local closed = B and B.closedOf and B.closedOf(casino.places.get(session.id)) ~= nil

    page(session, casino.owners.oosPage(true, session.id))
    refuse(source, session.id, closed and "casino_closed" or "machine_house_short")

    return true
end

local TIER_RANK = { small = 1, nice = 2, big = 3, mega = 4, epic = 5, jackpot = 6 }

local function shutBy(source, place)
    if not functions.CanPlay then return nil end

    local ok, allowed, why = pcall(functions.CanPlay, source, place.kind)

    if ok and allowed == false then return type(why) == "string" and why ~= "" and why or "machine_closed" end

    return nil
end

local function addBall(run, auto)
    local session, round, place, source = run.session, run.round, run.place, run.source
    local def = E.games[place.kind]
    local now = GetGameTimer()

    if run.settled or run.handpayDue or session.handpay then
        if auto then setAuto(session, 0) end

        return refuse(source, place.id, "machine_locked")
    end

    if now - run.lastBall < def.add.gap or #run.balls >= def.add.most then return end

    local stake = round.bet
    local shut = shutBy(source, place)

    if shut then
        if auto then setAuto(session, 0) end

        return refuse(source, place.id, shut, "open.canPlay said no")
    end

    if houseShort(source, session, stake) then return end

    local fed, tried = MM.take(source, stake), false

    if not fed and not auto then
        fed, tried = MM.topUp(source, stake)
        fed = fed and MM.take(source, stake)
    end

    if not fed then
        if auto then setAuto(session, 0) end

        return refuse(source, place.id, auto and "machine_auto_short" or (not tried and noCredits(source) or nil))
    end

    if run.settled or run.forfeit or session.run ~= run then
        if stake > 0 then MM.add(source, stake) end
        if sessions[source] ~= session then return end

        return MS.spin(source, place.id, round.level, false, auto)
    end

    if auto then setAuto(session, session.auto - 1) end
    if session.menu then closeMenu(session) end

    local ctx = run.ctx

    ctx.turbo = session.turbo == true
    ctx.clock = now

    local ok, ball = pcall(def.ball, ctx, #run.balls + 1)

    if not ok or type(ball) ~= "table" then
        gg.print.error(("Machine %d (%s) could not drop a ball: %s"):format(place.id, place.kind, tostring(ball)))

        if stake > 0 then MM.add(source, stake) end

        setAuto(session, 0)

        return refuse(source, place.id, "machine_closed", "the game's code failed (above)")
    end

    local at = now - run.started - run.shift

    run.lastBall = now
    run.bet = run.bet + stake
    run.balls[#run.balls + 1] = { n = ball.n, at = at, land = ball.land, amount = ball.amount, mult = ball.mult, gold = ball.gold }

    E.pay(round, ball.amount, ball.split or "base")

    if ball.jackpot then E.jackpot(round, ball.jackpot) end

    if def.saves and run.identifier then casino.saves.set(run.identifier, saveKey(place.kind, place.id, round.level), ctx.save) end

    round.balls = #run.balls
    round.dur = math.max(round.dur, at + ball.land + def.tailOf(ball.tier))
    round.skipFrom = round.dur

    if (TIER_RANK[ball.tier] or 0) > (TIER_RANK[round.tier] or 0) then round.tier = ball.tier end

    local last = round.timeline[#round.timeline]

    if last and last.t == "end" then last.at = round.dur end

    ball.id, ball.at, ball.dur, ball.risk, ball.split = "ball", at, round.dur, nil, nil
    run.released[#run.released + 1] = ball

    toBag(run)
end

local startRound

function MS.spin(source, placeId, level, pull, auto)
    local place = P.get(placeId)

    if not place or not MS.isMachine(place.kind) then return refuse(source, placeId, "place_gone") end

    local session = sessions[source]
    local where = casino.seats.of(source)

    if not session or not where or where.id ~= place.id or session.id ~= place.id then
        return refuse(source, placeId, "slots_not_seated", not session and "no session: the sit-down hook did not finish" or "seated elsewhere")
    end

    if session.starting then return refuse(source, placeId, nil) end

    local maths = E and E.games[place.kind]

    if maths and maths.add then
        if not auto and (session.auto or 0) > 0 then return setAuto(session, 0) end
        if session.run then return addBall(session.run, auto) end
    end

    if session.run then
        local run = session.run
        local left = run.started + (run.shift or 0) + (tonumber(run.round.dur) or 0) - GetGameTimer()

        if auto then return end
        if session.queued or left > QUEUE_MS then return refuse(source, placeId, nil) end

        session.queued = true

        CreateThread(function()
            local stop = GetGameTimer() + math.max(0, left) + 500

            while session.run and GetGameTimer() < stop do Wait(25) end

            session.queued = nil

            if sessions[source] == session and not session.run then return MS.spin(source, placeId, level, pull) end

            refuse(source, placeId, nil)
        end)

        return
    end

    session.starting = true

    local ok, err = pcall(startRound, source, placeId, place, session, level, pull, auto)

    session.starting = nil

    if not ok then error(err, 0) end
end

startRound = function(source, placeId, place, session, level, pull, auto)
    if session.handpay then return refuse(source, placeId, "machine_locked") end
    if not E or not E.games[place.kind] then return refuse(source, placeId, "machine_closed", ("no game code for %s"):format(tostring(place.kind))) end

    local game = cfg.games and cfg.games[place.kind]
    local denom = session.denom

    local hand = handOf(session)

    if not hand and not (game and game.enabled) then
        return refuse(source, placeId, "machine_closed", game and game.ready == false and "game not ready" or "game switched off in /ggsettings")
    end

    if not hand then
        local shut = shutBy(source, place)

        if shut then
            if auto then setAuto(session, 0) end

            return refuse(source, placeId, shut, "open.canPlay said no")
        end
    end

    if casino.stepOff and casino.stepOff.isDown(source) then
        if auto then setAuto(session, 0) end

        CreateThread(function() casino.stepOff.down(source) end)
        return refuse(source, placeId, nil, "down on the server's read")
    end

    level = hand and hand.level or math.floor(tonumber(level) or session.level)

    local bet = hand and hand.bet or betAt(place, level, session.denom)

    if not bet then
        local bets = MS.betsAt(place, session.denom)
        local below = nil

        for _, entry in ipairs(bets) do
            if entry.level <= level then below = entry.level end
        end

        level = below or (betAt(place, session.level, session.denom) and session.level) or (bets[1] and bets[1].level)
        bet = level and betAt(place, level, session.denom)
    end

    if not bet then return refuse(source, placeId, "machine_closed", ("no bets at denomination %s"):format(tostring(session.denom))) end

    session.level = level

    local def = E.games[place.kind]
    local cost = (not hand and def.costOf) and math.floor(tonumber(def.costOf(session.sitting, bet)) or bet) or bet

    if cost > bet and cost > MS.mostAt(place) then
        if auto then setAuto(session, 0) end

        return refuse(source, placeId, "machine_over_max")
    end

    local stake = cost

    if hand then
        stake = hand.stake or 0
    elseif houseShort(source, session, cost) then
        return
    elseif not MM.take(source, cost) then
        local fed, tried = false, false

        if not auto then
            fed, tried = MM.topUp(source, cost)
            fed = fed and MM.take(source, cost)
        end

        if not fed then
            if auto then setAuto(session, 0) end

            return refuse(source, placeId, auto and "machine_auto_short" or (not tried and noCredits(source) or nil))
        end
    end

    local costNow = (not hand and def.costOf) and math.floor(tonumber(def.costOf(session.sitting, bet)) or bet) or cost

    if costNow ~= cost or session.denom ~= denom then
        if stake > 0 and not hand then MM.add(source, stake) end
        if auto then setAuto(session, 0) end

        return refuse(source, placeId, "machine_locked", ("changed while its bet went in: cost %d now %d"):format(cost, costNow))
    end

    if not auto and (session.auto or 0) > 0 then setAuto(session, 0) end
    if auto then setAuto(session, session.auto - 1) end
    if session.menu then closeMenu(session) end

    if not hand then session.nonce = session.nonce + 1 end

    local client = session.identifier or tostring(source)
    local draw = F.stream(session.seed, client, session.nonce)
    local ctx, key = ctxOf(place, session.seat, level, session.identifier, session, draw)

    ctx.cents = F.stream(session.seed, client .. "#cents", session.nonce)
    local saveBefore = session.identifier and json.encode(ctx.save or {}) or nil

    ctx.turbo = session.turbo == true

    ctx.meters = MS.metersFor(ctx.meters, stake > 0 and not casino.chips.free())

    local ok, round = pcall(E.play, place.kind, ctx)

    if not ok or type(round) ~= "table" or type(round.timeline) ~= "table" then
        gg.print.error(("Machine %d (%s) could not play: %s"):format(place.id, place.kind, tostring(round)))

        if stake > 0 and not hand then MM.add(source, stake) end

        setAuto(session, 0)

        return refuse(source, placeId, "machine_closed", "the game's code failed (above)")
    end

    if session.identifier and json.encode(ctx.save or {}) ~= saveBefore then casino.saves.set(session.identifier, key, ctx.save) end

    round.id = round.id or casino.rng.roundId()
    round.game, round.machine, round.seat = place.kind, place.id, session.seat
    local roundBet = bet

    if def.costOf then roundBet = hand and math.floor(tonumber(round.bet) or bet) or cost end

    round.bet, round.level = roundBet, level
    round.win = math.max(0, math.floor(tonumber(round.win) or 0))
    round.dur = math.max(0, math.floor(tonumber(round.dur) or 0))
    round.by = source
    round.auto = auto == true

    local dealt = round.deal and def.open and def.open(session.sitting)

    if dealt then
        dealt.stake, dealt.round, dealt.nonce = stake, round.id, session.nonce
    end

    if session.turbo then MS.turbo(round) end

    local cabinet = MS.CABINETS[MS.GAMES[place.kind].cabinet]
    local hand = pull and session.pullHand or nil

    session.pullHand = nil

    if cabinet and cabinet.lever then
        local lead, down = hand and hand.bottom or MS.PULL_LEAD, hand and hand.down or MS.PULL_DOWN

        for _, event in ipairs(round.timeline) do event.at = (tonumber(event.at) or 0) + lead end

        round.dur = round.dur + lead
        if round.skipFrom then round.skipFrom = round.skipFrom + lead end
        round.pull = { lead = lead, down = down }
    end

    local started = GetGameTimer()

    local stepIn = round.stepIn

    round.stepIn = nil

    if stepIn then stepBy(source, session, stepIn) end

    local run = {
        round = round, place = place, seat = session.seat, session = session, source = source, identifier = session.identifier,
        bet = stake, commit = session.commit, nonce = session.nonce, started = started, shift = 0,
        released = {},
    }

    if def.add then
        run.add, run.ctx, run.balls, run.paid, run.lastBall = true, ctx, {}, 0, started

        for _, event in ipairs(round.timeline) do
            if event.t == "ball" then
                run.balls[1] = { n = 1, at = tonumber(event.at) or 0, land = tonumber(event.land) or 0, amount = tonumber(event.amount) or 0, mult = event.mult, gold = event.gold == true }
            end
        end
    end

    session.run = run
    live[place.id] = live[place.id] or {}
    live[place.id][session.seat] = run
    shown[place.id] = shown[place.id] or {}
    shown[place.id][session.seat] = round.state

    toBag(run)

    scheduleChase(place, round, 0)

    CreateThread(function() playOut(run) end)
end

spinNext = function(source, placeId, session)
    MS.spin(source, placeId, session.level, false, true)
end

local function autoDrop(source, session)
    if session.dropping then return end

    session.dropping = true

    CreateThread(function()
        local def = E.games[session.game]
        local every = def and def.add and def.add.every or 250

        while sessions[source] == session and (session.auto or 0) > 0 do
            MS.spin(source, session.id, session.level, false, true)

            if not session.run then setAuto(session, 0) end

            Wait(every)
        end

        session.dropping = nil
    end)
end

function MS.hold(source, placeId, n, quiet)
    local session = sessions[source]

    if not session or session.id ~= tonumber(placeId) or session.run or session.handpay or session.starting then return end

    local def = E and E.games[session.game]
    local place = P.get(session.id)

    if not (place and def and def.hold and def.hold(session.sitting, n)) then return end

    if not quiet then page(session, { t = "press", key = "bet" .. math.floor(tonumber(n) or 0) }) end

    if def.stepped then return MS.spin(source, session.id, session.level) end

    show(place, session.seat, stateOf(place, session.seat, session.level, session.identifier, session), session.level, session.denom)
end

function MS.touch(source, placeId, target)
    local session = sessions[source]

    if not session or session.id ~= tonumber(placeId) or type(target) ~= "string" or #target > 16 then return end
    if session.handpay then return notice(session.id, session.seat, "machine_locked") end

    if session.starting then return end

    local hold = tonumber(target:match("^hold([1-5])$"))

    if hold then return MS.hold(source, session.id, hold) end
    if session.run or (session.auto or 0) > 0 then return end

    local def = E and E.games[session.game]
    local place = P.get(session.id)

    if not (place and def and def.touch) then return end

    if def.stepped and handOf(session) then
        if def.touch(session.sitting, target) then MS.spin(source, session.id, session.level) end

        return
    end

    if handOf(session) then return notice(session.id, session.seat, "machine_hand_open") end
    if not def.touch(session.sitting, target) then return end

    if def.keep and session.identifier then casino.saves.set(session.identifier, keepKey(session.game, session.id), def.keep(session.sitting)) end

    show(place, session.seat, stateOf(place, session.seat, session.level, session.identifier, session), session.level, session.denom)
end

function MS.press(source, placeId)
    local session = sessions[source]
    local def = session and E and E.games[session.game]

    if session and session.id == tonumber(placeId) and (session.auto or 0) > 0 then
        setAuto(session, 0)

        if def and def.add then return end
    end

    local run = session and session.id == tonumber(placeId) and session.run

    if def and def.add and session.id == tonumber(placeId) then
        if run then return addBall(run) end

        return MS.spin(source, session.id, session.level)
    end

    if not run then return end

    if run.awaiting then
        run.pressed = GetGameTimer()
    elseif GetGameTimer() >= run.started + run.shift + (tonumber(run.round.skipFrom) or run.round.dur) then
        run.skipped = true
    else
        run.ahead = GetGameTimer()
    end
end

local function newBets(source, session, denom)
    local place = P.get(session.id)

    if not place then return end

    local def = E and E.games[place.kind]
    local was = def and def.bets and def.bets[session.level] or 0

    session.denom = denom

    local bets = MS.betsAt(place, denom)
    local level = session.level
    local fits = false

    for _, entry in ipairs(bets) do
        if entry.level == level then fits = true end
    end

    if not fits then
        level = bets[1] and bets[1].level or level

        for _, entry in ipairs(bets) do
            if entry.bet <= was then level = entry.level end
        end
    end

    session.level = level
    TriggerClientEvent("gg_casino:machines:bets", source, place.id, { bets = bets, level = level, denom = denom })
    show(place, session.seat, stateOf(place, session.seat, level, session.identifier, session), level, denom)
end

function MS.rebet(source, session)
    session.recap = nil

    newBets(source, session, session.denom)
end

function MS.capChanged(placeId)
    placeId = tonumber(placeId)

    for source, session in pairs(sessions) do
        if session.id == placeId then
            if session.run then
                session.recap = true
            else
                MS.rebet(source, session)
            end
        end
    end
end

function MS.deck(source, placeId, key, layout)
    local session = sessions[source]

    if not session or session.id ~= tonumber(placeId) or type(key) ~= "string" then return end
    if session.handpay then return notice(session.id, session.seat, "machine_locked") end

    if (layout == "deck" or layout == "strip") and layout ~= session.layout then
        session.layout = layout
        closeMenu(session)
    end

    local action, arg = MS.deckAction(session.layout, session, key)

    if action == "none" then return end

    if session.starting and action ~= "help_open" and action ~= "help_prev" and action ~= "help_next" and action ~= "help_close" and action ~= "menu_close" then
        return notice(session.id, session.seat, "machine_locked")
    end

    page(session, { t = "press", key = key })

    local hand = handOf(session)

    if hand and action == "bet" then return MS.hold(source, session.id, arg, true) end
    if hand and (action == "cashout" or action == "denom_open" or action == "auto_start") then
        return notice(session.id, session.seat, (E.games[session.game] or {}).stepped and "machine_step_open" or "machine_hand_open")
    end

    if action == "cashout" then
        if session.run then return notice(session.id, session.seat, "machine_locked") end

        setAuto(session, 0)

        if MM.cashOut(source) == "none" then notice(session.id, session.seat, "machine_no_credits") end
    elseif action == "help_open" then
        setMenu(session, "help")
    elseif action == "help_prev" or action == "help_next" then
        session.help = (session.help or MS.HELP_FIRST) + (action == "help_next" and 1 or -1)
        page(session, { t = "help", page = session.help })
    elseif action == "help_close" or action == "menu_close" then
        closeMenu(session)
    elseif action == "auto_start" then
        if not autoOf(session.game) then return end

        local def = E.games[session.game] or {}

        closeMenu(session)
        setAuto(session, MS.AUTO.spins)

        if def.add then
            autoDrop(source, session)
        elseif not session.run then
            spinNext(source, session.id, session)

            if not session.run then setAuto(session, 0) end
        end
    elseif action == "auto_stop" then
        setAuto(session, 0)
    elseif action == "turbo" then
        session.turbo = not session.turbo
        page(session, { t = "turbo", on = session.turbo })
    elseif action == "denom_open" then
        if session.run or (session.auto or 0) > 0 then return end

        setMenu(session, "denom")
    elseif action == "bet" then
        local entry = MS.betsAt(P.get(session.id), session.denom)[arg]

        if entry then TriggerClientEvent("gg_casino:machines:deckBet", source, session.id, entry.level) end
    elseif action == "choice" then
        local menu, value = session.menu, session.choices and session.choices[arg]

        closeMenu(session)

        if value == false or value == nil then return end

        if menu == "card" then
            MM.feed(source, "card", value)
        elseif menu == "denom" then
            newBets(source, session, value)
        end
    end
end

function MS.money(source, placeId, kind, layout, pick)
    local session = sessions[source]

    if not session or session.id ~= tonumber(placeId) then return end
    if session.handpay or session.starting then return notice(session.id, session.seat, "machine_locked") end
    if layout == "deck" or layout == "strip" then session.layout = layout end

    if kind == "card" then
        page(session, { t = "press", key = "card" })

        if MM.bankIn() then return MM.feed(source, "card", { step = tonumber(pick) }) end

        return MM.cardIn(source)
    end

    if kind == "bill" or kind == "ticket" then MM.feed(source, kind, tonumber(pick)) end
end

RegisterNetEvent("gg_casino:machines:spin", function(placeId, level, pull, bottom, down)
    local session = sessions[source]

    if session then
        session.pullHand = pull == true and {
            bottom = math.floor(math.max(400, math.min(2000, tonumber(bottom) or MS.PULL_LEAD))),
            down = math.floor(math.max(150, math.min(1000, tonumber(down) or MS.PULL_DOWN))),
        } or nil
    end

    MS.spin(source, tonumber(placeId), level, pull == true)
end)

RegisterNetEvent("gg_casino:machines:press", function(placeId)
    MS.press(source, placeId)
end)

RegisterNetEvent("gg_casino:machines:deck", function(placeId, key, layout)
    MS.deck(source, tonumber(placeId), key, layout)
end)

RegisterNetEvent("gg_casino:machines:money", function(placeId, kind, layout, pick)
    MS.money(source, tonumber(placeId), kind, layout, pick)
end)

RegisterNetEvent("gg_casino:machines:hold", function(placeId, n)
    MS.hold(source, tonumber(placeId), n)
end)

RegisterNetEvent("gg_casino:machines:touch", function(placeId, target)
    MS.touch(source, tonumber(placeId), target)
end)

RegisterNetEvent("gg_casino:machines:level", function(placeId, level)
    local source = source
    local session = sessions[source]
    local place = P.get(placeId)

    if not session or not place or session.id ~= place.id or session.run or session.starting or handOf(session) then return end

    level = math.floor(tonumber(level) or 0)

    if not betAt(place, level, session.denom) then return end

    session.level = level
    show(place, session.seat, stateOf(place, session.seat, level, session.identifier, session), level, session.denom)
end)

RegisterNetEvent("gg_casino:machines:near", function(placeId)
    local source = source
    local now = GetGameTimer()
    local place = P.get(tonumber(placeId))

    if not place or not MS.isMachine(place.kind) or not functions.Near(source, place, 4.0) then return end
    if asked[source] and now - asked[source] < 1000 then return end

    asked[source] = now

    local cash, slips, bank = MM.wallet(source, place)

    TriggerClientEvent("gg_casino:machines:wallet", source, place.id, cash, slips, bank)
end)

local floorEmpty = false

local function climb(place, crowd)
    local count = P.KINDS[place.kind].seats or 1
    local who = casino.seats.at(place.id)

    stale[place.id] = nil

    for seat = 1, count do
        if not (live[place.id] and live[place.id][seat]) then
            local sitter = who[seat] and sessions[who[seat].by]
            local state = sitter and stateOf(place, seat, sitter.level, sitter.identifier, sitter) or stateOf(place, seat, 1, nil, nil)
            local level, denom = sitter and sitter.level or 1, sitter and sitter.denom

            if sentText[place.id .. ":" .. seat] ~= sentOf(state, level, denom) then show(place, seat, state, level, denom, crowd) end
        end
    end
end

local WANT_BURST, WANT_RATE, WANT_REACH = 256, 64, 300.0
local wantLeft = {}

local function mayWant(source)
    local now = GetGameTimer()
    local b = wantLeft[source]

    if not b then
        b = { left = WANT_BURST, at = now }
        wantLeft[source] = b
    else
        b.left = math.min(WANT_BURST, b.left + (now - b.at) * WANT_RATE / 1000)
        b.at = now
    end

    if b.left < 1 then return false end

    b.left = b.left - 1

    return true
end

local function wantOf(source, placeId)
    local place = P.get(placeId)

    if not place or not MS.isMachine(place.kind) then return end
    if not P.shownTo(place, source) or functions.Distance(functions.PedCoords(source), place) > WANT_REACH then return end
    if not mayWant(source) then return end

    if (floorEmpty or stale[place.id]) and E and E.games[place.kind] then climb(place) end

    local seats = shown[place.id] or {}
    local count = P.KINDS[place.kind].seats or 1
    local denoms = {}

    for _, session in pairs(sessions) do
        if session.id == place.id then denoms[session.seat] = session.denom end
    end

    for seat = 1, count do
        local state = seats[seat] or stateOf(place, seat, 1, nil, nil)

        TriggerClientEvent("gg_casino:machines:state", source, place.id, seat, state, meterOf(place, levels[place.id] and levels[place.id][seat], denoms[seat]))
    end

    local joins = {}

    for seat, run in pairs(live[place.id] or {}) do
        if bagged[run.source] == run then
            joins[#joins + 1] = {
                seat = seat, by = run.source, rid = run.round.id, held = run.awaiting ~= nil,
                offset = run.awaiting and run.awaiting.at or (GetGameTimer() - run.started - run.shift),
                value = wholeOf(run),
            }
        end
    end

    TriggerClientEvent("gg_casino:machines:join", source, place.id, joins)

    for _, session in pairs(sessions) do
        if session.id == place.id then
            local theirs = source == session.source or (watching[place.id] ~= nil and watching[place.id][source] == true)

            for _, message in ipairs(floorOf(session)) do
                if theirs or not WATCHED[message.t] then TriggerClientEvent("gg_casino:machines:page", source, place.id, session.seat, message) end
            end
        end
    end

    local counted = (place.data and place.data.house) or (casino.business ~= nil and casino.business.runs(place))

    if counted and casino.owners.short(place) then
        for seat = 1, count do
            TriggerClientEvent("gg_casino:machines:page", source, place.id, seat, casino.owners.oosPage(true, place))
        end
    end
end

RegisterNetEvent("gg_casino:machines:wantMany", function(list)
    local source = source

    if type(list) ~= "table" or not mayWant(source) then return end

    for i = 1, math.min(#list, 64) do wantOf(source, list[i]) end
end)

AddEventHandler("playerDropped", function()
    asked[source] = nil
    wantLeft[source] = nil
    bagged[source] = nil
end)

CreateThread(function()
    for _, player in ipairs(GetPlayers()) do
        local id = tonumber(player)
        local ok, stale = pcall(function() return Player(id).state[MS.ROUND_BAG] end)
        if ok and stale ~= nil then pcall(function() Player(id).state:set(MS.ROUND_BAG, nil, true) end) end
    end
end)

local CLIMB_EVERY = 15000
local climbed = {}

CreateThread(function()
    while true do
        Wait(3000)

        if E and P.ready() then
            local crowd = crowdNow()

            floorEmpty = #crowd == 0

            if not floorEmpty then
                local changes = casino.meters and casino.meters.changes and casino.meters.changes() or -1
                local now = GetGameTimer()

                for id, place in pairs(P.all()) do
                    if MS.isMachine(place.kind) and E.games[place.kind] then
                        if anyNear(crowd, place) then
                            local last = climbed[id]

                            if stale[id] or changes < 0 or not last or last.changes ~= changes or now - last.at >= CLIMB_EVERY then
                                climb(place, crowd)
                                climbed[id] = { changes = changes, at = now }
                            end
                        else
                            stale[id] = true
                            climbed[id] = nil
                        end
                    end
                end
            end
        end
    end
end)

CreateThread(function()
    for _, game in ipairs(MS.ORDER) do
        if not (E and E.games[game]) then gg.print.warn(("Machine game %s has no maths here; its machines stay closed."):format(game)) end
    end
end)

MS.PRUNE_DAYS = 3

function MS.meterGone(key, kinds, banks)
    local rest = key:gsub("^[pw]%d+|", "")
    local game, second, third = rest:match("^([^:]+):([^:]+):?([^:]*)")

    if game == "nil" then return true end
    if not (game and E and E.games[game]) then return false end
    if second == "solo" then return kinds[tonumber(third)] ~= game end
    if second == "bank" then return not banks[tonumber(third)] end

    local id = tonumber(second)

    return id ~= nil and kinds[id] ~= game
end

function MS.pruneMeters()
    local kinds, banks = {}, {}

    for id, place in pairs(P.all()) do
        kinds[id] = place.kind

        local bank = bankOf(place)

        if bank then banks[bank] = true end
    end

    return casino.meters.prune(function(key) return not MS.meterGone(key, kinds, banks) end, MS.PRUNE_DAYS)
end

CreateThread(function()
    while not (P.ready and P.ready()) do Wait(1000) end

    Wait(60000)

    local ok, gone = pcall(MS.pruneMeters)

    if not ok then
        gg.print.error(("Old machine pools not cleared: %s"):format(tostring(gone)))
    elseif gone > 0 then
        gg.print.log(("Cleared %d pools of machines no longer on the floor."):format(gone))
    end
end)

local function lookOf(place)
    local data = place.data or {}
    local look = MS.lookOf(place.kind, data, place.model)

    return {
        family = look.family, trim = look.trim, stool = look.stool, topper = look.topper, vegas = look.vegas,
        bank = bankOf(place), bankIndex = tonumber(data.bankIndex), bankSize = tonumber(data.bankSize),
        spacer = data.spacer == true, row = tonumber(data.row), pod = data.pod == true or nil,
    }
end

for _, game in ipairs(MS.ORDER) do
    P.hooks[game] = P.hooks[game] or {}

    local before = P.hooks[game].removed

    P.hooks[game].public = lookOf

    P.hooks[game].removed = function(place)
        local runs = live[place.id]

        shown[place.id], levels[place.id], live[place.id] = nil, nil, nil

        for source, session in pairs(sessions) do
            if session.id == place.id then
                sessions[source] = nil
                finishHand(session, function(chips) MM.add(source, chips, "win") end)
                MM.close(source, playing(session))
            end
        end

        if runs then
            CreateThread(function()
                for _, run in pairs(runs) do settle(run) end
            end)
        end

        if before then before(place) end
    end
end

AddEventHandler("onResourceStop", function(resource)
    if resource ~= GetCurrentResourceName() then return end

    for _, seats in pairs(live) do
        for _, run in pairs(seats) do
            local due = (run.round.win or 0) - (run.paid or 0)

            if not run.settled and not run.forfeit and due > 0 then
                run.settled = true
                MM.payNow(run.source, run.identifier, due, run.place.kind, run.place.id)
            end
        end
    end

    for run in pairs(handpays) do
        MM.payNow(run.source, run.identifier, run.due or run.round.win, run.place.kind, run.place.id)
    end

    handpays = {}

    for source, session in pairs(sessions) do
        finishHand(session, function(credits) MM.payNow(source, session.identifier, credits, session.game, session.id) end)
    end

    for _, run in pairs(bagged) do pcall(sendRound, run, false) end

    bagged = {}
end)

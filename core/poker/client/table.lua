casino = casino or {}

casino.poker = casino.poker or {}
casino.cardDealer = casino.cardDealer or {}
casino.cardProps = casino.cardProps or {}

local PK = casino.poker
local B = PK.board
local Dealer = casino.cardDealer
local Props = casino.cardProps
local Spots = casino.cardSpots
local C = casino.cards
local P = casino.places
local T = casino.tables
local Pile = casino.pile
local TS = casino.tableSound

local KIND = "holdem"
local WANT_MS = 2000
local FRESH = 1000
local SLIDE_MS = 450
local FLIP_MS = 400

local PITCH_FROM = 0.22
local PITCH_RATE = 1.6
local PITCH_FIRST = 60
local PITCH_GAP = 130
local PITCH_SLIDE = 380

local CHIP_BET = 350
local CHIP_POT = 500
local CHIP_WIN = 700
local PEND_MS = 2500
local MUCK_MS = 420
local BURN_LEAD = 200
local GATHER_AFTER = 2000
local GATHER_MS = 450
local GATHER_GAP = 25
local BUTTON_MS = 600

local Bets = casino.cardBets

local live = {}

PK.live = live

for kind in pairs(PK.KINDS) do
    casino.layout[kind] = casino.layout[kind] or casino.layout.three_card_poker

    T.ownPiles[kind] = true
end

PK.CARD_KEY = "poker8"

local Deck = casino.seatDeck

if Deck and Deck.SPOTS then
    for kind in pairs(PK.KINDS) do Deck.SPOTS[kind] = PK.board.SCREEN end

    if PK.POKER8 and PK.POKER8.screen then
        local spots = {}

        for seat, at in ipairs(PK.POKER8.screen) do
            spots[seat] = { at[1], at[2], h = PK.POKER8.seat_spots[seat].heading, z = PK.POKER8.felt, s = at.s }
        end

        Deck.SPOTS[PK.CARD_KEY] = spots
    end
end

function PK.onFelt(ps, x, y)
    if ps.felt then return GetOffsetFromEntityInWorldCoords(ps.state.table, x, y, ps.felt.felt) end

    return T.onFelt(ps.state, x, y)
end

function PK.fits(ps, at)
    if not ps.felt then return T.fits(ps.state, at) end

    local own = GetOffsetFromEntityGivenWorldCoords(ps.state.table, at.x, at.y, at.z)

    return B.chipFits(ps.felt, own.x, own.y)
end

function PK.cardAt(ps)
    if not ps.felt then return ps.state end

    return { table = ps.state.table, place = { kind = PK.CARD_KEY }, from = ps.state }
end

local function bankOf(ps, seat)
    if not ps.felt then return T.bank(ps.state, seat) end

    local spots = {}

    for index, spot in ipairs(B.seatSpots(ps.felt, seat).bank) do spots[index] = PK.onFelt(ps, spot[1], spot[2]) end

    return spots
end

local function homeOf(ps, seat)
    local bank = bankOf(ps, seat)

    return bank and bank[1] or nil
end

local function facingOf(ps, seat)
    local _, _, facing = T.seat(ps.state, seat)

    return facing or ps.place.h
end

local function betAt(ps, seat)
    local layout = casino.layout[ps.game] or casino.layout[KIND]
    local spots = ps.felt and B.seatSpots(ps.felt, seat) or layout.seats[seat]
    local spot = spots and spots.bets[1]

    return spot and PK.onFelt(ps, spot[1], spot[2]) or nil
end

local function potAt(ps)
    local pot = B.potOf(ps.felt)

    return PK.onFelt(ps, pot.x, pot.y)
end

local function pileAt(ps, key, spots, facing, amount)
    local have = ps.piles[key]

    if ps.flying[key] then return end
    if have and have.amount == amount then return end
    if have then Pile.clear(have.pile) end

    ps.piles[key] = nil

    if amount > 0 and #spots > 0 and not ps.state.gone then ps.piles[key] = { amount = amount, pile = Pile.build(spots, facing, amount) } end
end

function PK.pileOf(placeId, seat)
    local ps = live[placeId]
    local have = ps and (ps.piles["stack" .. seat] or ps.piles["pocket" .. seat])

    return have and have.pile or nil, have and ps.piles["pocket" .. seat] == have
end

local function chipsOnFelt(ps)
    local board = ps.board
    local who = casino.seats.who(ps.id)

    for seat = 1, PK.seatsOf(ps.place) do
        local s = board.seats[seat]
        local stack = s and s.stack or 0
        local bank = bankOf(ps, seat)
        local facing = facingOf(ps, seat)
        local bet = betAt(ps, seat)

        local holding = ps.me == seat and (ps.holding or 0) + (ps.pending and ps.pending.amount or 0) or 0

        pileAt(ps, "stack" .. seat, bank, facing, math.max(0, stack - holding))

        local pocket = ps.me == seat and stack == 0 and who[seat] and who[seat].chips or 0

        pileAt(ps, "pocket" .. seat, bank, facing, math.max(0, pocket - (stack == 0 and holding or 0)))
        pileAt(ps, "bet" .. seat, bet and { bet } or {}, facing, board.bets[seat] or 0)
    end

    pileAt(ps, "pot", { potAt(ps) }, ps.place.h, board.pot or 0)
end

PK.chipsOnFelt = chipsOnFelt

local function clearChips(ps)
    for _, have in pairs(ps.piles) do Pile.clear(have.pile) end
    for pile in pairs(ps.flights) do Pile.clear(pile) end

    if ps.pending then Pile.clear(ps.pending.pile) end
    if ps.reach then ps.reach.done = true end

    ps.piles, ps.flights, ps.flying, ps.pending, ps.reach, ps.waitOn = {}, {}, {}, nil, nil, nil
end

local function landing(ps, keys, by)
    for _, key in ipairs(keys) do
        local n = (ps.flying[key] or 0) + by

        ps.flying[key] = n > 0 and n or nil
    end
end

local function fly(ps, pile, to, ms, keys, heard)
    if not pile or not pile.towers or #pile.towers == 0 then return end

    keys = keys or {}
    ps.flights[pile] = true
    landing(ps, keys, 1)

    local size = heard and TS.size(pile)

    Bets.glide(pile, to, ms, function()
        ps.flights[pile] = nil
        landing(ps, keys, -1)

        if ps.alive then
            chipsOnFelt(ps)

            if heard then heard(to, size) end
        end

        Pile.after(pile.towers)
    end)
end

local function flyNew(ps, from, to, facing, amount, ms, keys, heard)
    if not from or not to or (amount or 0) <= 0 or ps.state.gone then return nil end

    local pile = Pile.build({ from }, facing, amount)

    fly(ps, pile, to, ms, keys, heard)

    return pile
end

function PK.pend(ps, pile, amount)
    if ps.pending then Pile.clear(ps.pending.pile) end

    local pending = { pile = pile, amount = amount or 0 }

    ps.pending = pending
    chipsOnFelt(ps)

    CreateThread(function()
        Wait(PEND_MS)

        if ps.pending == pending then
            ps.pending = nil
            Pile.clear(pile)

            if ps.alive then chipsOnFelt(ps) end
        end
    end)
end

local function unpend(ps)
    local pending = ps.pending

    if not pending then return end

    ps.pending = nil
    Pile.clear(pending.pile)
end

function PK.reach(ps)
    local seat = ps.me

    if not seat then return nil end
    if ps.reach then ps.reach.release() end

    local keys = { "stack" .. seat, "bet" .. seat }
    local reach = { keys = keys }

    ps.reach = reach
    landing(ps, keys, 1)

    function reach.release()
        if reach.done then return end

        reach.landsAt = GetGameTimer() + (reach.fly and CHIP_BET or 0)
        reach.done = true
        landing(ps, keys, -1)

        if ps.reach == reach then ps.reach = nil end
        if not ps.alive then return end
        if reach.fly then reach.fly() end

        chipsOnFelt(ps)
    end

    function reach.go(ms)
        CreateThread(function()
            Wait(math.max(0, (ms or 0) - CHIP_BET))
            reach.release()
        end)
    end

    CreateThread(function()
        Wait(PEND_MS)
        reach.release()
    end)

    return reach
end

local CHIPS = {}

local function intoBet(ps, act, ctx)
    local seat = act.seat
    local mine = seat == ps.me and ps.pending or nil
    local add = act.dead and (act.amount or 0) or (ps.board.bets[seat] or 0) - (ctx.bets[seat] or 0)
    local to = act.dead and potAt(ps) or betAt(ps, seat)
    local keys = { act.dead and "pot" or "bet" .. seat }

    if mine then
        ps.pending = nil

        if add > 0 and to then return fly(ps, mine.pile, to, CHIP_BET, keys) end

        return Pile.clear(mine.pile)
    end

    local reach = seat == ps.me and not act.dead and ps.reach or nil

    if reach and not reach.done then
        local from, facing = homeOf(ps, seat), facingOf(ps, seat)

        if add > 0 and to then reach.fly = function() flyNew(ps, from, to, facing, add, CHIP_BET, keys, TS.chips) end end

        ps.waitOn = reach

        return
    end

    if add > 0 then flyNew(ps, homeOf(ps, seat), to, facingOf(ps, seat), add, CHIP_BET, keys, TS.chips) end
end

CHIPS.post = intoBet
CHIPS.action = intoBet

function CHIPS.collect(ps, act, ctx)
    local pot = potAt(ps)
    local back = act.back
    local swept = 0

    for seat in pairs(ctx.bets) do
        local key = "bet" .. seat
        local have = ps.piles[key]

        if have then
            ps.piles[key] = nil

            local home = back and back.seat == seat and (back.amount or 0) > 0 and homeOf(ps, seat) or nil
            local spot = have.pile.towers[1] and have.pile.towers[1].base

            if home and back.amount >= have.amount then
                fly(ps, have.pile, home, CHIP_POT, { "stack" .. seat })
            else
                swept = swept + TS.size(have.pile).count
                fly(ps, have.pile, pot, CHIP_POT, { "pot" })

                if home then flyNew(ps, spot, home, facingOf(ps, seat), back.amount, CHIP_POT, { "stack" .. seat }) end
            end
        end
    end

    if swept > 0 and pot then TS.drag(pot, swept) end
end

function CHIPS.win(ps, act)
    local from = potAt(ps)
    local pushed = 0

    for _, w in ipairs(act.seats or {}) do
        local pile = flyNew(ps, from, homeOf(ps, w.seat), facingOf(ps, w.seat), w.amount, CHIP_WIN, { "stack" .. w.seat })

        if pile then pushed = pushed + TS.size(pile).count end
    end

    if pushed > 0 then TS.push(from, pushed) end

    local tray = ps.felt and ps.felt.tray

    if tray and (act.rake or 0) > 0 then flyNew(ps, from, PK.onFelt(ps, tray[1], tray[2]), ps.place.h, act.rake, CHIP_WIN, {}) end
end

local function deckEntry(ps)
    local deck = B.deckOf(ps.felt)

    return { x = deck.x, y = deck.y, yaw = 0.0, up = false, layer = 0, z = Spots.cardZ(false, 0) }
end

local function deckAt(ps)
    local deck = B.deckOf(ps.felt)

    return P.toWorld(ps.place, deck.x, deck.y, Spots.FELT)
end

local function dealerTurned(ps, dict, clip, phase, turn, rate)
    local d = ps.dealer

    if (not turn or math.abs(turn) < 1.0) and not rate then return Dealer.play(ps, dict, clip, phase) end
    if not d or not DoesEntityExist(d.ped) then return end

    turn = turn or 0.0
    rate = rate or 1.0

    local stand = ps.felt.dealer
    local r = math.rad(turn)
    local c, s = math.cos(r), math.sin(r)
    local at = P.toWorld(ps.place, stand[1] - (stand[1] * c - stand[2] * s), stand[2] - (stand[1] * s + stand[2] * c), 0.0)
    local from = math.max(0.0, math.min(0.99, phase or 0.0))
    local name = d.female and dict ~= Dealer.POKER_DICT and "female_" .. clip or clip
    local scene = CreateSynchronizedScene(at.x, at.y, at.z, 0.0, 0.0, ps.place.h + turn, 2)

    SetSynchronizedSceneHoldLastFrame(scene, true)
    TaskSynchronizedScene(d.ped, scene, dict, name, 2.0, -2.0, 13, 16, 1000.0, 0)
    SetSynchronizedScenePhase(scene, from)
    SetSynchronizedSceneRate(scene, rate)
    PlayFacialAnim(d.ped, name .. "_facial", dict)

    d.busyUntil = GetGameTimer() + math.floor(GetAnimDuration(dict, name) * 1000.0 * (1.0 - from) / rate)
    d.idling = false
end

local function into(clip, late)
    local len = C.POKER_CLIPS[clip]

    if not len then return nil end

    local phase = late / (len * 1000.0)

    return phase < 0.9 and phase or nil
end

local PLAY = {}

function PLAY.shuffle(ps, act, ctx)
    local phase = into("deck_shuffle", ctx.late)

    if not phase then return end

    local cards = {}

    for i = 1, 3 do cards[i] = { key = "shuffle:" .. i, letter = i, trim = 0.0, model = C.BACK, at = deckAt(ps) } end

    Dealer.play(ps, Dealer.POKER_DICT, "deck_shuffle", phase)
    Props.pokerClip(ps, Dealer.POKER_DICT, "deck_shuffle", cards, ctx.at)
end

local DEAL_FROM = 0.3
local DEAL_GAP = 200

local function dealSliding(ps, act, ctx, clip, phase, turn)
    local len = C.POKER_CLIPS[clip] * 1000.0
    local first = ctx.at + math.floor(len * DEAL_FROM)

    dealerTurned(ps, Dealer.POKER_DICT, clip, phase, turn)

    for i = 1, ps.board.holes or 2 do
        local key = B.holeKey(act.seat, i)

        if ps.board.cards[key] then
            local started = first + (i - 1) * DEAL_GAP

            ps.busy[key] = true

            CreateThread(function()
                while ps.alive and GetGameTimer() < started do Wait(0) end

                if ps.alive then Props.slide(ps, key, deckEntry(ps), started, SLIDE_MS, "DLC_VW_CARD_SLIDE_FROM_DECK") end

                ps.busy[key] = nil
            end)
        end
    end

    while ps.alive and GetGameTimer() - ctx.at < len do Wait(0) end
end

local function dealPitched(ps, act, ctx, clip, turn)
    local pitch = ps.felt.pitch_ms

    if ctx.late >= pitch then return end

    local len = C.POKER_CLIPS[clip] * 1000.0

    dealerTurned(ps, Dealer.POKER_DICT, clip, PITCH_FROM + ctx.late * PITCH_RATE / len, turn, PITCH_RATE)

    for i = 1, ps.board.holes or 2 do
        local key = B.holeKey(act.seat, i)

        if ps.board.cards[key] then
            local started = ctx.at + PITCH_FIRST + (i - 1) * PITCH_GAP

            ps.busy[key] = true

            CreateThread(function()
                while ps.alive and GetGameTimer() < started do Wait(0) end

                if ps.alive then Props.slide(ps, key, deckEntry(ps), started, PITCH_SLIDE, "DLC_VW_CARD_SLIDE_FROM_DECK") end

                ps.busy[key] = nil
            end)
        end
    end

    while ps.alive and GetGameTimer() - ctx.at < pitch - 80 do Wait(0) end
end

function PLAY.deal(ps, act, ctx)
    local who, turn = B.dealerAim(ps.felt, act.seat, "cards")
    local clip = "deck_deal_p" .. who

    if ps.felt and ps.felt.pitch_ms then return dealPitched(ps, act, ctx, clip, turn) end

    local phase = into(clip, ctx.late)

    if not phase then return end

    if ps.felt then return dealSliding(ps, act, ctx, clip, phase, turn) end

    local n = ps.board.holes or 2
    local cards, after = {}, {}

    for i = 1, n do
        local key = B.holeKey(act.seat, i)
        local entry = ps.board.cards[key]

        if entry and i <= 3 then
            local at = B.holeSpot(act.seat, i, n)

            cards[#cards + 1] = { key = key, letter = i, trim = at.trim or 0.0, model = Props.modelOf(entry), at = deckAt(ps) }
        elseif entry then
            ps.busy[key] = true
            after[#after + 1] = key
        end
    end

    Dealer.play(ps, Dealer.POKER_DICT, clip, phase)
    Props.pokerClip(ps, Dealer.POKER_DICT, clip, cards, ctx.at)

    for _, key in ipairs(after) do
        CreateThread(function()
            if ps.alive then Props.slide(ps, key, deckEntry(ps), GetGameTimer(), SLIDE_MS, "DLC_VW_CARD_SLIDE_FROM_DECK") end

            ps.busy[key] = nil
        end)
    end
end

local function muckable(ps)
    return ps.felt and ps.felt.discard and ps.felt.muck_z and true or false
end

local function muckEntry(ps, card)
    local felt = ps.felt
    local n = (ps.mucked or 0) + 1
    local key = "m:" .. n

    ps.mucked = n
    ps.board.cards[key] = {
        key = key, card = card or "XX", up = false, layer = n,
        x = felt.discard[1] + ((n * 37) % 11 - 5) * 0.0012,
        y = felt.discard[2] + ((n * 53) % 11 - 5) * 0.0012,
        yaw = ((n * 71) % 17) - 8.0,
        z = Spots.cardZ(false, n) + (felt.muck_z - felt.felt),
    }

    return key
end

local function toMuck(ps, seat, ctx)
    if not muckable(ps) or ctx.late >= FRESH then return end

    for i = 1, ps.board.holes or 2 do
        local hole = B.holeKey(seat, i)
        local was = ctx.before[hole]

        if was and not ps.hold[hole] then
            local key = muckEntry(ps, was.card)

            ps.cardProps[key], ps.cardProps[hole] = ps.cardProps[hole], nil
            ps.busy[key] = true

            CreateThread(function()
                Wait((i - 1) * 70)

                if ps.alive then Props.slide(ps, key, was, GetGameTimer(), MUCK_MS, i == 1 and "DLC_VW_CARD_SLIDE_SHORT" or nil) end

                ps.busy[key] = nil
            end)
        end
    end
end

local function burn(ps)
    local key = muckEntry(ps, "XX")

    ps.busy[key] = true

    CreateThread(function()
        if ps.alive then Props.slide(ps, key, deckEntry(ps), GetGameTimer(), MUCK_MS, "DLC_VW_CARD_SLIDE_FROM_DECK") end

        ps.busy[key] = nil
    end)
end

local function gather(ps)
    local deck = deckAt(ps)
    local cards = {}

    for key in pairs(ps.board.cards) do
        local have = ps.cardProps[key]

        if have and DoesEntityExist(have.entity) and not ps.hold[key] and not ps.busy[key] then
            cards[#cards + 1] = { key = key, entity = have.entity, from = GetEntityCoords(have.entity) }
            ps.busy[key] = true
        end
    end

    if #cards == 0 then return end

    table.sort(cards, function(a, b) return a.key < b.key end)
    Dealer.play(ps, Dealer.POKER_DICT, "cards_collect_self", 0.0)

    local started = GetGameTimer()

    while ps.alive do
        local now, moving = GetGameTimer(), false

        for i, c in ipairs(cards) do
            local u = math.max(0.0, math.min(1.0, (now - started - (i - 1) * GATHER_GAP) / GATHER_MS))
            local e = u * u * (3.0 - 2.0 * u)
            local at = c.from + (deck + vector3(0.0, 0.0, 0.002 + i * 0.0004) - c.from) * e

            if DoesEntityExist(c.entity) then SetEntityCoordsNoOffset(c.entity, at.x, at.y, at.z, false, false, false) end
            if u < 1.0 then moving = true end
        end

        if not moving then break end

        Wait(0)
    end

    for _, c in ipairs(cards) do ps.busy[c.key] = nil end

    if ps.alive then TS.at("DLC_VW_CARD_RETRIEVE_PILE_DROP", deck) end

    if ps.alive and ps.board.over then
        for _, c in ipairs(cards) do ps.board.cards[c.key] = nil end

        Props.lay(ps)
    end
end

local function buttonSpot(ps, seat)
    local at = ps.felt.button[seat]
    local s = ps.felt.seat_spots[seat]

    return PK.onFelt(ps, at[1], at[2]), ps.place.h + (s and s.heading or 0.0)
end

local function buttonTo(ps, seat, ms)
    local felt = ps.felt

    if not felt or not felt.button or not seat or not felt.button[seat] then return end

    local at, h = buttonSpot(ps, seat)
    local b = ps.button

    if not (b and DoesEntityExist(b.entity)) then
        local model = felt.button_model

        if not model or not IsModelInCdimage(joaat(model)) then return end

        local entity = P.object(model, at, h)

        if not entity then return end
        if not ps.alive then return P.delete(entity) end

        SetEntityCollision(entity, false, false)
        ps.button = { entity = entity, seat = seat, at = at, h = h }

        return
    end

    if b.seat == seat then return end

    local from, h0 = b.at, b.h
    local spin = ((h - h0 + 180.0) % 360.0) - 180.0
    local started = GetGameTimer()

    b.seat, b.at, b.h, b.moving = seat, at, h, started

    if ms > 0 then TS.at("DLC_VW_DEALER_FINGER_SLIDE_TABLE", from) end

    CreateThread(function()
        while ps.alive and ps.button == b and b.moving == started do
            local u = ms > 0 and math.min(1.0, (GetGameTimer() - started) / ms) or 1.0
            local e = u * u * (3.0 - 2.0 * u)
            local p = from + (at - from) * e

            SetEntityCoordsNoOffset(b.entity, p.x, p.y, p.z, false, false, false)
            SetEntityHeading(b.entity, h0 + spin * e)

            if u >= 1.0 then break end

            Wait(0)
        end
    end)
end

local function dropButton(ps)
    if ps.button and ps.button.entity then P.delete(ps.button.entity) end

    ps.button = nil
end

function PLAY.hand(ps, act, ctx)
    ps.mucked = 0
    buttonTo(ps, ps.board.button, ctx.late < FRESH and BUTTON_MS or 0)
end

function PLAY.board(ps, act, ctx)
    if ctx.late >= FRESH then return end

    Dealer.play(ps, Dealer.POKER_DICT, "deck_deal_self", 0.0)

    local row = act.row or 1
    local from = #(act.board or {}) - #act.cards
    local lead = 0

    if muckable(ps) then
        burn(ps)
        lead = BURN_LEAD
    end

    for i = 1, #act.cards do
        local key = B.boardKey(from + i, row)

        ps.busy[key] = true

        CreateThread(function()
            Wait(lead + (i - 1) * 250)
            Props.slide(ps, key, deckEntry(ps), GetGameTimer(), SLIDE_MS, "DLC_VW_CARD_SLIDE_FROM_DECK")
            ps.busy[key] = nil
        end)
    end
end

function PLAY.action(ps, act, ctx)
    if ctx.late >= FRESH then return end
    if act.does == "fold" then toMuck(ps, act.seat, ctx) end

    local spot = betAt(ps, act.seat)

    if act.allin then
        TS.at("DLC_VW_CHIP_PLACE_MAX_BET", spot)
    elseif act.does == "check" then
        TS.at("DLC_VW_DEALER_FINGER_TAP_TABLE", spot)
    elseif act.does == "fold" and not muckable(ps) then
        TS.at("DLC_VW_CARD_SLIDE_SHORT", spot)
    end

    local who, turn = B.dealerAim(ps.felt, act.seat, "chair")

    dealerTurned(ps, Dealer.SHARED_DICT, "acknowledge_p" .. who, 0.0, turn)
end

function PLAY.muck(ps, act, ctx)
    toMuck(ps, act.seat, ctx)
end

function PLAY.done(ps, act, ctx)
    if not muckable(ps) or ctx.late >= GATHER_AFTER then return end

    local no = ps.board.no

    CreateThread(function()
        while ps.alive and GetGameTimer() < ctx.at + GATHER_AFTER do Wait(0) end

        if ps.alive and ps.board.no == no and ps.board.over then gather(ps) end
    end)
end

function PLAY.show(ps, act, ctx)
    if ctx.late >= FRESH then return end

    for i = 1, ps.board.holes or 2 do
        local key = B.holeKey(act.seat, i)
        local was = ctx.before[key]

        if was then
            ps.busy[key] = true
            CreateThread(function() Props.slide(ps, key, was, GetGameTimer(), FLIP_MS, i == 1 and "DLC_VW_CARD_PLACED_DOWN" or nil) ps.busy[key] = nil end)
        end
    end
end

function PLAY.win(ps, act, ctx)
    if ctx.late >= FRESH or not (act.seats and act.seats[1]) then return end

    local no = ps.board and ps.board.no

    if no and ps.saidWin == no then return end

    ps.saidWin = no
    Dealer.say(ps, "MINIGAME_DEALER_COMMENT_WIN")
end

local function want(ps)
    local now = GetGameTimer()

    if ps.wantedAt and now - ps.wantedAt < WANT_MS then return end

    ps.wantedAt = now
    TriggerServerEvent("gg_casino:poker:want", ps.id)
end

local function layOut(ps)
    Props.lay(ps)
    chipsOnFelt(ps)
end

local function copyCards(cards)
    local out = {}

    for key, entry in pairs(cards) do
        local copy = {}

        for k, v in pairs(entry) do copy[k] = v end

        out[key] = copy
    end

    return out
end

local function clock(ps, at)
    local turn = ps.board.turn

    if turn and turn.ms then
        turn.endsAt = at + turn.ms
        turn.total = math.max(1, turn.ms)
    elseif turn and turn.endsIn then
        turn.endsAt = at + turn.endsIn
        turn.total = math.max(1, turn.endsIn)
    end

    ps.turn = turn
end

local HANDLE = {}

function HANDLE.state(ps, item)
    ps.board = B.fromSnap(item.snap, ps.mine, ps.felt)
    if ps.reveal then B.reveal(ps.board, ps.reveal) end
    ps.n = #(item.snap.acts or {})
    B.stamp(ps.board, nil, item.at)

    if item.snap.mine then ps.mine = { seat = item.snap.mine.seat, cards = item.snap.mine.cards, no = item.snap.no } end
    ps.phase = item.snap.phase
    ps.last = item.snap.last
    clock(ps, item.at)
    layOut(ps)
    buttonTo(ps, ps.board.button, 0)
end

function HANDLE.act(ps, item)
    local act = item.act

    local n = act.n

    if act.what == "hand" then
        ps.n = 0
        Props.clear(ps)
    elseif n then
        if n <= ps.n then return end
        if n > ps.n + 1 then return want(ps) end
    end

    ps.n = n or ps.n

    local before = copyCards(ps.board.cards)
    local bets = {}

    for seat, amount in pairs(ps.board.bets) do bets[seat] = amount end

    B.apply(ps.board, act, ps.mine)
    if ps.reveal then B.reveal(ps.board, ps.reveal) end
    B.stamp(ps.board, act, item.at)

    if act.what == "turn" or act.what == "bank" then clock(ps, item.at) else ps.turn = ps.board.turn end
    if act.what == "turn" and ps.me and ps.turn and ps.turn.seat == ps.me and GetGameTimer() - item.at < FRESH then TS.front("DLC_VW_BET_PROMPT") end
    if act.what == "seed" then ps.last = { no = act.no, seed = act.seed, commit = act.commit } end

    local ctx = { at = item.at, late = GetGameTimer() - item.at, before = before, bets = bets }
    local chips, play = CHIPS[act.what], PLAY[act.what]

    if chips and ctx.late < FRESH then
        chips(ps, act, ctx)
    elseif act.seat and act.seat == ps.me and (act.what == "action" or act.what == "post") then
        unpend(ps)
    end

    if play then play(ps, act, ctx) end

    layOut(ps)
end

function HANDLE.mine(ps, item)
    ps.mine = item.mine
    B.mine(ps.board, item.mine)
    layOut(ps)
end

function HANDLE.reveal(ps, item)
    local data = item.reveal

    if not data then
        ps.reveal, ps.wantedAt = nil, nil
        want(ps)

        return
    end

    if not ps.reveal or ps.reveal.no ~= data.no then ps.reveal = { no = data.no, seats = {} } end

    for _, one in ipairs(data.list or {}) do ps.reveal.seats[one.seat] = one.cards end

    B.reveal(ps.board, ps.reveal)
    layOut(ps)
end

function HANDLE.refused(ps)
    ps.refusedAt = GetGameTimer()
    ps.answered = nil
    TS.front("DLC_VW_ERROR_MAX")

    if ps.reach then ps.reach.release() end

    if ps.pending then
        unpend(ps)
        chipsOnFelt(ps)
    end
end

local function run(ps)
    while ps.alive do
        local item = table.remove(ps.queue, 1)

        if not item then break end

        local ok, err = pcall(HANDLE[item.what], ps, item)

        if not ok then gg.print.error(("Poker table %d: %s"):format(ps.id, tostring(err))) end

        while ps.alive and ps.waitOn and (not ps.waitOn.done or GetGameTimer() < (ps.waitOn.landsAt or 0)) do Wait(0) end

        ps.waitOn = nil
    end

    ps.running = false
end

local function push(placeId, item)
    local ps = live[tonumber(placeId)]

    if not ps then return end

    item.at = GetGameTimer()
    ps.queue[#ps.queue + 1] = item

    if not ps.running then
        ps.running = true
        CreateThread(function() run(ps) end)
    end
end

RegisterNetEvent("gg_casino:poker:state", function(placeId, snap)
    if type(snap) == "table" then push(placeId, { what = "state", snap = snap }) end
end)

RegisterNetEvent("gg_casino:poker:act", function(placeId, act)
    if type(act) == "table" then push(placeId, { what = "act", act = act }) end
end)

RegisterNetEvent("gg_casino:poker:mine", function(placeId, mine)
    if type(mine) == "table" then push(placeId, { what = "mine", mine = mine }) end
end)

RegisterNetEvent("gg_casino:poker:refused", function(placeId)
    push(placeId, { what = "refused" })
end)

function casino.poker.reveal(placeId, data)
    if placeId then return push(placeId, { what = "reveal", reveal = data }) end

    for id in pairs(live) do push(id, { what = "reveal", reveal = false }) end
end

AddEventHandler("gg_casino:client:seats", function(placeId)
    local ps = live[tonumber(placeId)]

    if ps then chipsOnFelt(ps) end
end)

local function attach(state)
    local place = state.place
    local felt = B.feltOf(place)
    local ps = {
        id = place.id, state = state, place = place, kind = KIND, game = place.kind, alive = true, n = 0, felt = felt,
        board = B.new(felt), queue = {}, cardProps = {}, busy = {}, hold = {}, piles = {}, flying = {}, flights = {},
    }

    state.poker = ps
    live[place.id] = ps

    Props.preload()
    TS.bank()
    CreateThread(function() Dealer.idle(ps) end)
    TriggerServerEvent("gg_casino:poker:want", place.id)
end

local function detach(state)
    local ps = state.poker

    if not ps then return end

    ps.alive = false
    state.poker = nil

    if live[ps.id] == ps then live[ps.id] = nil end

    Props.clear(ps)
    clearChips(ps)
    dropButton(ps)

    if ps.dealer and DoesEntityExist(ps.dealer.ped) then DeletePed(ps.dealer.ped) end

    ps.dealer = nil
end

local handler = {}

function handler.spawn(place)
    local state = T.handler.spawn(place)

    if state then attach(state) end

    return state
end

function handler.changed(place, state, old)
    if state.poker then state.poker.place, state.poker.game = place, place.kind end

    T.handler.changed(place, state, old)
end

function handler.despawn(place, state)
    detach(state)
    T.handler.despawn(place, state)
end

for kind in pairs(PK.KINDS) do P.handlers[kind] = handler end

CreateThread(function()
    for id, place in pairs(P.each()) do
        local state = PK.isPoker(place.kind) and P.drawn(id)

        if state and state.table and not state.poker then attach(state) end
    end
end)

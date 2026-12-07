casino = casino or {}

casino.cardDealer = casino.cardDealer or {}
casino.cardProps = casino.cardProps or {}
casino.cardBets = casino.cardBets or {}
casino.cardSqueeze = casino.cardSqueeze or {}

local Dealer = casino.cardDealer
local Props = casino.cardProps
local Bets = casino.cardBets
local Squeeze = casino.cardSqueeze
local Spots = casino.cardSpots
local C = casino.cards
local P = casino.places
local Scene = casino.scene

local KINDS = { "blackjack", "baccarat" }

Dealer.KINDS = KINDS

local BJ_DICT = "anim_casino_b@amb@casino@games@blackjack@dealer"
local POKER_DICT = "anim_casino_b@amb@casino@games@threecardpoker@dealer"
local SHARED_DICT = "anim_casino_b@amb@casino@games@shared@dealer@"

local TS = casino.tableSound

local SPEECH = "SPEECH_PARAMS_FORCE_NORMAL_CLEAR"

local SQUEEZE_SLIDE = 600
local FLIP_SLIDE = 1200
local WANT_MS = 2000
local FRESH = 1000

local live = {}

local DEALERS = {
    male = {
        model = "S_M_Y_Casino_01",
        voices = { "S_M_Y_Casino_01_WHITE_01", "S_M_Y_Casino_01_WHITE_02", "S_M_Y_Casino_01_ASIAN_01", "S_M_Y_Casino_01_ASIAN_02" },
        look = {
            [0] = { 3, 0 }, [1] = { 1, 0 }, [2] = { 3, 0 }, [3] = { 1, 0 }, [4] = { 0, 0 }, [6] = { 1, 0 }, [7] = { 2, 0 },
            [8] = { 3, 0 }, [10] = { 1, 0 }, [11] = { 1, 0 },
        },
    },
    female = {
        model = "S_F_Y_Casino_01",
        voices = { "S_F_Y_Casino_01_ASIAN_01", "S_F_Y_Casino_01_ASIAN_02", "S_F_Y_Casino_01_LATINA_01", "S_F_Y_Casino_01_LATINA_02" },
        look = {
            [0] = { 1, 1 }, [1] = { 0, 0 }, [2] = { 1, 0 }, [3] = { 0, 3 }, [4] = { 0, 0 }, [6] = { 0, 0 }, [7] = { 0, 0 },
            [8] = { 0, 0 }, [10] = { 0, 0 }, [11] = { 0, 0 },
        },
    },
}

local function clipName(d, dict, clip)
    return d.female and dict ~= POKER_DICT and "female_" .. clip or clip
end

local function dealerPlay(cs, dict, clip, from, idle)
    local d = cs.dealer

    if not d or not DoesEntityExist(d.ped) then return end

    local name = clipName(d, dict, clip)
    local place = cs.place
    local phase = math.max(0.0, math.min(0.99, from or 0.0))
    local scene = CreateSynchronizedScene(place.x, place.y, place.z, 0.0, 0.0, place.h, 2)
    local rate = idle and 1.0 or C.clip(clip) and C.RATE or C.POKER_CLIPS[clip] and C.pokerRate(cs.kind) or 1.0

    SetSynchronizedSceneHoldLastFrame(scene, true)
    TaskSynchronizedScene(d.ped, scene, dict, name, 2.0, -2.0, 13, 16, 1000.0, 0)
    SetSynchronizedScenePhase(scene, phase)
    SetSynchronizedSceneRate(scene, rate)
    PlayFacialAnim(d.ped, name .. "_facial", dict)

    d.busyUntil = GetGameTimer() + math.floor(GetAnimDuration(dict, name) * 1000.0 * (1.0 - phase) / rate)
    d.idling = idle == true
end

function Dealer.say(cs, line)
    local d = cs and cs.dealer

    if d then TS.speak(d.ped, line, SPEECH) end
end

local function ownDealer(place)
    local own = type(place.dealer) == "table" and place.dealer or nil

    if not own or type(own.model) ~= "string" or own.model == "" then return nil end

    local female = own.female == true
    local base = DEALERS[female and "female" or "male"]
    local look = {}

    for component, v in pairs(type(own.look) == "table" and own.look or {}) do
        local c = tonumber(component)

        if c and type(v) == "table" then look[c] = { tonumber(v[1]) or 0, tonumber(v[2]) or 0 } end
    end

    return { model = own.model, female = female, look = look, own = true,
        voices = type(own.voice) == "string" and { own.voice } or base.voices }
end

local function spawnDealer(cs)
    local place = cs.place
    local poker = cs.kind == "three_card_poker" or cs.kind == "holdem"
    local def = ownDealer(place)
    local hash = def and P.load(def.model)

    if not hash then def = nil end

    local female = def and def.female or (not def and place.id % 2 == 0 and not poker)

    def = def or DEALERS[female and "female" or "male"]

    for _, dict in ipairs({ SHARED_DICT, poker and POKER_DICT or BJ_DICT }) do
        if not Scene.load(dict) then return end
    end

    local at = P.toWorld(place, 0.0, 0.76, 0.0)
    local ped = nil

    if def.own then
        ped = CreatePed(4, hash, at.x, at.y, at.z, place.h + 180.0, false, false)
        SetPedDefaultComponentVariation(ped)

        for component, look in pairs(def.look) do
            if IsPedComponentVariationValid(ped, component, look[1], look[2]) then
                SetPedComponentVariation(ped, component, look[1], look[2], 0)
            end
        end

        casino.staff.calm(ped)
    else
        ped = casino.staff.spawn(place, { female = female, at = at, heading = place.h + 180.0, stock = def })
    end

    if hash then SetModelAsNoLongerNeeded(hash) end

    if not ped then return end

    if not cs.alive then
        DeletePed(ped)

        return
    end

    SetAmbientVoiceName(ped, def.voices[place.id % #def.voices + 1])

    cs.dealer = { ped = ped, female = female, busyUntil = 0 }
end

local function idleOf(cs)
    local turn = cs.turn

    if C.variants.family(cs.kind) == "blackjack" and turn and turn.seat and turn.seat > 0 and GetGameTimer() < turn.endsAt then
        return "idle_single_p" .. C.player(turn.seat)
    end

    local k = math.random(0, 5)

    return k == 0 and "idle" or ("idle_var_%02d"):format(k)
end

local RESPAWN_MS = 5000

local function idle(cs)
    spawnDealer(cs)

    local retryAt = GetGameTimer() + RESPAWN_MS

    while cs.alive do
        local d = cs.dealer
        local now = GetGameTimer()

        if not d and now >= retryAt then
            retryAt = now + RESPAWN_MS
            spawnDealer(cs)
            d = cs.dealer
        end

        if d and now >= d.busyUntil then dealerPlay(cs, SHARED_DICT, idleOf(cs), 0.0, true) end

        Wait(250)
    end
end

Dealer.idle = idle
Dealer.play = dealerPlay
Dealer.POKER_DICT, Dealer.SHARED_DICT = POKER_DICT, SHARED_DICT

local function shown(cs, seat, hand)
    local cards = {}

    for slot = 1, 11 do
        local entry = cs.board.cards[Spots.cardKey(seat, seat ~= 0 and hand or nil, slot)]

        if not entry then break end
        if not entry.up then return nil end

        cards[#cards + 1] = entry.card
    end

    return cards
end

local function callTotal(cs, seat, hand)
    local cards = shown(cs, seat, hand or 1)

    if not cards or #cards < 2 then return end

    local total = C.blackjack.total(cards)
    local split = seat ~= 0 and cs.board.cards[Spots.cardKey(seat, 2, 1)] ~= nil

    if total > 21 then
        Dealer.say(cs, seat == 0 and "MINIGAME_DEALER_BUSTS" or "MINIGAME_BJACK_DEALER_PLAYER_BUST")
    elseif total == 21 and #cards == 2 and not split then
        Dealer.say(cs, "MINIGAME_BJACK_DEALER_BLACKJACK")
    else
        Dealer.say(cs, "MINIGAME_BJACK_DEALER_" .. total)
    end
end

local function won(cs, act)
    if not cs.me or tonumber(act.seat) ~= cs.me then return nil end

    if act.what == "side" then return (tonumber(act.back) or 0) > (tonumber(act.stake) or 0) and "side" or nil end
    if act.what == "envy" then return (tonumber(act.back) or 0) > 0 and "win" or nil end

    if act.what == "result" then
        local even = false

        for _, bet in pairs(act.hands or act.spots or {}) do
            local back, stake = tonumber(bet.back) or 0, tonumber(bet.stake) or 0

            if back > stake then return "win" end
            if back > 0 and back == stake then even = true end
        end

        return even and "push" or nil
    end

    return nil
end

local function into(cs, clip, late)
    local w = C.clip(clip, cs.dealer and cs.dealer.female)

    if not w then return nil end

    local phase = late / (w.len * 1000.0)

    return phase < w.out and phase or nil
end

local function pokerInto(clip, late)
    local len = C.pokerLen(clip, "three_card_poker")

    if not len then return nil end

    local phase = late / (len * 1000.0)

    return phase < 0.9 and phase or nil
end

local function whoOf(seat)
    return seat == 0 and "self" or "p" .. C.player(seat)
end

local function deck(cs)
    return P.toWorld(cs.place, 0.0, 0.0, Spots.FELT)
end

local function lostPiles(cs, seat)
    local piles = {}
    local spots = cs.board.chips[seat] or {}

    for key, have in pairs(cs.stacks or {}) do
        local entry = have.seat == seat and not have.won and spots[have.spot]

        if entry and entry.lost then
            piles[#piles + 1] = have.pile
            cs.stacks[key] = nil
            entry.waits = nil
        end
    end

    return piles
end

local function collect(cs, act, ctx)
    local phase = into(cs, act.clip, ctx.late)

    if not phase then return end

    local cards = {}

    for key, entry in pairs(ctx.before) do
        if entry.seat == act.seat then cards[key] = entry end
    end

    dealerPlay(cs, BJ_DICT, act.clip, phase)
    Props.collect(cs, cards, act.clip, ctx.at, lostPiles(cs, act.seat))
end

local function sweep(cs, act, ctx)
    if not act.seat or act.seat == 0 then return end

    local clip = "retrieve_cards_player_" .. C.player(act.seat)
    local phase = into(cs, clip, ctx.late)
    local piles = phase and lostPiles(cs, act.seat) or {}

    if #piles == 0 then return end

    dealerPlay(cs, BJ_DICT, clip, phase)
    Props.collect(cs, {}, clip, ctx.at, piles)
end

local function pay(cs, act, ctx)
    if not act.pay or not act.seat or act.seat == 0 or not cs.dealer then return nil end

    local phase = into(cs, act.pay, ctx.late)

    if not phase then return nil end

    dealerPlay(cs, BJ_DICT, act.pay, phase)
    cs.carry = { seat = act.seat, clip = act.pay, at = ctx.at }

    return C.clipMs(act.pay)
end

local function waiting(cs, seat)
    for _, entry in pairs(cs.board.chips[seat] or {}) do
        if entry.lost and entry.waits then return true end
    end

    return false
end

local function nod(cs, act, ctx)
    if ctx.late < FRESH and act.seat and act.seat > 0 then dealerPlay(cs, SHARED_DICT, "acknowledge_p" .. C.player(act.seat), 0.0) end
end

local PLAY = { blackjack = {}, three_card_poker = {}, baccarat = {} }

Dealer.PLAY = PLAY

function PLAY.blackjack.card(cs, act, ctx)
    local phase = into(cs, act.clip, ctx.late)

    if not phase then return end

    dealerPlay(cs, BJ_DICT, act.clip, phase)
    Props.deal(cs, Spots.cardKey(act.seat, act.seat ~= 0 and act.hand or nil, act.slot), act.clip, ctx.at)
    callTotal(cs, act.seat, act.hand)
end

function PLAY.blackjack.peek(cs, act, ctx)
    local phase = into(cs, act.clip, ctx.late)

    if not phase then return end

    dealerPlay(cs, BJ_DICT, act.clip, phase)
    Props.look(cs, "d:2", act.clip, ctx.at)
end

function PLAY.blackjack.reveal(cs, act, ctx)
    local phase = into(cs, act.clip, ctx.late)

    if not phase then return end

    dealerPlay(cs, BJ_DICT, act.clip, phase)
    Props.turnOver(cs, "d:" .. act.slot, ctx.before["d:" .. act.slot], act.clip, ctx.at)
    callTotal(cs, 0)
end

function PLAY.blackjack.split(cs, act, ctx)
    local phase = into(cs, act.clip, ctx.late)
    local w = C.clip(act.clip, cs.dealer and cs.dealer.female)

    if not phase or not w then return end

    local from = Spots.cardKey(act.seat, act.hand, 2)
    local to = Spots.cardKey(act.seat, act.into, 1)

    dealerPlay(cs, BJ_DICT, act.clip, phase)

    cs.cardProps[to], cs.cardProps[from] = cs.cardProps[from], nil
    cs.busy[to] = true

    local grab = ctx.at + math.floor(w.len * 1000.0 * w.grab[1])

    while cs.alive and GetGameTimer() < grab do Wait(0) end

    cs.busy[to] = nil
    Props.slide(cs, to, ctx.before[from], grab, w.len * 1000.0 * (w.place[2] - w.grab[1]), "DLC_VW_CARD_SLIDE_SHORT")
end

PLAY.blackjack.stand = nod
PLAY.blackjack.collect = collect
PLAY.blackjack.result = pay
PLAY.blackjack.side = pay
PLAY.blackjack.envy = pay

function PLAY.three_card_poker.shuffle(cs, act, ctx)
    local phase = pokerInto(act.clip, ctx.late)

    if not phase then return end

    local cards = {}

    for i = 1, 3 do cards[i] = { key = "shuffle:" .. i, letter = i, trim = 0.0, model = C.BACK, at = deck(cs) } end

    dealerPlay(cs, POKER_DICT, act.clip, phase)
    Props.pokerClip(cs, POKER_DICT, act.clip, cards, ctx.at)
end

local function pokerCards(cs, act, ctx, stage)
    local phase = pokerInto(act.clip, ctx.late)

    if not phase then return end

    local who = whoOf(act.seat)
    local cards = {}

    for i = 1, 3 do
        local key = Spots.cardKey(act.seat, nil, i)
        local entry, was = cs.board.cards[key], ctx.before[key]
        local lies = entry or was

        if lies and (stage == "deal" or was) then
            cards[#cards + 1] = {
                key = key,
                letter = Spots.letterOf(stage, who, i),
                trim = lies.trim or 0.0,
                model = Props.modelOf(lies),
                at = was and P.toWorld(cs.place, was.x, was.y, was.z) or deck(cs),
            }
        end
    end

    dealerPlay(cs, POKER_DICT, act.clip, phase)
    Props.pokerClip(cs, POKER_DICT, act.clip, cards, ctx.at)
end

function PLAY.three_card_poker.deal(cs, act, ctx) pokerCards(cs, act, ctx, "deal") end
function PLAY.three_card_poker.reveal(cs, act, ctx) pokerCards(cs, act, ctx, "reveal") end
function PLAY.three_card_poker.collect(cs, act, ctx) pokerCards(cs, act, ctx, "collect") end

PLAY.three_card_poker.play = nod
PLAY.three_card_poker.fold = nod

function PLAY.baccarat.card(cs, act, ctx)
    local phase = into(cs, act.clip, ctx.late)

    if not phase then return end

    dealerPlay(cs, BJ_DICT, act.clip, phase)
    Props.deal(cs, act.side .. ":" .. act.slot, act.clip, ctx.at)
end

function PLAY.baccarat.squeeze(cs, act, ctx)
    local key = act.side .. ":2"

    if ctx.late < SQUEEZE_SLIDE then Props.slide(cs, key, ctx.before[key], ctx.at, SQUEEZE_SLIDE, "DLC_VW_CARD_SLIDE_SHORT") end
end

function PLAY.baccarat.flip(cs, act, ctx)
    local key = act.side .. ":2"

    if act.clip then
        local phase = into(cs, act.clip, ctx.late)

        if not phase then return end

        dealerPlay(cs, BJ_DICT, act.clip, phase)
        Props.turnOver(cs, key, ctx.before[key], act.clip, ctx.at)
    elseif ctx.late < FLIP_SLIDE then
        Props.slide(cs, key, ctx.before[key], ctx.at, FLIP_SLIDE, "DLC_VW_CARD_SLIDE_SHORT")
    end
end

PLAY.baccarat.collect = collect

local function keyed(raw)
    local out = {}

    for key, value in pairs(type(raw) == "table" and raw or {}) do out[tonumber(key) or key] = value end

    return out
end

local function madeOf(raw)
    local out = {}

    for spot, list in pairs(type(raw) == "table" and raw or {}) do out[spot] = casino.chipKinds.parts(list) end

    return out
end

local function spotsOf(raw)
    local out = {}

    for spot, amount in pairs(type(raw) == "table" and raw or {}) do
        amount = tonumber(amount)

        if amount and amount > 0 then out[spot] = amount end
    end

    return out
end

local function turnOf(raw, endsAt, seat, hand)
    return {
        seats = keyed(raw.seats), can = keyed(raw.can), endsAt = endsAt, seat = tonumber(seat), hand = tonumber(hand),
        answered = keyed(raw.answered), stage = raw.stage,
        wave = raw.wave, switch = raw.switch, war = raw.war,
        insurance = raw.insurance,
    }
end

local function want(cs)
    local now = GetGameTimer()

    if cs.wantedAt and now - cs.wantedAt < WANT_MS then return end

    cs.wantedAt = now
    TriggerServerEvent("gg_casino:cards:want", cs.id)
end

local function layOut(cs, animate)
    Props.lay(cs)
    Bets.lay(cs, animate)

    if cs.board.squeeze then Squeeze.watch(cs) end
end

function PLAY.baccarat.result(cs, act, ctx)
    local ms = pay(cs, act, ctx)

    if ms and waiting(cs, act.seat) then
        layOut(cs, true)
        cs.carry = nil

        local at = ctx.at + ms
        local left = at - GetGameTimer()

        if left > 0 then Wait(left) end
        if not cs.alive then return end

        ctx = { at = at, late = GetGameTimer() - at, before = ctx.before }
    end

    sweep(cs, act, ctx)
end

local HANDLE = {}

function HANDLE.state(cs, item)
    local snap = item.snap
    local round = snap.round or nil

    if round ~= cs.round then
        cs.pending = {}

        if round and cs.round and snap.phase == "betting" and cs.me then Dealer.say(cs, "MINIGAME_DEALER_PLACE_BET") end
    end

    local acts = type(snap.acts) == "table" and snap.acts or {}

    if cs.commit ~= nil and snap.commit and snap.commit ~= cs.commit and GetGameTimer() - item.at < FRESH then
        TS.own("shuffle", deck(cs), { key = "table:" .. tostring(cs.id) })
    end

    cs.commit = snap.commit

    cs.round = round
    cs.phase = snap.phase
    cs.closesAt = tonumber(snap.closesIn) and item.at + tonumber(snap.closesIn) or nil
    cs.min, cs.max = tonumber(snap.min), tonumber(snap.max)
    cs.ember = tonumber(snap.ember)
    cs.meter = tonumber(snap.meter)
    cs.mine = type(snap.mine) == "table" and snap.mine or nil
    cs.bets = {}
    cs.n = #acts
    cs.turn = nil

    for seat, spots in pairs(keyed(snap.bets)) do cs.bets[seat] = spotsOf(spots) end

    cs.made = {}

    for seat, spots in pairs(keyed(snap.made)) do cs.made[seat] = madeOf(spots) end

    if type(snap.turn) == "table" then
        local last = nil

        for i = #acts, 1, -1 do
            if acts[i].what == "turn" then
                last = acts[i]

                break
            end
        end

        cs.turn = turnOf(snap.turn, item.at + (tonumber(snap.turn.endsIn) or 0), last and last.seat, last and last.hand)
        cs.turn.stage = cs.turn.stage or (last and last.stage)

        if last then cs.turn.wave, cs.turn.switch, cs.turn.war, cs.turn.insurance = last.wave, last.switch, last.war, last.insurance end
    end

    cs.board = Spots.boardOf(cs.kind, cs.bets, acts, cs.mine)
    Spots.know(cs.board, cs.mine)
    layOut(cs, false)
end

function HANDLE.act(cs, item)
    local act = item.act
    local n = tonumber(act.n)

    if not cs.round or not n or n <= cs.n then return end

    if n > cs.n + 1 then return want(cs) end

    cs.n = n

    local ctx = { at = item.at, late = GetGameTimer() - item.at, before = {} }

    for key, entry in pairs(cs.board.cards) do ctx.before[key] = entry end

    act.seat = tonumber(act.seat)
    act.hand = tonumber(act.hand)
    act.into = tonumber(act.into)
    act.slot = tonumber(act.slot)

    Spots.apply(cs.board, act, cs.mine)

    if act.what == "turn" then
        cs.turn = turnOf(act, item.at + (tonumber(act.ms) or 0), act.seat, act.hand)

        if cs.dealer and cs.dealer.idling then cs.dealer.busyUntil = 0 end

        local cue = ("%s:%s"):format(tostring(cs.round), tostring(act.hand))

        if act.seat == cs.me and cs.cuedTurn ~= cue and ctx.late < FRESH then
            cs.cuedTurn = cue
            TS.front("DLC_VW_BET_PROMPT")
        end
    else
        cs.turn = nil
    end

    local play = PLAY[cs.kind] and PLAY[cs.kind][act.what]

    if play then play(cs, act, ctx) end

    layOut(cs, true)
    cs.carry = nil

    local result = ctx.late < FRESH and won(cs, act)

    if result == "win" then
        TS.front("DLC_VW_WIN_CHIPS")
    elseif result == "side" then
        TS.own("bj_side")
    elseif result == "push" then
        TS.own("bj_push")
    end
end

function HANDLE.bets(cs, item)
    local seat = tonumber(item.seat)

    if not seat then return end
    if seat == cs.me then Bets.answered(cs) end
    if tonumber(item.closesIn) then cs.closesAt = item.at + tonumber(item.closesIn) end

    cs.bets[seat] = spotsOf(item.spots)
    cs.made = cs.made or {}
    cs.made[seat] = madeOf(item.parts)

    if cs.phase == "betting" and cs.n == 0 then
        Spots.betsDown(cs.board, seat, cs.bets[seat])
        Bets.lay(cs, seat ~= cs.me)
    end
end

function HANDLE.refused(cs)
    Bets.answered(cs)
    Bets.lay(cs, true)
    TS.front("DLC_VW_ERROR_MAX")
    want(cs)
end

function HANDLE.closed(cs, item)
    cs.phase = "playing"
    cs.closesAt = nil

    if GetGameTimer() - item.at < FRESH then Dealer.say(cs, "MINIGAME_DEALER_CLOSED_BETS") end

    Bets.lay(cs, true)
end

function HANDLE.mine(cs, item)
    cs.mine = type(item.mine) == "table" and item.mine or nil
    Spots.know(cs.board, cs.mine)
    Props.lay(cs)
end

local function run(cs)
    while cs.alive do
        local item = table.remove(cs.queue, 1)

        if not item then break end

        local ok, err = pcall(HANDLE[item.what], cs, item)

        if not ok then gg.print.error(("Card table %d: %s"):format(cs.id, tostring(err))) end
    end

    cs.running = false
end

local function push(placeId, item)
    local cs = live[tonumber(placeId)]

    if not cs then return end

    item.at = GetGameTimer()
    cs.queue[#cs.queue + 1] = item

    if cs.running then return end

    cs.running = true

    if coroutine.isyieldable() then return run(cs) end

    CreateThread(function() run(cs) end)
end

RegisterNetEvent("gg_casino:cards:state", function(placeId, snap)
    if type(snap) == "table" then push(placeId, { what = "state", snap = snap }) end
end)

RegisterNetEvent("gg_casino:cards:act", function(placeId, act)
    if type(act) == "table" then push(placeId, { what = "act", act = act }) end
end)

RegisterNetEvent("gg_casino:cards:bets", function(placeId, seat, spots, closesIn, parts)
    push(placeId, { what = "bets", seat = seat, spots = spots, closesIn = closesIn, parts = parts })
end)

RegisterNetEvent("gg_casino:cards:refused", function(placeId)
    push(placeId, { what = "refused" })
end)

RegisterNetEvent("gg_casino:cards:closed", function(placeId)
    push(placeId, { what = "closed" })
end)

RegisterNetEvent("gg_casino:cards:mine", function(placeId, mine)
    push(placeId, { what = "mine", mine = mine })
end)

RegisterNetEvent("gg_casino:cards:peel", function(placeId, side, corner, lift)
    local cs = live[tonumber(placeId)]

    if cs then cs.peel = { side = side, corner = math.floor(tonumber(corner) or 1), lift = tonumber(lift) or 0.0 } end
end)

AddEventHandler("gg_casino:client:tablespin", function(tableId, hub, ms)
    local cs = live[tonumber(tableId)]

    if cs and hub then cs.spinView = { hub = hub, till = GetGameTimer() + math.max(0, tonumber(ms) or 0) } end
end)

local function attach(state)
    local place = state.place
    local cs = {
        id = place.id, state = state, place = place, kind = place.kind, alive = true, phase = "idle", n = 0,
        board = Spots.boardOf(place.kind), bets = {}, queue = {}, cardProps = {}, busy = {}, hold = {}, stacks = {}, pending = {},
    }

    state.cards = cs
    live[place.id] = cs

    Props.preload()
    TS.bank()
    CreateThread(function() idle(cs) end)
    TriggerServerEvent("gg_casino:cards:want", place.id)
end

local function detach(state)
    local cs = state.cards

    if not cs then return end

    cs.alive = false
    state.cards = nil

    if live[cs.id] == cs then live[cs.id] = nil end

    Props.clear(cs)
    Bets.clear(cs)

    if cs.dealer and DoesEntityExist(cs.dealer.ped) then DeletePed(cs.dealer.ped) end

    cs.dealer = nil
end

CreateThread(function()
    local layout = casino.layout

    if layout then layout.baccarat = layout.baccarat or layout.blackjack end

    local bases = {}

    for _, kind in ipairs(KINDS) do bases[kind] = P.handlers[kind] end

    bases.baccarat = bases.baccarat or bases.blackjack

    for _, kind in ipairs(KINDS) do
        local base = bases[kind]

        if base then
            local handler = {}

            function handler.spawn(place)
                local state = base.spawn(place)

                if state then attach(state) end

                return state
            end

            function handler.changed(place, state, old)
                if state.cards then state.cards.place = place end

                base.changed(place, state, old)
            end

            function handler.despawn(place, state)
                detach(state)
                base.despawn(place, state)
            end

            P.handlers[kind] = handler
        end
    end

    for id, place in pairs(P.each()) do
        local state = bases[place.kind] and P.drawn(id)

        if state and state.table and not state.cards then attach(state) end
    end
end)

casino = casino or {}

local P = casino.places
local MS = casino.machines

local C = {}

casino.machineCabinet = C

local BANKS = { "DLC_VINEWOOD/CASINO_SLOT_MACHINES_01", "DLC_VINEWOOD/CASINO_SLOT_MACHINES_02", "DLC_VINEWOOD/CASINO_SLOT_MACHINES_03", "DLC_VINEWOOD/CASINO_GENERAL" }

local KEPT = { "credits", "denom", "turbo", "auto", "menu", "help", "handpay", "oos" }

local BILL_MS, PRINT_MS, TICKET_KEEP = 600, 1200, 30000
local BILL_LONG, TICKET_LONG = 0.156, 0.155
local BILL_MODEL = "prop_anim_cash_note"
local SCREEN_Z = 1.40
local KEEP_BONUS = 6.0
local DETAIL_RANGE = 12.0
local DETAIL_SLACK = 3.0

local drawn = {}
local attracts = {}
local banks = false
local present = {}
local warned = {}
local paintSerial = 0

local function hook(module, name, ...)
    local fn = module and module[name]

    if type(fn) == "function" then fn(...) end
end

local function loadBanks()
    if banks then return end

    banks = true

    for _, bank in ipairs(BANKS) do RequestScriptAudioBank(bank, false) end
end

local function me()
    return GetPlayerServerId(PlayerId())
end

function C.get(placeId)
    return drawn[tonumber(placeId)]
end

function C.all()
    return drawn
end

local function inGame(model)
    if present[model] == nil then present[model] = IsModelInCdimage(joaat(model)) and true or false end

    return present[model]
end

function C.has(model)
    inGame(model)

    if not present[model] and not warned[model] then
        warned[model] = true
        gg.print.warn(("Model %s is not in the game"):format(tostring(model)))
    end

    return present[model]
end

function C.object(model, at, heading)
    if not model or not C.has(model) then return nil end

    return P.object(model, at, heading)
end

function C.seatOrigin(s, seat)
    return P.toWorld(s.place, MS.seatOffset(s.game, seat), 0.0, 0.0)
end

function C.seatPoint(s, seat, x, y, z)
    return P.toWorld(s.place, MS.seatOffset(s.game, seat) + x, y, z)
end

function C.toSeat(s, seat, at)
    local right, forward = P.frame(s.place)
    local rel = at - C.seatOrigin(s, seat)

    return rel.x * right.x + rel.y * right.y, rel.x * forward.x + rel.y * forward.y, rel.z
end

function C.deckNormal(s)
    local right, forward = P.frame(s.place)
    local tilt = math.rad(MS.DECK_TILT)

    return vector3(0.0, 0.0, math.cos(tilt)) - forward * math.sin(tilt), right
end

local function panelAt(s, seat, model)
    local entity = C.object(model, C.seatOrigin(s, seat), s.place.h)

    if entity then SetEntityCollision(entity, false, false) end

    return entity
end

local function setPanel(s, seat, model)
    local view = s.seats[seat]

    if view.panelModel == model and view.panel and DoesEntityExist(view.panel) then return end

    local entity = panelAt(s, seat, model)

    if s.gone then
        P.delete(entity)

        return
    end

    P.delete(view.panel)
    view.panel, view.panelModel = entity, model
end

local function buttonOf(s, name)
    local fam = s.vegas and MS.FAMILIES[s.family]
    local own = fam and fam.buttons and fam.buttons[name]

    if own and C.has(own.model) and C.has(own.model .. "_off") then return own end

    local def = MS.CABINETS[s.cabinet]
    local mine = def and def.buttons and def.buttons[name]

    if mine then return mine end

    return MS.BUTTONS[name]
end

function C.buttonAt(s, name)
    local button = buttonOf(s, name)

    if not button then return nil end

    return button.at, button.cap
end

local function buttonModel(s, name, lit)
    return buttonOf(s, name).model .. (lit and "" or "_off")
end

local function placeButton(s, seat, name, lit)
    local view = s.seats[seat]
    local button = view.buttons[name] or {}
    local at = buttonOf(s, name).at
    local rest = C.seatPoint(s, seat, at.x, at.y, at.z)

    view.buttons[name] = button

    if button.entity and DoesEntityExist(button.entity) and button.lit == lit then return end

    local entity = C.object(buttonModel(s, name, lit), rest, s.place.h)

    if not entity then return end

    SetEntityCollision(entity, false, false)
    P.delete(button.entity)
    button.entity, button.lit, button.rest = entity, lit, rest
end

local function worksOf(s, seat)
    local view = s.seats[seat]
    local busy = view.round ~= nil
    local running = (tonumber(view.floor and view.floor.auto and view.floor.auto.left) or 0) > 0
    local level, top = view.level or 1, view.bets and #view.bets or 1
    local index = 1

    for i, entry in ipairs(view.bets or {}) do
        if entry.level == level then index = i end
    end

    if busy then
        return { betdown = false, betup = false, max = false, spin = true, cashout = false, help = false, auto = running }, running
    end

    if type(view.state) == "table" and view.state.dealt == true then
        return { betdown = false, betup = false, max = false, spin = true, cashout = false, help = true, auto = false }, running
    end

    return {
        betdown = index > 1, betup = index < top, max = true, spin = true, cashout = true, help = true,
        auto = running or view.autoOk ~= false,
    }, running
end

function C.buttons(s, seat)
    if s.gone or not s.detail then return end

    local works, running = worksOf(s, seat)

    local def = MS.CABINETS[s.cabinet]

    if def and def.lever == true then works.spin = nil end
    if def and (def.lever == true or def.noAuto == true) then works.auto = nil end

    for name, own in pairs(def and def.buttons or {}) do
        if own.spin and C.has(own.model) and C.has(own.model .. "_off") then works[name] = works.spin end
    end

    for name, on in pairs(works) do
        placeButton(s, seat, name, name == "auto" and running or (name ~= "auto" and on))
        s.seats[seat].buttons[name].works = on
    end
end

local function setDetail(s, on)
    if s.gone or s.detail == on then return end

    s.detail = on

    for seat, view in ipairs(s.seats) do
        if on then
            C.buttons(s, seat)
        else
            for _, button in pairs(view.buttons) do P.delete(button.entity) end

            view.buttons = {}
        end
    end
end

local PARK_MS = 4000
local parked = {}

local function clearParked(kept)
    for _, buttons in pairs(kept.seats) do
        for _, button in pairs(buttons) do P.delete(button.entity) end
    end
end

local function park(id, s)
    local kept = { game = s.game, cabinet = s.cabinet, family = s.family, seats = {} }

    for seat, view in ipairs(s.seats) do kept.seats[seat], view.buttons = view.buttons, {} end

    if parked[id] then clearParked(parked[id]) end

    parked[id] = kept

    SetTimeout(PARK_MS, function()
        if parked[id] ~= kept then return end

        parked[id] = nil
        clearParked(kept)
    end)
end

local function takeParked(s)
    local kept = parked[s.place.id]

    if not kept then return false end

    parked[s.place.id] = nil

    local took = false

    for seat, buttons in pairs(kept.seats) do
        local same = kept.game == s.game and kept.cabinet == s.cabinet and kept.family == s.family
        local view = same and s.seats[seat] or nil

        for name, button in pairs(buttons) do
            local own = view and buttonOf(s, name)
            local at = own and own.at
            local rest = at and C.seatPoint(s, seat, at.x, at.y, at.z)
            local d = rest and button.rest and (rest - button.rest)

            if d and button.entity and DoesEntityExist(button.entity) and d.x * d.x + d.y * d.y + d.z * d.z < 0.000004 then
                view.buttons[name], took = button, true
            else
                P.delete(button.entity)
            end
        end
    end

    if took then s.detail = true end

    return took
end

local CLICK = { cashout = "button_2", help = "button_3", auto = "button_3" }
local NO_CLICK = { betup = true, betdown = true, max = true }

function C.press(s, seat, name)
    local button = s.seats[seat] and s.seats[seat].buttons[name]

    if not button or not button.entity or not DoesEntityExist(button.entity) then return end

    local normal = C.deckNormal(s)
    local entity, rest = button.entity, button.rest
    local inAt = rest - normal * MS.PRESS

    if not NO_CLICK[name] then C.ui(s, seat, CLICK[name] or "button_1", nil) end

    SetEntityCoordsNoOffset(entity, inAt.x, inAt.y, inAt.z, false, false, false)

    SetTimeout(150, function()
        if DoesEntityExist(entity) then SetEntityCoordsNoOffset(entity, rest.x, rest.y, rest.z, false, false, false) end
    end)
end

function C.buttonParts(s, seat)
    local out = {}

    for name, button in pairs(s.seats[seat].buttons) do
        local works = button.works

        if works == nil then works = button.lit end
        if button.entity then out[#out + 1] = { entity = button.entity, pad = 0.008, name = name, lit = works } end
    end

    return out
end

function C.mouthParts(s, seat)
    local mouths = s.vegas and MS.MOUTHS.vegas or MS.MOUTHS.riser
    local out = {}

    for _, name in ipairs({ "bill", "card" }) do
        local at = mouths[name]

        out[#out + 1] = { at = C.seatPoint(s, seat, at.x, at.y, at.z), radius = MS.MOUTH_RADIUS[name], name = name, lit = true }
    end

    local ticket = s.seats[seat].ticket

    if ticket and DoesEntityExist(ticket.entity) then out[#out + 1] = { entity = ticket.entity, pad = 0.01, name = "ticket", lit = true } end

    return out
end

function C.sound(s, seat, name, range)
    if casino.machineAudio and casino.machineAudio.muted() then return end

    local at = C.seatPoint(s, seat or 1, 0.0, -0.4, 1.0)
    local play = casino.machinePlay
    local own = play and play.at and play.at() == s.place.id and play.seatAt(s.place.id) == (seat or 1)

    PlaySoundFromCoord(-1, name, at.x, at.y, at.z, MS.soundsOf(s.game, not own), false, range or 20, false)
end

function C.ui(s, seat, own, gta, range)
    local A = casino.machineAudio

    if A and A.ui and A.ui(own, s, seat or 1, { range = range }) then return end
    if gta then C.sound(s, seat, gta, range) end
end

C.HELD = {
    bill   = { model = BILL_MODEL, long = BILL_LONG, back = BILL_LONG * 0.5 },
    ticket = { model = "gg_cas_ticket", long = TICKET_LONG, back = TICKET_LONG },
}

local function glide(s, seat, entity, from, to, ms, done)
    local a = C.seatPoint(s, seat, from.x, from.y, from.z)
    local b = C.seatPoint(s, seat, to.x, to.y, to.z)
    local start = GetGameTimer()

    while not s.gone and DoesEntityExist(entity) do
        local t = math.min(1.0, (GetGameTimer() - start) / ms)
        local p = a + (b - a) * t

        SetEntityCoordsNoOffset(entity, p.x, p.y, p.z, false, false, false)

        if t >= 1.0 then break end

        Wait(0)
    end

    if s.gone or not done then return P.delete(entity) end

    done(entity)
end

local function slide(s, seat, model, from, to, ms, done)
    CreateThread(function()
        local a = C.seatPoint(s, seat, from.x, from.y, from.z)
        local entity = C.object(model, a, s.place.h)

        if not entity then return end

        SetEntityCollision(entity, false, false)
        glide(s, seat, entity, from, to, ms, done)
    end)
end

local function mouthOf(s, name)
    return (s.vegas and MS.MOUTHS.vegas or MS.MOUTHS.riser)[name]
end

C.mouth = mouthOf

function C.swallow(s, seat, kind, entity)
    if not entity or not DoesEntityExist(entity) then return end

    local mouth = mouthOf(s, "bill")
    local x, y, z = C.toSeat(s, seat, GetEntityCoords(entity))
    local held = C.HELD[kind] or C.HELD.bill

    CreateThread(function()
        glide(s, seat, entity, vector3(x, y, z), vector3(mouth.x, mouth.y + held.back, mouth.z), BILL_MS * 0.6)
    end)

    C.ui(s, seat, "bill_in", "place_bet", 8)
end

function C.feed(s, seat, kind)
    local mouth = mouthOf(s, "bill")

    if kind == "ticket" then
        slide(s, seat, "gg_cas_ticket", mouth, vector3(mouth.x, mouth.y + TICKET_LONG, mouth.z), BILL_MS)
    else
        local half = BILL_LONG * 0.5

        slide(s, seat, BILL_MODEL, vector3(mouth.x, mouth.y - half, mouth.z), vector3(mouth.x, mouth.y + half, mouth.z), BILL_MS)
    end

    C.ui(s, seat, "bill_in", "place_bet", 8)
end

function C.takeTicket(s, seat)
    local view = s.seats[seat]
    local ticket = view and view.ticket

    if not ticket then return end

    view.ticket = nil
    P.delete(ticket.entity)
end

function C.print(s, seat)
    local mouth = mouthOf(s, "ticket")
    local inside = vector3(mouth.x, mouth.y + TICKET_LONG, mouth.z)

    C.takeTicket(s, seat)
    C.ui(s, seat, "cashout", "place_max_bet", 8)

    slide(s, seat, "gg_cas_ticket", inside, mouth, PRINT_MS, function(entity)
        local view = s.seats[seat]
        local token = {}

        view.ticket = { entity = entity, token = token }

        SetTimeout(TICKET_KEEP, function()
            if view.ticket and view.ticket.token == token then C.takeTicket(s, seat) end
        end)
    end)
end

local function attractName(game) return "gg_cas_dui_att_" .. game end

local function attractOf(s)
    if s.attract then return end

    s.attract = true
    P.load(MS.CABINETS[s.cabinet].panel .. s.game)
    casino.machineDui.hold(attractName(s.game), casino.machineDui.attractUrl(s.game), MS.ATLAS[1], MS.ATLAS[2])
    C.attractState(s.game)
end

local function screenOf(s)
    if not s.vegas then return MS.CABINETS[s.cabinet].panel .. s.game end

    local attract = attracts[s.pair]

    if attract and casino.machineDui.live(attract.name) then return MS.vegasPanel(s.family, ("a%02d"):format(attract.n)) end

    local still = MS.vegasIdle(s.family, s.game)

    return C.has(still) and still or MS.vegasPanel(s.family, "idle")
end

local function playPanel(s, n)
    if s.vegas then return MS.vegasPanel(s.family, ("p%02d"):format(n)) end

    return ("%sp%02d"):format(MS.CABINETS[s.cabinet].panel, n)
end

function C.attractState(game)
    if casino.machineDui.attractCount() == 0 then return end

    local here = casino.here()
    local best, nearest = {}, {}

    for _, s in pairs(drawn) do
        if s.game == game and s.seats[1].state then
            local key = s.pair or "round3"
            local d = #(here - vector3(s.place.x, s.place.y, s.place.z))

            if d < (nearest[key] or math.huge) then best[key], nearest[key] = s, d end
        end
    end

    casino.machineDui.sendChanged(attractName(game), { t = "attract", game = game, state = best.round3 and best.round3.seats[1].state or {} })

    for pair, attract in pairs(attracts) do
        if attract.game == game then
            local s = best[pair]

            casino.machineDui.sendChanged(attract.name, { t = "attract", game = game, family = attract.family, state = s and s.seats[1].state or {} })
        end
    end
end

local function chipValue(place)
    if place and place.house then return 1 end

    local cage = cfg and cfg.settings and cfg.settings.cage

    return math.max(1, math.floor(tonumber(cage and cage.chip_value) or 1))
end

C.chipValue = chipValue

local function moneyRules(place)
    if not MS.realistic() then return nil end

    if place and place.house then return { lang:get("machine_help_in_house"), lang:get("machine_help_out_house") } end

    local cage = cfg and cfg.settings and cfg.settings.cage
    local bank = not (cage and cage.pay_from == "cash")

    return { lang:get(bank and "machine_help_in_card" or "machine_help_in"), lang:get("machine_help_out") }
end

local function initOf(s, seat)
    local view = s.seats[seat]
    local bets, level, bet = {}, view.level or 1, nil

    for _, entry in ipairs(view.bets or {}) do
        bets[#bets + 1] = entry.bet

        if entry.level == level then bet = entry.bet end
    end

    local mine = casino.machinePlay and casino.machinePlay.seatAt(s.place.id) == seat
    local credits = view.floor.credits

    local out = {
        t = "init", game = s.game, cabinet = s.cabinet, machine = s.place.id, seat = seat,
        credits = credits and credits.value or 0, bet = bet or bets[1] or 0, bets = bets, level = level,
        state = view.state or {}, mine = mine, denoms = view.denoms, denom = view.denom, handpay = view.handpay,
        chip = chipValue(s.place), money = moneyRules(s.place),
    }

    if s.vegas then
        out.family, out.trim, out.topper = s.family, s.look.preset or s.look.trim, s.look.topper
        out.bankIndex, out.bankSize = s.place.bankIndex, s.place.bankSize
    else
        out.h = MS.CABINETS[s.cabinet].h
    end

    return out
end

function C.reinit(s, seat)
    local view = s.seats[seat]

    if not view or not view.slot then return end

    local D = casino.machineDui

    D.send(view.slot, initOf(s, seat))

    for _, t in ipairs(KEPT) do
        local message = view.floor[t]

        if message then
            if t == "credits" then message = { t = "credits", value = message.value } end

            D.send(view.slot, message)
        end
    end
end

local function sendMode(s, seat)
    local D = casino.machineDui
    local view = s.seats[seat]

    D.cap(view.slot, view.mode == "lite" and MS.WATCH.liteFps or nil)

    if view.mode == "near" then
        local wallet = casino.machineNear and casino.machineNear.wallet(s.place.id) or {}

        D.send(view.slot, { t = "attract", game = s.game, family = s.family, trim = s.look and (s.look.preset or s.look.trim), topper = s.look and s.look.topper, state = view.state or {} })
        D.send(view.slot, { t = "near", on = true, key = casino.machineNear and casino.machineNear.pressE and casino.machineNear.pressE() or false, cash = wallet.cash or 0, slips = wallet.slips or 0, bank = wallet.bank == true })

        return
    end

    C.reinit(s, seat)

    if view.mode == "lite" then
        local last = casino.machineShow.last(s, seat)

        if last then D.send(view.slot, { t = "round", result = last, offset = (tonumber(last.dur) or 0) + 1 }) end

        return
    end

    local round, offset = casino.machineShow.current(s, seat)

    if round then D.send(view.slot, { t = "round", result = round, offset = offset }) end
end

local function playUrlOf(s, n)
    local D = casino.machineDui

    if s.vegas then return D.vegasUrl(("p%02d"):format(n), s.family, s.game, "play", s.look.topper, s.look.preset or s.look.trim) end

    return D.playUrl(s.game, s.cabinet)
end

local function toPlay(s, seat, pool, name, n, mode)
    local D = casino.machineDui
    local view = s.seats[seat]
    local model = playPanel(s, n)

    view.slot, view.n, view.pool, view.mode = name, n, pool, mode
    D.spots(name, { C.seatPoint(s, seat, 0.0, 0.0, SCREEN_Z) })

    if C.has(model) then P.load(model) end

    D.point(pool, name, playUrlOf(s, n))

    if s.gone or view.slot ~= name then return end

    sendMode(s, seat)
    D.whenLive(name, function() return not s.gone and view.slot == name end, function() setPanel(s, seat, model) end)
end

local function toScreen(s, seat)
    local view = s.seats[seat]

    if not view.slot then return end

    local key = s.place.id .. ":" .. seat
    local pool = view.pool

    view.slot, view.n, view.pool, view.mode = nil, nil, nil, nil
    setPanel(s, seat, screenOf(s))
    casino.machineDui.release(pool, key)
end

function C.page(s, seat, message)
    local view = s.seats[seat]

    if view and view.slot then casino.machineDui.send(view.slot, message) end
end

local function assignAttracts(here)
    local D = casino.machineDui

    if D.attractCount() == 0 and not next(attracts) then return end
    local list, closest, spots, gameSpots = {}, {}, {}, {}

    for _, s in pairs(drawn) do
        if not s.gone then
            local at = vector3(s.place.x, s.place.y, s.place.z + SCREEN_Z)

            if s.vegas then
                local d = #(here - vector3(s.place.x, s.place.y, s.place.z))

                list[#list + 1] = { pair = s.pair, d = attracts[s.pair] and d - KEEP_BONUS or d }
                spots[s.pair] = spots[s.pair] or {}
                spots[s.pair][#spots[s.pair] + 1] = at

                if not closest[s.pair] or d < closest[s.pair].d then closest[s.pair] = { s = s, d = d } end
            elseif s.attract then
                gameSpots[s.game] = gameSpots[s.game] or {}
                gameSpots[s.game][#gameSpots[s.game] + 1] = at
            end
        end
    end

    for game, where in pairs(gameSpots) do D.spots(attractName(game), where) end

    local keep, dropped = {}, {}

    for _, pair in ipairs(MS.attractPairs(list, D.attractCount())) do keep[pair] = true end

    for pair in pairs(attracts) do
        if not keep[pair] then
            attracts[pair] = nil
            dropped[#dropped + 1] = pair
        end
    end

    for pair in pairs(keep) do
        if not attracts[pair] then
            local name, n = D.claim("vatt", pair)
            local s = closest[pair].s

            if name then
                local slot = ("a%02d"):format(n)

                attracts[pair] = { name = name, n = n, game = s.game, family = s.family }

                if C.has(MS.vegasPanel(s.family, slot)) then P.load(MS.vegasPanel(s.family, slot)) end

                D.point("vatt", name, D.vegasUrl(slot, s.family, s.game, "attract", s.look.topper, s.look.preset or s.look.trim))
                C.attractState(s.game)
            end
        end
    end

    for pair, attract in pairs(attracts) do D.spots(attract.name, spots[pair] or {}) end

    for _, s in pairs(drawn) do
        if s.vegas and not s.gone then
            for seat = 1, #s.seats do
                if not s.seats[seat].slot then setPanel(s, seat, screenOf(s)) end
            end
        end
    end

    for _, pair in ipairs(dropped) do D.release("vatt", pair) end
end

local function assign()
    local D = casino.machineDui
    local here = casino.here()
    local Play = casino.machinePlay
    local mineId = Play and Play.at()
    local near = casino.machineNear and casino.machineNear.slotFor()
    local entries = { play = {}, vplay = {} }
    local reach = DETAIL_RANGE

    local reach2, gone2 = reach * reach, (reach + DETAIL_SLACK) * (reach + DETAIL_SLACK)

    for id, s in pairs(drawn) do
        if not s.gone then
            local who = casino.seats.who(id)
            local list = entries[s.vegas and "vplay" or "play"]
            local busy = false

            for seat = 1, #s.seats do
                local view = s.seats[seat]
                local own = mineId == id and Play.seatAt(id) == seat
                local active = who[seat] ~= nil or view.round ~= nil
                local stood = near ~= nil and near.id == id and near.seat == seat

                if own or active or stood or view.slot then
                    local e = { key = id .. ":" .. seat, s = s, seat = seat, d = #(here - C.seatOrigin(s, seat)), own = own, active = active, near = stood }

                    list[#list + 1] = e
                    busy = busy or e.own or e.near or (e.active and e.d <= MS.PLAY_RANGE)
                end
            end

            local dx, dy, dz = s.place.x - here.x, s.place.y - here.y, s.place.z - here.z
            local d2 = dx * dx + dy * dy + dz * dz

            if busy or d2 <= reach2 then
                setDetail(s, true)
            elseif d2 > gone2 then
                setDetail(s, false)
            end
        end
    end

    local picked = casino.machineWatch.pick(entries)

    for pool, list in pairs(entries) do
        local keep = {}

        for _, e in ipairs(picked[pool] or {}) do keep[e.key] = e end

        for _, e in ipairs(list) do
            if e.s.seats[e.seat].slot and not keep[e.key] then toScreen(e.s, e.seat) end
        end

        for key, e in pairs(keep) do
            local view = e.s.seats[e.seat]
            local mode = e.mode

            if not view.slot then
                local name, n = D.claim(pool, key, function(i) return playUrlOf(e.s, i) end)
                if name then toPlay(e.s, e.seat, pool, name, n, mode) end
            elseif view.mode ~= mode then
                view.mode = mode
                sendMode(e.s, e.seat)
            end
        end
    end

    assignAttracts(here)
end

local assignAt = 0
local assigning, again = false, false

local function runAssign()
    if assigning then
        again = true

        return
    end

    assigning = true

    repeat
        again = false
        assignAt = GetGameTimer() + 500

        local ok, err = pcall(assign)

        if not ok then gg.print.error(("Machine screens: %s"):format(tostring(err))) end
    until not again

    assigning = false
end

function C.wake()
    assignAt = 0

    if next(drawn) then CreateThread(runAssign) end
end

-- Parked while no machine is drawn here (P.wake starts it with the first one).
P.loop("Machine screens", function()
    if not next(drawn) then return nil end

    if GetGameTimer() >= assignAt then runAssign() end

    return math.max(50, math.min(500, assignAt - GetGameTimer()))
end, true)

function C.freeSeat(s)
    local who = casino.seats.who(s.place.id)
    local here = GetEntityCoords(PlayerPedId())
    local best, nearest = nil, math.huge

    for seat = 1, #s.seats do
        if not who[seat] then
            local d = #(here - C.seatPoint(s, seat, 0.0, -0.75, 0.0))

            if d < nearest then best, nearest = seat, d end
        end
    end

    return best
end

local function takeOption(s, how, icon, allowed)
    return {
        name     = "gg_casino_machine_" .. how,
        label    = lang:get("owners_target_" .. how),
        icon     = icon,
        distance = 2.5,
        canInteract = function()
            if casino.machinePlay and casino.machinePlay.busy() then return false end

            return allowed()
        end,
        onSelect = function()
            TriggerServerEvent("gg_casino:owners:take", s.place.id, how)
        end,
    }
end

local function addTarget(s)
    local id = s.place.id
    local O = casino.owners

    gg.target.addEntity(s.body, {
        distance = 2.5,
        options = {
            {
                name     = "gg_casino_machine_play",
                label    = lang:get("slot_target_play"),
                icon     = "fa-solid fa-coins",
                distance = 2.5,
                canInteract = function()
                    if casino.machinePlay and casino.machinePlay.busy() then return false end
                    if casino.seats.busy() then return false end

                    return C.freeSeat(s) ~= nil
                end,
                onSelect = function()
                    local seat = C.freeSeat(s)

                    if seat then casino.machinePlay.start(id, seat) end
                end,
            },
            takeOption(s, "pickup", "fa-solid fa-box", function()
                if s.place.house then return O.canMove(O.roleHere(s.place.house)) end

                return casino.me ~= nil and casino.me.staff == true
            end),
            takeOption(s, "seize", "fa-solid fa-handcuffs", function() return s.place.house ~= nil and O.seizer() end),
            takeOption(s, "remove", "fa-solid fa-trash-can", function() return s.place.house ~= nil and casino.me ~= nil and casino.me.staff == true end),
        },
    })
end

local function slotBody(look, owner)
    local MC = casino.machineColour

    if not (look.custom and MC and MC.has(look.family)) then return nil end

    local slot, shows = MC.take(owner, look.color)
    local stop = GetGameTimer() + 1500

    while slot and not shows and GetGameTimer() < stop do
        Wait(0)
        slot, shows = MC.take(owner, look.color)
    end

    if not (slot and shows) then return nil end

    local model = MC.model(look.family, slot)

    return inGame(model) and model or nil
end

local function bodyOf(game, place, owner)
    local def = MS.GAMES[game]
    local look = MS.lookOf(game, place, place.model)
    local at = vector3(place.x, place.y, place.z)

    if look.vegas then
        local painted = slotBody(look, owner)

        if painted then
            local body = P.object(painted, at, place.h)

            if body then return body, look, look.family, painted end
        end

        for _, model in ipairs(MS.bodiesOf(look)) do
            if inGame(model) then
                local body = P.object(model, at, place.h)

                if body then return body, look, look.family, model end
            end
        end

        local key = "vegas:" .. look.family .. ":" .. look.trim

        if not warned[key] then
            warned[key] = true
            gg.print.warn(("The %s cabinet in %s did not load (is gg_casino_props started?); %s machines use their game's own cabinet instead, where it has one"):format(look.family, look.trim, game))
        end

        look = { family = def.cabinet, vegas = false }
    end

    if not def.body or not C.has(def.body) then return nil end

    return P.object(def.body, at, place.h), look, def.cabinet
end

local function swapBody(s, model)
    if s.gone or s.bodyModel == model or not inGame(model) then return end

    local body = P.object(model, vector3(s.place.x, s.place.y, s.place.z), s.place.h)

    if not body then return end
    if s.gone then return P.delete(body) end

    local old = s.body

    if old and DoesEntityExist(old) then gg.target.removeEntity(old) end

    s.body, s.bodyModel = body, model
    addTarget(s)
    P.delete(old)
end

function C.recolour(s)
    local MC = casino.machineColour

    if not (s and s.vegas and not s.gone and MC) then return false end

    local model, shows = MC.ghostModel(s.family, s.preview or s.look.trim, s.paintOwner)

    if model then swapBody(s, model) end

    return shows == true
end

function C.waitColour(s)
    local MC = casino.machineColour

    if not MC or s.gone then return end
    if C.recolour(s) or s.waiting then return end

    s.waiting = true
    MC.whenPainted(function()
        s.waiting = nil
        C.waitColour(s)
    end)
end

function C.previewColour(placeId, colour)
    local s = drawn[tonumber(placeId)]

    if not (s and s.vegas) then return end

    s.preview = MS.trimOf(colour)
    C.waitColour(s)
end

function C.setStrip(s, slot)
    local strip = s.strip

    if not strip or strip.slot == slot or not inGame(strip.base .. "_" .. slot) then return end

    local entity = P.object(strip.base .. "_" .. slot, strip.at, s.place.h)

    if not entity then return end
    if s.gone then return P.delete(entity) end

    SetEntityCollision(entity, false, false)
    P.delete(strip.entity)
    strip.entity, strip.slot = entity, slot
end

local function propsOf(s)
    local fam = MS.FAMILIES[s.family]
    local place = s.place
    local spacerAt = P.toWorld(place, fam.pitch / 2.0, 0.0, 0.0)
    local stool = C.object(MS.stoolModel(s.look.stool), C.seatPoint(s, 1, MS.STOOL_AT.x, MS.STOOL_AT.y, MS.STOOL_AT.z), place.h)
    local candle = C.object("gg_cas_candle", P.toWorld(place, fam.candle.x, fam.candle.y, fam.candle.z), place.h)
    local spacer = place.spacer and C.object(fam.spacer, spacerAt, place.h) or nil

    if candle then SetEntityCollision(candle, false, false) end

    s.props = {}

    for _, entity in ipairs({ stool or false, candle or false, spacer or false }) do
        if entity then s.props[#s.props + 1] = entity end
    end

    if spacer then
        s.strip = { base = fam.spacer, at = spacerAt }
        C.setStrip(s, "b_att")
    end
end

local function wantLater(place)
    casino.machineWant.ask(place)
end

local function makeHandler(game)
    local handler = {}

    local function build(place, into)
        paintSerial = paintSerial + 1

        local owner = ("machine:%s:%d"):format(tostring(place.id), paintSerial)

        into.owner = owner

        local body, look, cabinetName, bodyModel = bodyOf(game, place, owner)

        if not body then
            if casino.machineColour then casino.machineColour.release(owner) end

            return nil
        end

        into.body = body
        loadBanks()

        local cabinet = MS.CABINETS[cabinetName]
        local vegas = look.vegas == true

        local s = {
            place = place, game = game, cabinet = cabinetName, body = body, seats = {}, look = look, vegas = vegas,
            family = vegas and look.family or nil, pair = vegas and (game .. ":" .. look.family) or nil,
            layout = vegas and "deck" or "strip", bodyModel = bodyModel, paintOwner = owner,
        }

        into.s = s

        for seat = 1, (cabinet.seats and #cabinet.seats or 1) do
            s.seats[seat] = { buttons = {}, level = 1, floor = {} }
        end

        if vegas then propsOf(s) else attractOf(s) end

        takeParked(s)

        for seat = 1, #s.seats do
            setPanel(s, seat, screenOf(s))
            C.buttons(s, seat)
        end

        for name in pairs(MS.BUTTONS) do
            local model = buttonModel(s, name, false)

            if C.has(model) then RequestModel(joaat(model)) end
        end

        for _, own in pairs(cabinet.buttons or {}) do
            if C.has(own.model .. "_off") then RequestModel(joaat(own.model .. "_off")) end
        end

        casino.machineParts.spawn(s, cabinetName)
        casino.machinePiece.add(s)

        addTarget(s)
        drawn[place.id] = s

        if vegas and look.custom then C.waitColour(s) end

        wantLater(place)

        return s
    end

    function handler.spawn(place)
        local into = {}
        local ok, s = pcall(build, place, into)

        if ok then return s end

        if into.s then pcall(handler.despawn, place, into.s) end
        if into.body then pcall(P.delete, into.body) end
        if into.owner and casino.machineColour then casino.machineColour.release(into.owner) end

        error(s, 0)
    end

    function handler.despawn(place, s)
        if s.swappedTo and s.detail and not s.gone then park(place.id, s) end

        s.gone = true
        drawn[place.id] = nil
        casino.machineWant.drop(place.id)

        if casino.machinePlay and casino.machinePlay.at() == place.id then casino.machinePlay.stop() end
        if s.body and DoesEntityExist(s.body) then gg.target.removeEntity(s.body) end

        casino.machineShow.stopAll(s)

        for seat, view in ipairs(s.seats) do
            if view.slot then casino.machineDui.release(view.pool, place.id .. ":" .. seat) end

            C.takeTicket(s, seat)
            P.delete(view.panel)

            for _, button in pairs(view.buttons) do P.delete(button.entity) end
        end

        for _, entity in pairs(s.props or {}) do P.delete(entity) end

        if s.strip then P.delete(s.strip.entity) end
        if s.attract then casino.machineDui.drop(attractName(game)) end

        casino.machineParts.despawn(s)
        casino.machinePiece.remove(s)
        P.delete(s.body)

        if s.paintOwner and casino.machineColour then casino.machineColour.release(s.paintOwner) end
    end

    return handler
end

for _, game in ipairs(MS.ORDER) do P.handlers[game] = makeHandler(game) end

local function seatOf(placeId, seat)
    local s = drawn[tonumber(placeId)]
    local view = s and s.seats[tonumber(seat) or 1]

    return s, view, tonumber(seat) or 1
end

local function betsMark(bets)
    local out = {}

    for _, entry in ipairs(bets or {}) do out[#out + 1] = tostring(entry.bet) end

    return table.concat(out, ",")
end

RegisterNetEvent("gg_casino:machines:state", function(placeId, seat, state, meter)
    local s, view
    s, view, seat = seatOf(placeId, seat)

    if not view then return end

    view.state = type(state) == "table" and state or {}

    local before = betsMark(view.bets) .. ":" .. tostring(view.denom)

    if type(meter) == "table" then
        view.level = tonumber(meter.level) or view.level
        view.bets = type(meter.bets) == "table" and meter.bets or view.bets
        view.denom = tonumber(meter.denom) or view.denom
    end

    if before ~= betsMark(view.bets) .. ":" .. tostring(view.denom) and view.mode == "play" then C.reinit(s, seat) end

    C.page(s, seat, { t = "state", state = view.state })

    local level, bet = view.level or 1, nil

    for _, entry in ipairs(view.bets or {}) do
        if entry.level == level then bet = entry.bet end
    end

    if bet then C.page(s, seat, { t = "bet", value = bet, level = level }) end

    if not view.round then
        C.buttons(s, seat)

        if s.cabinet == "f7" then casino.machineParts.f7.state(s, view.state) end
    end

    if seat == 1 then C.attractState(s.game) end
    hook(casino.machineBank, "touched", s)
end)

local END_SLACK = 1000
local JOIN_WAIT = 5000
local JOIN_KEEP = 30000
local BAG_KEEP = 600000

local bags = {}
local pruneAt = 0

local function bagOf(by, rid, sent)
    if type(sent) == "table" and sent.rid == rid and type(sent.round) == "table" then
        bags[tonumber(by)] = { value = sent, at = GetGameTimer() }

        return sent
    end

    local kept = bags[tonumber(by)]

    if kept and kept.value.rid == rid and type(kept.value.round) == "table" then return kept.value end

    return nil
end

local function grown(by, value)
    return MS.roundGrow(bags[by] and bags[by].value, value)
end

local function take(s, seat, value, offset)
    local view = s.seats[seat]
    local steps

    steps, view.bag = MS.bagSteps(view.bag, value, offset)

    for _, step in ipairs(steps) do
        if step.t == "play" then
            if type(value.round.timeline) == "table" then
                casino.machineShow.play(s, seat, value.round, step.offset)

                hook(casino.machineBank, "round", s.place.id, seat, value.round)
                hook(casino.machineBank, "touched", s)
            end
        elseif step.t == "release" then
            casino.machineShow.release(s, seat, step.id, step.n, step)
        elseif step.t == "skip" then
            casino.machineShow.skip(s, seat)
        elseif step.t == "void" then
            casino.machineShow.void(s, seat)
        end
    end
end

local function ended(s, seat, rid)
    local view = s.seats[seat]

    if not view.bag or view.bag.rid ~= rid then return end

    local round, clock = casino.machineShow.current(s, seat)

    if round and round.id == rid and (tonumber(round.dur) or 0) - clock > END_SLACK then casino.machineShow.skip(s, seat) end
end

local function join(s, list)
    if s.joined then return end

    s.joined = true

    local now = GetGameTimer()
    local early = s.stash or {}
    local named = {}

    s.stash = nil

    for _, entry in ipairs(type(list) == "table" and list or {}) do
        local seat = tonumber(entry.seat)
        local held = early[seat]

        if seat and s.seats[seat] and not (held and held.rid ~= entry.rid) then
            named[seat] = entry.rid

            local value

            if held then
                value = held.value and (bagOf(entry.by, entry.rid, entry.value) or held.value) or nil
            else
                value = bagOf(entry.by, entry.rid, entry.value)
            end

            if value then
                take(s, seat, value, tonumber(entry.offset) or 0)
            elseif not held then
                s.pend = s.pend or {}
                s.pend[seat] = { rid = entry.rid, offset = tonumber(entry.offset) or 0, held = entry.held == true, at = now }
            end
        end
    end

    for seat, held in pairs(early) do
        if held.value and named[seat] ~= held.rid then take(s, seat, held.value, now - held.at) end
    end
end

RegisterNetEvent("gg_casino:machines:join", function(placeId, list)
    local s = drawn[tonumber(placeId)]

    casino.machineWant.answered(placeId)

    if s and not s.gone then join(s, list) end
end)

RegisterNetEvent("gg_casino:machines:round", function(by, value)
    by = tonumber(by)

    if not by then return end

    local now = GetGameTimer()
    local before = bags[by] and bags[by].value

    if type(value) ~= "table" then value = nil end

    if value and value.from ~= nil then
        value = grown(by, value)

        if not value then return end
    end

    bags[by] = value and { value = value, at = now } or nil

    if now >= pruneAt then
        pruneAt = now + 60000

        for id, kept in pairs(bags) do
            if now - kept.at > BAG_KEEP then bags[id] = nil end
        end
    end

    local about = value or before

    if not about then return end

    local s, view, seat = seatOf(about.id, about.seat)

    if not view or s.gone then return end

    if not s.joined then
        local held = s.stash and s.stash[seat]

        s.stash = s.stash or {}
        s.stash[seat] = {
            rid = about.rid, value = value and type(value.round) == "table" and value or false,
            at = held and held.rid == about.rid and held.at or now,
        }

        if not s.waiting then
            s.waiting = true

            SetTimeout(JOIN_WAIT, function()
                if not s.gone and not s.joined then join(s, {}) end
            end)
        end

        return
    end

    local pend = s.pend and s.pend[seat]
    local offset = 0

    if pend then
        s.pend[seat] = nil

        if value and value.rid == pend.rid and now - pend.at < JOIN_KEEP then
            offset = pend.held and pend.offset or pend.offset + (now - pend.at)
        end
    end

    if value then
        take(s, seat, value, offset)
    elseif before then
        ended(s, seat, before.rid)
    end
end)

RegisterNetEvent("gg_casino:machines:page", function(placeId, seat, message)
    local s, view
    s, view, seat = seatOf(placeId, seat)

    if not view or type(message) ~= "table" or type(message.t) ~= "string" then return end

    local t = message.t

    for _, kept in ipairs(KEPT) do
        if kept == t then view.floor[t] = message end
    end

    if t == "denom" then view.denom = tonumber(message.value) or view.denom end
    if t == "menu" and message.open == false then view.floor.help = nil end

    C.page(s, seat, message)

    if t == "auto" then C.buttons(s, seat) end

    local hand = casino.machinePlay

    if t == "credits" and (message.from == "bill" or message.from == "ticket") then
        if not (hand and hand.fed(s.place.id, seat, message.from)) then C.feed(s, seat, message.from) end
    end

    if t == "notice" and hand then hand.noticed(s.place.id, seat, message.key) end

    if t == "print" then
        C.print(s, seat)

        if hand then hand.printed(s.place.id, seat) end
    end

    if t == "handpay" or t == "bank" or t == "credits" then
        hook(casino.machineBank, "touched", s)
    end
end)

AddEventHandler("gg_casino:client:seats", function(placeId)
    local s = drawn[placeId]

    if not s then return end

    local who = casino.seats.who(placeId)

    C.wake()

    for seat = 1, #s.seats do
        C.buttons(s, seat)

        if not who[seat] then C.takeTicket(s, seat) end
    end

    hook(casino.machineBank, "touched", s)
end)

AddEventHandler("onResourceStop", function(resource)
    if resource ~= GetCurrentResourceName() then return end

    for _, s in pairs(drawn) do
        if s.body and DoesEntityExist(s.body) then gg.target.removeEntity(s.body) end

        for seat in ipairs(s.seats) do C.takeTicket(s, seat) end
        for _, entity in pairs(s.props or {}) do P.delete(entity) end

        if s.strip then P.delete(s.strip.entity) end
    end
end)

function C.mine(round)
    return round and round.by == me()
end

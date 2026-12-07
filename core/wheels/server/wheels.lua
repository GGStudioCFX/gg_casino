casino = casino or {}

local W = casino.wheel
local P = casino.places
local F = casino.fair

casino.wheels = casino.wheels or {}

local S = casino.wheels

local wheels = {}
local stands = {}
S.stands = stands

local CLAIM_MS = 60000
local NEAR = 3.5

S.REACH = NEAR + 1.0

function S.staff(source)
    return source == 0 or IsPlayerAceAllowed(source, "command") or IsPlayerAceAllowed(source, "gg_casino.staff")
end

local function decode(text)
    if type(text) ~= "string" or text == "" then return nil end

    local ok, value = pcall(json.decode, text)

    return ok and value or nil
end

local function standOf(place)
    local stand = stands[place.id]

    if not stand then
        stand = { angle = tonumber(place.data and place.data.angle) or 0.0, nonce = 0, free = {}, shown = {} }
        stands[place.id] = stand
    end

    return stand
end

local LOOK_VERSION = 3

local function rowToWheel(row)
    local look = decode(row.look) or {}

    local wheel = W.cleanLook(look)

    wheel.id       = row.id
    wheel.owner    = row.owner
    wheel.label    = W.nameOf(row.label)
    wheel.price    = tonumber(row.price) or 0
    wheel.every    = tonumber(look.every) or 0
    wheel.staff    = look.staff == true
    wheel.boost    = look.boost == true
    wheel.segments = decode(row.segments) or {}
    wheel.spins    = tonumber(row.spins) or 0
    wheel.taken    = tonumber(row.taken) or 0
    wheel.paid     = tonumber(row.paid) or 0
    wheel.pay      = (look.pay == "cash" or look.pay == "bank" or look.pay == "item") and look.pay or "chips"
    wheel.daily    = look.daily == true
    wheel.off      = look.off == true or nil
    wheel.blip    = type(look.blip) == "table" and look.blip or nil
    wheel.pay_item = type(look.pay_item) == "string" and look.pay_item or nil
    wheel.limit    = (tonumber(look.limit) or 0) > 0 and math.floor(tonumber(look.limit)) or nil
    wheel.garage   = type(look.garage) == "string" and look.garage ~= "" and look.garage or nil

    if wheel.pay == "item" and not wheel.pay_item then wheel.pay = "chips" end

    for _, segment in ipairs(wheel.segments) do
        if type(segment) == "table" then W.filled(segment.prize) end
    end

    return wheel
end

S.fromRow = rowToWheel

function S.get(id)
    return wheels[tonumber(id)]
end

function S.load()
    functions.WaitForSchema(30000)

    for _, row in ipairs(MySQL.query.await("SELECT * FROM gg_studio_casino_wheels") or {}) do
        wheels[row.id] = rowToWheel(row)
    end
end

local function lookOf(wheel)
    local look = {
        v = LOOK_VERSION, every = wheel.every, staff = wheel.staff or nil, boost = wheel.boost or nil,
        pay = wheel.pay ~= "chips" and wheel.pay or nil, daily = wheel.daily or nil, off = wheel.off or nil, blip = wheel.blip,
        pay_item = wheel.pay == "item" and wheel.pay_item or nil, limit = wheel.limit, garage = wheel.garage,
    }

    for _, field in ipairs(W.LOOK_FIELDS) do look[field] = wheel[field] end

    return json.encode(look)
end

S.lookOf = lookOf

local KEPT = { "pay", "daily", "off", "blip", "pay_item", "limit", "garage" }

S.KEPT = KEPT

function S.create(def, owner, staff)
    local now = os.time()
    local wheel = {
        owner = owner, label = def.label, price = def.price, every = def.every, staff = staff == true,
        boost = def.boost == true, segments = def.segments, spins = 0, taken = 0, paid = 0,
    }

    for _, field in ipairs(KEPT) do wheel[field] = def[field] end

    for _, field in ipairs(W.LOOK_FIELDS) do wheel[field] = def[field] end

    wheel.id = MySQL.insert.await(
        "INSERT INTO gg_studio_casino_wheels (owner, label, price, segments, look, created_at, updated_at) VALUES (?, ?, ?, ?, ?, ?, ?)",
        { owner, wheel.label, wheel.price, json.encode(wheel.segments), lookOf(wheel), now, now }
    )

    if not wheel.id then return nil end

    wheels[wheel.id] = wheel

    return wheel
end

function S.update(wheel, def)
    wheel.label, wheel.price, wheel.every, wheel.segments = def.label, def.price, def.every, def.segments
    wheel.boost = def.boost == true

    for _, field in ipairs(KEPT) do wheel[field] = def[field] end
    for _, field in ipairs(W.LOOK_FIELDS) do wheel[field] = def[field] end

    MySQL.update.await(
        "UPDATE gg_studio_casino_wheels SET label = ?, price = ?, segments = ?, look = ?, updated_at = ? WHERE id = ?",
        { wheel.label, wheel.price, json.encode(wheel.segments), lookOf(wheel), os.time(), wheel.id }
    )

    if casino.podium and casino.podium.resend then casino.podium.resend(wheel) end
end

function S.delete(id)
    wheels[tonumber(id)] = nil
    MySQL.update.await("DELETE FROM gg_studio_casino_wheels WHERE id = ?", { tonumber(id) })
end

local function starterCar(data)
    if type(data) ~= "table" or data.casino == nil or tonumber(data.house) then return nil end

    local PD = casino.podium
    local ok, rows = pcall(function() local _, byId = casino.builder.casinos() return byId end)
    local row = ok and type(rows) == "table" and rows[tostring(data.casino)] or nil

    return PD and (PD.cleanCar(row and row.car) or PD.CAR) or nil
end

local function vehicleName(model)
    local ok, label = pcall(function() return gg.vehicles.label(model) end)
    return ok and type(label) == "string" and label ~= "" and label or model
end

local function templateOf(id)
    return casino.lucky.templateFor(id, true)
end

local function fromTemplate(id, starter, over)
    return casino.wheel.fromTemplate(id, starter, over, vehicleName)
end

function S.place(at, opts)
    opts = opts or {}

    local source = opts.def or W.starter(opts.segments, starterCar(opts.data))

    if not opts.def and source.segments[1] and source.segments[1].prize.kind == "vehicle" then
        local ok, label = pcall(function() return gg.vehicles.label(source.segments[1].prize.model) end)
        if ok and type(label) == "string" and label ~= "" then source.segments[1].label = label end
    end

    if opts.template ~= nil and not opts.def then
        local made = fromTemplate(opts.template, source, opts.row)

        if made then
            source = made
        else
            gg.print.warn(("Prize Wheels: no wheel template %s; the wheel gets the starter prizes"):format(tostring(opts.template)))
        end
    end

    if opts.boost ~= nil then source.boost = opts.boost == true end

    if type(opts.look) == "table" then
        for _, field in ipairs(W.LOOK_FIELDS) do
            if opts.look[field] ~= nil then source[field] = opts.look[field] end
        end
    end

    local def = W.clean(source, opts.staff ~= false)

    if not def then return nil, "the wheel did not pass its checks" end

    local wheel = S.create(def, opts.owner, opts.staff ~= false)

    if not wheel then return nil, "the database did not take the wheel" end

    local data = opts.data or {}

    data.wheel = wheel.id

    local place, why = P.add("prize_wheel", at, { owner = opts.owner, data = data, bucket = opts.bucket })

    if not place then S.delete(wheel.id) end

    return place, why
end

P.hooks.prize_wheel = {
    public = function(place)
        local stand = standOf(place)

        local wheel = S.get(place.data.wheel)
        local SL = casino.slips
        local venue = SL and SL.standsIn and select(2, SL.standsIn(place)) or nil

        return {
            wheel = W.public(S.payableWheel(place, wheel), wheel and function(index) return S.outOf(wheel, index) end or nil),
            angle = stand.angle,
            venue = type(venue) == "string" and venue or "",
        }
    end,

    moved = function(place)
        local stand = stands[place.id]

        if stand and stand.spin and S.landNow then S.landNow(place, stand) end
        if stand and stand.user then TriggerClientEvent("gg_casino:wheel:released", stand.user, place.id) end

        stands[place.id] = nil
    end,

    removed = function(place)
        local stand = stands[place.id]

        if stand and stand.spin and S.landNow then S.landNow(place, stand, true) end
        if stand and stand.user then TriggerClientEvent("gg_casino:wheel:released", stand.user, place.id) end

        stands[place.id] = nil

        if place.data.wheel then S.delete(place.data.wheel) end
    end,
}

local function spotOf(place)
    local spot = W.anchorsOf(S.get(place.data and place.data.wheel)).spot
    local h = math.rad(place.heading or 0.0)
    local c, s = math.cos(h), math.sin(h)

    return { x = place.x + spot.x * c - spot.y * s, y = place.y + spot.x * s + spot.y * c, z = place.z }
end

S.spotOf = spotOf

local function tell(source, key, status, ...)
    functions.Notify(source, key, status or "error", ...)
end

local bagged = {}

local function setBag(source, value)
    if not functions.Online(source) then return false end

    local ok, err = pcall(function() Player(source).state:set(W.SPIN_BAG, value, true) end)
    if not ok then gg.print.error(("Wheel spin bag for %s not set: %s"):format(tostring(source), tostring(err))) end

    return ok
end

local NEWS_RANGE = ((casino.lucky and casino.lucky.DESPAWN_RANGE) or 140.0) + 10.0

local function toNear(place, event, ...)
    local spot = { x = place.x, y = place.y, z = place.z }

    for _, player in ipairs(GetPlayers()) do
        local src = tonumber(player)

        if src and (not P.shownTo or P.shownTo(place, src)) and functions.Near(src, spot, NEWS_RANGE) then
            TriggerClientEvent(event, src, place.id, ...)
        end
    end
end

S.toNear = toNear

local function release(place, stand)
    if stand.user then TriggerClientEvent("gg_casino:wheel:released", stand.user, place.id) end

    if stand.user and not stand.spin then toNear(place, "gg_casino:wheel:free") end

    stand.user, stand.till, stand.seed, stand.commit = nil, nil, nil, nil
    stand.deal = nil
end

local lastSpin = {}

local function lastKey(key)
    return "gg_casino_wheel_last:" .. key
end

local function lastSpinOf(identifier, place)
    local key = identifier .. ":" .. place.id

    if lastSpin[key] == nil then
        local kept = GetResourceKvpInt(lastKey(key)) or 0

        if kept <= 0 then
            local row = MySQL.single.await("SELECT created_at FROM gg_studio_casino_log WHERE identifier = ? AND game = 'prize_wheel' AND place = ? ORDER BY id DESC LIMIT 1", { identifier, place.id })

            kept = row and tonumber(row.created_at) or 0

            if kept > 0 then SetResourceKvpInt(lastKey(key), kept) end
        end

        lastSpin[key] = kept
    end

    return lastSpin[key]
end

local function spunNow(identifier, place)
    local key = identifier .. ":" .. place.id
    local now = os.time()

    lastSpin[key] = now
    SetResourceKvpInt(lastKey(key), now)
end

local function dayStart(now)
    now = now or os.time()

    local zone = cfg.settings and cfg.settings.casino and cfg.settings.casino.time_zone
    local off = casino.hours and casino.hours.offsetOf(zone)

    if off and casino.limits and casino.limits.today then
        return casino.limits.today(now) * 86400 - off * 60
    end

    local today = os.date("*t", now)

    today.hour, today.min, today.sec = 0, 0, 0

    return os.time(today)
end

S.dayStart = dayStart

local function secondsLeft()
    local now = os.time()

    return math.max(0, dayStart(now) + 86400 - now)
end

local function freeKey(identifier)
    return "gg_casino_wheel_free:" .. identifier
end

local function hasFree(identifier)
    return (GetResourceKvpInt(freeKey(identifier)) or 0) < dayStart()
end

S.hasFree = hasFree

local function countToday(key)
    local day, count = (GetResourceKvpString(key) or ""):match("^(%d+):(%d+)$")

    if tonumber(day) ~= dayStart() then return 0 end

    return tonumber(count) or 0
end

local function addToday(key)
    SetResourceKvp(key, ("%d:%d"):format(dayStart(), countToday(key) + 1))
end

local function spinsKey(identifier, wheel)
    return ("gg_casino_wheel_spins:%s:%s"):format(identifier, tostring(wheel.id))
end

local function wonKey(wheel, index)
    return ("gg_casino_wheel_won:%s:%d"):format(tostring(wheel.id), index)
end

local function outOf(wheel, index)
    local segment = wheel and wheel.segments[index]

    if not segment then return true end
    if segment.stock ~= nil and segment.stock <= 0 then return true end
    if (segment.day_most or 0) > 0 and countToday(wonKey(wheel, index)) >= segment.day_most then return true end
    if S.biz and S.biz.itemOut and S.biz.itemOut(wheel, index) then return true end

    return false
end

S.outOf = outOf

local function liveOf(wheel)
    local live, changed, total = {}, false, 0

    for index, segment in ipairs(wheel.segments) do
        if outOf(wheel, index) then
            local copy = {}

            for key, value in pairs(segment) do copy[key] = value end

            copy.weight = 0
            live[index] = copy
            changed = true
        else
            live[index] = segment
            total = total + math.max(0, tonumber(segment.weight) or 0)
        end
    end

    if total <= 0 then return nil end

    return changed and live or wheel.segments
end

S.liveOf = liveOf

local function takeOne(wheel, index)
    local segment = wheel and wheel.segments[index]

    if not segment then return false end

    local shown = false

    if (segment.day_most or 0) > 0 then
        addToday(wonKey(wheel, index))
        shown = outOf(wheel, index)
    end

    if segment.stock ~= nil then
        segment.stock = math.max(0, segment.stock - 1)
        shown = true

        MySQL.update("UPDATE gg_studio_casino_wheels SET segments = ? WHERE id = ?", { json.encode(wheel.segments), wheel.id })
    end

    return shown
end

local function chipValue()
    return math.max(1, tonumber(cfg.settings.cage and cfg.settings.cage.chip_value) or 1)
end

local function itemName(item)
    local ok, label = pcall(function() return gg.items.label(item) end)
    return ok and type(label) == "string" and label ~= "" and label or tostring(item)
end

local function priceText(price, pay, item)
    if pay == "chips" then return tostring(price) end
    if pay == "item" then return ("%dx %s"):format(price, itemName(item)) end

    return casino.lucky.money(price)
end

local function freePlay(place)
    return casino.chips.free() and not (type(place.data) == "table" and place.data.biz)
end

local function bizOf(place)
    return type(place.data) == "table" and place.data.biz and S.biz or nil
end

local function mostOf(prize, depth)
    if type(prize) ~= "table" then return 0 end

    local kind = prize.kind

    if kind == "money" then return math.max(0, tonumber(prize.amount) or 0) end
    if kind == "chips" then return math.max(0, tonumber(prize.amount) or 0) * chipValue() end

    if kind == "mystery" then
        local most = 0

        if (depth or 0) < 4 then
            for _, entry in ipairs(prize.box or {}) do
                if type(entry) == "table" and (tonumber(entry.weight) or 0) > 0 then
                    most = math.max(most, mostOf(entry.prize, (depth or 0) + 1))
                end
            end
        end

        return most
    end

    local value = tonumber(prize.value) or 0

    if kind == "item" and value > 0 then return value * math.max(1, tonumber(prize.count) or tonumber(prize.amount) or 1) end
    if kind == "vehicle" and value > 0 then return value end

    return math.max(0, tonumber(prize.worth) or 0) * chipValue()
end

S.mostOf = mostOf

local function overLimit(place, wheel)
    local CO = casino.owners and casino.owners.cashout

    if not CO or not CO.keyOf or not CO.limitOf then return nil end

    local okKey, key = pcall(CO.keyOf, place)

    if not okKey or not key then return nil end

    local okLimit, limit = pcall(CO.limitOf, key)

    limit = okLimit and tonumber(limit) or 0

    if limit <= 0 then return nil end

    local top = nil
    local boostMost = 1

    if wheel.boost then
        for _, row in ipairs(casino.odds.BOOST) do boostMost = math.max(boostMost, row.mult) end
    end

    for _, segment in ipairs(wheel.segments or {}) do
        if (tonumber(segment.weight) or 0) > 0 then
            local amount = mostOf(segment.prize)

            if wheel.boost and casino.odds.boostable(segment) then amount = amount * boostMost end

            amount = math.floor(amount + 0.5)

            if amount > limit and (not top or amount > top) then top = amount end
        end
    end

    return top
end

local function dealOf(source, identifier, place, wheel, stand)
    if wheel.off then return nil, "wheel_closed" end

    local biz = bizOf(place)
    local refused, said = nil, nil

    if biz then refused, said = biz.refuse(place, wheel) end

    if refused then return nil, refused, said end

    if not biz then
        local over = overLimit(place, wheel)

        if over then return nil, "wheel_over_limit", casino.lucky.money(over) end
    end

    if stand.free[source] then return { free = true } end

    if not liveOf(wheel) then return nil, "wheel_sold_out" end

    if wheel.daily and hasFree(identifier) then return { free = true, daily = true } end

    if not freePlay(place) and wheel.every > 0 then
        local wait = lastSpinOf(identifier, place) + wheel.every - os.time()

        if wait > 0 then return nil, "wheel_wait", math.ceil(wait / 60) end
    end

    if not freePlay(place) and wheel.limit and countToday(spinsKey(identifier, wheel)) >= wheel.limit then
        return nil, "wheel_limit", casino.lucky.duration(secondsLeft())
    end

    if wheel.price > 0 then return { price = wheel.price, pay = wheel.pay or "chips", item = wheel.pay == "item" and wheel.pay_item or nil } end
    if wheel.daily then return nil, "wheel_daily_used", casino.lucky.duration(secondsLeft()) end

    return { free = true }
end

local function canPay(source, deal)
    if not deal.price then return true end

    if deal.pay == "chips" then return casino.chips.balance(source) >= deal.price end

    if deal.pay == "item" then
        local ok, count = pcall(gg.inventory.getCount, source, deal.item)

        return ok and (tonumber(count) or 0) >= deal.price
    end

    local ok, held = pcall(gg.framework.GetMoney, source, deal.pay)

    return ok and (tonumber(held) or 0) >= deal.price
end

local function takePay(source, deal)
    if deal.pay == "chips" then
        return casino.chips.take(source, deal.price) and deal.price or nil
    end

    if deal.pay == "item" then
        local ok, removed = pcall(gg.inventory.removeItem, source, { item = deal.item, count = deal.price })

        return ok and removed ~= false and removed ~= nil and 0 or nil
    end

    local ok, paid = pcall(gg.framework.RemoveMoney, source, deal.pay, deal.price, "casino-wheel")

    if not ok or paid == false then return nil end

    return math.floor(deal.price / chipValue() + 0.5)
end

local function payBack(source, place, deal)
    if not deal or not deal.price or deal.price < 1 then return end

    local biz = bizOf(place)

    if biz then
        if biz.refund then pcall(biz.refund, source, deal) end

        return
    end

    if deal.pay == "chips" then
        local id = type(place.data) == "table" and place.data.casino or nil
        local ok, origin = pcall(function() return id ~= nil and casino.chips.originOf and casino.chips.originOf(id) or nil end)
        pcall(casino.chips.add, source, deal.price, nil, ok and type(origin) == "table" and origin or nil)
    elseif deal.pay == "item" then
        pcall(gg.inventory.addItem, source, { item = deal.item, count = deal.price })
    else
        pcall(gg.framework.AddMoney, source, deal.pay, deal.price, "casino-wheel")
    end
end

local function noPay(deal)
    if deal.pay == "item" then return "wheel_no_ticket" end

    if deal.pay == "chips" then return tonumber(deal.price) == 1 and "wheel_no_chips_one" or "wheel_no_chips" end

    return "wheel_no_money"
end

local function closedFor(source)
    if not functions.CanPlay then return nil end

    local ok, allowed, why = pcall(functions.CanPlay, source, "prize_wheel")

    if ok and allowed == false then return why or "wheel_closed" end
end

local function barredFor(source, place)
    if not (casino.bans and casino.bans.refuses) then return nil end

    local ok, why, named = pcall(casino.bans.refuses, source, place)

    if ok and why then return why, named end
end

local function shortFor(place, deal)
    if bizOf(place) or not (casino.business and casino.business.refuse) then return nil end

    local stake = 0

    if deal and deal.price and deal.pay ~= "item" then
        stake = deal.pay == "chips" and deal.price or math.floor(deal.price / chipValue() + 0.5)
    end

    local ok, why = pcall(casino.business.refuse, place, stake)

    return ok and why or nil
end

local function costOf(deal)
    if not deal or not deal.price then return nil end

    return { price = deal.price, pay = deal.pay, item = deal.item }
end

local function shownOf(stand)
    stand.shown = stand.shown or {}

    return stand.shown
end

local function asShown(deal, seen)
    if not deal or not deal.price then return true end

    return type(seen) == "table" and seen.price ~= nil and deal.price <= seen.price and deal.pay == seen.pay and deal.item == seen.item
end

function S.status(source, placeId)
    local place = P.get(placeId)
    local wheel = place and place.kind == "prize_wheel" and S.get(place.data.wheel)
    local identifier = functions.Identifier(source)

    if not wheel or not identifier then return { closed = true } end

    local stand = standOf(place)

    if closedFor(source) or barredFor(source, place) then return { closed = true } end

    local deal, why, extra = dealOf(source, identifier, place, wheel, stand)

    if deal then shownOf(stand)[source] = costOf(deal) or false end

    if deal and shortFor(place, deal) then return { closed = true } end

    local busy = stand.spin ~= nil or (stand.user ~= nil and stand.user ~= source and GetGameTimer() < (stand.till or 0))
    local wait = nil

    if why == "wheel_wait" then wait = casino.lucky.duration((tonumber(extra) or 1) * 60) end
    if why == "wheel_daily_used" or why == "wheel_limit" then wait = extra end

    return {
        free   = deal and deal.free or false,
        daily  = deal and deal.daily or nil,
        again  = (deal and deal.free and stand.free[source] == true) or nil,
        price  = deal and deal.price or nil,
        pay    = deal and deal.pay or nil,
        item   = deal and deal.item or nil,
        cost   = deal and deal.price and priceText(deal.price, deal.pay, deal.item) or nil,
        wait   = wait,
        spent  = why == "wheel_daily_used" or nil,
        limit  = why == "wheel_limit" or nil,
        soldout = (why == "wheel_sold_out" or why == "wheel_over_limit" or (type(why) == "string" and why:sub(1, 14) == "bizwheel_short")) or nil,
        why    = type(why) == "string" and (why:sub(1, 15) == "bizwheel_short_" or why == "wheel_over_limit") and lang:get(why .. "_hub", extra) or nil,
        closed = why == "wheel_closed" or nil,
        busy   = busy or nil,
    }
end

gg.rpc.handle("wheel:status", { busy = false }, function(source, placeId)
    return S.status(source, tonumber(placeId))
end)

function S.claim(source, placeId)
    local place = P.get(placeId)

    if not place or place.kind ~= "prize_wheel" then return false, "wheel_gone" end

    local wheel = S.get(place.data.wheel)

    if not wheel then return false, "wheel_gone" end

    local stand = standOf(place)

    if stand.spin or (stand.user and stand.user ~= source and GetGameTimer() < (stand.till or 0)) then return false, "wheel_busy" end
    if not functions.Near(source, spotOf(place), S.REACH) then return false, "wheel_too_far" end

    local identifier = functions.Identifier(source)

    if not identifier then return false, "wheel_gone" end

    local closed = closedFor(source)

    if closed then return false, closed end

    local barred, named = barredFor(source, place)

    if barred then return false, barred, named end

    local deal, why, extra = dealOf(source, identifier, place, wheel, stand)

    if not deal then return false, why, extra end

    local short = shortFor(place, deal)

    if short then return false, short end

    local seen = shownOf(stand)[source]

    if seen ~= nil and not asShown(deal, seen or nil) then
        shownOf(stand)[source] = costOf(deal)

        return false, "wheel_price_changed", priceText(deal.price, deal.pay, deal.item)
    end

    if not canPay(source, deal) then return false, noPay(deal), priceText(deal.price, deal.pay, deal.item) end

    local again = stand.user == source and stand.seed ~= nil

    stand.user, stand.till = source, GetGameTimer() + CLAIM_MS
    stand.deal = costOf(deal)

    if not again then
        stand.seed = F.seed()
        stand.commit = F.commit(stand.seed)

        toNear(place, "gg_casino:wheel:ready", source)
    end

    return true, stand.commit, { free = deal.free or nil, daily = deal.daily, price = deal.price, pay = deal.pay, item = deal.item, cost = deal.price and priceText(deal.price, deal.pay, deal.item) or nil }
end

local opening = {}

local function settleGift(gift, given)
    if not gift.settle then return end

    local ok, err = pcall(gift.settle, given and casino.odds.worth(gift.prize) or 0)

    if not ok then gg.print.error(("A mystery gift's spin was not logged: %s"):format(tostring(err))) end
end

local function giveLater(source, identifier, prize)
    local gift = { source = source, identifier = identifier, prize = prize }

    opening[gift] = true

    SetTimeout(W.REVEAL_MS, function()
        if not opening[gift] then return end

        opening[gift] = nil

        local given = false
        local ok, err = pcall(function()
            local how

            given, how = casino.prizes.giveNow(source, identifier, prize)

            local on = functions.Online(source) and functions.Identifier(source) == identifier

            if on and how == "kept" then tell(source, "wheel_prize_kept", "info") end
            if on and not given then tell(source, "wheel_prize_failed", "error") end
        end)

        if not ok then gg.print.error(("A mystery gift was not given: %s"):format(tostring(err))) end

        settleGift(gift, given)
    end)

    return gift
end

AddEventHandler("onResourceStop", function(resource)
    if resource ~= GetCurrentResourceName() then return end

    local gifts = {}

    for gift in pairs(opening) do
        opening[gift] = nil
        gifts[#gifts + 1] = { gift, casino.prizes.giveNow(gift.source, gift.identifier, gift.prize, true) }
    end

    for _, done in ipairs(gifts) do settleGift(done[1], done[2]) end
end)

local SHOWN_NEAR = 150.0

local function shownPaint(place, model)
    model = type(model) == "string" and model:lower() or nil

    if not model then return nil end

    local here = vector3(place.x, place.y, place.z)
    local best, bestDist = nil, nil

    for _, other in pairs(P.all()) do
        local hook = (other.kind == "prize_podium" or other.kind == "prize_car") and P.hooks[other.kind] or nil

        if hook and hook.public and (other.bucket or 0) == (place.bucket or 0) then
            local ok, out = pcall(hook.public, other)
            local shows = ok and type(out) == "table" and out.car == model and tonumber(out.paint)
                and (other.kind == "prize_car" or out.prize == "vehicle")

            if shows then
                local dist = #(vector3(other.x, other.y, other.z) - here)

                if dist <= SHOWN_NEAR and (not bestDist or dist < bestDist) then best, bestDist = tonumber(out.paint), dist end
            end
        end
    end

    return best
end

S.shownPaint = shownPaint

local function dressed(place, wheel, prize)
    if type(prize) == "table" and prize.kind == "service" and casino.giftReceipts then return casino.giftReceipts.stamp(place, wheel, prize) end

    if type(prize) == "table" and prize.kind == "item" and not bizOf(place) then return casino.prizes.payable(prize) end

    if type(prize) == "table" and prize.kind == "chips" and not bizOf(place) then
        local id = type(place.data) == "table" and place.data.casino or nil
        local ok, origin = pcall(function() return id ~= nil and casino.chips.originOf and casino.chips.originOf(id) or nil end)
        if not ok or type(origin) ~= "table" then return prize end

        local out = {}

        for key, value in pairs(prize) do out[key] = value end

        out.origin = origin

        return out
    end

    if type(prize) ~= "table" or prize.kind ~= "vehicle" then return prize end

    local out = {}

    for key, value in pairs(prize) do out[key] = value end

    out.garage = wheel.garage
    out.paint = shownPaint(place, prize.model)

    return out
end

S.dressed = dressed

local function paidSegment(segment, prize)
    local out = {}

    for key, value in pairs(segment) do out[key] = value end

    local face = {}

    for key, value in pairs(type(segment.face) == "table" and segment.face or {}) do face[key] = value end

    face.text, face.icon = "", "auto"
    out.face, out.prize = face, prize
    out.label = casino.lucky.money(prize.amount)

    return out
end

function S.payableWheel(place, wheel)
    if type(wheel) ~= "table" or type(wheel.segments) ~= "table" or bizOf(place) then return wheel end

    local Z = casino.prizes
    local segments = nil

    for index, segment in ipairs(wheel.segments) do
        local prize = type(segment.prize) == "table" and segment.prize or nil
        local swapped = nil

        if prize and prize.kind == "item" and not Z.knows(prize.item) then
            swapped = paidSegment(segment, Z.payable(prize))
        elseif prize and prize.kind == "mystery" and type(prize.box) == "table" then
            local box = nil

            for at, entry in ipairs(prize.box) do
                local inner = type(entry) == "table" and entry.prize or nil

                if type(inner) == "table" and inner.kind == "item" and not Z.knows(inner.item) then
                    box = box or { table.unpack(prize.box) }
                    box[at] = paidSegment(entry, Z.payable(inner))
                end
            end

            if box then
                local gift = {}

                for key, value in pairs(prize) do gift[key] = value end

                gift.box = box
                swapped = {}

                for key, value in pairs(segment) do swapped[key] = value end

                swapped.prize = gift
            end
        end

        if swapped then
            segments = segments or { table.unpack(wheel.segments) }
            segments[index] = swapped
        end
    end

    if not segments then return wheel end

    local out = {}

    for key, value in pairs(wheel) do out[key] = value end

    out.segments = segments

    return out
end

local function sendWheel(wheel)
    for _, other in pairs(P.all()) do
        if other.kind == "prize_wheel" and type(other.data) == "table" and other.data.wheel == wheel.id then P.send(other) end
    end

    if casino.podium and casino.podium.resend then casino.podium.resend(wheel) end
end

S.sendWheel = sendWheel

local function land(place, stand, spin, now)
    local source = spin.by
    local wheel = S.get(place.data.wheel)

    stand.angle = spin.to % 360.0
    place.data.angle = stand.angle
    stand.spin = nil
    release(place, stand)

    if not wheel then return end

    local segment = spin.seg or wheel.segments[spin.segment] or { label = "?", prize = { kind = "nothing" } }
    local online = not now and functions.Online(source) and functions.Identifier(source) == spin.identifier
    local result = { kind = segment.prize.kind, worth = 0 }
    local prize = segment.prize
    local mult = spin.boost and spin.boost.segment == spin.segment and spin.boost.mult or nil
    local inner = nil
    local later = nil

    if mult then
        prize = {}

        for key, value in pairs(segment.prize) do prize[key] = value end

        prize.amount = math.floor((tonumber(prize.amount) or 0) * mult)
    end

    prize = dressed(place, wheel, prize)

    if spin.held and S.biz then prize = S.biz.paidAs(prize, wheel) end

    if spin.forfeit then
        result = { kind = segment.prize.kind, worth = 0 }
    elseif prize.kind == "mystery" then
        local entry, index = casino.prizes.open(prize, spin.draw, spin.segs, spin.segment)

        if entry then
            inner = { label = entry.label, kind = entry.prize.kind, icon = W.iconOf(entry.prize), index = index }
            result = { kind = "mystery", worth = casino.odds.worth(entry.prize) }

            local gift = dressed(place, wheel, entry.prize)

            if gift ~= entry.prize and gift.kind == "money" and entry.prize.kind == "item" then
                inner = { label = casino.lucky.money(gift.amount), kind = "money", icon = W.iconOf(gift), index = index }
            end

            if online then
                later = giveLater(source, spin.identifier, gift)
            elseif not casino.prizes.giveNow(source, spin.identifier, gift, now) then
                result.worth = 0
            end
        end
    elseif online then
        result = casino.prizes.give(source, prize, spin.draw)

        if result.again then stand.free[source] = true end

        if result.given == false then
            if prize.kind ~= "export" and prize.kind ~= "event" and casino.prizes.owe(spin.identifier, prize) then
                result.kept = true
                tell(source, "wheel_prize_kept", "info")
            else
                result.worth, result.failed = 0, true
                tell(source, "wheel_prize_failed", "error")
            end
        end
    else
        local given = casino.prizes.giveNow(source, spin.identifier, prize, now)

        result = { kind = prize.kind, worth = given and casino.odds.worth(prize) or 0, given = given and true or false }
    end

    if spin.held and S.biz then S.biz.landed(place, wheel, spin, result) end

    local out = nil

    if not spin.forfeit and not casino.chips.free() and (not spin.seg or wheel.segments[spin.segment] == spin.seg) then
        local changed = takeOne(wheel, spin.segment)

        if inner and inner.index and not segment.prize.box and takeOne(wheel, inner.index) then changed = true end

        if changed then
            out = {}

            for index in ipairs(wheel.segments) do
                if outOf(wheel, index) then out[#out + 1] = index end
            end

            sendWheel(wheel)

            if casino.wheelStudio and casino.wheelStudio.refresh then casino.wheelStudio.refresh() end
        end
    end

    local shown = segment.label

    if inner then shown = ("%s: %s"):format(segment.label, inner.label or "?") end
    if mult then shown = ("%s x%d"):format(segment.label, mult) end

    local landed = {
        segment = spin.segment,
        label   = mult and shown or segment.label,
        kind    = segment.prize.kind,
        size    = W.sizeOf({ segments = spin.segs or wheel.segments }, spin.segment, inner and inner.kind or segment.prize.kind, result.worth or 0),
        boost   = mult,
        inner   = inner,
        by      = not spin.forfeit and source or nil,
        forfeit = spin.forfeit and true or nil,
        failed  = result.failed or nil,
        seed    = spin.seed,
        lucky   = wheel.type == "lucky" or nil,
    }

    local onBag = not now and bagged[source] == spin.round
        and setBag(source, { id = place.id, sid = spin.round, spin = spin.public, landed = landed })

    if onBag then
        SetTimeout(W.BAG_KEEP_MS, function()
            if bagged[source] ~= spin.round then return end

            bagged[source] = nil
            setBag(source, nil)
        end)
    else
        if bagged[source] == spin.round then bagged[source] = nil end

        toNear(place, "gg_casino:wheel:landed", landed)
    end

    MySQL.update("UPDATE gg_studio_casino_places SET data = ? WHERE id = ?", { json.encode(place.data), place.id })

    if spin.identifier then spunNow(spin.identifier, place) end

    local function settle(worth)
        worth = math.floor(worth or 0)

        wheel.spins = wheel.spins + 1
        wheel.taken = wheel.taken + spin.paid
        wheel.paid = wheel.paid + worth

        MySQL.update("UPDATE gg_studio_casino_wheels SET spins = spins + 1, taken = taken + ?, paid = paid + ? WHERE id = ?", { spin.paid, worth, wheel.id })

        if not spin.identifier then return end

        local held = spin.held

        functions.Settle(spin.identifier, {
            round  = spin.round,
            game   = "prize_wheel",
            place  = place.id,
            stake  = held and 0 or spin.paid,
            payout = held and 0 or worth,
            dollars = not held and spin.cash or nil,
            noPoints = held and true or nil,
            detail = { segment = spin.segment, label = shown, inner = inner and inner.index or nil, seed = spin.seed, commit = spin.commit, nonce = spin.nonce, boost = spin.boost, pay = spin.pay, daily = spin.daily, forfeit = spin.forfeit, out = out and #out > 0 and out or nil, biz = held and { wheel = wheel.id, price = held.price, tickets = held.tickets, pay = held.pay } or nil },
        })

        if online and open and open.onSettle then pcall(open.onSettle, source, { game = "prize_wheel", place = place.id, round = spin.round, stake = held and 0 or spin.paid, payout = held and 0 or worth }) end

        if casino.log and not spin.forfeit and not result.failed then
            casino.log.prize(online and source or nil, spin.identifier, place, wheel.label, shown, inner and inner.kind or prize.kind, worth, held and wheel.owner or nil)
        end
    end

    if later then later.settle = settle else settle(result.worth) end
end

function S.spin(source, placeId, effort)
    local place = P.get(placeId)

    if not place or place.kind ~= "prize_wheel" then return false, "wheel_gone" end

    local wheel = S.get(place.data.wheel)
    local stand = standOf(place)

    if not wheel or #wheel.segments == 0 then return false, "wheel_gone" end
    if stand.spin or stand.paying then return false, "wheel_busy" end
    if stand.user ~= source or not stand.seed then return false, "wheel_not_yours" end
    if not functions.Near(source, spotOf(place), NEAR) then return false, "wheel_too_far" end

    local seed, commit = stand.seed, stand.commit
    effort = (effort == "low" or effort == "high") and effort or "med"

    local identifier = functions.Identifier(source)

    if not identifier then return false, "wheel_gone" end

    local closed = closedFor(source)

    if closed then return false, closed end

    local barred, named = barredFor(source, place)

    if barred then return false, barred, named end

    local deal, why, extra = dealOf(source, identifier, place, wheel, stand)

    if not deal then return false, why, extra end

    if not asShown(deal, stand.deal) then
        shownOf(stand)[source] = costOf(deal)

        return false, "wheel_price_changed", priceText(deal.price, deal.pay, deal.item)
    end

    local short = shortFor(place, deal)

    if short then return false, short end

    local live = liveOf(wheel)

    if not live then return false, "wheel_sold_out" end

    local respin = not deal.price and stand.free[source] == true
    local paid, payWith, daily = 0, nil, nil

    if deal.price then
        stand.paying = true

        local took = takePay(source, deal)

        stand.paying = nil

        if not took then return false, noPay(deal), priceText(deal.price, deal.pay, deal.item) end

        if stands[place.id] ~= stand then
            payBack(source, place, deal)

            return false, "wheel_gone"
        end

        paid, payWith = took, deal.pay
    elseif stand.free[source] then
        stand.free[source] = nil
    elseif deal.daily then
        SetResourceKvpInt(freeKey(identifier), os.time())
        daily = true
    end

    if wheel.limit and not respin and not freePlay(place) then addToday(spinsKey(identifier, wheel)) end

    local pull = W.effortOf(wheel, effort)

    stand.nonce = stand.nonce + 1

    local draw = F.stream(seed, identifier or tostring(source), stand.nonce)

    local boost = nil

    if wheel.boost then
        local candidates = {}

        for i, segment in ipairs(wheel.segments) do
            if casino.odds.boostable(segment) and (tonumber(live[i].weight) or 0) > 0 then candidates[#candidates + 1] = i end
        end

        if #candidates > 0 then
            local pick = candidates[F.int(draw, 1, #candidates)]
            local row = F.weighted(draw, casino.odds.BOOST, "weight")

            boost = { segment = pick, mult = row and row.mult or 2, label = wheel.segments[pick].label }
        end
    end

    local _, index = F.weighted(draw, live, "weight")

    index = index or 1

    local held = nil
    local biz = bizOf(place)

    if biz then
        held = biz.reserve(place, wheel, index, deal)

        if not held then
            biz.refund(source, deal)

            return false, "bizwheel_short"
        end
    end

    local wedge = W.wedges(wheel)[index]
    local target = wedge.from + (0.15 + draw() * 0.7) * wedge.width
    local lean = draw() - 0.5
    local from = stand.angle
    local ms = pull.ms + F.int(draw, 0, W.JITTER_MS)
    local grab = W.grabOf(wheel)
    local to = from + W.travelFor(grab, ms, (target - from) % 360.0, lean)

    local spin = {
        by = source, identifier = identifier, round = casino.rng.roundId(), segment = index, seg = wheel.segments[index], segs = live,
        from = from, to = to, ms = ms, grab = grab, draw = draw, seed = seed, commit = commit, nonce = stand.nonce, paid = paid,
        pay = payWith, daily = daily, boost = boost, held = held,
        cash = payWith ~= nil and payWith ~= "chips" and payWith ~= "item" and deal and deal.price or nil,
    }

    stand.spin = spin
    stand.seed = nil

    spin.at = GetGameTimer()
    spin.public = { from = from, to = to, ms = ms, grab = grab, effort = effort, by = source, boost = boost }
    bagged[source] = spin.round

    setBag(source, { id = place.id, sid = spin.round, spin = spin.public })

    SetTimeout(ms + 250, function()
        if stands[place.id] ~= stand or stand.spin ~= spin then return end

        local ok, err = pcall(land, place, stand, spin)

        if not ok then
            stand.spin = nil
            gg.print.error(("Wheel %d did not land: %s"):format(place.id, tostring(err)))
        end
    end)

    return true
end

function S.landNow(place, stand, gone)
    local spin = stand.spin

    if not spin or (gone and bizOf(place)) then return end

    local ok, err = pcall(land, place, stand, spin)

    if not ok then
        stand.spin = nil
        gg.print.error(("Wheel %d did not land as it was moved: %s"):format(place.id, tostring(err)))
    end
end

AddEventHandler("onResourceStop", function(resource)
    if resource ~= GetCurrentResourceName() then return end

    for id, stand in pairs(stands) do
        local spin = stand.spin
        local place = spin and P.get(id)

        if place then
            local ok, err = pcall(land, place, stand, spin, true)

            if not ok then gg.print.error(("Wheel %d did not land on stop: %s"):format(id, tostring(err))) end
        end
    end

    for source in pairs(bagged) do setBag(source, nil) end

    bagged = {}
end)

if casino.stepOff then
    casino.stepOff.add("wheel", function(source, why)
        local hit = false

        for _, stand in pairs(stands) do
            local spin = stand.spin

            if spin and spin.by == source and not spin.forfeit then
                spin.forfeit = why or true
                hit = true
            end
        end

        return hit
    end, function(source)
        for id, stand in pairs(stands) do
            local place = stand.user == source and not stand.spin and P.get(id)

            if place then release(place, stand) end
        end
    end)
end

function S.resetAll()
    for id, stand in pairs(stands) do
        local place = P.get(id)

        stand.spin = nil

        if place then release(place, stand) end
    end
end

local asks = {}
local ASK_BURST, ASK_PER_SECOND = 10, 2

local function mayAsk(source)
    local now = GetGameTimer()
    local a = asks[source] or { left = ASK_BURST, at = now }

    a.left = math.min(ASK_BURST, a.left + (now - a.at) * ASK_PER_SECOND / 1000)
    a.at = now
    asks[source] = a

    if a.left < 1 then return false end

    a.left = a.left - 1

    return true
end

RegisterNetEvent("gg_casino:wheel:claim", function(placeId)
    local source = source
    if not mayAsk(source) then
        TriggerClientEvent("gg_casino:wheel:claimed", source, placeId, false, nil, nil)

        return
    end
    local ok, answer, extra = S.claim(source, placeId)

    if not ok then tell(source, answer, "error", extra) end

    CreateThread(function() casino.prizes.payOwed(source, functions.Identifier(source)) end)
    TriggerClientEvent("gg_casino:wheel:claimed", source, placeId, ok, ok and answer or nil, ok and extra or nil)
end)

RegisterNetEvent("gg_casino:wheel:spin", function(placeId, effort)
    local source = source
    local ok, why, extra = S.spin(source, placeId, tostring(effort))

    if not ok then
        tell(source, why, "error", extra)

        local place = P.get(tonumber(placeId))
        local stand = place and place.kind == "prize_wheel" and stands[place.id]

        if stand and stand.user == source and not stand.spin and not stand.paying then
            release(place, stand)
        else
            TriggerClientEvent("gg_casino:wheel:released", source, placeId)
        end
    end
end)

RegisterNetEvent("gg_casino:wheel:release", function(placeId)
    local source = source
    local place = P.get(placeId)

    if not place or place.kind ~= "prize_wheel" then return end

    local stand = standOf(place)

    if stand.user == source and not stand.spin and not stand.paying then release(place, stand) end
end)

RegisterNetEvent("gg_casino:wheel:want", function(placeId)
    local source = source
    local place = P.get(placeId)

    if not place or place.kind ~= "prize_wheel" then return end

    local stand = standOf(place)
    local spin = stand.spin
    local answer = { angle = stand.angle, held = stand.user ~= nil }

    if spin and spin.at and bagged[spin.by] == spin.round then
        answer.by, answer.sid, answer.elapsed = spin.by, spin.round, GetGameTimer() - spin.at
    end

    TriggerClientEvent("gg_casino:wheel:join", source, place.id, answer)
end)

AddEventHandler("playerDropped", function()
    local source = source

    bagged[source] = nil
    asks[source] = nil

    for id, stand in pairs(stands) do
        if stand.user == source and not stand.spin then
            local place = P.get(id)

            if place then release(place, stand) end
        end

        stand.free[source] = nil
        if stand.shown then stand.shown[source] = nil end
    end
end)

local function mayEdit(source, wheel)
    if S.staff(source) then return true end

    return wheel.owner ~= nil and wheel.owner == functions.Identifier(source)
end

local editing = {}

local ITEMS_MOST = 3000

local function itemList()
    local ok, all = pcall(gg.inventory.getItemTable)

    if not ok or type(all) ~= "table" then return {} end

    local out = {}

    for key, data in pairs(all) do
        local item = type(key) == "string" and key or type(data) == "table" and data.name or nil

        if type(item) == "string" and item ~= "" then
            local label = type(data) == "table" and type(data.label) == "string" and data.label or item

            out[#out + 1] = { name = item, label = label, image = W.imageOf(item) }
        end
    end

    table.sort(out, function(a, b) return a.label:lower() < b.label:lower() end)
    for index = #out, ITEMS_MOST + 1, -1 do out[index] = nil end

    return out
end

S.itemList = itemList

local function unknownItem(segments)
    local ok, all = pcall(gg.inventory.getItemTable)

    if not ok or type(all) ~= "table" or next(all) == nil then return nil end

    local function known(name)
        local found, item = pcall(gg.inventory.getItemTable, name)

        return found and item ~= nil and item ~= false
    end

    for _, segment in ipairs(segments or {}) do
        local prize = segment.prize or {}
        local list = prize.kind == "mystery" and prize.box or { { prize = prize } }

        for _, entry in ipairs(list or {}) do
            local inner = entry.prize or {}

            if inner.kind == "item" and not known(inner.item) then return tostring(inner.item) end
        end
    end
end

S.unknownItem = unknownItem

RegisterNetEvent("gg_casino:wheel:edit", function(placeId)
    local source = source
    local place = P.get(placeId)

    if not place or place.kind ~= "prize_wheel" then return end

    local wheel = S.get(place.data.wheel)

    if bizOf(place) then return tell(source, "bizwheel_use_app", "error") end
    if not wheel or not mayEdit(source, wheel) then return tell(source, "wheel_not_yours", "error") end

    local holder = editing[wheel.id]

    if holder and holder ~= source and functions.Online(holder) then return tell(source, "wheel_being_edited", "error") end

    editing[wheel.id] = source

    local staff = S.staff(source)
    local def = W.cleanLook(wheel)

    def.label, def.price, def.every, def.boost, def.segments = wheel.label, wheel.price, wheel.every, wheel.boost, wheel.segments
    def.pay = wheel.pay
    def.lucky = nil

    TriggerLatentClientEvent("gg_casino:wheel:editing", source, 256 * 1024, place.id, def, {
        staff     = staff,
        least     = 1,
        most      = W.mostOf(wheel),
        chipValue = math.max(1, tonumber(cfg.settings.cage and cfg.settings.cage.chip_value) or 1),
        stats     = { spins = wheel.spins, taken = wheel.taken, paid = wheel.paid },
    }, {
        looks     = W.LOOKS,
        templates = W.readyWheels(),
        items     = staff and itemList() or nil,
    })
end)

RegisterNetEvent("gg_casino:wheel:editDone", function(placeId)
    local source = source
    local place = P.get(placeId)
    local wheel = place and place.kind == "prize_wheel" and S.get(place.data.wheel)

    if wheel and editing[wheel.id] == source then editing[wheel.id] = nil end
end)

RegisterNetEvent("gg_casino:wheel:save", function(placeId, def)
    local source = source
    local place = P.get(placeId)

    if not place or place.kind ~= "prize_wheel" then return end

    local wheel = S.get(place.data.wheel)

    if bizOf(place) then return tell(source, "bizwheel_use_app", "error") end
    if not wheel or not mayEdit(source, wheel) then return tell(source, "wheel_not_yours", "error") end

    local stand = stands[place.id]

    if stand and (stand.spin or stand.paying) then
        return TriggerClientEvent("gg_casino:wheel:saved", source, place.id, false, lang:get("wheel_busy"))
    end

    local staff = S.staff(source)

    if type(def) == "table" then
        def.lucky = wheel.lucky

        for _, field in ipairs(KEPT) do
            if def[field] == nil then def[field] = wheel[field] end
        end

        if type(def.segments) == "table" then
            for index, segment in ipairs(def.segments) do
                local was = wheel.segments[index]

                if type(segment) == "table" and segment.face == nil and was and was.face then
                    local face = {}

                    for key, value in pairs(was.face) do face[key] = value end

                    if segment.label ~= was.label then face.text = nil end

                    segment.face = face
                end

                if type(segment) == "table" and was and segment.label == was.label then
                    if segment.stock == nil then segment.stock = was.stock end
                    if segment.day_most == nil then segment.day_most = was.day_most end
                end
            end
        end
    end

    local clean, why = W.clean(def, staff)

    if not clean then
        return TriggerClientEvent("gg_casino:wheel:saved", source, place.id, false, lang:get(why))
    end

    local missing = unknownItem(clean.segments)

    if missing then
        return TriggerClientEvent("gg_casino:wheel:saved", source, place.id, false, lang:get("wheel_unknown_item", missing))
    end

    local rules = staff and { least = 1, most = W.mostOf(clean), leastPrice = 0 } or { least = 1, most = W.mostOf(clean) }

    local ok, key = casino.odds.check(clean.segments, clean.price, rules, clean.boost)

    if ok then
        local again = 0

        for _, segment in ipairs(clean.segments) do
            if segment.prize.kind == "respin" then again = again + 1 end
        end

        if again == #clean.segments then ok, key = false, "wheel_all_respin" end
    end

    if not ok then
        return TriggerClientEvent("gg_casino:wheel:saved", source, place.id, false, lang:get(key))
    end

    S.update(wheel, clean)
    editing[wheel.id] = nil

    P.send(place)
    TriggerClientEvent("gg_casino:wheel:saved", source, place.id, true)

    local shown = W.public(clean)

    pcall(function() exports.gg_lib:ggAction("casino.wheel", {
        source = source, name = functions.PlayerName(source), identifier = functions.Identifier(source) or "",
        wheel = wheel.id, label = wheel.label, ret = math.floor((shown and shown.ret or 0) * 100 + 0.5),
    }) end)
end)

CreateThread(S.load)

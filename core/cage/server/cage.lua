casino = casino or {}

local CG = casino.cage
local P = casino.places
local SL = casino.slips
local L = casino.limits

local windows = {}
local busy = {}
local holding = {}

CG.MOST = { buy = 0, sell = 0, kiosk = 0 }

local ACTS = {
    cage     = { chips_buy = true, chips_pick = true, chips_sell = true, slip_buy = true, slip_redeem = true, slips_redeem_all = true, held_collect = true },
    kiosk    = { slip_buy = true, slip_redeem = true, slips_redeem_all = true, change = true },
    counting = { dirty_in = true, dirty_back = true },
}

local MONEY_IN = { chips_buy = true, chips_pick = true, slip_buy = true, dirty_in = true }

local function puttingIn(act, as)
    return MONEY_IN[act] == true or (act == "slip_redeem" and as == "chips")
end

local function barredCashOut()
    return (cfg.settings.cage or {}).barred_cash_out ~= false
end

P.hooks = P.hooks or {}
P.hooks.cage = P.hooks.cage or {}
P.hooks.cage.public = function(place)
    local data = type(place.data) == "table" and place.data or {}

    if data.counter ~= true then return nil end

    local top = tonumber(data.top)

    if top and (top < CG.TOP_RANGE[1] or top > CG.TOP_RANGE[2]) then top = nil end

    local seat = tonumber(data.seat)

    if seat and (seat < CG.SEAT_RANGE[1] or seat > CG.SEAT_RANGE[2]) then seat = nil end

    return { counter = true, top = top, seat = seat, dressed = data.dressed == true or nil }
end

local SLIP_REFUSED = {
    spent = "cage_slip_spent", void = "cage_slip_spent", unknown = "cage_slip_spent", expired = "slip_expired",
    elsewhere = "slip_elsewhere", gone = "cage_no_slip", busy = "cage_busy", unpaid = "cage_no_room",
}

local function whole(value)
    local n = math.tointeger(math.floor(tonumber(value) or 0))

    return n and math.max(0, n) or 0
end

local function settingsOf()
    return cfg.settings.cage or {}
end

local function setting(key, default)
    local value = settingsOf()[key]

    if value == nil then return default end

    return value
end

local function commas(value)
    return CG.commas(value)
end

local function accountOk(account)
    local from = setting("pay_from", "both")

    return (account == "cash" or account == "bank") and (from == "both" or from == account)
end

local function payTo(account)
    local from = setting("pay_from", "both")

    if from == "both" then return account == "bank" and "bank" or "cash" end

    return from == "bank" and "bank" or "cash"
end

local function held(source, account)
    local ok, amount = pcall(gg.framework.GetMoney, source, account)

    return ok and whole(amount) or 0
end

local function take(source, account, dollars)
    local ok, paid = pcall(gg.framework.RemoveMoney, source, account, dollars, "casino-cage")

    return ok and paid ~= false
end

local function give(source, account, dollars)
    local ok, paid = pcall(gg.framework.AddMoney, source, account, dollars, "casino-cage")

    return ok and paid ~= false
end

local function fail(key, ...)
    return { ok = false, key = key, args = { ... } }
end

local function done(key, extra, ...)
    local result = extra or {}

    result.ok, result.key, result.args = true, key, { ... }

    return result
end

local function log(identifier, place, act, account, cash, chips, fee, slip)
    MySQL.insert(
        "INSERT INTO gg_studio_casino_cage (identifier, place, kind, act, account, cash, chips, fee, slip, created_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
        { identifier, place.id, place.kind, act, account or "", whole(cash), whole(chips), whole(fee), slip or "", os.time() }
    )

    if whole(fee) > 0 and casino.business and casino.business.fee then pcall(casino.business.fee, place, whole(fee)) end

    if casino.gamblers and casino.gamblers.cage then pcall(casino.gamblers.cage, identifier, place.id, act, account, whole(cash)) end
end

local function report(name, source, identifier, dollars, method, place, chipsMoved, extra)
    local LOG = casino.log

    if not LOG then return end

    local data = extra or {}
    local after = chipsMoved and LOG.chipsOf(source)

    data.identifier, data.amount, data.method = identifier, whole(dollars), method
    data.casino = LOG.casinoOf(place)
    data.chips = after and LOG.change(after - chipsMoved, after) or nil

    LOG.money(name, source, data)
end

local function kindsOf(source)
    local list, out = casino.chips.kinds(), {}

    if #list == 0 or casino.chips.free() then return out end

    local value, counts = SL.chipValue(), {}

    if casino.chipKinds.single() ~= nil then
        counts[list[1].units] = whole(casino.chips.balance(source))
    else
        for _, entry in ipairs(casino.chips.held(source) or {}) do counts[entry.units] = entry.count end
    end

    for _, kind in ipairs(list) do
        out[#out + 1] = {
            units = kind.units, dollars = kind.units * value, held = counts[kind.units] or 0,
            color = type(kind.color) == "string" and kind.color or setting("chip_color", "#1A1A1A"),
        }
    end

    return out
end

local function dirtyWhere(source, place)
    local WA = casino.washing

    if not WA or not WA.carries or not WA.on() then return false end

    local here = SL.standsIn(place.id)
    local found = false

    for _, other in pairs(P.all()) do
        if other.kind == "counting" and SL.standsIn(other.id) == here then
            found = true

            break
        end
    end

    return found and WA.carries(source) > 0
end

function CG.walletOf(source, place)
    local row = functions.ProfileOf(source)
    local tier = row and casino.tierOf and casino.tierOf(tonumber(row.points) or 0)
    local heldNow, collectNow = casino.payouts.heldOf(row)
    local slips, total, count = {}, 0, 0

    for _, slip in ipairs(SL.carried(source)) do
        total, count = total + slip.amount, count + 1

        if #slips < 8 then slips[#slips + 1] = { id = slip.id, amount = slip.amount } end
    end

    return {
        kind = place.kind, cash = held(source, "cash"), bank = held(source, "bank"), chips = whole(casino.chips.balance(source)),
        free = casino.chips.free(), kinds = kindsOf(source), slipCount = count,
        slips = slips, slipTotal = total, value = SL.chipValue(), fee = whole(setting("cashout_fee", 0)),
        from = setting("pay_from", "both"), slipChips = true, item = SL.item() ~= nil,
        points = row and whole(row.points) or 0, tier = tier and tier.label or nil,
        buyLeft = L.left("bought", row), cashLeft = L.left("cashed", row),
        held = heldNow, collect = collectNow,
        dirty = place.kind == "counting" and casino.washing and casino.washing.walletOf(source, row) or nil,
        dirtyWhere = place.kind == "cage" and dirtyWhere(source, place) or nil,
        kioskMax = CG.MOST.kiosk, buyMax = CG.MOST.buy, sellMax = CG.MOST.sell,
        casino = select(2, SL.venue(place.id)),
    }
end

local function hold(source, account, dollars)
    local token = { source = source, account = account, dollars = dollars }

    holding[token] = true

    return token
end

local DO = {}

local function overBuyin(source)
    local left = L.left("bought", functions.ProfileOf(source))

    if not left or left < 1 then return fail("cage_buyin_limit") end

    return fail("cage_buyin_left", lang.money(left))
end

local function buyChips(source, place, identifier, account, chips, dollars, hand)
    local most = CG.MOST.buy

    if most > 0 and dollars > most then return fail("cage_over_max", lang.money(most)) end
    if held(source, account) < dollars then return fail(account == "bank" and "cage_no_bank" or "cage_no_cash") end

    local counted, day = L.count("bought", identifier, dollars)

    if not counted then return overBuyin(source) end

    if not take(source, account, dollars) then
        L.undo("bought", identifier, dollars, day)

        return fail(account == "bank" and "cage_no_bank" or "cage_no_cash")
    end

    local token = hold(source, account, dollars)
    local given = hand()

    holding[token] = nil

    if not given then
        give(source, account, dollars)
        L.undo("bought", identifier, dollars, day)

        return fail("cage_no_room")
    end

    log(identifier, place, "chips_buy", account, dollars, chips, 0, nil)
    report("casino.buyin", source, identifier, dollars, "cage-" .. account, place, dollars)

    return nil
end

function DO.chips_buy(source, place, identifier, amount, account)
    account = account == "bank" and "bank" or "cash"

    if not accountOk(account) then return fail("cage_no_account") end

    local value = SL.chipValue()
    local chips = whole(amount) // value
    local kinds = casino.chips.kinds()

    if #kinds > 0 then chips = chips - select(2, casino.chipKinds.make(chips, kinds)) end

    local dollars = chips * value

    if chips < 1 then return fail("cage_too_small", lang.money((kinds[1] and kinds[1].units or 1) * value)) end

    local refused = buyChips(source, place, identifier, account, chips, dollars, function() return casino.chips.add(source, chips) end)
    if refused then return refused end

    return done("cage_chips_bought", { chips = chips, cash = dollars, account = account }, commas(chips), lang.money(dollars))
end

function DO.chips_pick(source, place, identifier, count, account, units)
    account = account == "bank" and "bank" or "cash"

    if not accountOk(account) then return fail("cage_no_account") end

    count, units = whole(count), whole(units)

    local kind

    for _, entry in ipairs(casino.chips.kinds()) do
        if entry.units == units then kind = entry break end
    end

    if not kind then return fail("cage_no_kind") end

    local value = SL.chipValue()

    if count < 1 then return fail("cage_too_small", lang.money(units * value)) end

    if count > held(source, account) // (units * value) then return fail(account == "bank" and "cage_no_bank" or "cage_no_cash") end

    local chips = count * units
    local dollars = chips * value
    local refused = buyChips(source, place, identifier, account, chips, dollars, function() return casino.chips.addParts(source, { [units] = count }) end)
    if refused then return refused end

    return done("cage_chips_picked", { chips = chips, count = count, cash = dollars, account = account }, commas(count), lang.money(units * value), lang.money(dollars))
end

function DO.chips_sell(source, place, identifier, amount, account)
    account = payTo(account)

    local balance = whole(casino.chips.balance(source))
    local chips = amount == "all" and balance or whole(amount)

    if chips < 1 or chips > balance then return fail("cage_no_chips") end

    local gross = chips * SL.chipValue()
    local fee = gross * math.min(50, whole(setting("cashout_fee", 0))) // 100
    local paid = gross - fee
    local most = CG.MOST.sell

    if most > 0 and gross > most then return fail("cage_over_max", lang.money(most)) end
    if not casino.chips.take(source, chips) then return fail("cage_no_chips") end

    local token = { source = source, identifier = identifier, chips = chips, mark = {} }

    holding[token] = true

    local went, now, kept = casino.payouts.pay(source, identifier, paid, account, "casino-cage", { quiet = true, tally = true, mark = token.mark })

    holding[token] = nil

    if not went then
        casino.chips.add(source, chips)

        return fail("cage_failed")
    end

    log(identifier, place, "chips_sell", account, now, chips, fee, nil)

    if now > 0 or kept > 0 then
        report("casino.cashout", source, identifier, now, "chips-" .. account, place, -gross, { held = kept > 0 and kept or nil, fee = fee > 0 and fee or nil })
    end

    if kept > 0 then
        return done("cage_chips_cashed_held", { chips = chips, cash = now, held = kept, fee = fee, account = account }, commas(chips), lang.money(now), lang.money(kept))
    end

    if fee > 0 then return done("cage_chips_cashed_fee", { chips = chips, cash = paid, fee = fee, account = account }, commas(chips), lang.money(paid), lang.money(fee)) end

    return done("cage_chips_cashed", { chips = chips, cash = paid, account = account }, commas(chips), lang.money(paid))
end

function DO.slip_buy(source, place, identifier, amount, account)
    account = account == "bank" and "bank" or "cash"

    if place.kind == "kiosk" and account ~= "bank" then return fail("cage_no_account") end
    if place.kind ~= "kiosk" and not accountOk(account) then return fail("cage_no_account") end
    if not SL.item() then return fail("cage_no_slips") end

    local dollars = whole(amount)
    local most = place.kind == "kiosk" and CG.MOST.kiosk or CG.MOST.buy

    if dollars < 1 then return fail("cage_too_small", lang.money(1)) end
    if most > 0 and dollars > most then return fail("cage_over_max", lang.money(most)) end
    if held(source, account) < dollars then return fail(account == "bank" and "cage_no_bank" or "cage_no_cash") end

    local counted, day = L.count("bought", identifier, dollars)

    if not counted then return overBuyin(source) end

    if not take(source, account, dollars) then
        L.undo("bought", identifier, dollars, day)

        return fail(account == "bank" and "cage_no_bank" or "cage_no_cash")
    end

    local token = hold(source, account, dollars)
    local number = SL.print(source, identifier, dollars, dollars // SL.chipValue(), { kind = place.kind, game = place.kind, place = place.id })

    holding[token] = nil

    if not number then
        give(source, account, dollars)
        L.undo("bought", identifier, dollars, day)

        return fail("cage_no_room")
    end

    log(identifier, place, "slip_buy", account, dollars, 0, 0, number)
    report("casino.buyin", source, identifier, dollars, place.kind .. "-slip", place, nil, { slip = SL.pretty and SL.pretty(number) or tostring(number) })

    return done("cage_slip_printed", { cash = dollars, account = account, slip = { id = number, amount = dollars } }, lang.money(dollars))
end

function DO.slip_redeem(source, place, identifier, number, as)
    as = (as == "chips" or as == "bank") and as or "cash"

    if place.kind == "kiosk" and as ~= "cash" then return fail("cage_no_account") end

    local account = as ~= "chips" and place.kind ~= "kiosk" and payTo(as) or "cash"
    if not SL.item() then return fail("cage_no_slips") end

    local carried = SL.carried(source)
    local slip

    for _, entry in ipairs(carried) do
        if number == nil or entry.id == tostring(number) then slip = entry break end
    end

    if not slip then return fail("cage_no_slip") end

    local dollars = SL.peek(slip.id) or slip.amount
    local most = place.kind == "kiosk" and CG.MOST.kiosk or CG.MOST.sell

    if most > 0 and dollars > most then return fail("cage_over_max", lang.money(most)) end

    local value = SL.chipValue()
    local chips, rest = 0, 0
    local now, kept = 0, 0

    local paid, why = SL.redeem(source, slip.id, { kind = place.kind, place = place.id }, as, function(amount, mark)
        if as ~= "chips" then
            local went

            went, now, kept = casino.payouts.pay(source, identifier, amount, account, "casino-cage", { quiet = true, tally = true, mark = mark })

            return went
        end

        chips, rest = amount // value, amount % value

        if chips > 0 and not casino.chips.add(source, chips) then return false end

        mark.account, mark.due = "cash", rest

        if rest > 0 then give(source, "cash", rest) end

        mark.paid = true

        return true
    end)

    if not paid then return fail(SLIP_REFUSED[why] or "cage_failed") end

    log(identifier, place, "slip_redeem", as == "chips" and "chips" or account, as == "chips" and rest or now, chips, 0, slip.id)

    local printed = SL.pretty and SL.pretty(slip.id) or tostring(slip.id)

    if as ~= "chips" then
        if now > 0 or kept > 0 then
            report("casino.cashout", source, identifier, now, place.kind .. "-slip-" .. account, place, nil, { held = kept > 0 and kept or nil, slip = printed })
        end

        if kept > 0 then
            return done("cage_slip_paid_held", { cash = now, held = kept, account = account, slip = { id = slip.id, amount = paid } }, lang.money(now), lang.money(kept))
        end

        return done("cage_slip_paid", { cash = paid, account = account, slip = { id = slip.id, amount = paid } }, lang.money(paid))
    end

    report("casino.buyin", source, identifier, paid, "slip-chips", place, chips * value, { slip = printed })

    return done("cage_slip_chips", { chips = chips, cash = rest, slip = { id = slip.id, amount = paid } }, commas(chips))
end

function DO.slips_redeem_all(source, place, identifier, _, account)
    if not SL.item() then return fail("cage_no_slips") end

    local carried = SL.carried(source)

    if #carried == 0 then return fail("cage_no_slip") end

    local count, total, kept, refused = 0, 0, 0, nil

    for _, slip in ipairs(carried) do
        local r = DO.slip_redeem(source, place, identifier, slip.id, account == "bank" and "bank" or "cash")

        if r.ok then
            count, total, kept = count + 1, total + (r.cash or 0), kept + (r.held or 0)
        else
            refused = refused or r
        end
    end

    if count == 0 then return refused end

    local result = { cash = total, count = count, held = kept > 0 and kept or nil }

    if kept > 0 and not refused then return done("cage_slips_paid_held", result, commas(count), lang.money(total), lang.money(kept)) end

    if refused then
        return done("cage_slips_paid_some", result, commas(count), lang.money(total), lang:get(refused.key, table.unpack(refused.args or {})))
    end

    return done("cage_slips_paid", result, commas(count), lang.money(total))
end

function DO.held_collect(source, place, identifier, _, account)
    account = payTo(account)

    local paid, left = casino.payouts.collect(source, identifier, account, "casino-cage")

    if not paid then
        if left == "none" then return fail("cage_held_none") end
        if left == "day" then return fail("cage_held_day", lang.money(casino.payouts.limit())) end
        if left == "busy" then return fail("cage_busy") end

        return fail("cage_failed")
    end

    log(identifier, place, "held_collect", account, paid, 0, 0, nil)
    report("casino.cashout", source, identifier, paid, "held-" .. account, place, nil, { held = left > 0 and left or nil })

    if left > 0 then return done("cage_held_collected_some", { cash = paid, held = left, account = account }, lang.money(paid), lang.money(left)) end

    return done("cage_held_collected", { cash = paid, account = account }, lang.money(paid))
end

function DO.dirty_in(source, place, identifier, amount)
    local gross, net, extra = casino.washing.handIn(source, identifier, amount)

    if not gross then return fail(net, extra) end

    log(identifier, place, "dirty_in", "dirty", gross, 0, 0, nil)

    if casino.log then
        casino.log.money("casino.dirty", source, { identifier = identifier, kind = "handed in", amount = whole(gross), washing = casino.log.dollars(net) .. " on the tab", casino = casino.log.casinoOf(place) })
    end

    return done("cage_dirty_taken", { cash = gross, washing = net }, lang.money(gross), lang.money(net))
end

function DO.dirty_back(source, place, identifier)
    local given, why = casino.washing.takeBack(source, identifier)

    if not given then return fail(why) end

    log(identifier, place, "dirty_back", "dirty", given, 0, 0, nil)

    if casino.log then
        casino.log.money("casino.dirty", source, { identifier = identifier, kind = "given back", amount = whole(given), casino = casino.log.casinoOf(place) })
    end

    return done("cage_dirty_back_done", { cash = given }, lang.money(given))
end

function DO.change(source, place, identifier)
    local cash = held(source, "cash")
    local bill

    for _, note in ipairs(CG.NOTES) do
        if note > 1 and cash >= note then bill = note break end
    end

    if not bill then return fail("cage_no_cash") end

    log(identifier, place, "change", "cash", bill, 0, 0, nil)

    return done("cage_changed", { bill = bill, notes = CG.breakOf(bill) }, lang.money(bill))
end

local function windowOf(source, placeId)
    local place = P.get(tonumber(placeId))

    if not place or not CG.isWindow(place.kind) then return nil end
    if not functions.Near(source, CG.standOf(place), CG.REACH) then return nil end

    return place
end

function CG.ask(source, placeId, act, a, b, c)
    local place = windowOf(source, placeId)

    if not place or windows[source] ~= place.id then return { ok = false, key = "cage_far", text = lang:get("cage_far") } end
    if busy[source] then return nil end

    local locked = casino.lockout and casino.lockout.refuses(source)

    if locked and puttingIn(act, b) then return { ok = false, key = locked, text = lang:get(locked) } end

    local barred, named = casino.bans.refuses(source, place)

    if barred and (barred ~= "casino_banned" or puttingIn(act, b) or not barredCashOut()) then
        return { ok = false, key = barred, text = lang:get(barred, named) }
    end

    busy[source] = true

    local identifier = functions.Identifier(source)
    local ok, result

    if not ACTS[place.kind][tostring(act)] then
        ok, result = true, fail("cage_closed")

        if casino.log then pcall(casino.log.flag, source, "spoofed", ("Asked a %s window for \"%s\", which it never offers."):format(place.kind, tostring(act):sub(1, 40))) end
    elseif casino.chips.free() then
        ok, result = true, fail("cage_free_play")
    elseif not identifier or not functions.Profile(identifier, functions.PlayerName(source)) then
        ok, result = true, fail("cage_closed")
    else
        ok, result = pcall(DO[act], source, place, identifier, a, b, c)
    end

    busy[source] = nil

    if not ok then
        gg.print.error(("Cage %d (%s): %s"):format(place.id, tostring(act), tostring(result)))
        result = fail("cage_failed")
    end

    result.act = act
    result.text = lang:get(result.key, table.unpack(result.args or {}))
    result.args = nil
    result.wallet = CG.walletOf(source, place)

    return result
end

RegisterNetEvent("gg_casino:cage:open", function(placeId)
    local source = source
    local place = windowOf(source, placeId)

    if not place then return TriggerClientEvent("gg_casino:cage:opened", source, tonumber(placeId) or 0, false, lang:get("cage_far")) end

    local barred, named = casino.bans.refuses(source, place)

    if barred and (barred ~= "casino_banned" or not barredCashOut()) then
        return TriggerClientEvent("gg_casino:cage:opened", source, place.id, false, lang:get(barred, named))
    end

    windows[source] = place.id
    TriggerClientEvent("gg_casino:cage:opened", source, place.id, CG.walletOf(source, place))
end)

RegisterNetEvent("gg_casino:cage:ask", function(placeId, act, a, b, c)
    local source = source

    if type(act) ~= "string" then return end

    if type(a) ~= "number" and type(a) ~= "string" then a = nil end
    if type(b) ~= "string" then b = nil end
    if type(c) ~= "number" then c = nil end

    local result = CG.ask(source, placeId, act, a, b, c)

    if result then TriggerClientEvent("gg_casino:cage:done", source, tonumber(placeId) or 0, result) end
end)

RegisterNetEvent("gg_casino:cage:close", function()
    windows[source] = nil
end)

AddEventHandler("playerDropped", function()
    windows[source], busy[source] = nil, nil
end)

for kind in pairs(ACTS) do
    P.hooks[kind] = P.hooks[kind] or {}

    local before = P.hooks[kind].removed

    P.hooks[kind].removed = function(place)
        for source, id in pairs(windows) do
            if id == place.id then
                windows[source] = nil
                TriggerClientEvent("gg_casino:cage:closed", source, place.id)
            end
        end

        if before then before(place) end
    end
end

AddEventHandler("onResourceStop", function(resource)
    if resource ~= GetCurrentResourceName() then return end

    for token in pairs(holding) do
        if token.chips then
            if not token.mark.paid then casino.chips.addNow(token.source, token.identifier, token.chips) end
        elseif functions.Online(token.source) then
            give(token.source, token.account, token.dollars)
        end
    end

    holding = {}
end)

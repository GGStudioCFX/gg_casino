casino = casino or {}

casino.cageWindow = casino.cageWindow or {}
casino.counter = casino.counter or {}

local W = casino.cageWindow
local CG = casino.cage
local P = casino.places
local CT = casino.counter
local TS = casino.tableSound

local SPEECH = "SPEECH_PARAMS_FORCE_NORMAL_CLEAR"

local LINES = { hello = "WELCOME", done = "TRANSACTION_EXCHANGE", bye = "FAREWELL" }

local DONE_SOUND = {
    chips_pick = "DLC_VW_CHIP_PUSH_STACK_SHORT",
    chips_buy = "DLC_VW_CHIP_PUSH_STACK_SHORT",
    chips_sell = "DLC_VW_CHIP_PICKUP_DEALER",
}
local COUNTED = { chips_pick = true, chips_buy = true, chips_sell = true, held_collect = true, slips_redeem_all = true, slip_redeem = true }
local DIRTY = { dirty_in = true, dirty_back = true }
local COUNT_MS = 800
local COUNT_AFTER = 0.45
local NOD = { dict = "anim_casino_b@amb@casino@games@shared@dealer@", clip = "female_acknowledge_p02" }

local OPEN_MS = 4000
local ANSWER_MS = 8000
local PER_SLIP_MS = 1000
local STEP_OUT = 3.5

local visit = nil

local function money(value)
    value = math.floor(tonumber(value) or 0)

    return gg.util.formatMoney(value)
end

local function moneyFormat()
    local sample = money(1234567)

    return { pre = sample:match("^(%D*)") or "", group = sample:match("^%D*1(%D*)234") or "", post = sample:match("(%D*)$") or "" }
end

local function spendable(w, account)
    local have = w[account] or 0

    if w.buyLeft then have = math.min(have, w.buyLeft) end

    return math.max(0, have)
end

local function slipMost(w)
    local most = spendable(w, "bank")

    if (w.kioskMax or 0) > 0 then most = math.min(most, w.kioskMax) end

    return most
end

local function keyOf(v)
    return ("cage:%d"):format(math.floor(tonumber(v.place.id) or 0))
end

local function cashier(v)
    if v.place.kind ~= "cage" then return nil end

    local state = P.drawn(v.place.id)

    return state and state.ped and DoesEntityExist(state.ped) and state.ped or nil, state
end

local function say(v, line)
    local ped = cashier(v)

    if ped then TS.speak(ped, line, SPEECH) end
end

local function nod(v)
    local ped, state = cashier(v)

    if not ped or not CG.loadDict(NOD.dict) then return end

    state.serving = true
    TaskPlayAnim(ped, NOD.dict, NOD.clip, 3.0, -3.0, -1, CG.seated(ped) and 48 or 0, 0.0, false, false, false)

    local ms = math.floor(GetAnimDuration(NOD.dict, NOD.clip) * 1000.0)

    SetTimeout(math.max(600, ms - 200), function()
        if not DoesEntityExist(ped) then return end

        state.serving = false
        CG.idle(ped)
    end)
end

local function accounts(w)
    local out = {}

    if w.from ~= "bank" then out[#out + 1] = "cash" end
    if w.from ~= "cash" then out[#out + 1] = "bank" end

    return out
end

local function accountOf(v)
    local list = accounts(v.wallet)

    for _, account in ipairs(list) do
        if account == v.account then return account end
    end

    return list[1] or "cash"
end

local function payoutOf(v)
    local list = accounts(v.wallet)

    for _, account in ipairs(list) do
        if account == v.payout then return account end
    end

    return list[1] or "cash"
end

local function cheapest(w)
    local least = nil

    for _, kind in ipairs(w.kinds or {}) do
        if not least or kind.dollars < least then least = kind.dollars end
    end

    return least or math.max(1, w.value or 1)
end

local function firstAccount(w)
    local list = accounts(w)

    for _, account in ipairs(list) do
        if spendable(w, account) >= cheapest(w) then return account end
    end

    return list[1] or "cash"
end

local function accountName(account)
    return lang:get(account == "bank" and "owners_ui_bank" or "counter_cash")
end

local function payTo(v)
    local options = {}

    for _, id in ipairs(accounts(v.wallet)) do options[#options + 1] = { id = id, label = accountName(id) } end

    return { label = lang:get("cage_menu_pay_to"), value = payoutOf(v), options = options }
end

local function buyTab(v)
    local w = v.wallet
    local account = accountOf(v)
    local have = spendable(w, account)
    local rows = {}

    for _, kind in ipairs(w.kinds or {}) do
        local most = have // math.max(1, kind.dollars)

        rows[#rows + 1] = {
            id = ("chip:%d"):format(math.floor(kind.units)), swatch = kind.color,
            title = lang:get("cage_menu_chip", money(kind.dollars)),
            sub = most > 0 and lang:get("cage_menu_chip_have", CG.commas(kind.held), CG.commas(most))
                or lang:get("cage_menu_chip_short", CG.commas(kind.held)),
            disabled = most < 1,
            field = { label = lang:get("cage_menu_how_many"), min = 1, max = math.max(1, most), value = 1, unit = kind.dollars },
            go = { icon = "coins", label = lang:get("counter_buy_chips") },
        }
    end

    local value = math.max(1, w.value or 1)
    local most = have - have % value

    rows[#rows + 1] = {
        id = "any", icon = "dollar", title = lang:get("cage_menu_any"),
        sub = w.buyLeft and lang:get("cage_menu_any_desc") .. "  ·  " .. lang:get("cage_menu_buy_left", money(w.buyLeft)) or lang:get("cage_menu_any_desc"),
        disabled = have < value,
        field = { label = lang:get("cage_menu_dollars"), min = value, max = math.max(value, most), value = math.max(value, math.min(most, 1000)), unit = 1 },
        go = { icon = "coins", label = lang:get("counter_buy_chips") },
    }

    local options = {}

    for _, id in ipairs(accounts(w)) do options[#options + 1] = { id = id, label = accountName(id) } end

    return {
        id = "buy", icon = "coins", label = lang:get("counter_buy_chips"), rows = rows,
        pay = { label = lang:get("counter_pay_with"), value = account, options = options },
    }
end

local function cashInTab(v)
    local w = v.wallet
    local value = math.max(1, w.value or 1)
    local worth = w.chips * value
    local title = lang:get("cage_menu_no_chips")

    if w.chips > 0 then
        title = (w.fee or 0) > 0 and lang:get("cage_menu_chips_fee", money(worth), tostring(w.fee)) or lang:get("cage_menu_chips_held", money(worth))
    end

    return {
        id = "cash_in", icon = "cash_in", label = lang:get("cage_menu_cash_in"),
        rows = { {
            id = "cash_in", icon = "coins", title = title, disabled = w.chips < 1,
            field = { label = lang:get("cage_menu_dollars"), min = value, max = math.max(value, worth), value = math.max(value, worth), unit = 1 },
            go = { icon = "cash_in", label = lang:get("cage_menu_cash_in") },
        } },
        pay = payTo(v),
    }
end

local function slipsTab(v)
    local w = v.wallet
    local count = w.slipCount or 0
    local rows = {}

    if count > 1 then
        rows[#rows + 1] = {
            id = "slips_all", icon = "tickets", title = lang:get("cage_menu_slips_all"), price = money(w.slipTotal),
            go = { icon = "cash", label = lang:get("cage_menu_slips"), total = money(w.slipTotal) },
        }
    end

    for _, slip in ipairs(w.slips or {}) do
        rows[#rows + 1] = {
            id = "slip:" .. tostring(slip.id), icon = "ticket", title = lang:get("slip_label"), sub = "#" .. tostring(slip.id):sub(-4),
            price = money(slip.amount),
            go = { icon = "cash", label = lang:get("counter_cash_slip"), total = money(slip.amount) },
        }
    end

    return {
        id = "slips", icon = "tickets", label = lang:get("cage_menu_slips"), count = count > 0 and count or nil, rows = rows,
        note = count == 0 and lang:get("cage_menu_slips_none") or nil,
        pay = v.place.kind ~= "kiosk" and count > 0 and payTo(v) or nil,
    }
end

local function heldTab(v)
    local w = v.wallet
    local held, collect = w.held or 0, w.collect or 0

    return {
        id = "held", icon = "hourglass", label = lang:get("cage_menu_held_tab"),
        rows = { {
            id = "held", icon = "cash", title = lang:get("cage_menu_held", money(held)),
            sub = held < 1 and lang:get("cage_menu_held_none") or collect < 1 and lang:get("cage_menu_held_tomorrow") or nil,
            price = collect > 0 and money(collect) or nil, disabled = collect < 1,
            go = { icon = "cash", label = lang:get("counter_collect"), total = money(collect) },
        } },
        pay = payTo(v),
    }
end

local function dirtyMost(d)
    return d.room and math.min(d.have or 0, d.room) or (d.have or 0)
end

local function dirtyTab(v)
    local d = v.wallet.dirty
    local most = dirtyMost(d)
    local cut = tostring(math.floor(tonumber(d.cut) or 0)) .. "%"
    local sub

    if d.off then
        sub = lang:get("cage_menu_dirty_off")
    elseif d.room then
        sub = lang:get("cage_menu_dirty_room", money(d.room), cut)
    else
        sub = lang:get("cage_menu_dirty_no_limit", cut)
    end

    local rows = { {
        id = "dirty_in", icon = "cash_in", title = lang:get("cage_menu_dirty_have", money(d.have or 0)), sub = sub,
        disabled = d.off or most < 1,
        field = { label = lang:get("cage_menu_dollars"), min = 1, max = math.max(1, most), value = math.max(1, most), unit = 1 },
        go = { icon = "cash_in", label = lang:get("cage_menu_dirty_in") },
    } }

    rows[#rows + 1] = {
        id = "dirty_back", icon = "cash", title = lang:get("cage_menu_dirty_washing", money(d.washing or 0)),
        sub = lang:get("cage_menu_dirty_washing_sub"), disabled = (d.washing or 0) < 1,
        go = { icon = "cash", label = lang:get("cage_menu_dirty_back"), total = money(d.washing or 0) },
    }

    return { id = "dirty", icon = "washer", label = lang:get("cage_menu_dirty_tab"), rows = rows }
end

local function slipBuyTab(v)
    local w = v.wallet
    local most = slipMost(w)

    return {
        id = "slip_buy", icon = "printer", label = lang:get("cage_menu_slip_buy"),
        rows = { {
            id = "slip_buy", icon = "printer", title = lang:get("counter_from_bank"), disabled = most < 1,
            field = { label = lang:get("cage_menu_dollars"), min = 1, max = math.max(1, most), value = math.max(1, math.min(most, 1000)), unit = 1 },
            go = { icon = "printer", label = lang:get("cage_menu_slip_buy") },
        } },
    }
end

local function countingView(v, out)
    local w = v.wallet

    out.icon, out.title = "washer", lang:get("counting_title")

    if w.free then
        out.note = lang:get("cage_free_play")
    elseif type(w.dirty) == "table" then
        out.tabs = { dirtyTab(v) }
    else
        out.note = lang:get("cage_dirty_off")
    end

    return out
end

local function view(v)
    local w = v.wallet
    local kiosk = v.place.kind == "kiosk"
    local title = lang:get(kiosk and "kiosk_target" or "cage_target")

    if not kiosk and type(w.casino) == "string" and w.casino ~= "" then title = lang:get("cage_menu_title_at", w.casino) end

    local out = {
        key = keyOf(v), icon = kiosk and "ticket" or "coins", title = title, moneyFormat = moneyFormat(),
        money = {
            { id = "cash", icon = "cash", label = accountName("cash"), value = money(w.cash) },
            { id = "bank", icon = "bank", label = accountName("bank"), value = money(w.bank) },
        },
    }

    if v.place.kind == "counting" then return countingView(v, out) end

    if w.free then
        out.note = lang:get("cage_free_play")
    else
        out.tabs = kiosk and { slipsTab(v), slipBuyTab(v) } or { buyTab(v), cashInTab(v), slipsTab(v) }

        if not kiosk and (w.held or 0) > 0 then v.held = true end
        if not kiosk and v.held then table.insert(out.tabs, 1, heldTab(v)) end

        if not kiosk and w.dirtyWhere == true then out.tip = lang:get("cage_dirty_where") end
    end

    return out
end

local function step(v, fn)
    v.step = (v.step or 0) + 1

    CreateThread(function()
        local ok, err = pcall(fn)

        if not ok then gg.print.error(("Cashier: %s"):format(tostring(err))) end

        v.step = v.step - 1
    end)
end

local function ask(v, act, a, b, c)
    v.answer = nil

    TriggerServerEvent("gg_casino:cage:ask", v.place.id, act, a, b, c)

    local started = GetGameTimer()
    local wait = ANSWER_MS

    if act == "slips_redeem_all" then wait = wait + PER_SLIP_MS * math.max(0, math.floor(tonumber(v.wallet and v.wallet.slipCount) or 0)) end

    local function answered()
        return v.answer and (v.answer.act == nil or v.answer.act == act)
    end

    while visit == v and not v.abort and not answered() and GetGameTimer() - started < wait do Wait(50) end

    if visit == v and v.answer and not answered() then v.answer = nil end

    if visit ~= v or v.abort then return end

    local r = v.answer or { ok = false, text = lang:get("cage_failed") }

    v.answer = nil

    if r.wallet then v.wallet = r.wallet end

    CT.result(keyOf(v), r.ok, r.text)
    CT.view(view(v))

    if r.ok then
        local ped = cashier(v)
        local at = ped and GetEntityCoords(ped) or vector3(v.stand.x, v.stand.y, v.stand.z)
        local chips = ped and DONE_SOUND[act]
        local cash = DIRTY[act] or (COUNTED[act] and b == "cash")

        if cash and act ~= "chips_sell" then
            TS.own("cash_count", at, { key = keyOf(v) })

            if chips then SetTimeout(COUNT_MS, function() TS.at(chips, at) end) end
        else
            if chips then TS.at(chips, at) end
            if cash then TS.own("cash_count", at, { key = keyOf(v), delay = chips and COUNT_AFTER or nil }) end
        end

        say(v, LINES.done)
        nod(v)
    else
        TS.error()
    end
end

local function refuse(v)
    TS.error()
    CT.result(keyOf(v), false, lang:get("cage_failed"))
end

local function kindOf(w, units)
    for _, kind in ipairs(w.kinds or {}) do
        if kind.units == units then return kind end
    end

    return nil
end

local function slipOf(w, id)
    for _, slip in ipairs(w.slips or {}) do
        if tostring(slip.id) == id then return slip end
    end

    return nil
end

local function chosen(v, data)
    if visit ~= v or v.abort or not v.wallet then return end
    if (v.step or 0) > 0 then
        TS.error()

        return CT.result(keyOf(v), false, lang:get("cage_busy"))
    end
    if v.wallet.free then return refuse(v) end

    local w = v.wallet
    local row = tostring(data.row or "")
    local typed = math.floor(tonumber(data.value) or 0)
    local account = accountOf(v)
    local payout = payoutOf(v)
    local slipTo = v.place.kind == "kiosk" and "cash" or payout
    local have = spendable(w, account)
    local value = math.max(1, w.value or 1)
    local units = tonumber(row:match("^chip:(%d+)$"))

    if units then
        local kind = kindOf(w, units)
        local most = kind and have // math.max(1, kind.dollars) or 0

        if most < 1 or typed < 1 then return refuse(v) end

        return step(v, function() ask(v, "chips_pick", math.min(typed, most), account, kind.units) end)
    end

    if row == "any" then
        local dollars = math.min(typed, have - have % value)

        if dollars < value then return refuse(v) end

        return step(v, function() ask(v, "chips_buy", dollars, account) end)
    end

    if row == "cash_in" then
        local worth = math.floor(w.chips * value)
        local count = math.min(typed, worth) // value

        if count < 1 then return refuse(v) end

        return step(v, function() ask(v, "chips_sell", count >= w.chips and "all" or count, payout) end)
    end

    if row == "held" then
        if (w.collect or 0) < 1 then return refuse(v) end

        return step(v, function() ask(v, "held_collect", nil, payout) end)
    end

    if row == "dirty_in" then
        local d = w.dirty
        local dollars = d and not d.off and math.min(typed, dirtyMost(d)) or 0

        if dollars < 1 then return refuse(v) end

        return step(v, function() ask(v, "dirty_in", dollars) end)
    end

    if row == "dirty_back" then
        if not w.dirty or (w.dirty.washing or 0) < 1 then return refuse(v) end

        return step(v, function() ask(v, "dirty_back") end)
    end

    if row == "slips_all" then
        if (w.slipCount or 0) < 1 then return refuse(v) end

        return step(v, function() ask(v, "slips_redeem_all", nil, slipTo) end)
    end

    local slip = row:match("^slip:(.+)$") and slipOf(w, row:sub(6))

    if slip then return step(v, function() ask(v, "slip_redeem", slip.id, slipTo) end) end

    if row == "slip_buy" then
        local dollars = math.min(typed, slipMost(w))

        if dollars < 1 then return refuse(v) end

        return step(v, function() ask(v, "slip_buy", dollars, "bank") end)
    end

    refuse(v)
end

local function picked(v, data)
    if visit ~= v or v.abort or not v.wallet then return end

    if data.pay == "cash" or data.pay == "bank" then
        if data.tab == "buy" then v.account = data.pay else v.payout = data.pay end
    end

    CT.view(view(v))
end

local function run(v)
    TriggerServerEvent("gg_casino:cage:open", v.place.id)

    local started = GetGameTimer()

    while not v.wallet and not v.abort and GetGameTimer() - started < OPEN_MS do Wait(50) end

    if not v.wallet then
        if v.refused then
            TS.error()
            gg.display.notify({ msg = v.refused, status = "error" })
        end

        return
    end

    v.opened = true
    v.account = v.account or firstAccount(v.wallet)
    TS.bank()
    say(v, LINES.hello)

    if not CT.open(view(v), {
        act = function(data) chosen(v, data) end,
        pick = function(data) picked(v, data) end,
    }) then return end

    local stand = vector3(v.stand.x, v.stand.y, v.stand.z)
    local key = keyOf(v)

    while not v.abort do
        Wait(250)

        if #(GetEntityCoords(PlayerPedId()) - stand) > STEP_OUT then break end
        if not CT.is(key) and (v.step or 0) == 0 then break end
    end
end

local function finish(v)
    v.abort = true

    if visit == v then visit = nil end

    CT.close(keyOf(v))

    if v.opened then
        TriggerServerEvent("gg_casino:cage:close")
        say(v, LINES.bye)
    end
end

function W.free()
    if visit or CT.is() then return false end
    if casino.seats and casino.seats.busy() then return false end
    if casino.wheelSpin and casino.wheelSpin.busy() then return false end
    if casino.machinePlay and casino.machinePlay.busy() then return false end

    return true
end

function W.busy()
    return visit ~= nil
end

function W.open(placeId)
    if not W.free() then return end

    local place = P.get(placeId)

    if not place or not CG.isWindow(place.kind) or not P.drawn(place.id) then return end

    local v = { place = place, stand = CG.standOf(place) }

    visit = v

    CreateThread(function()
        local ok, err = pcall(run, v)

        if not ok then gg.print.error(("Cashier: %s"):format(tostring(err))) end

        finish(v)
    end)
end

function W.gone(placeId)
    if visit and visit.place.id == tonumber(placeId) then visit.abort = true end
end

RegisterNetEvent("gg_casino:cage:opened", function(placeId, wallet, why)
    local v = visit

    if not v or v.place.id ~= placeId then return end

    if wallet then v.wallet = wallet else v.refused, v.abort = why, true end
end)

RegisterNetEvent("gg_casino:cage:done", function(placeId, result)
    local v = visit

    if v and v.place.id == placeId and type(result) == "table" then v.answer = result end
end)

RegisterNetEvent("gg_casino:cage:closed", function(placeId)
    W.gone(placeId)
end)

AddEventHandler("onResourceStop", function(resource)
    if resource == GetCurrentResourceName() and visit then CT.close(keyOf(visit)) end
end)

casino = casino or {}

casino.machineMoney = casino.machineMoney or {}

local MM = casino.machineMoney
local MS = casino.machines
local SL = casino.slips
local O = casino.owners

local meters = {}
local closing = {}
local busy = {}
local paying = {}
local asks = {}

local CLOSE_MS = 250
local HOLD_MS = 120000
local OWED = "owed_cash"
local OWED_BANK = "owed_bank"
local askId = 0

MM.OWED_BANK = OWED_BANK

MM.ASK_MS = 8000
MM.ASK_LATE_MS = 4000

local CARD_COLOURS = {
    { 150, 150, 150 },
    { 235, 235, 235 },
    { 217, 180, 90 },
    { 205, 215, 230 },
    { 130, 220, 255 },
}

local function whole(value)
    return math.max(0, math.floor(tonumber(value) or 0))
end

MM.DENOMS = { 1, 5, 25, 100 }
MM.HANDPAY = 12000

local function settingsOf()
    return cfg.settings.machines or {}
end

local function chipValue()
    return SL.chipValue()
end

local housesSeen = {}

local venuesSeen = {}

local function houseAt(placeId)
    local place = casino.places.get(placeId)

    if place then return O.houseOf(place) end

    return housesSeen[tonumber(placeId)]
end

local function valueAt(placeId)
    return houseAt(placeId) and 1 or chipValue()
end

MM.valueAt = valueAt

local function worthOf(meter)
    return meter.worth or valueAt(meter.place)
end

local function seatedWorth(source, placeId)
    local meter = meters[source]

    return meter and meter.place == tonumber(placeId) and meter.worth or nil
end

function MM.inserts()
    return MS.insertSteps()
end

function MM.denoms()
    local out = {}

    for _, value in ipairs(MM.DENOMS) do out[#out + 1] = value end

    return out
end

function MM.handpayAt()
    return whole(MM.HANDPAY)
end

function MM.autoOn()
    return settingsOf().auto ~= false
end

function MM.realistic()
    return MS.realistic()
end

function MM.bankIn()
    return (cfg.settings.cage or {}).pay_from ~= "cash"
end

local function page(meter, message)
    if MS.page then MS.page(meter.place, meter.seat, message) end
end

function MM.notice(source, key, ...)
    local meter = meters[source]

    if meter then page(meter, { t = "notice", key = key, text = lang:get(key, ...) }) end
end

local function show(meter, from, colour)
    page(meter, { t = "credits", value = meter.value, from = from, colour = colour })
end

local FREE_CREDITS = 10000

local function free()
    return casino.chips.free()
end

function MM.open(source, place, seat, identifier)
    meters[source] = {
        source = source, value = free() and FREE_CREDITS or 0, place = place.id, seat = seat, identifier = identifier, game = place.kind,
        house = O.houseOf(place), opening = free() or nil,
    }

    meters[source].worth = meters[source].house and 1 or chipValue()

    if meters[source].house then housesSeen[place.id] = meters[source].house end

    local seenId, seenName = SL.standsIn(place)

    if seenId then venuesSeen[place.id] = { id = seenId, name = seenName } end

    return meters[source]
end

function MM.of(source)
    return meters[source]
end

function MM.value(source)
    local meter = meters[source]

    return meter and meter.value or 0
end

local FED = { bill = true, ticket = true, card = true, bank = true }

function MM.add(source, amount, from, colour)
    local meter = meters[source]

    amount = whole(amount)

    if not meter or amount < 1 then return false end

    if meter.house and not FED[from] and not free() then
        local now = O.pay(meter.house, amount, meter.place, meter.identifier)

        if now < amount then page(meter, { t = "notice", key = "machine_iou", text = lang:get("machine_iou", lang.money(amount - now)) }) end

        amount = now
    end

    meter.value, meter.opening = meter.value + amount, nil
    show(meter, from, colour)

    return true
end

function MM.take(source, amount)
    local meter = meters[source]

    amount = whole(amount)

    if meter and free() then
        while meter.value < amount do meter.value = meter.value + FREE_CREDITS end
    end

    if not meter or meter.value < amount then return false end

    meter.value, meter.opening = meter.value - amount, nil
    show(meter)

    if meter.house and not free() then O.take(meter.house, amount, meter.place) end

    return true
end

function MM.short(source, amount)
    local meter = meters[source]

    if meter == nil then return false end

    if meter.house == nil then return casino.business ~= nil and casino.business.machineShort(meter.place, amount) == true end

    return O.closed(meter.place)
end

local function here(source, identifier)
    return identifier ~= nil and functions.Online(source) and functions.Identifier(source) == identifier
end

local function tally(identifier, placeId, dollarsIn, dollarsOut)
    local GS = casino.gamblers

    if GS and GS.money and identifier then pcall(GS.money, identifier, placeId, dollarsIn, dollarsOut) end
end

local function cash(source, dollars)
    return casino.payouts.give(source, "cash", dollars, "casino-machine")
end

local function toBank(source, dollars)
    return casino.payouts.give(source, "bank", dollars, "casino-machine")
end

local function bankHeld(source)
    local ok, held = pcall(gg.framework.GetMoney, source, "bank")

    return ok and whole(held) or 0
end

local function receipt(source, dollars)
    if dollars > 0 and functions.Online(source) then functions.Notify(source, "machine_bank_back", "success", lang.money(dollars)) end
end

function MM.owe(identifier, dollars, save)
    dollars = whole(dollars)
    save = save or OWED

    if not identifier or dollars < 1 then return end

    casino.saves.add(identifier, save, "dollars", dollars)
end

local function oweNow(identifier, dollars, save)
    casino.saves.add(identifier, save or OWED, "dollars", whole(dollars), true)
end

function MM.payOwed(source, identifier)
    if not identifier or paying[identifier] then return end

    paying[identifier] = true

    for _, save in ipairs({ OWED, OWED_BANK }) do
        local dollars = whole(casino.saves.get(identifier, save).dollars)

        if dollars > 0 and here(source, identifier) and casino.saves.clear(identifier, save) then
            local bank = save == OWED_BANK
            local paid, now = false, dollars

            if here(source, identifier) then
                if bank then paid, now = toBank(source, dollars) else paid = cash(source, dollars) end
            end

            if not paid then
                MM.owe(identifier, dollars, save)
            elseif bank then
                receipt(source, now)
            end
        end
    end

    paying[identifier] = nil
end

local function payCredits(source, identifier, credits, game, placeId, worth)
    credits = whole(credits)

    if credits < 1 then return "none" end

    local house = houseAt(placeId)
    local dollars = credits * (worth or valueAt(placeId))

    if here(source, identifier) then
        local number = not house and SL.print(source, identifier, dollars, credits, { kind = "machine", game = game, place = placeId, kept = venuesSeen[tonumber(placeId)] }) or nil

        if number then return "slip", number end

        if free() then return "none" end

        local paid, now = cash(source, dollars)

        if paid then
            tally(identifier, placeId, 0, now)

            return "cash", now
        end
    end

    if free() then return "none" end

    MM.owe(identifier, dollars, OWED)

    tally(identifier, placeId, 0, dollars)

    return identifier and "owed" or "none"
end

local function fromFloat(identifier, credits, placeId)
    local house = houseAt(placeId)

    credits = whole(credits)

    if not house or not identifier or credits < 1 or free() then return credits, 0 end

    local now = O.pay(house, credits, placeId, identifier)

    return now, credits - now
end

function MM.payOut(source, identifier, credits, game, placeId)
    local now, owed = fromFloat(identifier, credits, placeId)
    local how, number = payCredits(source, identifier, now, game, placeId, seatedWorth(source, placeId))

    if how == "none" and owed > 0 then how = "iou" end

    return how, number
end

local function payCreditsNow(source, identifier, credits, game, placeId, worth)
    credits = whole(credits)

    if credits < 1 or not identifier then return "none" end

    local house = houseAt(placeId)
    local dollars = credits * (worth or valueAt(placeId))

    if here(source, identifier) then
        if not house and SL.printNow(source, identifier, dollars, credits, { kind = "machine", game = game, place = placeId, kept = venuesSeen[tonumber(placeId)] }) then return "slip" end
        if free() then return "none" end

        local paid, now = cash(source, dollars)

        if paid then
            tally(identifier, placeId, 0, now)

            return "cash"
        end
    end

    if free() then return "none" end

    oweNow(identifier, dollars, OWED)
    tally(identifier, placeId, 0, dollars)

    return "owed"
end

function MM.payNow(source, identifier, credits, game, placeId)
    local now, owed = fromFloat(identifier, credits, placeId)
    local how = payCreditsNow(source, identifier, now, game, placeId, seatedWorth(source, placeId))

    if how == "none" and owed > 0 then how = "iou" end

    return how
end

local function payMeter(meter)
    local credits = meter.value

    meter.value, meter.out = 0, credits

    local how, number = payCredits(meter.source, meter.identifier, credits, meter.game, meter.place, meter.worth)

    meter.out = nil

    return how, number, credits
end

local walletTo

function MM.cashOut(source)
    local meter = meters[source]

    if not meter or meter.value < 1 then return "none" end

    local how, number, credits = payMeter(meter)
    local dollars = credits * worthOf(meter)

    if how == "slip" then
        page(meter, { t = "print", credits = credits, dollars = dollars, how = how })
    elseif how == "cash" then
        page(meter, { t = "paid", dollars = whole(number or dollars), how = how })
    end

    show(meter, "cashout")

    if how == "slip" then walletTo(source, meter.place) end

    return how
end

local function closeAsk(source)
    local ask = asks[source]

    asks[source] = nil

    if ask and functions.Online(source) then TriggerClientEvent("gg_casino:machines:bankAsk", source, ask.meter.place, false) end
end

function MM.close(source, pending)
    local meter = meters[source]

    closeAsk(source)
    meters[source], busy[source] = nil, nil

    if not meter or meter.value < 1 or meter.opening then return end

    closing[meter] = true

    CreateThread(function()
        Wait(CLOSE_MS)

        local stop = GetGameTimer() + HOLD_MS

        while pending and closing[meter] and GetGameTimer() < stop and pending() do Wait(250) end

        if not closing[meter] then return end

        payMeter(meter)

        closing[meter] = nil
    end)
end

function MM.join(identifier, placeId, credits)
    credits = whole(credits)

    if not identifier or credits < 1 then return false end

    for meter in pairs(closing) do
        if meter.identifier == identifier and meter.place == placeId and not meter.out then
            if meter.house and not free() then credits = O.pay(meter.house, credits, meter.place, meter.identifier) end

            meter.value = meter.value + credits

            return true
        end
    end

    return false
end

local feedSlip

local function buyIn(source, meter, account, dollars, credits, from, colour)
    local identifier = meter.identifier

    if not identifier or not functions.Profile(identifier, functions.PlayerName(source)) then return MM.notice(source, "machine_closed") end
    if casino.lockout and casino.lockout.refuses(source) then return MM.notice(source, "gambling_locked_out") end

    if free() then return MM.add(source, credits, from, colour) end

    if meter.house then
        local okPay, paid = pcall(gg.framework.RemoveMoney, source, account, dollars, "casino-machine")

        if not okPay or paid == false then return MM.notice(source, account == "bank" and "machine_no_bank" or "machine_no_cash") end

        if not MM.add(source, credits, from, colour) then
            pcall(gg.framework.AddMoney, source, account, dollars, "casino-machine")
        else
            tally(identifier, meter.place, dollars, 0)
        end

        return
    end

    local counted, day = casino.limits.count("bought", identifier, dollars)

    if not counted then return MM.notice(source, "machine_buyin_limit") end

    local okPay, paid = pcall(gg.framework.RemoveMoney, source, account, dollars, "casino-machine")

    if not okPay or paid == false then
        casino.limits.undo("bought", identifier, dollars, day)

        return MM.notice(source, account == "bank" and "machine_no_bank" or "machine_no_cash")
    end

    if not MM.add(source, credits, from, colour) then
        pcall(gg.framework.AddMoney, source, account, dollars, "casino-machine")
        casino.limits.undo("bought", identifier, dollars, day)

        return
    end

    tally(identifier, meter.place, dollars, 0)

    if casino.log then
        casino.log.money("casino.buyin", source, {
            identifier = identifier, amount = dollars, method = account == "bank" and "machine-bank" or "machine",
            casino = casino.log.casinoOf(meter.place),
        })
    end
end

local function firstStep()
    local steps = MM.inserts()

    return steps[math.min(MS.INSERT_FIRST, #steps)]
end

local function bankable(meter)
    return meter ~= nil and meter.house ~= nil and not free()
end

local function bankCredits(source, step)
    step = tonumber(step)

    if not step or step < 0 then step = firstStep() end
    if step <= MS.INSERT_ALL then
        local steps = MM.inserts()

        step = steps[#steps - 1] or firstStep()
    end

    return MS.insertCredits(step, bankHeld(source), 1)
end

local function feedBank(source, meter, credits)
    credits = whole(credits)

    if credits < 1 then return MM.notice(source, "machine_no_bank") end

    buyIn(source, meter, "bank", credits, credits, "bank")
end

local function bankTopUp(source, need)
    local held = bankHeld(source)

    if need < 1 or held < need then return 0 end

    return math.min(math.max(need, firstStep()), held)
end

local function askBank(source, meter, kind, amount)
    if not bankable(meter) or meter.bank or bankHeld(source) < 1 then return false end

    local open = asks[source]

    if open and open.meter == meter and GetGameTimer() - open.at < MM.ASK_MS then return true end

    askId = askId + 1
    asks[source] = { id = askId, meter = meter, kind = kind, amount = amount, at = GetGameTimer() }

    MM.notice(source, "machine_out_of_cash")
    TriggerClientEvent("gg_casino:machines:bankAsk", source, meter.place, askId, MM.ASK_MS)

    return true
end

function MM.bankAnswer(source, placeId, id, yes)
    local ask = asks[source]

    if not ask or ask.id ~= tonumber(id) then return end

    asks[source] = nil

    local meter = meters[source]

    if meter ~= ask.meter or meter.place ~= tonumber(placeId) or not bankable(meter) then return end
    if GetGameTimer() - ask.at > MM.ASK_MS + MM.ASK_LATE_MS then return end

    if yes ~= true then
        meter.declined = true

        return MM.notice(source, "machine_no_cash")
    end

    meter.bank, meter.declined = true, nil

    if busy[source] then return MM.notice(source, "machine_bank_on") end

    busy[source] = true

    local before = meter.value
    local ok, err = pcall(function()
        if ask.kind == "spin" then
            local need = math.max(whole(ask.amount) - meter.value, 0)

            if need < 1 then return MM.notice(source, "machine_bank_on") end

            feedBank(source, meter, bankTopUp(source, need))
        else
            feedBank(source, meter, bankCredits(source, ask.amount))
        end
    end)

    busy[source] = nil

    if not ok then gg.print.error(("Machine %d bank in: %s"):format(meter.place, tostring(err))) end

    if meters[source] == meter and meter.value > before then MM.notice(source, "machine_bank_on") end
end

local function feedBill(source, meter, pick)
    local okCash, held = pcall(gg.framework.GetMoney, source, "cash")

    held = okCash and whole(held) or 0

    local value = worthOf(meter)

    if free() then held = FREE_CREDITS * value end

    local step = tonumber(pick)

    if not step or step < 0 then step = firstStep() end

    local credits = MS.insertCredits(step, held, value)

    if credits < 1 then
        if bankable(meter) and held < value then
            if meter.bank then return feedBank(source, meter, bankCredits(source, step)) end
            if askBank(source, meter, "bill", step) then return end
        end

        if not meter.house and SL.item() and #SL.carried(source) > 0 then return feedSlip(source, meter) end
        if held < 1 then return MM.notice(source, "machine_no_cash") end

        return MM.notice(source, "machine_bill_small", lang.money(value))
    end

    buyIn(source, meter, "cash", credits * value, credits, "bill")
end

function MM.topUp(source, credits)
    local meter = meters[source]

    credits = whole(credits)

    if not meter or busy[source] then return false, false end

    local need = credits - meter.value

    if need < 1 then return true, false end
    if MM.realistic() then return false, false end

    local value = worthOf(meter)
    local okCash, held = pcall(gg.framework.GetMoney, source, "cash")
    local account, amount = "cash", need

    if not okCash or whole(held) < need * value then
        if not bankable(meter) then return false, false end

        if not meter.bank then
            if meter.declined then return false, false end

            return false, askBank(source, meter, "spin", credits)
        end

        amount = bankTopUp(source, need)

        if amount < 1 then
            MM.notice(source, "machine_no_bank")

            return false, true
        end

        account = "bank"
    end

    busy[source] = true

    local ok, err = pcall(buyIn, source, meter, account, amount * value, amount, account == "bank" and "bank" or "bill")

    busy[source] = nil

    if not ok then gg.print.error(("Machine %d cash for a spin: %s"):format(meter.place, tostring(err))) end

    return meter.value >= credits, true
end

local function cardColour(source)
    local row = functions.ProfileOf(source)
    local tier = row and casino.tierOf and casino.tierOf(tonumber(row.points) or 0)
    local rank = 1

    for i, entry in ipairs(cfg.tiers or {}) do
        if tier and entry.id == tier.id then rank = i end
    end

    return CARD_COLOURS[math.min(rank, #CARD_COLOURS)]
end

function MM.cardIn(source)
    local meter = meters[source]

    if meter then show(meter, "card", cardColour(source)) end
end

local function feedCard(source, meter, choice)
    if not MM.bankIn() then return MM.cardIn(source) end

    local okBank, bank = pcall(gg.framework.GetMoney, source, "bank")

    bank = okBank and whole(bank) or 0

    local value = worthOf(meter)
    local credits

    if type(choice) == "table" then
        local steps = MM.inserts()
        local step = tonumber(choice.step)

        if not step or step < 0 then step = steps[math.min(MS.INSERT_FIRST, #steps)] end
        if bank < 1 then return MM.notice(source, "machine_no_bank") end

        credits = MS.insertCredits(step, bank, value)
    else
        local want = choice == "all" and bank or whole(choice)

        if want < 1 or want > bank then return MM.notice(source, "machine_no_bank") end

        credits = want // value
    end

    if credits < 1 then return MM.notice(source, "machine_bill_small", lang.money(value)) end

    buyIn(source, meter, "bank", credits * value, credits, "card", cardColour(source))
end

local REFUSED = {
    spent = "machine_ticket_spent", void = "machine_ticket_spent", unknown = "machine_ticket_spent",
    expired = "slip_expired", elsewhere = "slip_elsewhere", unpaid = "machine_pay_failed",
}

function walletTo(source, placeId)
    local place = casino.places.get(placeId)

    if not place or not functions.Online(source) then return end

    local held, slips, bank = MM.wallet(source, place)

    TriggerClientEvent("gg_casino:machines:wallet", source, place.id, held, slips, bank)
end

local function slipPay(source, meter)
    return function(dollars, mark)
        mark = mark or {}

        if meters[source] ~= meter then
            if free() or here(source, meter.identifier) then return false end

            MM.owe(meter.identifier, dollars)
            mark.paid = true

            return true
        end

        local value = worthOf(meter)
        local credits = dollars // value
        local rest = dollars - credits * value

        if meter.opening and credits > 0 then meter.value = 0 end
        if credits > 0 and not MM.add(source, credits, "ticket") then return false end

        mark.account, mark.due = "cash", rest

        if rest > 0 and not cash(source, rest) and not free() then MM.owe(meter.identifier, rest) end

        mark.paid = true

        return true
    end
end

function feedSlip(source, meter)
    if not SL.item() then return MM.notice(source, "machine_ticket_none") end

    local refused

    for _, slip in ipairs(SL.carried(source)) do
        local dollars, why = SL.redeem(source, slip.id, { kind = "machine", place = meter.place }, "credits", slipPay(source, meter))

        if dollars then return walletTo(source, meter.place) end

        refused = refused or REFUSED[why]
    end

    MM.notice(source, refused or "machine_ticket_none")
    walletTo(source, meter.place)
end

MM.SLIPS_IN = true

local function slipsInAt(place)
    if MM.SLIPS_IN ~= true or MM.realistic() then return false end

    local B = casino.builder
    local rows = cfg.slipsIn

    if type(rows) ~= "table" or not (B and B.casinos and B.member) then return true end

    local ok, list, byId = pcall(B.casinos)

    if not ok or type(list) ~= "table" then return true end

    for _, c in ipairs(list) do
        if B.member(place, c, byId) then return rows[tostring(c.id)] ~= false end
    end

    return true
end

function MM.slipsIn(source, place)
    local meter = meters[source]

    if not meter or meter.house or busy[source] or not place or not SL.item() then return 0 end
    if not slipsInAt(place) then return 0, walletTo(source, meter.place) end

    local _, name = SL.venue(place)
    local mine = {}

    for _, slip in ipairs(SL.carried(source)) do
        if type(slip.metadata) == "table" and slip.metadata.casino == name then mine[#mine + 1] = slip end
    end

    if #mine == 0 then return 0, walletTo(source, meter.place) end

    busy[source] = true

    local total = 0
    local ok, err = pcall(function()
        for _, slip in ipairs(mine) do
            if meters[source] ~= meter then return end

            total = total + (SL.redeem(source, slip.id, { kind = "machine", place = meter.place }, "credits", slipPay(source, meter)) or 0)
        end
    end)

    if busy[source] and meters[source] == meter then busy[source] = nil end
    if not ok then gg.print.error(("Machine %d slips in: %s"):format(meter.place, tostring(err))) end

    walletTo(source, meter.place)

    return total
end

function MM.feed(source, kind, choice)
    local meter = meters[source]

    if not meter or busy[source] then return end

    busy[source] = true

    local ok, err = pcall(function()
        if meter.house and kind ~= "bill" then
            MM.notice(source, "machine_cash_only")
        elseif kind == "bill" then
            feedBill(source, meter, choice)
        elseif kind == "ticket" then
            feedSlip(source, meter)
        elseif kind == "card" then
            feedCard(source, meter, choice)
        end
    end)

    busy[source] = nil

    if not ok then gg.print.error(("Machine %d money in (%s): %s"):format(meter.place, tostring(kind), tostring(err))) end
end

function MM.wallet(source, place)
    local ok, held = pcall(gg.framework.GetMoney, source, "cash")

    if place and O.houseOf(place) then return ok and whole(held) or 0, 0, false end

    return ok and whole(held) or 0, SL.total(source), MM.bankIn()
end

local function payOwedChips(source, identifier)
    if not identifier then return end

    local amount = whole(casino.saves.get(identifier, "owed").chips)

    if amount < 1 or not casino.saves.clear(identifier, "owed") then return end

    if not casino.chips.add(source, amount) then casino.saves.add(identifier, "owed", "chips", amount) end
end

local OWED_GAP = 1000
local owedAt = {}

AddEventHandler("gg_casino:chips:want", function()
    local source = source
    local identifier = functions.Identifier(source)

    if not identifier then return end

    local now = GetGameTimer()

    if owedAt[source] and now - owedAt[source] < OWED_GAP then return end

    owedAt[source] = now

    MM.payOwed(source, identifier)
    payOwedChips(source, identifier)
end)

AddEventHandler("playerDropped", function()
    owedAt[source] = nil
end)

RegisterNetEvent("gg_casino:machines:bankAnswer", function(placeId, id, yes)
    MM.bankAnswer(source, placeId, id, yes == true)
end)

AddEventHandler("onResourceStop", function(resource)
    if resource ~= GetCurrentResourceName() then return end

    for source, meter in pairs(meters) do
        if not meter.opening then payCreditsNow(source, meter.identifier, meter.value + (meter.out or 0), meter.game, meter.place, meter.worth) end
    end

    for meter in pairs(closing) do
        payCreditsNow(meter.source, meter.identifier, meter.value + (meter.out or 0), meter.game, meter.place, meter.worth)
    end

    meters, closing = {}, {}
end)

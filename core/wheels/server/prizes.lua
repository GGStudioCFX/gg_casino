casino = casino or {}

casino.prizes = casino.prizes or {}

local Z = casino.prizes

local function argsOf(text)
    if type(text) ~= "string" or text == "" then return {} end

    local ok, value = pcall(json.decode, text)

    if ok and type(value) == "table" then
        if value[1] ~= nil or next(value) == nil then return value end

        return { value }
    end

    if ok and value ~= nil then return { value } end

    return { text }
end

local GIVE = {}

GIVE.nothing = function() return true end
GIVE.respin = function() return true end

GIVE.chips = function(source, prize)
    return casino.chips.add(source, prize.amount, nil, prize.origin)
end

local function sharedAccount()
    local s = cfg.settings and cfg.settings.wheels
    local ok, account = pcall(gg.util.moneyAccount, s and s.account)

    return ok and type(account) == "string" and account ~= "" and account or "cash"
end

GIVE.money = function(source, prize)
    if prize.biz and casino.bizWheels then return casino.bizWheels.give(source, prize) end

    local account = prize.account == "shared" and sharedAccount() or prize.account
    local ok, done = pcall(casino.payouts.give, source, account, prize.amount, "casino-wheel")

    return ok and done ~= false
end

local function cashInstead(source, amount)
    amount = math.floor(tonumber(amount) or 0)

    if amount <= 0 then return false end

    local ok, done = pcall(casino.payouts.give, source, sharedAccount(), amount, "casino-wheel")

    return ok and done ~= false
end

Z.cashInstead = cashInstead

Z.ITEM_CASH = 100

local KNOWN_MS = 30000
local known = {}

function Z.knows(item)
    if type(item) ~= "string" or item == "" then return false end

    local now = GetGameTimer()
    local hit = known[item]

    if hit and now - hit.at < KNOWN_MS then return hit.yes end

    local ok, def = pcall(gg.inventory.getItemTable, item)
    local yes = ok and type(def) == "table" and next(def) ~= nil

    known[item] = { yes = yes, at = now }

    return yes
end

function Z.itemCash(prize)
    local each = math.floor(tonumber(prize and prize.value) or 0)
    local count = math.max(1, math.floor(tonumber(prize and (prize.count or prize.amount)) or 1))

    if each <= 0 then each = Z.ITEM_CASH end

    return each * count
end

function Z.payable(prize)
    if type(prize) ~= "table" or prize.kind ~= "item" or prize.biz then return prize end
    if Z.knows(prize.item) then return prize end

    return { kind = "money", account = "shared", amount = Z.itemCash(prize), instead = prize.item }
end

GIVE.item = function(source, prize)
    if prize.biz and casino.bizWheels then return casino.bizWheels.give(source, prize) end

    local count = prize.count or 1

    if not Z.knows(prize.item) then
        gg.print.error(("Wheel prize item '%s' is not an item on this server; paid as money instead"):format(tostring(prize.item)))

        return cashInstead(source, Z.itemCash(prize))
    end

    local okCarry, carry = pcall(gg.inventory.canCarryitem, source, { item = prize.item, count = count })

    if okCarry and carry == false then return cashInstead(source, (prize.value or 0) * count) end

    local ok, added = pcall(gg.inventory.addItem, source, { item = prize.item, count = count })

    if ok and added ~= false and added ~= nil then return true end

    return cashInstead(source, (prize.value or 0) * count)
end

local function garageOf(prize)
    local s = cfg.settings and cfg.settings.wheels
    local function named(value) return type(value) == "string" and value:match("^%s*(.-)%s*$") or "" end
    local own, shared = named(prize.garage), named(s and s.garage)

    if own ~= "" then return own end
    if shared ~= "" then return shared end

    if GetResourceState("qbx_core") == "started" or GetResourceState("qb-core") == "started" then return "motelgarage" end

    return nil
end

function Z.vehicleProps(prize, plate)
    local props = {
        model = GetHashKey(prize.model),
        plate = plate,
        fuelLevel = 100.0,
        bodyHealth = 1000.0,
        engineHealth = 1000.0,
        dirtLevel = 0.0,
    }
    local paint = tonumber(prize.paint)

    if paint and paint >= 0 and paint <= 160 then
        paint = math.floor(paint)
        props.color1, props.color2, props.pearlescentColor = paint, paint, 0
    end

    return props
end

GIVE.vehicle = function(source, prize)
    local okPlate, plate = pcall(gg.framework.GetUniquePlate)

    if okPlate and type(plate) == "string" and plate ~= "" then
        local garage = garageOf(prize)

        local ok, given = pcall(gg.framework.InsertVehiclePlayerGarage, {
            source  = source,
            vehicle = prize.model,
            plate   = plate,
            mods    = Z.vehicleProps(prize, plate),
            garage  = garage,
            state   = garage and 1 or nil,
        })

        if ok and given ~= false and given ~= nil then return true end

        gg.print.error(("Wheel prize car '%s' was not given: %s"):format(tostring(prize.model), tostring(given)))
    end

    return cashInstead(source, prize.value)
end

GIVE.export = function(source, prize)
    local ok, err = pcall(function()
        local resource = exports[prize.resource]

        return resource[prize.export](source, table.unpack(argsOf(prize.args)))
    end)

    if not ok then gg.print.error(("Wheel prize export %s.%s failed: %s"):format(prize.resource, prize.export, tostring(err))) end

    return ok
end

GIVE.event = function(source, prize)
    TriggerEvent(prize.event, source, table.unpack(argsOf(prize.args)))

    return true
end

GIVE.service = function(source, prize)
    local R = casino.giftReceipts

    if not R then return false end

    local ok, given = pcall(R.give, source, prize)

    if not ok then gg.print.error(("A gift receipt was not given: %s"):format(tostring(given))) end

    return ok and given == true
end

function Z.open(prize, draw, segments, index)
    if type(prize) ~= "table" or prize.kind ~= "mystery" then return nil end

    if not prize.box and segments then
        local pool = casino.wheel.mysteryPool(segments, index)
        local entry = casino.fair.weighted(draw, pool, "weight")

        if not entry then return nil end

        return { label = entry.label, prize = entry.prize }, entry.index
    end

    return casino.fair.weighted(draw, prize.box or {}, "weight")
end

function Z.give(source, prize, draw, segments, index)
    prize = type(prize) == "table" and prize or { kind = "nothing" }

    if prize.kind == "mystery" then
        local entry, index = Z.open(prize, draw, segments, index)

        if not entry then return { kind = "mystery", given = false, worth = 0 } end

        local inner = Z.give(source, entry.prize, draw)

        inner.label, inner.index = entry.label, index

        return { kind = "mystery", given = inner.given, worth = inner.worth, inner = inner }
    end

    local give = GIVE[prize.kind]
    local given = give and ((casino.chips.free() and not prize.biz) or give(source, prize)) or false

    return {
        kind  = prize.kind,
        given = given,
        worth = casino.odds.worth(prize),
        again = prize.kind == "respin" or nil,
    }
end

local OWED = "wheel_owed"
local OWED_CASH = "owed_cash"
local KEEPS = { chips = true, money = true, item = true, vehicle = true, export = true, event = true, service = true }

local paying = {}

local function here(source, identifier)
    return source ~= nil and identifier ~= nil and functions.Online(source) and functions.Identifier(source) == identifier
end

function Z.owe(identifier, prize)
    if type(identifier) ~= "string" or type(prize) ~= "table" then return false end
    if prize.biz and casino.bizWheels and prize.kind ~= "service" then return casino.bizWheels.owe(identifier, prize) end
    if not KEEPS[prize.kind] or not casino.saves then return false end
    if casino.chips.free() and not prize.biz then return true end

    local saved = casino.saves.get(identifier, OWED)
    local list = {}

    for _, kept in ipairs(type(saved.prizes) == "table" and saved.prizes or {}) do list[#list + 1] = kept end

    list[#list + 1] = prize
    casino.saves.set(identifier, OWED, { prizes = list })

    return true
end

local function dollarsOf(prize)
    if prize.kind == "money" then return math.floor(tonumber(prize.amount) or 0) end
    if prize.kind == "item" then return math.floor((tonumber(prize.value) or 0) * (tonumber(prize.count) or 1)) end
    if prize.kind == "vehicle" then return math.floor(tonumber(prize.value) or 0) end

    return nil
end

local function oweNow(identifier, prize)
    if type(identifier) ~= "string" then return false end
    if prize.kind == "service" then return casino.saves.push(identifier, OWED, "prizes", prize, true) ~= false end
    if prize.biz and casino.bizWheels then return casino.bizWheels.owe(identifier, prize, true) end
    if prize.kind == "chips" then return casino.saves.push(identifier, OWED, "prizes", prize, true) ~= false end

    local dollars = dollarsOf(prize)

    if not dollars or dollars < 1 then
        gg.print.error(("A wheel prize (%s) for %s could not be kept while the script stopped"):format(tostring(prize.kind), identifier))

        return false
    end

    MySQL.update([[
        INSERT INTO gg_studio_casino_saves (identifier, save, data, updated_at) VALUES (?, ?, ?, ?)
        ON DUPLICATE KEY UPDATE data = JSON_OBJECT('dollars', CAST(COALESCE(JSON_EXTRACT(data, '$.dollars'), 0) AS UNSIGNED) + ?), updated_at = VALUES(updated_at)
    ]], { identifier, OWED_CASH, json.encode({ dollars = dollars }), os.time(), dollars })

    return true
end

function Z.giveNow(source, identifier, prize, now)
    if type(prize) ~= "table" then return false end

    if prize.kind == "nothing" or prize.kind == "respin" or (casino.chips.free() and not prize.biz) then return true, "given" end

    if prize.kind == "chips" and now and here(source, identifier) then
        casino.chips.addNow(source, identifier, prize.amount, prize.origin)

        return true, "given"
    end

    local give = GIVE[prize.kind]

    if give and here(source, identifier) then
        local ok, given = pcall(give, source, prize)

        if ok and given ~= false and given ~= nil then return true, "given" end

        if prize.kind == "export" or prize.kind == "event" then return false end
    end

    local kept

    if now then kept = oweNow(identifier, prize) else kept = Z.owe(identifier, prize) end

    return kept, kept and "kept" or nil
end

function Z.payOwed(source, identifier)
    if not casino.saves or not here(source, identifier) or paying[identifier] then return end

    local free = casino.chips.free()

    paying[identifier] = true

    local ok, err = pcall(function()
        local saved = casino.saves.get(identifier, OWED)
        local list = type(saved.prizes) == "table" and saved.prizes or {}

        if #list == 0 then return end

        if free then
            local any = false

            for _, prize in ipairs(list) do
                if type(prize) == "table" and prize.biz then any = true break end
            end

            if not any then return end
        end

        casino.saves.set(identifier, OWED, {})

        local left, given = {}, 0

        for _, prize in ipairs(list) do
            local wait = free and not (type(prize) == "table" and prize.biz)
            local give = not wait and type(prize) == "table" and GIVE[prize.kind]
            local done = false

            if wait then left[#left + 1] = prize end

            if give then casino.wheel.filled(prize) end

            if give then
                local okGive, result = pcall(give, source, prize)

                done = okGive and result ~= false and result ~= nil
            end

            if done then
                given = given + 1
            elseif give and prize.kind ~= "export" and prize.kind ~= "event" then
                left[#left + 1] = prize
            end
        end

        if #left > 0 then
            local now = casino.saves.get(identifier, OWED)

            for _, prize in ipairs(type(now.prizes) == "table" and now.prizes or {}) do left[#left + 1] = prize end

            casino.saves.set(identifier, OWED, { prizes = left })
        end

        if given > 0 then functions.Notify(source, "wheel_owed_given", "success") end
    end)

    paying[identifier] = nil

    if not ok then gg.print.error(("Kept wheel prizes were not given: %s"):format(tostring(err))) end
end

AddEventHandler("gg_casino:chips:want", function()
    local source = source

    Z.payOwed(source, functions.Identifier(source))
end)

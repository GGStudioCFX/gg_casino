casino = casino or {}

casino.chips = casino.chips or {}

local C = casino.chips
local K = casino.chipKinds

local known = { sign = nil, at = 0, kinds = {} }

local function kinds()
    local sign = K.sign()
    local now = GetGameTimer()

    if sign == known.sign and now - known.at < 60000 then return known.kinds end

    local list = {}
    local single = K.single()

    if single ~= nil then
        local ok, def = pcall(gg.inventory.getItemTable, single or "")

        if single and ok and def then list[1] = { item = single, units = 1, slot = 0, dollars = K.unit() } end

        known.sign, known.at, known.kinds = sign, now, list

        return list
    end

    for _, kind in ipairs(K.list()) do
        local ok, def = pcall(gg.inventory.getItemTable, kind.item)

        if ok and def then list[#list + 1] = kind end
    end

    known.sign, known.at, known.kinds = sign, now, list

    return list
end

C.kinds = kinds

local function amountOf(value)
    return math.max(0, math.floor(tonumber(value) or 0))
end

C.FREE = 100000

function C.free()
    local cage = cfg.settings.cage

    return cage ~= nil and cage.free_play == true
end

local function heldOf(source, list)
    local held = {}

    for index, kind in ipairs(list) do
        local ok, count = pcall(gg.inventory.getCount, source, kind.item)

        held[index] = ok and amountOf(count) or 0
    end

    return held
end

local ORIGIN_HEIGHT = 80.0

local function tagOf(c)
    return { casino = c.id, casino_name = c.name, description = lang:get("chips_from", c.name) }
end

local function originOf(source)
    local B = casino.builder
    local ped = GetPlayerPed(source)

    if not (B and B.casinos) or not ped or ped == 0 then return nil end

    local at = GetEntityCoords(ped)
    local bucket = GetPlayerRoutingBucket(source) or 0

    for _, c in ipairs((B.casinos())) do
        local dx, dy = at.x - c.x, at.y - c.y

        if c.bucket == bucket and dx * dx + dy * dy <= c.reach * c.reach and math.abs(at.z - c.z) <= ORIGIN_HEIGHT then
            return tagOf(c)
        end
    end

    return nil
end

function C.originOf(id)
    local B = casino.builder

    if id == nil or not (B and B.casinos) then return nil end

    local ok, _, byId = pcall(B.casinos)
    local c = ok and type(byId) == "table" and (byId[id] or byId[tostring(id)]) or nil

    return c and tagOf(c) or nil
end

local function quietTiles(source, on)
    if GetResourceState("ox_inventory") ~= "started" then return end

    TriggerClientEvent("ox_inventory:suppressItemNotifications", source, on)
end

local function addItem(source, item, count, origin)
    if type(origin) ~= "table" then
        local found, here = pcall(originOf, source)

        origin = found and here or nil
    end

    quietTiles(source, true)

    local ok, added = pcall(gg.inventory.addItem, source, { item = item, count = count, metadata = origin })

    quietTiles(source, false)

    return ok and added ~= false
end

local function removeItem(source, item, count)
    quietTiles(source, true)

    local ok, removed = pcall(gg.inventory.removeItem, source, { item = item, count = count })

    quietTiles(source, false)

    return ok and removed ~= false
end

local REASON = "casino-chips"

local function oweChips(identifier, units)
    if not identifier or units < 1 then return end

    local owed, out = casino.saves.get(identifier, "owed"), {}

    for key, value in pairs(owed) do out[key] = value end

    out.chips = amountOf(owed.chips) + units
    casino.saves.set(identifier, "owed", out)
end

local function payLoose(source, units)
    if units < 1 then return end

    local PO = casino.payouts
    local ok, done = false, false

    if PO and PO.give then ok, done = pcall(PO.give, source, "cash", units * K.unit(), REASON) end
    if ok and done then return end

    oweChips(functions.Identifier(source), units)
end

local busy = {}
local LOCK_STEP, LOCK_TRIES = 10, 500

local function locked(source, fn)
    for _ = 1, LOCK_TRIES do
        if not busy[source] then break end

        Wait(LOCK_STEP)
    end

    if busy[source] then
        gg.print.error(("Chips: player %s still busy after %d ms, change refused"):format(tostring(source), LOCK_STEP * LOCK_TRIES))

        return false
    end

    busy[source] = true

    local ok, result = pcall(fn)

    busy[source] = nil

    if not ok then
        gg.print.error(("Chips: %s"):format(result))

        return false
    end

    return result
end

local function giveAll(source, list, give, origin)
    local given = {}

    for index = #list, 1, -1 do
        local count = give[index] or 0

        if count > 0 then
            if not addItem(source, list[index].item, count, origin) then
                for back, n in pairs(given) do removeItem(source, list[back].item, n) end

                return false
            end

            given[index] = count
        end
    end

    return true
end

function C.balance(source)
    if C.free() then return C.FREE end

    local list = kinds()

    if #list > 0 then
        local total = 0

        for index, count in ipairs(heldOf(source, list)) do total = total + count * list[index].units end

        return total
    end

    local row = functions.ProfileOf(source)

    return row and amountOf(row.chips) or 0
end

function C.held(source)
    if C.free() or K.single() ~= nil then return nil end

    local list = kinds()

    if #list == 0 then return nil end

    local out = {}

    for index, count in ipairs(heldOf(source, list)) do
        if count > 0 then out[#out + 1] = { units = list[index].units, count = count } end
    end

    return out
end

function C.tell(source)
    TriggerClientEvent("gg_casino:chips:balance", source, C.balance(source))

    if casino.seats and casino.seats.touched then casino.seats.touched(source) end
end

function C.add(source, amount, prefer, origin)
    amount = amountOf(amount)

    if amount < 1 or C.free() then return true end

    local list = kinds()
    local done = false

    if #list > 0 then
        done = locked(source, function()
            local give, loose = K.make(amount, list, tonumber(prefer))

            if not giveAll(source, list, give, origin) then return false end

            payLoose(source, loose)

            return true
        end)
    else
        local identifier = functions.Identifier(source)

        if identifier and functions.ProfileOf(source) then
            done = (tonumber(MySQL.update.await("UPDATE gg_studio_casino SET chips = chips + ? WHERE identifier = ?", { amount, identifier })) or 0) > 0
        end
    end

    if done then C.tell(source) end

    return done
end

local OWE_NOW = [[
    INSERT INTO gg_studio_casino_saves (identifier, save, data, updated_at) VALUES (?, 'owed', ?, ?)
    ON DUPLICATE KEY UPDATE data = JSON_OBJECT('chips', CAST(COALESCE(JSON_EXTRACT(data, '$.chips'), 0) AS UNSIGNED) + ?), updated_at = VALUES(updated_at)
]]

function C.addNow(source, identifier, amount, origin)
    amount = amountOf(amount)

    if amount < 1 or not identifier or C.free() then return end

    local list = known.kinds

    if #list > 0 then
        if source and functions.Online(source) and functions.Identifier(source) == identifier then
            local give, loose = K.make(amount, list)

            for index, count in pairs(give) do
                if count > 0 then addItem(source, list[index].item, count, origin) end
            end

            payLoose(source, loose)

            return
        end

        MySQL.update(OWE_NOW, { identifier, json.encode({ chips = amount }), os.time(), amount })

        return
    end

    MySQL.update("UPDATE gg_studio_casino SET chips = chips + ? WHERE identifier = ?", { amount, identifier })
end

function C.change(source, identifier, dollars)
    dollars = amountOf(dollars)

    if dollars < 1 or C.free() then return true end

    if source and functions.Online(source) and functions.Identifier(source) == identifier then
        local ok, done = pcall(casino.payouts.pay, source, identifier, dollars, "cash", REASON)

        if ok and done then return true end
    end

    if identifier then
        local owed = casino.saves.get(identifier, "owed_cash")

        casino.saves.set(identifier, "owed_cash", { dollars = amountOf(owed.dollars) + dollars })
    end

    return false
end

function C.take(source, amount, prefer)
    amount = amountOf(amount)

    if amount < 1 or C.free() then return true end

    local list = kinds()
    local done = false

    if #list > 0 then
        done = locked(source, function()
            local take, give, loose = K.take(amount, heldOf(source, list), list, tonumber(prefer))

            if not take then return false end

            local taken = {}

            for index, count in ipairs(take) do
                if count > 0 then
                    if not removeItem(source, list[index].item, count) then
                        for back, n in pairs(taken) do addItem(source, list[back].item, n) end

                        return false
                    end

                    taken[index] = count
                end
            end

            for index, count in ipairs(give) do
                if count > 0 and not addItem(source, list[index].item, count) then
                    loose = loose + count * list[index].units
                end
            end

            payLoose(source, loose)

            return true
        end)
    else
        local identifier = functions.Identifier(source)

        if identifier and functions.ProfileOf(source) then
            done = (tonumber(MySQL.update.await("UPDATE gg_studio_casino SET chips = chips - ? WHERE identifier = ? AND chips >= ?", { amount, identifier, amount })) or 0) > 0
        end
    end

    if done then C.tell(source) end

    return done
end

local function worthOf(parts)
    local total = 0

    for units, count in pairs(parts) do total = total + units * count end

    return total
end

function C.takeParts(source, parts)
    local total = worthOf(parts)

    if total < 1 or C.free() then return true end

    local list = kinds()

    if K.single() ~= nil or #list == 0 then return C.take(source, total) end

    local done = locked(source, function()
        local have = {}

        for _, kind in ipairs(list) do have[kind.units] = true end

        for units, count in pairs(parts) do
            if count > 0 and not have[units] then return false end
        end

        local held = heldOf(source, list)

        for index, kind in ipairs(list) do
            if (parts[kind.units] or 0) > held[index] then return false end
        end

        local taken = {}

        for index, kind in ipairs(list) do
            local count = parts[kind.units] or 0

            if count > 0 then
                if not removeItem(source, kind.item, count) then
                    for back, n in pairs(taken) do addItem(source, list[back].item, n) end

                    return false
                end

                taken[index] = count
            end
        end

        return true
    end)

    if done then C.tell(source) end

    return done
end

function C.addParts(source, parts)
    local total = worthOf(parts)

    if total < 1 or C.free() then return true end

    local list = kinds()

    if K.single() ~= nil or #list == 0 then return C.add(source, total) end

    local give, known = {}, 0

    for index, kind in ipairs(list) do
        give[index] = amountOf(parts[kind.units])
        known = known + give[index] * kind.units
    end

    local loose = 0

    if total > known then
        local more, left = K.make(total - known, list)

        for index, count in pairs(more) do give[index] = (give[index] or 0) + count end

        loose = left
    end

    local done = locked(source, function()
        if not giveAll(source, list, give) then return false end

        payLoose(source, loose)

        return true
    end)

    if done then C.tell(source) end

    return done
end

local asked = {}

RegisterNetEvent("gg_casino:chips:want", function()
    local source = source
    local now = GetGameTimer()

    if asked[source] and now - asked[source] < 1000 then return end

    asked[source] = now
    C.tell(source)
end)

AddEventHandler(GetCurrentResourceName() .. ":server:OnPlayerLoaded", function(playerSource)
    local target = tonumber(playerSource)

    if target then C.tell(target) end
end)

AddEventHandler("playerDropped", function()
    asked[source] = nil
    busy[source] = nil
end)

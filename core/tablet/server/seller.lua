casino = casino or {}

local TB = casino.tablet

local selling = {}

local ACCOUNTS = { cash = true, bank = true }

local function money(source, account)
    local ok, amount = pcall(gg.framework.GetMoney, source, account)

    return ok and math.floor(tonumber(amount) or 0) or 0
end

local function carried(source)
    local ok, count = pcall(gg.inventory.getCount, source, TB.ITEM)

    return ok and (tonumber(count) or 0) > 0
end

local function refused(source)
    if not TB.sellerOn() then return "seller_off" end
    if not functions.Near(source, TB.sellerSpot(), TB.SELLER.near) then return "seller_far" end
    if carried(source) then return "seller_has" end

    return nil
end

local function no(why)
    return { ok = false, why = why, text = lang:get(why) }
end

gg.rpc.handle("seller:view", function(source)
    if not TB.sellerOn() then return no("seller_off") end
    if not functions.Near(source, TB.sellerSpot(), TB.SELLER.near) then return no("seller_far") end

    return { ok = true, price = TB.sellerPrice(), cash = money(source, "cash"), bank = money(source, "bank"), has = carried(source) }
end)

gg.rpc.handle("seller:buy", function(source, account)
    if selling[source] then return no("seller_wait") end

    local phone = casino.phone

    if phone and phone.gap and not phone.gap(source, "tablet_seller", 1500) then return no("seller_wait") end

    local why = refused(source)

    if why then return no(why) end

    local price = TB.sellerPrice()

    if price > 0 and not ACCOUNTS[account] then return no("seller_failed") end

    local okRoom, room = pcall(gg.inventory.canCarryitem, source, { item = TB.ITEM, count = 1 })

    if okRoom and room == false then return no("seller_room") end

    selling[source] = true

    local ran, result = pcall(function()
        if price > 0 then
            if money(source, account) < price then return no("seller_short") end

            local okTake, took = pcall(gg.framework.RemoveMoney, source, account, price, "casino-tablet")

            if not okTake or took == false then return no("seller_short") end
        end

        local okGive, given = pcall(gg.inventory.addItem, source, { item = TB.ITEM, count = 1 })

        if not okGive or given ~= true then
            if price > 0 then pcall(gg.framework.AddMoney, source, account, price, "casino-tablet-refund") end

            return no("seller_failed")
        end

        return { ok = true, text = lang:get("seller_bought") }
    end)

    selling[source] = nil

    if not ran then
        gg.print.error(("Tablet Seller: %s"):format(tostring(result)))

        return no("seller_failed")
    end

    return result
end)

AddEventHandler("playerDropped", function()
    selling[source] = nil
end)

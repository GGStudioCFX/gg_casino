casino = casino or {}

casino.tablet = casino.tablet or {}

local TB = casino.tablet

TB.SELLER = {
    models   = { "s_m_y_casino_01", "a_m_y_business_03" },
    scenario = "WORLD_HUMAN_CLIPBOARD",
    reach    = 2.5,
    near     = 4.0,
    draw     = 90.0,
    keep     = 120.0,
    blip     = { sprite = 521, colour = 0, scale = 0.75 },
    price    = 2500,
}

TB.SELLER_SPOT = { x = 926.09, y = 50.94, z = 81.1, heading = 58.0 }

local function owners()
    return cfg.settings and cfg.settings.owners or {}
end

function TB.sellerOn()
    return owners().tablet_seller ~= false
end

function TB.sellerPrice()
    return math.max(0, math.floor(tonumber(owners().tablet_price) or TB.SELLER.price))
end

function TB.sellerSpot()
    local at = owners().tablet_seller_at
    local x, y, z = type(at) == "table" and tonumber(at.x), type(at) == "table" and tonumber(at.y), type(at) == "table" and tonumber(at.z)

    if not x or not y or not z then
        at = TB.SELLER_SPOT
        x, y, z = at.x, at.y, at.z
    end

    return { x = x, y = y, z = z, h = tonumber(at.heading or at.h or at.w) or 0.0 }
end

function TB.sellerBlip()
    return owners().tablet_seller_blip == true
end

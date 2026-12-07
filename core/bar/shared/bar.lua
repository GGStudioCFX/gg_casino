casino = casino or {}

casino.bar = casino.bar or {}

local BR = casino.bar
local P = casino.places

local TROLLEY = "ch_prop_casino_drinks_trolley01"
local TILL = "vw_prop_casino_till"

P.KINDS.bar = {
    model  = TROLLEY,
    models = { TROLLEY, TILL },
    front  = 1.2,
}

BR.TROLLEY = TROLLEY
BR.TILL = TILL

BR.BEHIND = { [TROLLEY] = 0.85, [TILL] = 0.95 }
BR.COUNTER = 1.07
BR.REACH = 3.0
BR.WAIT = 3

BR.ITEMS = {
    { id = "beer",   kind = "drink", model = "prop_amb_beer_bottle", use = "bottle", price = 12, food = 0,  water = 10 },
    { id = "whisky", kind = "drink", model = "prop_drink_whisky",    use = "glass",  price = 30, food = 0,  water = 0 },
    { id = "burger", kind = "food",  model = "prop_cs_burger_01",    use = "eat",    price = 15, food = 40, water = 0 },
}

BR.USES = { glass = true, bottle = true, eat = true }

BR.ITEM = {}

for index, item in ipairs(BR.ITEMS) do
    item.order = index
    BR.ITEM[item.id] = item
end

BR.DRINKS, BR.DRINK = BR.ITEMS, BR.ITEM

BR.PATH = "settings.bar.menu"

local function amount(value, fallback)
    value = math.floor(tonumber(value) or fallback or 0)

    return math.max(0, math.min(100, value))
end

function BR.menu()
    local rows = settings and settings.read and settings.read(BR.PATH)
    local out, seen = {}, {}

    for _, row in ipairs(type(rows) == "table" and rows or {}) do
        local item = type(row) == "table" and BR.ITEM[row.item or row.drink]
        local price = math.floor(tonumber(row.price) or -1)

        if item and not seen[item.id] and price >= 0 and row.enabled ~= false then
            local use = BR.USES[row.use] and row.use or item.use

            seen[item.id] = true
            out[#out + 1] = {
                id = item.id, kind = item.kind, model = item.model, use = use, bottle = use == "bottle", price = price,
                food = amount(row.food, item.food), water = amount(row.water, item.water),
            }
        end
    end

    return out
end

function BR.sold(id)
    for _, item in ipairs(BR.menu()) do
        if item.id == id then return item end
    end

    return nil
end

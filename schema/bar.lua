cfg = cfg or {}

local BR = casino.bar

local function title(id)
    return (id:gsub("_", " "):gsub("(%a)(%w*)", function(a, b) return a:upper() .. b end))
end

local function itemOptions()
    local out = {}

    for _, item in ipairs(BR.ITEMS) do out[#out + 1] = { value = item.id, label = title(item.id) } end

    return out
end

local function defaults()
    local out = {}

    for _, item in ipairs(BR.ITEMS) do
        out[#out + 1] = { item = item.id, price = item.price, food = item.food, water = item.water, use = item.use, enabled = true }
    end

    return out
end

settings.define(BR.PATH, settings.shape.rows({
    group = "casinos",
    label = "Bar Menu",
    help  = "What the bars sell (put a Bar down in Open Builder: a drinks trolley, or a till on your building's own bar). Nothing goes in an inventory: a player pays (cash, or the bank when the cash is short), and has it there and then. Food and Water fill hunger and thirst on QBox, QBCore and ESX (esx_status); 0 is just the roleplay. A casino run by its staff sets its own prices and turns items off on the Casino Tablet, and the money goes into its account. Turn an item off here to stop every bar selling it.",
    type  = "list",
    item  = {
        { key = "item",    label = "Item",  type = "enum", options = itemOptions() },
        { key = "price",   label = "Price", type = "currency", min = 0, max = 100000 },
        { key = "food",    label = "Food",  type = "integer", min = 0, max = 100, suffix = "%", help = "How much hunger it fills." },
        { key = "water",   label = "Water", type = "integer", min = 0, max = 100, suffix = "%", help = "How much thirst it fills." },
        { key = "use",     label = "Animation", type = "enum", options = {
            { value = "glass",  label = "Drink From A Glass" },
            { value = "bottle", label = "Drink From A Bottle" },
            { value = "eat",    label = "Eat" },
        } },
        { key = "enabled", label = "On", type = "boolean", help = "Off: no bar sells it." },
    },
    item_default = { item = "beer", price = 10, food = 0, water = 10, use = "bottle", enabled = true },
    row_fields   = { "item", "price", "food", "water", "enabled" },
    max_items    = #BR.ITEMS,
    default      = defaults(),
}))

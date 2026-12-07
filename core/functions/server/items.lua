local RESOURCE = GetCurrentResourceName()
local WAIT_FOR_LIST = 60000

local ITEMS = {
    "gg_casino_chip_white",
    "gg_casino_chip_red",
    "gg_casino_chip_green",
    "gg_casino_chip_black",
    "gg_casino_chip_purple",
    "gg_casino_chip_yellow",
    "gg_casino_chip_orange",
    "gg_casino_chip",
    "gg_casino_ticket",
    "gg_casino_receipt",
    "gg_casino_crate",
    "gg_casino_machine",
    "gg_casino_table",
    "gg_casino_wheel",
    "gg_casino_tablet",
}

local INSTALL = {
    ["ox_inventory"] = { file = "ox_inventory.lua", into = "ox_inventory/data/items.lua", images = "ox_inventory/web/images" },
    ["qb-inventory"] = { file = "qb_inventory.lua", into = "qb-core/shared/items.lua", images = "qb-inventory/html/images" },
    ["ps-inventory"] = { file = "qb_inventory.lua", into = "qb-core/shared/items.lua", images = "ps-inventory/html/images" },
    ["lj-inventory"] = { file = "qb_inventory.lua", into = "qb-core/shared/items.lua", images = "lj-inventory/html/images" },
    ["qs-inventory"] = { file = "qs_inventory.lua", into = "qs-inventory's items list", images = "qs-inventory/html/images" },
}

local missing = {}
local inventory = nil

local function inventoryName()
    local name = gg.bridge and gg.bridge.inventory

    if type(name) ~= "string" or name == "" or name == "default" then return nil end

    return name
end

local function say()
    local how = INSTALL[inventory]

    print("^3==========================================^0")
    print(("^1[%s] %d of the casino's %d items are missing from %s: %s^0"):format(RESOURCE, #missing, #ITEMS, inventory, table.concat(missing, ", ")))

    if how then
        print(("^3[%s] Add the items in %s/install/items/%s to %s, and copy the pictures in %s/install/images to %s.^0"):format(RESOURCE, RESOURCE, how.file, how.into, RESOURCE, how.images))
    else
        print(("^3[%s] Add them to %s with the same names. %s/install/items/ox_inventory.lua has each one's label, weight and description, and %s/install/images a picture for each.^0"):format(RESOURCE, inventory, RESOURCE, RESOURCE))
    end

    print(("^3[%s] Then restart the server. Chips, slips, the Casino Tablet and the pieces players place all need them.^0"):format(RESOURCE))
    print(("^3[%s] GG Studio Discord: https://discord.gg/SdGaVsdYuT^0"):format(RESOURCE))
    print("^3==========================================^0")
end

local function tellAdmin(source)
    source = tonumber(source)

    if not source or #missing == 0 then return end
    if not (casino.adminMoney and casino.adminMoney.allowed(source)) then return end

    functions.Notify(source, "items_missing_admin", "error", #missing, inventory)
end

CreateThread(function()
    inventory = inventoryName()

    if not inventory then return end
    if not gg.items.await(WAIT_FOR_LIST) then return end

    for _, name in ipairs(ITEMS) do
        if not gg.items.exists(name) then missing[#missing + 1] = name end
    end

    if #missing == 0 then return end

    say()

    for _, id in ipairs(GetPlayers()) do tellAdmin(id) end
end)

AddEventHandler(RESOURCE .. ":server:OnPlayerLoaded", function(playerSource)
    tellAdmin(playerSource)
end)

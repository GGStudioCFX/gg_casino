casino = casino or {}

casino.bar = casino.bar or {}

local BR = casino.bar

local function started(name)
    return GetResourceState(name) == "started"
end

local function clamp(value)
    return math.max(0, math.min(100, tonumber(value) or 0))
end

local function metaFeed(player, food, water, source)
    if type(player) ~= "table" or type(player.PlayerData) ~= "table" then return false end

    local meta = player.PlayerData.metadata or {}
    local hunger = clamp((tonumber(meta.hunger) or 100) + food)
    local thirst = clamp((tonumber(meta.thirst) or 100) + water)
    local set = player.Functions and player.Functions.SetMetaData

    if type(set) ~= "function" then return false end

    if food > 0 then set("hunger", hunger) end
    if water > 0 then set("thirst", thirst) end

    TriggerClientEvent("hud:client:UpdateNeeds", source, hunger, thirst)

    return true
end

local FEEDS = {
    {
        name = "qbx_core",
        feed = function(source, food, water)
            local player = exports.qbx_core:GetPlayer(source)

            if metaFeed(player, food, water, source) then return true end

            local meta = player and player.PlayerData and player.PlayerData.metadata or {}

            if food > 0 then exports.qbx_core:SetMetadata(source, "hunger", clamp((tonumber(meta.hunger) or 100) + food)) end
            if water > 0 then exports.qbx_core:SetMetadata(source, "thirst", clamp((tonumber(meta.thirst) or 100) + water)) end

            return true
        end,
    },
    {
        name = "qb-core",
        feed = function(source, food, water)
            local core = exports["qb-core"]:GetCoreObject()

            return metaFeed(core and core.Functions.GetPlayer(source), food, water, source)
        end,
    },
    {
        name = "esx_status",
        feed = function(source, food, water)
            if food > 0 then TriggerClientEvent("esx_status:add", source, "hunger", math.floor(food * 10000)) end
            if water > 0 then TriggerClientEvent("esx_status:add", source, "thirst", math.floor(water * 10000)) end

            return true
        end,
    },
}

function BR.feed(source, food, water)
    food, water = clamp(food), clamp(water)

    if food <= 0 and water <= 0 then return false end

    if open and type(open.feed) == "function" then
        local ok, done = pcall(open.feed, source, food, water)

        if ok and done ~= nil then return done == true end
    end

    for _, way in ipairs(FEEDS) do
        if started(way.name) then
            local ok, done = pcall(way.feed, source, food, water)

            if ok and done then return true end
            if not ok then gg.print.warn(("Bar: %s did not take food and water: %s"):format(way.name, tostring(done))) end
        end
    end

    return false
end

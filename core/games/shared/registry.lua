casino = casino or {}

casino.games = casino.games or {}

local catalog = {}
local order = {}

local KIND = {}

for _, kind in ipairs(schema.KINDS) do KIND[kind.id] = true end

local function warn(message)
    gg.print.warn(message)
end

local function whole(value, fallback, least)
    value = math.floor(tonumber(value) or fallback)

    if least and value < least then value = least end

    return value
end

function casino.games.define(def)
    if type(def) ~= "table" or type(def.id) ~= "string" or def.id == "" then
        warn("A game without an id was skipped")

        return nil
    end

    if catalog[def.id] then
        warn(("Game '%s' is defined twice; the second one was skipped"):format(def.id))

        return nil
    end

    if not KIND[def.kind] then
        warn(("Game '%s' has no kind the casino knows (%s)"):format(def.id, tostring(def.kind)))

        return nil
    end

    def.seats = whole(def.seats, 1, 1)
    def.ready = def.ready ~= false
    def.limits = type(def.limits) == "table" and def.limits or {}
    def.limits.min = whole(def.limits.min, 1, 1)
    def.limits.max = whole(def.limits.max, def.limits.min * 100, def.limits.min)

    catalog[def.id] = def
    order[#order + 1] = def.id

    return def
end

function casino.games.get(id)
    return catalog[id]
end

local RANK = {}

for index, kind in ipairs(schema.KINDS) do RANK[kind.id] = index end

function casino.games.list()
    local out = {}

    for index, id in ipairs(order) do out[#out + 1] = { def = catalog[id], index = index } end

    table.sort(out, function(a, b)
        local left, right = RANK[a.def.kind], RANK[b.def.kind]
        if left ~= right then return left < right end

        return a.index < b.index
    end)

    for index, entry in ipairs(out) do out[index] = entry.def end

    return out
end

function casino.games.sideBets()
    local games = cfg and cfg.settings and cfg.settings.games

    return not (type(games) == "table" and games.side_bets == false)
end

casino = casino or {}

casino.builder = casino.builder or {}

local B = casino.builder
local P = casino.places
local MS = casino.machines

local CARDS = "slots/cards/%s.webp"

local PICTURES = "shared/cards/%s.webp"
local PICTURED = {
    blackjack = true, roulette = true, roulette_plain = "roulette", holdem = true, baccarat = true, table_spin = true,
    prize_wheel = true, prize_cash = true, prize_car = true, prize_podium = true,
    cage = true, counting = true, casino_office = true, boss_computer = true,
    bar = true, bouncer = true, guard = true,
}

local function pictureOf(id)
    local file = PICTURED[id]

    if not file then return nil end

    return PICTURES:format(file == true and id or file)
end

local HIDDEN = { roulette = true, table_spin = true }

B.GUARD = "guard"

local ROLE = { bouncer = "job", guard = "looks" }

B.CATS = {
    { id = "machines", icon = "slot" },
    { id = "tables",   icon = "cards" },
    { id = "wheel",    icon = "wheel" },
    { id = "cage",     icon = "cash" },
    { id = "bar",      icon = "glass" },
    { id = "staff",    icon = "staff" },
    { id = "signs",    icon = "sign" },
    { id = "more",     icon = "box" },
}

function B.cats()
    local out = {}

    for _, cat in ipairs(B.CATS) do out[#out + 1] = { id = cat.id, icon = cat.icon, label = lang:get(("builder_cat_%s"):format(cat.id)) } end

    return out
end

local IN = {
    tables = {
        "blackjack", "roulette", "holdem", "baccarat",
        "table_spin",
    },
    wheel = { "prize_wheel", "prize_cash", "prize_car", "prize_podium" },
    cage  = { "cage", "kiosk", "counting", "casino_office" },
    bar   = { "bar" },
    staff = { "bouncer" },
    signs = {},
    more  = {},
}

local NEVER = { bank_pod = true }

B.PARKED = {
    kiosk = true,
}

function B.isParked(kind)
    if B.PARKED[kind] then return true end

    local def = casino.games and casino.games.get and casino.games.get(kind)

    return def ~= nil and def.ready == false
end

local TABLES = { tables = true }

B.PLAIN_ROULETTE = "roulette_plain"

B.BOSS_COMPUTER = "boss_computer"

B.ZONE = {
    cage          = { w = 1.6, d = 1.6, h = 2.0 },
    casino_office = { w = 1.4, d = 1.4, h = 1.6 },
}
B.ZONE_LEAST, B.ZONE_MOST = 0.4, 6.0

function B.zoneOf(kind, zone)
    local base = B.ZONE[kind]

    if not base then return nil end

    zone = type(zone) == "table" and zone or {}

    local function one(value, default)
        value = math.floor((tonumber(value) or default) * 10 + 0.5) / 10

        return math.max(B.ZONE_LEAST, math.min(B.ZONE_MOST, value))
    end

    return { w = one(zone.w, base.w), d = one(zone.d, base.d), h = one(zone.h, base.h) }
end

function B.zoneMiddle(kind, size, own)
    if kind == "cage" then return 0.0, 0.25 - size.d * 0.5, size.h * 0.5 end
    if type(own) == "table" and own.auto then return 0.0, 0.0, 0.0 end

    return 0.0, 0.0, size.h * 0.5
end

local function said(key)
    local text = lang and lang.strings and lang.strings[key]

    return type(text) == "string" and text ~= "" and text or nil
end

function B.nameOf(kind, place)
    if type(place) == "table" then
        local tile = B.tileOf(kind, place.model, place)

        if tile and tile.label then return tile.label end
    end

    local name = said(("game_%s"):format(kind)) or said(("builder_kind_%s"):format(kind))

    return name or (tostring(kind):gsub("_", " "):gsub("^%l", string.upper))
end

local all, tiles, byId, byKind, allById = nil, nil, {}, {}, {}
local builtIn = nil

local function build()
    all, tiles, byId, byKind, allById = {}, {}, {}, {}, {}
    builtIn = lang and lang.code

    local function add(tile)
        if allById[tile.id] then return end

        tile.image = tile.image or pictureOf(tile.id)
        tile.desc = tile.desc or said(("builder_desc_%s"):format(tile.id))
        tile.role = tile.role or ROLE[tile.id]
        tile.hidden = HIDDEN[tile.id] or nil
        all[#all + 1] = tile
        allById[tile.id] = tile
        byKind[tile.kind] = byKind[tile.kind] or tile
    end

    for _, game in ipairs(MS.ORDER) do
        if P.KINDS[game] then
            add({ id = game, kind = game, cat = "machines", label = B.nameOf(game), image = CARDS:format(game), swap = "machine", vegas = MS.LOOKS[game] ~= nil })
        end
    end

    for cat, kinds in pairs(IN) do
        for _, kind in ipairs(kinds) do
            if P.KINDS[kind] and not NEVER[kind] then add({ id = kind, kind = kind, cat = cat, label = B.nameOf(kind), swap = TABLES[cat] and "table" or nil }) end

            if kind == "roulette" and P.KINDS[kind] then
                add({ id = B.PLAIN_ROULETTE, kind = kind, cat = cat, label = said("game_roulette_plain") or "Roulette", swap = "table", data = { strike = false } })
            end

            if kind == "bouncer" and P.KINDS[kind] then
                add({ id = B.GUARD, kind = kind, cat = cat, label = said("builder_kind_guard") or "Guard", data = { alone = true } })
            end

            if kind == "casino_office" and P.KINDS[kind] then
                local L = casino.business and casino.business.LAYOUT
                local monitor = casino.office and casino.office.MONITOR

                add({
                    id = B.BOSS_COMPUTER, kind = kind, cat = cat, label = said("builder_boss_computer") or "Boss Computer",
                    model = monitor and monitor.model or nil, rise = L and (L.monitor.z - L.top) or nil, data = { own = { auto = true } },
                })
            end
        end
    end

    local rest = {}

    for kind in pairs(P.KINDS) do
        if not allById[kind] and not NEVER[kind] then rest[#rest + 1] = kind end
    end

    table.sort(rest)

    for _, kind in ipairs(rest) do add({ id = kind, kind = kind, cat = "more", label = B.nameOf(kind) }) end

    local catOrder, kindOrder = {}, {}

    for index, cat in ipairs(B.CATS) do catOrder[cat.id] = index end

    for _, kinds in pairs(IN) do
        for index, kind in ipairs(kinds) do kindOrder[kind] = index end
    end

    for index, game in ipairs(MS.ORDER) do kindOrder[game] = index end

    for index, tile in ipairs(all) do tile.n = index end

    table.sort(all, function(a, b)
        local ca, cb = catOrder[a.cat] or 99, catOrder[b.cat] or 99

        if ca ~= cb then return ca < cb end

        local ka, kb = kindOrder[a.kind] or 999, kindOrder[b.kind] or 999

        if ka ~= kb then return ka < kb end

        return a.n < b.n
    end)

    for _, tile in ipairs(all) do
        tile.parked = B.isParked(tile.kind) or nil

        if not tile.parked and not tile.hidden then
            tiles[#tiles + 1] = tile
            byId[tile.id] = tile
        end
    end
end

local function stale()
    return not tiles or builtIn ~= (lang and lang.code)
end

function B.tiles()
    if stale() then build() end

    return tiles
end

function B.tile(id)
    if stale() then build() end

    return byId[tostring(id)]
end

function B.tileAny(id)
    if stale() then build() end

    return allById[tostring(id)]
end

function B.isGuard(kind, place)
    if kind ~= "bouncer" or type(place) ~= "table" then return false end

    local data = type(place.data) == "table" and place.data or place

    return place.alone == true or data.alone == true
end

function B.tileOf(kind, model, place)
    if stale() then build() end
    if kind == "casino_office" and type(place) == "table" then
        local data = type(place.data) == "table" and place.data or place
        local own = type(place.own) == "table" and place.own or type(data.own) == "table" and data.own or nil

        if own and own.auto then return allById[B.BOSS_COMPUTER] end
    end
    if kind == "roulette" and casino.roulette and casino.roulette.plainAt and casino.roulette.plainAt(place) then return allById[B.PLAIN_ROULETTE] end
    if B.isGuard(kind, place) then return allById[B.GUARD] end

    return byKind[kind]
end

function B.cabinetsOf(kind)
    if not MS.LOOKS[kind] then return {} end

    local out = {}

    if MS.GAMES[kind] and MS.GAMES[kind].cabinet == "crest" and MS.GAMES[kind].body then out[#out + 1] = "crest" end

    for _, family in ipairs(MS.FAMILY_ORDER) do out[#out + 1] = family end

    return out
end

B.CABINET_NAMES = { crest = "Crest", halo = "Halo", twin = "Twin", pillar = "Pillar", grand = "Grand" }
B.TRIM_NAMES = { onyx = "Onyx", ember = "Ember", royal = "Royal", rose = "Rose", neon = "Neon", jade = "Jade" }

function B.stoolName(value)
    return said(("builder_stool_%s"):format(value)) or tostring(value)
end

function B.topperName(value)
    return said(("builder_topper_%s"):format(value)) or tostring(value)
end

function B.topperChoice(family)
    return MS.isVegas(family) and family ~= "pillar"
end

function B.arrangeName(value)
    return said(("builder_arrange_%s"):format(value)) or tostring(value)
end

function B.stylesOf(kind, place)
    if MS.isMachine(kind) then return {} end

    if kind == "prize_podium" then return {} end

    if B.isGuard(kind, place) then return {} end

    local def = P.KINDS[kind]

    return def and def.models and #def.models > 1 and def.models or {}
end

local STYLE_KEYS = {
    bar = { "builder_style_bar_trolley", "builder_style_bar_till" },
    bouncer = { "builder_style_bouncer_rope", "builder_style_bouncer_post" },
    blackjack = { "builder_style_look_classic", "builder_style_look_midnight", "builder_style_look_side" },
    roulette = { "builder_style_look_classic", "builder_style_look_midnight" },
    holdem = { "builder_style_poker_eight", "builder_style_poker_four", "builder_style_poker_four_two" },
}

function B.styleName(kind, index)
    local keys = STYLE_KEYS[kind]

    return keys and keys[index] and said(keys[index]) or lang:get("builder_style_n", index)
end

function B.doorOf(kind, place)
    if kind == "bouncer" then return not B.isGuard(kind, place) and "door" or nil end

    local def = P.KINDS[kind]

    if not def then return nil end
    if (tonumber(def.seats) or 0) > 0 then return "play" end
    if casino.poker and casino.poker.isPoker and casino.poker.isPoker(kind) then return "play" end

    return nil
end

function B.lookFor(kind, want)
    want = type(want) == "table" and want or {}

    local crest = want.family == "crest"
    local look = MS.lookOf(kind, { family = not crest and want.family or nil, trim = want.trim, stool = want.stool, topper = want.topper })

    if crest and MS.GAMES[kind] and MS.GAMES[kind].cabinet == "crest" and MS.GAMES[kind].body then
        return look, MS.GAMES[kind].body, true
    end

    return look, MS.bodiesOf(look)[1], false
end

B.REACH = { least = 20, most = 400, default = 120, auto = 40, margin = 10 }

casino = casino or {}

local P = casino.places

P.RETIRED = {
    belllap            = { name = "Bell Lap" },
    bigsix             = { name = "Big Six" },
    blackjack_switch   = { name = "Blackjack Switch", type = "table", cat = "cards" },
    blast_pad          = { name = "Blast Pad", type = "machine" },
    caribbean_stud     = { name = "Caribbean Stud", type = "table", cat = "cards" },
    casino_war         = { name = "Casino War", type = "table", cat = "cards" },
    chip_cascade       = { name = "Chip Cascade", type = "machine" },
    craps              = { name = "Craps", type = "table", cat = "dice" },
    crosswalk          = { name = "Crosswalk", type = "machine" },
    dragon_tiger       = { name = "Dragon Tiger", type = "table", cat = "cards" },
    ez_baccarat        = { name = "EZ Baccarat", type = "table", cat = "cards" },
    four_card_poker    = { name = "Four Card Poker", type = "table", cat = "cards" },
    free_bet_blackjack = { name = "Free Bet Blackjack", type = "table", cat = "cards" },
    golden_hour        = { name = "Golden Hour Wheel", type = "machine" },
    hot_air            = { name = "Hot Air Hustle", type = "machine" },
    keno_blower        = { name = "Keno Blower" },
    keno_board         = { name = "Keno Board" },
    keno_counter       = { name = "Keno Counter" },
    keno_kiosk         = { name = "Keno Kiosk" },
    let_it_ride        = { name = "Let It Ride", type = "table", cat = "cards" },
    mississippi_stud   = { name = "Mississippi Stud", type = "table", cat = "cards" },
    omaha              = { name = "Pot-Limit Omaha", type = "table", cat = "poker" },
    pai_gow            = { name = "Pai Gow Poker", type = "table", cat = "cards" },
    poker_lottery      = { name = "Lottery Sit-and-Go" },
    poker_sng          = { name = "Sit-and-Go", type = "table", cat = "poker" },
    pressure_plates    = { name = "Pressure Plates", type = "machine" },
    prize_claw         = { name = "Prize Claw" },
    race_diamond       = { name = "Inside Track Wall" },
    race_terminal      = { name = "Betting Terminal" },
    race_wall          = { name = "Race Screen" },
    rig_race           = { name = "Rig Race", type = "machine" },
    scaffold_climb     = { name = "Scaffold Climb", type = "machine" },
    shutter_wheel      = { name = "Shutter Wheel", type = "machine" },
    sic_bo             = { name = "Sic Bo", type = "table", cat = "dice" },
    slots              = { name = "Slots (GTA cabinets)" },
    spanish_21         = { name = "Spanish 21", type = "table", cat = "cards" },
    sports_board       = { name = "Sports Board" },
    starfall_grand     = { name = "Bellfall" },
    three_card_poker   = { name = "Three Card Poker", type = "table", cat = "cards" },
    ultimate_holdem    = { name = "Ultimate Texas Hold'em", type = "table", cat = "cards" },
    vinewood_streak    = { name = "Vinewood Streak", type = "machine" },
}

local KEPT_CAT = { blackjack = "cards", baccarat = "cards", holdem = "poker", roulette = "dice" }

local function O() return casino.owners end

local function firstOf(list, kind)
    local owners = O()
    local fallback

    for _, game in ipairs(list or {}) do
        if P.KINDS[game] and owners.typeOf(game) == kind and owners.forPlayers(game) then
            if owners.placeable(game) then return game end

            fallback = fallback or game
        end
    end

    return fallback
end

local function allTables()
    local out = {}

    for _, cat in ipairs(O().TABLE_CATS) do
        for _, game in ipairs(cat.kinds) do out[#out + 1] = game end
    end

    return out
end

function P.retiredAs(kind)
    local owners = O()

    if type(kind) ~= "string" or not owners or not casino.machines then return nil end

    local old = P.RETIRED[kind]
    local was, cat

    if old then
        was, cat = old.type, old.cat
    elseif P.KINDS[kind] and owners.typeOf(kind) == nil and KEPT_CAT[kind] then
        was, cat = "table", KEPT_CAT[kind]
    end

    if not was then return nil end

    local game

    if was == "machine" then
        game = firstOf(casino.machines.ORDER, "machine")
    else
        for _, group in ipairs(owners.TABLE_CATS) do
            if group.id == cat then game = firstOf(group.kinds, "table") end
        end

        game = game or firstOf(allTables(), "table")
    end

    if not game then return nil end

    return game, was
end

function P.retireKept(kind)
    local owners = O()

    return KEPT_CAT[kind] ~= nil and owners ~= nil and owners.typeOf(kind) == nil
end

local function nameOf(kind, data)
    local R = casino.roulette
    local plain = kind == "roulette" and type(data) == "table" and R and R.plainAt and R.plainAt({ data = data })
    local text = lang and lang.strings and lang.strings[plain and "game_roulette_plain" or "game_" .. tostring(kind)]

    return type(text) == "string" and text ~= "" and text or tostring(kind)
end

function P.retiredName(kind, data)
    local old = P.RETIRED[kind]

    return old and old.name or nameOf(kind, data)
end

local function decode(text)
    if type(text) ~= "string" or text == "" then return {} end

    local ok, value = pcall(json.decode, text)

    return ok and type(value) == "table" and value or {}
end

local function houseOfRow(row, data)
    local house = tonumber(data.house)

    if house then return house end

    local owner = type(row.owner) == "string" and row.owner:match("^casino:(%d+)$")

    return tonumber(owner)
end

local DROP = { "family", "trim", "stool", "topper", "cap", "colors", "spot" }

local left = {}
local turned = 0

function P.retire(row)
    local known = P.KINDS[row.game] ~= nil
    local data = decode(row.data)
    local house = houseOfRow(row, data)

    if known and not house then return row end

    local game, kind = nil, nil

    if house then game, kind = P.retiredAs(row.game) end

    if known and not game then return row end

    if not game then
        left[#left + 1] = { id = row.id, kind = row.game, x = tonumber(row.x) or 0.0, y = tonumber(row.y) or 0.0, z = tonumber(row.z) or 0.0, bucket = row.bucket or 0, data = data, house = house, owner = row.owner }

        return nil
    end

    local owners = O()
    local choice = owners.choiceOf(kind, { kind = game }, game)

    if not choice then
        left[#left + 1] = { id = row.id, kind = row.game, x = tonumber(row.x) or 0.0, y = tonumber(row.y) or 0.0, z = tonumber(row.z) or 0.0, bucket = row.bucket or 0, data = data, house = house, owner = row.owner }

        return nil
    end

    local after = owners.cleanData(data)

    for _, key in ipairs(DROP) do after[key] = nil end
    for key, value in pairs(choice.data or {}) do after[key] = value end

    after.house = house

    local ok, done = pcall(MySQL.update.await,
        "UPDATE gg_studio_casino_places SET game = ?, model = ?, x = ?, y = ?, z = ?, heading = ?, data = ? WHERE id = ?",
        { choice.kind, choice.model, row.x, row.y, row.z, row.heading, json.encode(after), row.id }
    )

    if not ok or not done or done < 1 then
        gg.print.error(("Player casinos: place %s (casino %s) is %s, a game no longer in gg_casino, and could not be turned into %s: %s"):format(
            tostring(row.id), tostring(house), P.retiredName(row.game, data), choice.kind, tostring(ok and "the database did not take it" or done)))

        left[#left + 1] = { id = row.id, kind = row.game, x = tonumber(row.x) or 0.0, y = tonumber(row.y) or 0.0, z = tonumber(row.z) or 0.0, bucket = row.bucket or 0, data = data, house = house, owner = row.owner }

        return nil
    end

    gg.print.log(("Player casinos: place %s (casino %d) was %s, %s. It is now %s; its owner can change its game."):format(
        tostring(row.id), house, P.retiredName(row.game, data), known and "a game player casinos can no longer have" or "a game no longer in gg_casino",
        nameOf(choice.kind, after)))

    turned = turned + 1

    local out = {}

    for key, value in pairs(row) do out[key] = value end

    out.game, out.model, out.data = choice.kind, choice.model, json.encode(after)

    return out
end

local KVP = "gg_casino:retired_left"

function P.retireDone()
    local rows = left

    left = {}

    if #rows == 0 then
        pcall(DeleteResourceKvp, KVP)

        return
    end

    local ids = {}

    for _, row in ipairs(rows) do ids[#ids + 1] = tonumber(row.id) or 0 end

    table.sort(ids)

    local key = table.concat(ids, ",")
    local okKvp, seen = pcall(GetResourceKvpString, KVP)

    if okKvp and seen == key then return end

    pcall(SetResourceKvp, KVP, key)

    local B = casino.builder
    local list, byId = {}, {}

    if B and B.casinos then
        local ok, a, b = pcall(B.casinos)

        if ok then list, byId = a or {}, b or {} end
    end

    local groups, order = {}, {}

    for _, row in ipairs(rows) do
        local label

        if row.house then
            label = ("player casino %d"):format(row.house)
        else
            for _, c in ipairs(list) do
                local ok, yes = pcall(B.member, row, c, byId)

                if ok and yes then label = ("%s (%s)"):format(tostring(c.name), tostring(c.id)) break end
            end

            label = label or "the floor outside every casino"
        end

        if not groups[label] then
            groups[label] = { count = 0, names = {}, seen = {} }
            order[#order + 1] = label
        end

        local g = groups[label]
        local name = P.retiredName(row.kind, row.data)

        g.count = g.count + 1

        if not g.seen[name] then
            g.seen[name] = 0
            g.names[#g.names + 1] = name
        end

        g.seen[name] = g.seen[name] + 1
    end

    table.sort(order)

    for _, label in ipairs(order) do
        local g = groups[label]
        local parts = {}

        for _, name in ipairs(g.names) do parts[#parts + 1] = ("%s x%d"):format(name, g.seen[name]) end

        gg.print.log(("Games no longer in gg_casino: %d place%s on %s left out (%s). Their rows stay in gg_studio_casino_places."):format(
            g.count, g.count == 1 and "" or "s", label, table.concat(parts, ", ")))
    end
end

function P.retiredLeft()
    return left
end

function P.retiredTurned()
    return turned
end

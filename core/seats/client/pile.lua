casino = casino or {}

local P = casino.places

local Pile = {}

casino.pile = Pile

local STACK = 10
local CHIP = 0.0061

local TALL = 20

local THIN = 5

local STAKE = 12
local AROUND = {
    { 0.0, 0.0 }, { 0.043, 0.0 }, { -0.043, 0.0 }, { 0.0215, 0.037 }, { -0.0215, 0.037 }, { 0.0215, -0.037 }, { -0.0215, -0.037 },
}

local STOCK = {
    { value = 10000, stack = "vw_prop_chip_10kdollar_st",  one = "vw_prop_chip_10kdollar_x1" },
    { value = 5000,  stack = "vw_prop_chip_5kdollar_st",   one = "vw_prop_chip_5kdollar_x1" },
    { value = 1000,  stack = "vw_prop_chip_1kdollar_st",   one = "vw_prop_chip_1kdollar_x1" },
    { value = 500,   stack = "vw_prop_chip_500dollar_st",  one = "vw_prop_chip_500dollar_x1" },
    { value = 100,   stack = "vw_prop_chip_100dollar_st",  one = "vw_prop_chip_100dollar_x1" },
    { value = 50,    stack = "vw_prop_chip_50dollar_st",   one = "vw_prop_chip_50dollar_x1" },
    { value = 10,    stack = "vw_prop_chip_10dollar_st",   one = "vw_prop_chip_10dollar_x1" },
}

local built = { sign = nil, chips = STOCK }

local function chipsNow()
    local K = casino.chipKinds
    local sign = K.sign()

    if sign == built.sign then return built.chips end

    local chips = {}
    local list = K.list()

    for index = #list, 1, -1 do
        local kind = list[index]

        chips[#chips + 1] = { value = kind.units, stack = kind.stack, one = kind.one }
    end

    built.sign, built.chips = sign, #chips > 0 and chips or STOCK

    return built.chips
end

Pile.chips = chipsNow
Pile.CHIP = CHIP
Pile.TALL = TALL

function Pile.warm()
    for _, chip in ipairs(chipsNow()) do
        RequestModel(joaat(chip.stack))
        RequestModel(joaat(chip.one))
    end

    if casino.cashTables and casino.cashTables.warm then casino.cashTables.warm() end
end

local function towersOf(counts)
    local n = 0

    for _, count in ipairs(counts) do n = n + (count + TALL - 1) // TALL end

    return n
end

function Pile.count(amount, room, most)
    local CHIPS = chipsNow()
    local rest = math.max(0, math.floor(tonumber(amount) or 0))
    local counts = {}

    for index, chip in ipairs(CHIPS) do
        counts[index] = (most and chip.value > most) and 0 or rest // chip.value
        rest = rest - counts[index] * chip.value

        if most and #CHIPS > 1 then counts[index] = math.min(counts[index], TALL) end
    end

    for _ = 1, room > 1 and 200 or 0 do
        local broke = false

        for index = 1, #CHIPS - 1 do
            local into = CHIPS[index].value // CHIPS[index + 1].value

            if counts[index] > 0 and counts[index + 1] < THIN and counts[index + 1] + into <= TALL
                and CHIPS[index].value % CHIPS[index + 1].value == 0 then
                counts[index] = counts[index] - 1
                counts[index + 1] = counts[index + 1] + into

                if towersOf(counts) <= room then
                    broke = true

                    break
                end

                counts[index] = counts[index] + 1
                counts[index + 1] = counts[index + 1] - into
            end
        end

        if not broke then break end
    end

    return counts
end

function Pile.towers(amount, room, most)
    local CHIPS = chipsNow()
    local towers = {}

    for index, count in ipairs(Pile.count(amount, room, most)) do
        while count > 0 do
            local take = math.min(TALL, count)

            towers[#towers + 1] = { { chip = CHIPS[index], count = take } }
            count = count - take
        end
    end

    while #towers > room and room > 0 do
        local last = table.remove(towers)
        local into = towers[#towers]

        if into[#into].chip ~= last[1].chip then
            for _, part in ipairs(last) do into[#into + 1] = part end
        end
    end

    return towers
end

local hangs = {}

local function hangOf(model)
    if not hangs[model] then
        local low = GetModelDimensions(joaat(model))

        hangs[model] = -low.z
    end

    return hangs[model]
end

local talls = {}

local function tallOf(model)
    if not talls[model] then
        local low, high = GetModelDimensions(joaat(model))

        talls[model] = high.z - low.z
    end

    return talls[model]
end

local function cashAt(point)
    local CASH = casino.cashTables

    return CASH and CASH.lookAt and CASH.lookAt(point) or nil
end

local function mostAt(place)
    local state = P.drawn and P.drawn(place.id) or nil
    local live = state and (state.cards or state.roulette)
    local most = live and tonumber(live.max) or nil

    if not most and state and state.poker and state.poker.board and state.poker.board.buyin then
        most = tonumber(state.poker.board.buyin[2])
    end

    if most and most > 0 then return most end

    local def = P.KINDS and P.KINDS[place.kind]

    return Pile.most(def and def.game or place.kind)
end

local function worthOf(towers)
    local worth = 0

    for _, tower in ipairs(towers) do
        local shown, chip = 0, nil

        for _, part in ipairs(tower) do
            shown = shown + part.count * part.chip.value

            if chip == nil then chip = part.chip elseif chip ~= part.chip then chip = false end
        end

        worth = worth + ((chip and tower.count) and math.max(shown, tower.count * chip.value) or shown)
    end

    return worth
end

local function raise(tower, foot, facing, shape)
    local props = {}
    local z = 0.0

    local function put(model, at, turn)
        local lift = at + hangOf(model)
        local prop = P.object(model, foot + vector3(0.0, 0.0, lift), facing + turn)

        if prop then
            SetEntityCollision(prop, false, false)
            props[#props + 1] = { entity = prop, lift = lift }
        end
    end

    if shape then
        for _, part in ipairs(shape.parts) do
            put(part.model, z, part.turn or 0.0)
            z = z + tallOf(part.model)
        end

        return props, #props > 0 and z or 0.0
    end

    for index, part in ipairs(tower) do
        local odd = part.count % STACK

        if index == 1 and odd > 0 then
            put(part.chip.stack, -(STACK - odd) * CHIP, 0.0)
            z = odd * CHIP
            odd = 0
        end

        for level = 1, part.count // STACK do
            put(part.chip.stack, z, (level * 37) % 14 - 7)
            z = z + STACK * CHIP
        end

        for k = 1, odd do
            put(part.chip.one, z, (k * 53) % 30)
            z = z + CHIP
        end
    end

    return props, z
end

function Pile.most(game)
    local row = cfg and cfg.games and cfg.games[game]
    local def = casino.games and casino.games.get and casino.games.get(game)

    return tonumber(row and row.maxBet) or (def and def.limits and tonumber(def.limits.max)) or nil
end

local function asOne(towers)
    local one, count = {}, 0

    for _, tower in ipairs(towers) do
        for _, part in ipairs(tower) do
            if part.count > 0 then one[#one + 1] = part end
        end

        count = count + (tower.count or 0)
    end

    one.count = count > 0 and count or nil

    return #one > 0 and { one } or {}
end

local function lay(spots, facing, towers, worth, top)
    local pile = { spots = spots, facing = facing, towers = {} }
    local cash = spots[1] and cashAt(spots[1]) or nil
    local shape = nil

    if cash then
        worth = worth or worthOf(towers)
        towers = asOne(towers)
        shape = casino.cashTables.shape(worth, tonumber(top) or mostAt(cash))
    end

    for index, tower in ipairs(towers) do
        local foot = spots[index]
        local props, height = raise(tower, foot, facing, shape)

        if #props > 0 then
            pile.towers[#pile.towers + 1] = {
                props = props, base = foot, height = height, parts = tower, chip = tower[1].chip, count = tower.count,
                ticket = shape and true or nil, reach = shape and shape.reach or nil, band = shape and shape.band or nil,
            }
        end
    end

    return pile
end

function Pile.build(spots, facing, amount, most, top)
    return lay(spots, facing, Pile.towers(amount, #spots, most), math.max(0, math.floor(tonumber(amount) or 0)), top)
end

Pile.byHand = Pile.byHand or {}

for _, kind in ipairs({
    "blackjack", "baccarat",
}) do
    Pile.byHand[kind] = true
end

Pile.HOUSE = TALL

function Pile.countsOf(held, most, room, least)
    local CHIPS = chipsNow()
    local counts, kinds, over = {}, 0, 0

    for index, chip in ipairs(CHIPS) do
        local count = 0

        if held == true then
            count = #CHIPS == 1 and Pile.HOUSE * math.max(1, room or 1) or Pile.HOUSE
        elseif type(held) == "table" then
            for _, kind in ipairs(held) do
                if kind.units == chip.value then count = count + kind.count end
            end
        end

        if most and chip.value > most then
            if held ~= true then over = over + count * chip.value end

            count = 0
        end

        counts[index] = count
    end

    for index, chip in ipairs(CHIPS) do
        if over > 0 and (not most or chip.value <= most) then
            counts[index] = counts[index] + over // chip.value
            over = over % chip.value
        end

        if counts[index] > 0 then kinds = kinds + 1 end
    end

    for _, under in ipairs({ true, false }) do
        for index = #CHIPS, 1, -1 do
            if kinds <= room then break end

            if counts[index] > 0 and (not under or (least and CHIPS[index].value < least)) then
                counts[index] = 0
                kinds = kinds - 1
            end
        end
    end

    return counts
end

function Pile.exact(held)
    local counts = {}

    for index, chip in ipairs(chipsNow()) do
        counts[index] = 0

        for _, kind in ipairs(type(held) == "table" and held or {}) do
            if kind.units == chip.value then counts[index] = counts[index] + kind.count end
        end
    end

    return counts
end

function Pile.lay(spots, facing, counts)
    local CHIPS = chipsNow()
    local towers, feet = {}, {}
    local own = #spots >= #CHIPS

    if #CHIPS == 1 then
        local count = counts[1] or 0
        local left = count

        while left > 0 and #towers < #spots do
            local take = math.min(TALL, left)

            towers[#towers + 1] = { { chip = CHIPS[1], count = take }, count = count }
            feet[#feet + 1] = spots[#towers]
            left = left - take
        end

        return lay(feet, facing, towers)
    end

    for index, count in ipairs(counts) do
        if count > 0 and #towers < #spots then
            towers[#towers + 1] = { { chip = CHIPS[index], count = math.min(TALL, count) }, count = count }
            feet[#feet + 1] = own and spots[index] or spots[#towers]
        end
    end

    return lay(feet, facing, towers)
end

function Pile.update(old, spots, facing, counts)
    local CHIPS = chipsNow()

    if not old or #spots < #CHIPS or #CHIPS == 1 then
        local pile = Pile.lay(spots, facing, counts)

        return pile, pile.towers, old and old.towers or {}
    end

    local have, fresh = {}, {}
    local pile = { spots = spots, facing = facing, towers = {} }

    for _, tower in ipairs(old.towers) do have[tower.chip.value] = tower end

    for index, count in ipairs(counts) do
        local chip = CHIPS[index]
        local was = have[chip.value]
        local shown = math.min(TALL, count)

        if count > 0 and was and was.parts[1].count == shown and #(was.base - spots[index]) < 0.001 then
            was.count, have[chip.value] = count, nil
            pile.towers[#pile.towers + 1] = was
        elseif count > 0 then
            local made = lay({ spots[index] }, facing, { { { chip = chip, count = shown }, count = count } }).towers[1]

            if made then
                pile.towers[#pile.towers + 1] = made
                fresh[#fresh + 1] = made
            end
        end
    end

    local stale = {}

    for _, tower in pairs(have) do stale[#stale + 1] = tower end

    return pile, fresh, stale
end

function Pile.only(value, count)
    local counts = {}

    for index, chip in ipairs(chipsNow()) do counts[index] = chip.value == value and count or 0 end

    return counts
end

function Pile.less(counts, amount)
    local CHIPS = chipsNow()
    local out, rest = {}, math.max(0, math.floor(tonumber(amount) or 0))

    for index, count in ipairs(counts) do
        local take = math.min(count, rest // CHIPS[index].value)

        out[index] = count - take
        rest = rest - take * CHIPS[index].value
    end

    return out
end

function Pile.without(counts, parts)
    local out = {}

    for index, chip in ipairs(chipsNow()) do
        out[index] = math.max(0, (counts[index] or 0) - (parts[chip.value] or 0))
    end

    return out
end

function Pile.sig(parts)
    local out = {}

    for _, chip in ipairs(chipsNow()) do
        local count = parts[chip.value]

        if count and count > 0 then out[#out + 1] = ("%dx%d"):format(count, chip.value) end
    end

    return table.concat(out, ",")
end

function Pile.stake(at, facing, parts, around, top)
    local towers, tower, height = {}, {}, 0
    local worth = 0

    around = around or AROUND

    for _, chip in ipairs(chipsNow()) do
        local count = parts[chip.value] or 0

        worth = worth + count * chip.value

        while count > 0 do
            local take = math.min(count, STAKE - height)

            tower[#tower + 1] = { chip = chip, count = take }
            height, count = height + take, count - take

            if height == STAKE then towers[#towers + 1], tower, height = tower, {}, 0 end
        end
    end

    if height > 0 then towers[#towers + 1] = tower end

    while #towers > #around do
        local last = table.remove(towers)
        local into = towers[#towers]
        local high = 0

        for _, part in ipairs(into) do high = high + part.count end

        for _, part in ipairs(last) do
            local take = math.min(part.count, TALL - high)

            if take > 0 then
                into[#into + 1] = { chip = part.chip, count = take }
                high = high + take
            end
        end
    end

    local h = math.rad(facing)
    local rx, ry, fx, fy = math.cos(h), math.sin(h), -math.sin(h), math.cos(h)
    local feet = {}

    for index = 1, #towers do
        local off = around[index]

        feet[index] = at + vector3(rx * off[1] + fx * off[2], ry * off[1] + fy * off[2], 0.0)
    end

    return lay(feet, facing, towers, worth, top)
end

function Pile.loose(at, facing, value)
    for _, chip in ipairs(chipsNow()) do
        if chip.value == value then return lay({ at }, facing, { { { chip = chip, count = 0 }, { chip = chip, count = 1 } } }) end
    end

    return nil
end

function Pile.runs(at, facing, runs)
    local byValue, tower, total = {}, {}, 0

    for _, chip in ipairs(chipsNow()) do byValue[chip.value] = chip end

    for _, run in ipairs(runs) do
        if byValue[run[1]] then
            tower[#tower + 1] = { chip = byValue[run[1]], count = run[2] }
            total = total + run[2]
        end
    end

    tower.count = total

    if #tower == 0 then return { spots = { at }, facing = facing, towers = {} } end

    return lay({ at }, facing, { tower })
end

function Pile.clear(pile)
    if not pile then return end

    for _, tower in ipairs(pile.towers) do
        for _, part in ipairs(tower.props) do P.delete(part.entity) end
    end

    pile.towers = {}
end

function Pile.after(towers)
    if #towers == 0 then return end

    CreateThread(function()
        Wait(0)
        Wait(0)
        Pile.clear({ towers = towers })
    end)
end

function Pile.peel(pile)
    local out, chips = {}, {}

    for _, tower in ipairs(pile.towers) do
        if tower.ticket then
            out[#out + 1] = tower
        else
            chips[#chips + 1] = tower

            local lifted, z = {}, 0.0

            for _, part in ipairs(tower.parts or {}) do
                local foot = tower.base + vector3(0.0, 0.0, z)
                local parts = { { chip = part.chip, count = 0 }, { chip = part.chip, count = part.count } }
                local props, height = raise(parts, foot, pile.facing, nil)

                if #props > 0 then lifted[#lifted + 1] = { props = props, base = foot, height = height, parts = parts, chip = part.chip, count = part.count } end

                z = z + height
            end

            for index = #lifted, 1, -1 do out[#out + 1] = lifted[index] end
        end
    end

    pile.towers = chips
    Pile.clear(pile)

    return out
end

function Pile.top(tower)
    local last = tower.props[#tower.props]

    return last and last.entity or nil
end

function Pile.move(tower, at)
    for _, part in ipairs(tower.props) do
        SetEntityCoordsNoOffset(part.entity, at.x, at.y, at.z + part.lift, false, false, false)
    end

    tower.base = at
end

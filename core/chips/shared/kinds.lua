casino = casino or {}

casino.chipKinds = casino.chipKinds or {}

local K = casino.chipKinds

K.MODELS = {
    { one = "vw_prop_chip_10dollar_x1",  stack = "vw_prop_chip_10dollar_st" },
    { one = "vw_prop_chip_50dollar_x1",  stack = "vw_prop_chip_50dollar_st" },
    { one = "vw_prop_chip_100dollar_x1", stack = "vw_prop_chip_100dollar_st" },
    { one = "vw_prop_chip_500dollar_x1", stack = "vw_prop_chip_500dollar_st" },
    { one = "vw_prop_chip_1kdollar_x1",  stack = "vw_prop_chip_1kdollar_st" },
    { one = "vw_prop_chip_5kdollar_x1",  stack = "vw_prop_chip_5kdollar_st" },
    { one = "vw_prop_chip_10kdollar_x1", stack = "vw_prop_chip_10kdollar_st" },
}

K.SEVEN = {
    { item = "gg_casino_chip_white",  color = "#F2F2EE", value = 10 },
    { item = "gg_casino_chip_black",  color = "#1A1A1A", value = 100 },
    { item = "gg_casino_chip_purple", color = "#6A2C91", value = 500 },
    { item = "gg_casino_chip_yellow", color = "#E8B90E", value = 1000 },
    { item = "gg_casino_chip_orange", color = "#E86A12", value = 5000 },
    { item = "gg_casino_chip_green",  color = "#1E8C3A", value = 10000 },
    { item = "gg_casino_chip_red",    color = "#C8202A", value = 50 },
}

local function whole(value)
    return math.max(0, math.floor(tonumber(value) or 0))
end

function K.unit()
    local cage = cfg and cfg.settings and cfg.settings.cage

    return math.max(1, whole(cage and cage.chip_value))
end

function K.dollars(units)
    local dollars = whole(units) * K.unit()

    if lang and lang.money then return lang.money(dollars) end

    local text = tostring(dollars):reverse():gsub("(%d%d%d)", "%1,"):reverse()

    return "$" .. (text:gsub("^,", ""))
end

function K.single()
    local cage = cfg and cfg.settings and cfg.settings.cage

    if type(cage) ~= "table" or cage.chip_mode ~= "single" then return nil end

    local item = type(cage.chip_item) == "string" and cage.chip_item:lower() or ""

    return item ~= "" and item or false
end

local last = { sign = nil, list = {} }

function K.list()
    local cage = cfg and cfg.settings and cfg.settings.cage
    local rows = type(cage) == "table" and type(cage.chips) == "table" and cage.chips or {}
    local unit = K.unit()
    local single = K.single()
    local color = type(cage) == "table" and type(cage.chip_color) == "string" and cage.chip_color or "#1A1A1A"
    local parts = { tostring(unit), tostring(single), single ~= nil and color or "" }

    for _, row in ipairs(rows) do
        if type(row) == "table" then parts[#parts + 1] = ("%s|%s|%s"):format(row.item, row.color, row.value) end
    end

    local sign = table.concat(parts, ";")

    if sign == last.sign then return last.list end

    if single ~= nil then
        local model = K.MODELS[1]

        last.sign = sign
        last.list = { { item = single or "", color = color, units = 1, slot = 1, dollars = unit, one = model.one, stack = model.stack } }

        return last.list
    end

    local list, seenUnits, seenItems = {}, {}, {}

    local function take(row)
        local item = type(row) == "table" and type(row.item) == "string" and row.item:lower() or ""
        local units = type(row) == "table" and whole(row.value) // unit or 0
        local itemOk = item ~= "" and not seenItems[item]

        if itemOk and units >= 1 and not seenUnits[units] then
            seenUnits[units] = true
            seenItems[item] = true

            list[#list + 1] = { item = item, color = type(row.color) == "string" and row.color or "#FFFFFF", units = units }
        end
    end

    for _, row in ipairs(rows) do take(row) end

    table.sort(list, function(a, b) return a.units < b.units end)
    while #list > #K.MODELS do table.remove(list) end

    for slot, kind in ipairs(list) do
        kind.slot = slot
        kind.dollars = kind.units * unit
        kind.one = K.MODELS[slot].one
        kind.stack = K.MODELS[slot].stack
    end

    last.sign, last.list = sign, list

    return list
end

function K.parts(raw)
    if type(raw) ~= "table" then return nil end

    local known, parts, total = {}, {}, 0

    for _, kind in ipairs(K.list()) do known[kind.units] = true end

    for _, row in ipairs(raw) do
        local units = type(row) == "table" and whole(row[1]) or 0
        local count = type(row) == "table" and whole(row[2]) or 0

        if known[units] and count > 0 then
            parts[units] = (parts[units] or 0) + count
            total = total + units * count
        end
    end

    if total < 1 then return nil end

    return parts, total
end

function K.partsList(parts)
    local out = {}

    for units, count in pairs(parts or {}) do
        if count > 0 then out[#out + 1] = { units, count } end
    end

    table.sort(out, function(a, b) return a[1] > b[1] end)
    return out
end

K.HANDS = { 1, 5, 10, 25, 100, 500, 1000 }

function K.hands(most)
    local out = {}

    for _, hand in ipairs(K.HANDS) do
        if #out == 0 or not most or hand <= most then out[#out + 1] = hand end
    end

    return out
end

function K.up(units)
    local first = K.list()[1]
    local step = first and first.units or 1

    return math.max(step, (whole(units) + step - 1) // step * step)
end

function K.sign()
    K.list()

    return last.sign
end

function K.make(units, kinds, prefer)
    local rest = whole(units)
    local counts = {}

    for index, kind in ipairs(kinds) do
        if prefer and kind.units == prefer then
            counts[index] = rest // kind.units
            rest = rest - counts[index] * kind.units
        end
    end

    for index = #kinds, 1, -1 do
        if not counts[index] then
            counts[index] = rest // kinds[index].units
            rest = rest - counts[index] * kinds[index].units
        end
    end

    return counts, rest
end

function K.take(units, held, kinds, prefer)
    units = whole(units)

    local total = 0

    for index, kind in ipairs(kinds) do total = total + whole(held[index]) * kind.units end

    if total < units then return nil end

    local used, rest = {}, units

    for index, kind in ipairs(kinds) do
        if prefer and kind.units == prefer then
            used[index] = math.min(whole(held[index]), rest // kind.units)
            rest = rest - used[index] * kind.units
        end
    end

    for index = #kinds, 1, -1 do
        if not used[index] then
            used[index] = math.min(whole(held[index]), rest // kinds[index].units)
            rest = rest - used[index] * kinds[index].units
        end
    end

    for index = 1, #kinds do used[index] = used[index] or 0 end

    local change = {}

    for index = 1, #kinds do change[index] = 0 end

    local loose = 0

    if rest > 0 then
        for index = 1, #kinds do
            if whole(held[index]) > used[index] then
                used[index] = used[index] + 1
                change, loose = K.make(kinds[index].units - rest, kinds)

                break
            end
        end
    end

    local take, give = {}, {}

    for index = 1, #kinds do
        local net = (change[index] or 0) - used[index]

        take[index] = net < 0 and -net or 0
        give[index] = net > 0 and net or 0
    end

    return take, give, loose
end

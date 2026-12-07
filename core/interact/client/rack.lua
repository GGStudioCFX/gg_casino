casino = casino or {}

local R = {}

casino.rack = R

R.KEYS = { 157, 158, 160, 164, 165, 159, 161 }

local COLOURS = { "#F2F2EE", "#C8202A", "#1A1A1A", "#6A2C91", "#E8B90E", "#E86A12", "#1E8C3A" }

local PICK_KVP = "gg_casino:chip:%s"

local shown = nil
local rects = {}

RegisterNUICallback("rackRects", function(data, cb)
    local list = type(data) == "table" and type(data.list) == "table" and data.list or {}
    local out = {}

    for _, r in ipairs(list) do
        if type(r) == "table" and type(r.id) == "string" then
            out[#out + 1] = { id = r.id, x0 = tonumber(r.x0) or 0, y0 = tonumber(r.y0) or 0, x1 = tonumber(r.x1) or 0, y1 = tonumber(r.y1) or 0 }
        end
    end

    rects = out
    cb({})
end)

function R.chips(most)
    local kinds = casino.chipKinds.list()
    local colours = {}

    if casino.chipKinds.single() ~= nil and kinds[1] then
        local out = {}

        for _, hand in ipairs(casino.chipKinds.hands(most)) do out[#out + 1] = { value = hand, color = kinds[1].color } end

        return out
    end

    for _, kind in ipairs(kinds) do colours[kind.units] = kind.color end

    local stock = casino.pile.chips()
    local out = {}

    for i = #stock, 1, -1 do
        local value = stock[i].value

        if #out == 0 or not most or value <= most then
            out[#out + 1] = { value = value, color = colours[value] or COLOURS[#out + 1] or "#FFFFFF" }
        end
    end

    return out
end

function R.cash(least, most)
    local out = {}
    local unit = casino.chipKinds.unit()

    for _, amount in ipairs(casino.cashTables.steps(least, most)) do
        local dollars = amount * unit
        local label = gg.util.formatMoney(dollars)

        out[#out + 1] = { value = amount, cash = true, label = label }
    end

    return out
end

function R.picked(game, chips, fits)
    local want = GetResourceKvpInt(PICK_KVP:format(game))
    local best = 1

    for i, chip in ipairs(chips) do
        if chip.value == want then return i end
        if fits and chip.value <= fits then best = i end
    end

    return best
end

function R.pick(game, chip)
    if chip then SetResourceKvpInt(PICK_KVP:format(game), chip.value) end
end

function R.kept(game)
    local value = tonumber(GetResourceKvpInt(PICK_KVP:format(game))) or 0

    return value > 0 and value or nil
end

function R.keyPick(chips, at, wheel)
    for i, control in ipairs(R.KEYS) do
        if i <= #chips and IsDisabledControlJustPressed(0, control) then return i end
    end

    if wheel and wheel ~= 0 and #chips > 0 then
        local to = math.max(1, math.min(#chips, (at or 1) + wheel))

        if to ~= at then return to end
    end

    return nil
end

function R.amount(value, least, most)
    local amount = math.max(least, value)

    if amount > most or amount <= 0 then return 0 end

    return amount
end

function R.hit(input)
    if not shown or not input then return nil end

    local over = nil

    for _, r in ipairs(rects) do
        if input.x >= r.x0 and input.x <= r.x1 and input.y >= r.y0 and input.y <= r.y1 then
            if r.id ~= "box" then
                local kind, key = r.id:match("^(%a+):(.+)$")

                if kind then return kind, kind == "chip" and tonumber(key) or key end
            end

            over = "box"
        end
    end

    return over
end

function R.show(spec)
    if shown ~= nil and R.same(spec, shown) then return end

    shown = R.copy(spec)
    SendNUIMessage({ action = "rack", data = spec })
end

function R.same(a, b)
    if a == b or (a ~= a and b ~= b) then return true end
    if type(a) ~= "table" or type(b) ~= "table" then return false end

    for k, v in pairs(a) do
        if not R.same(v, b[k]) then return false end
    end

    for k in pairs(b) do
        if a[k] == nil then return false end
    end

    return true
end

function R.copy(t)
    if type(t) ~= "table" then return t end

    local out = {}

    for k, v in pairs(t) do out[k] = R.copy(v) end

    return out
end

function R.hide()
    if shown == nil then return end

    shown = nil
    SendNUIMessage({ action = "rack", data = false })
end

function R.face(chips, room)
    local out = {}
    local keys = IsUsingKeyboard(0)

    for i, chip in ipairs(chips) do
        out[i] = {
            value = chip.value, color = chip.color, off = room ~= nil and chip.value > room,
            key = keys and i <= #R.KEYS and (casino.keys and casino.keys.cap(R.KEYS[i], tostring(i)) or tostring(i)) or nil,
            cash = chip.cash or nil, label = chip.label,
        }
    end

    return out
end

function R.left(counts)
    local left = {}

    for index, chip in ipairs(casino.pile.chips()) do left[chip.value] = (counts or {})[index] or 0 end

    return left
end

function R.held(chips, room, left)
    local out = R.face(chips, room)

    if not left or casino.chipKinds.single() ~= nil then return out end

    for i, chip in ipairs(chips) do
        local n = left[chip.value] or 0

        out[i].count = tostring(n)

        if n <= 0 then out[i].off = true end
    end

    return out
end

local clocks = {}

function R.clock(name, endsAt, total)
    local now = GetGameTimer()

    if not endsAt or endsAt <= now then
        clocks[name] = nil

        return nil
    end

    local c = clocks[name]

    if not c or c.endsAt ~= endsAt then
        c = { endsAt = endsAt, out = { key = ("%s:%d"):format(name, endsAt), left = endsAt - now, total = math.max(total or 0, endsAt - now) } }
        clocks[name] = c
    end

    return c.out
end

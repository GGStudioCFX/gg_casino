casino = casino or {}

local BP = {}

casino.betParts = BP

function BP.worth(parts)
    local total = 0

    for units, count in pairs(parts or {}) do total = total + units * count end

    return total
end

function BP.read(raw, amount)
    if type(raw) ~= "table" then return nil, amount end

    local parts, total = casino.chipKinds.parts(raw)

    if not parts then return false, 0 end

    return parts, total
end

function BP.take(source, parts, amount, money)
    money = money or casino.chips

    if parts then return money.takeParts(source, parts) == true end

    return money.take(source, amount) == true
end

function BP.merge(into, parts)
    if not into and not parts then return nil end

    local out = {}

    for units, count in pairs(into or {}) do out[units] = count end
    for units, count in pairs(parts or {}) do out[units] = (out[units] or 0) + count end

    return out
end

function BP.add(b, spot, parts)
    b.parts = b.parts or {}

    if parts and (not b.spots[spot] or b.parts[spot]) then
        b.parts[spot] = BP.merge(b.parts[spot], parts)
    else
        b.parts[spot] = nil
    end
end

function BP.move(b, spot, to)
    b.parts = b.parts or {}

    local moving = b.parts[spot]

    b.parts[spot] = nil

    if moving and (not b.spots[to] or b.parts[to]) then
        b.parts[to] = BP.merge(b.parts[to], moving)
    else
        b.parts[to] = nil
    end
end

function BP.off(b, spot)
    local parts = b.parts and b.parts[spot]

    if b.parts then b.parts[spot] = nil end

    return parts
end

function BP.of(b, spots)
    local out = {}

    for _, spot in ipairs(spots) do
        local parts = b.parts and b.parts[spot]

        if parts then out = BP.merge(out, parts) end
    end

    return next(out) and out or nil
end

function BP.give(source, identifier, amount, prefer, money)
    amount = math.floor(amount or 0)

    if amount < 1 then return true end

    local C = money or casino.chips

    if source and functions.Online(source) and functions.Identifier(source) == identifier then
        local worth = type(prefer) == "table" and BP.worth(prefer) or 0

        if worth > 0 and worth <= amount and C.addParts and C.addParts(source, prefer) then
            amount = amount - worth

            if amount < 1 or C.add(source, amount) then return true end
        elseif C.add(source, amount) then
            return true
        end
    end

    if not identifier then return false end

    if C.cash then
        casino.purse.owe(identifier, amount)

        return false
    end

    local owed = casino.saves.get(identifier, "owed")

    casino.saves.set(identifier, "owed", { chips = math.floor(tonumber(owed.chips) or 0) + amount })

    return false
end

function BP.down(b, extra)
    local total = extra or 0

    for _, chips in pairs(b and b.spots or {}) do total = total + chips end
    for _, chips in pairs(b and b.pending or {}) do total = total + chips end

    return total
end

function BP.short(place, stake)
    local business = casino.business

    return business and business.refuse and business.refuse(place, stake) or nil
end

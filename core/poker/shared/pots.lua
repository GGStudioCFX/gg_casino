casino = casino or {}

casino.poker = casino.poker or {}

local PK = casino.poker
local Pots = {}

PK.pots = Pots

local function sorted(set)
    local out = {}

    for seat in pairs(set) do out[#out + 1] = seat end

    table.sort(out)

    return out
end

function Pots.uncalled(bets)
    local top, most, second = nil, 0, 0

    for seat, amount in pairs(bets or {}) do
        amount = amount or 0

        if amount > most then
            top, second, most = seat, most, amount
        elseif amount > second then
            second = amount
        end
    end

    if not top then return nil, 0 end

    return top, most - second
end

function Pots.build(put, live)
    local levels, seen = {}, {}

    for seat in pairs(live or {}) do
        local amount = put[seat] or 0

        if amount > 0 and not seen[amount] then
            seen[amount] = true
            levels[#levels + 1] = amount
        end
    end

    table.sort(levels)

    local pots, prev = {}, 0

    for _, level in ipairs(levels) do
        local amount, seats = 0, {}

        for seat, chips in pairs(put) do
            amount = amount + math.max(0, math.min(chips, level) - prev)

            if live[seat] and chips >= level then seats[seat] = true end
        end

        if amount > 0 then pots[#pots + 1] = { amount = amount, seats = sorted(seats) } end

        prev = level
    end

    local over = 0

    for _, chips in pairs(put) do over = over + math.max(0, chips - prev) end

    if over > 0 then
        if #pots == 0 then
            pots[1] = { amount = over, seats = {} }
        else
            pots[#pots].amount = pots[#pots].amount + over
        end
    end

    return pots
end

function Pots.total(pots)
    local sum = 0

    for _, pot in ipairs(pots or {}) do sum = sum + pot.amount end

    return sum
end

function Pots.rake(pots, bp, cap, flop)
    bp, cap = math.floor(tonumber(bp) or 0), math.floor(tonumber(cap) or 0)

    if not flop or bp <= 0 then return 0 end

    local rake = Pots.total(pots) * bp // 10000

    if cap > 0 then rake = math.min(rake, cap) end

    local rest = rake

    for _, pot in ipairs(pots) do
        local take = math.min(rest, pot.amount)

        pot.rake = take
        pot.amount = pot.amount - take
        rest = rest - take
    end

    return rake
end

function Pots.runs(amount, n)
    n = math.max(1, math.floor(n or 1))

    local out, share, odd = {}, amount // n, amount % n

    for i = 1, n do out[i] = share + (i <= odd and 1 or 0) end

    return out
end

function Pots.split(amount, winners, order)
    local out = {}
    local count = #winners

    if count == 0 then return out end

    local share, odd = amount // count, amount % count
    local wins = {}

    for _, seat in ipairs(winners) do
        wins[seat] = true
        out[seat] = share
    end

    for _, seat in ipairs(order or {}) do
        if odd <= 0 then break end

        if wins[seat] then
            out[seat] = out[seat] + 1
            odd = odd - 1
        end
    end

    if odd > 0 then
        local rest = { table.unpack(winners) }

        table.sort(rest)

        for _, seat in ipairs(rest) do
            if odd <= 0 then break end

            out[seat] = out[seat] + 1
            odd = odd - 1
        end
    end

    return out
end

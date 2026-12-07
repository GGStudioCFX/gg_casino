casino = casino or {}

casino.cardBets = casino.cardBets or {}

local Bets = casino.cardBets
local Spots = casino.cardSpots
local Pile = casino.pile
local TS = casino.tableSound

local GLIDE = 700
local BACK = 320
local ANSWER_MS = 5000

local function felt(cs, x, y)
    return casino.tables.onFelt(cs.state, x, y)
end

local function facingOf(cs, seat)
    local _, _, facing = casino.tables.seat(cs.state, seat)

    return facing or cs.place.h
end

local function homeOf(cs, seat)
    return casino.tables.spot(cs.state, seat)
end

function Bets.tray(cs)
    return felt(cs, Spots.TRAY.x, Spots.TRAY.y)
end

function Bets.pending(cs)
    if not cs.pending[1] then return cs.pending end

    local now = GetGameTimer()

    while cs.pending[1] and now - cs.pending[1].at > ANSWER_MS do table.remove(cs.pending, 1) end

    return cs.pending
end

function Bets.inFlight(cs)
    local total = 0

    for _, action in ipairs(Bets.pending(cs)) do
        if action.kind == "bet" then total = total + action.amount end
    end

    return total
end

function Bets.answered(cs)
    table.remove(Bets.pending(cs), 1)
end

function Bets.mine(cs)
    local out = {}
    local entries = cs.me and cs.board.chips[cs.me] or {}

    for spot, entry in pairs(entries) do
        if entry.amount > 0 and not entry.lost then out[spot] = entry.amount end
    end

    if cs.phase ~= "betting" then return out end

    for _, action in ipairs(Bets.pending(cs)) do
        if action.kind == "bet" then
            out[action.spot] = (out[action.spot] or 0) + action.amount
        else
            out[action.spot] = nil

            if action.spot == "main" or action.spot == "ante" then
                for _, rider in ipairs({ "ember", "pairs", "plus3", "buster", "main2", "tie" }) do out[rider] = nil end
            end
        end
    end

    return out
end

function Bets.glide(pile, to, ms, after)
    local tower = pile and pile.towers[1]

    if not tower then
        if after then after() end

        return
    end

    local from = tower.base
    local beside = {}
    local started = GetGameTimer()

    for index, each in ipairs(pile.towers) do beside[index] = each.base - from end

    CreateThread(function()
        while true do
            local u = math.min(1.0, (GetGameTimer() - started) / ms)

            if not DoesEntityExist(Pile.top(tower) or 0) then break end

            local at = from + (to - from) * (1.0 - (1.0 - u) ^ 2)

            for index, each in ipairs(pile.towers) do Pile.move(each, at + beside[index]) end

            if u >= 1.0 then break end

            Wait(0)
        end

        if after then after() end
    end)
end

function Bets.madeOf(cs, seat, spot, amount)
    local parts = cs.made and cs.made[seat] and cs.made[seat][spot]

    if not parts then return nil end

    local worth = 0

    for value, count in pairs(parts) do worth = worth + value * count end

    return worth == amount and parts or nil
end

local function dealtTo(board, seat)
    for _, entry in pairs(board.cards or {}) do
        if entry.seat == seat then return true end
    end

    return false
end

function Bets.cash(cs)
    local CASH = casino.cashTables
    local place = cs and (cs.place or (cs.state and cs.state.place))

    return CASH ~= nil and CASH.at ~= nil and place ~= nil and CASH.at(place) == true
end

function Bets.cashSet(cs, seat, key)
    if not Bets.cash(cs) then return nil end

    local present = { [key] = true }

    for spot, entry in pairs(cs.board.chips[seat] or {}) do
        if entry.amount > 0 and not entry.lost then present[spot] = true end
    end

    if seat == cs.me then
        for spot in pairs(Bets.mine(cs)) do present[spot] = true end
    end

    return present
end

local function toCash(cs, out)
    local present = {}

    for _, w in pairs(out) do
        if not w.won then
            present[w.seat] = present[w.seat] or {}
            present[w.seat][w.spot] = true
        end
    end

    for _, w in pairs(out) do
        if not w.won then
            local x, y, _, turn = Spots.pot(cs.kind, w.seat, w.spot, present[w.seat])

            if x and turn then w.x, w.y, w.around, w.turn = x, y, nil, turn end
        end
    end

    for key, w in pairs(out) do
        local bet = w.won and out[w.seat .. ":" .. w.spot] or nil

        if bet then
            if cs.landed and cs.landed[key] == w.amount then
                bet.amount, bet.parts = bet.amount + w.amount, nil
                out[key] = nil
            else
                w.x, w.y, w.turn, w.onTop = bet.x, bet.y, bet.turn, w.seat .. ":" .. w.spot
            end
        end
    end
end

local function wanted(cs)
    local out = {}
    local board = cs.board

    if board.paid then
        cs.landed = nil

        return out
    end

    for seat, spots in pairs(board.chips) do
        for spot, entry in pairs(spots) do
            local waits = entry.lost and entry.waits and dealtTo(board, seat)

            if entry.amount > 0 and (waits or not entry.lost and seat ~= cs.me) then
                local x, y, around = Spots.pot(cs.kind, seat, spot)

                if x then out[seat .. ":" .. spot] = { seat = seat, spot = spot, amount = entry.amount, parts = Bets.madeOf(cs, seat, spot, entry.amount), x = x, y = y, around = around } end
            end

            if entry.profit > 0 then
                local x, y = Spots.paidAt(cs.kind, seat, spot)

                if x then out[seat .. ":" .. spot .. ":won"] = { seat = seat, spot = spot, amount = entry.profit, x = x, y = y, won = true } end
            end
        end
    end

    if cs.me then
        for spot, amount in pairs(Bets.mine(cs)) do
            local x, y, around = Spots.pot(cs.kind, cs.me, spot)

            amount = amount - (cs.carrying and cs.carrying[spot] or 0)

            if cs.held and cs.held[spot] then amount = 0 end

            if x and amount > 0 then out[cs.me .. ":" .. spot] = { seat = cs.me, spot = spot, amount = amount, parts = Bets.madeOf(cs, cs.me, spot, amount), x = x, y = y, around = around } end
        end
    end

    if Bets.cash(cs) then toCash(cs, out) end

    return out
end

local function goneTo(cs, have)
    local entry = cs.board.chips[have.seat] and cs.board.chips[have.seat][have.spot]

    if entry and entry.lost and not have.won then return Bets.tray(cs), true end

    return homeOf(cs, have.seat), false
end

function Bets.lay(cs, animate)
    if cs.laying then
        cs.again = true
        cs.againAnimate = cs.againAnimate or animate

        return
    end

    cs.laying = true

    local carried = {}

    repeat
        cs.again = false

        local want = wanted(cs)

        for key, w in pairs(want) do
            local have = cs.stacks[key]
            local sig = w.parts and Pile.sig(w.parts) or ""

            local moved = have and have.x ~= nil and (have.x ~= w.x or have.y ~= w.y)

            if w.onTop and not (animate and not have) and not (have and not moved and have.amount == w.amount) then
                if have then Pile.clear(have.pile) end

                cs.stacks[key] = nil
                cs.landed = cs.landed or {}
                cs.landed[key] = w.amount
                cs.again = true
            elseif not (have and not moved and have.amount == w.amount and have.sig == sig) and cs.alive then
                local at = felt(cs, w.x, w.y)
                local from = nil
                local under = w.onTop and cs.stacks[w.onTop]
                local base = under and under.pile.towers[1]

                if base then at = base.base + vector3(0.0, 0.0, base.height) end

                if animate and not have then
                    if w.won then
                        from = Bets.tray(cs)
                    elseif w.seat ~= cs.me or cs.phase ~= "betting" then
                        from = homeOf(cs, w.seat)
                    end
                end

                if have then Pile.clear(have.pile) end

                local facing = facingOf(cs, w.seat) + (w.turn or 0.0)
                local top = Bets.limits and select(2, Bets.limits(cs, w.spot)) or nil
                local pile = w.parts and Pile.stake(from or at, facing, w.parts, w.around, top) or Pile.build({ from or at }, facing, w.amount, nil, top)

                cs.stacks[key] = { seat = w.seat, spot = w.spot, amount = w.amount, sig = sig, won = w.won, pile = pile, x = w.x, y = w.y }

                if from then
                    local size = not w.won and w.seat ~= cs.me and TS.size(pile) or nil
                    local landed = nil

                    if w.won then TS.push(from, pile) end

                    if w.onTop then
                        landed = function()
                            if not cs.alive or cs.stacks[key] == nil or cs.stacks[key].pile ~= pile then return end

                            Pile.clear(pile)
                            cs.stacks[key] = nil
                            cs.landed = cs.landed or {}
                            cs.landed[key] = w.amount
                            Bets.lay(cs, false)
                        end
                    elseif size then
                        landed = function() if cs.alive then TS.chips(at, size) end end
                    end

                    if w.won and cs.carry and cs.carry.seat == w.seat then
                        carried[#carried + 1] = { pile = pile, to = at, after = landed }
                    else
                        Bets.glide(pile, at, GLIDE, landed)
                    end
                end
            end
        end

        local home = {}
        local swept = 0

        for key, have in pairs(cs.stacks) do
            if not want[key] then
                cs.stacks[key] = nil

                local to, lost = nil, false

                if animate and cs.alive then to, lost = goneTo(cs, have) end
                if lost then swept = swept + TS.size(have.pile).count end

                if to and cs.homing and cs.board.paid and have.seat == cs.me then
                    home[#home + 1] = have
                elseif to then
                    Bets.glide(have.pile, to, cs.board.paid and BACK or GLIDE, function() Pile.clear(have.pile) end)
                else
                    Pile.clear(have.pile)
                end
            end
        end

        if swept > 0 then TS.drag(Bets.tray(cs), swept) end
        if #home > 0 then Bets.home(cs, home) end

        animate = cs.againAnimate or animate
        cs.againAnimate = false
    until not cs.again or not cs.alive

    cs.laying = false

    if #carried > 0 and cs.carry then casino.cardProps.carry(cs, cs.carry.clip, cs.carry.at, carried) end
end

function Bets.stackOf(cs, seat, spot)
    return cs.stacks[seat .. ":" .. spot]
end

function Bets.clear(cs)
    cs.landed = nil

    for key, have in pairs(cs.stacks) do
        Pile.clear(have.pile)
        cs.stacks[key] = nil
    end
end

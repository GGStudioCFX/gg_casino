casino = casino or {}

casino.feltSeat = casino.feltSeat or {}

local FS = casino.feltSeat
local H = casino.hands
local Pile = casino.pile

local UP = vector3(0.0, 0.0, 1.0)
local LOOK = { yaw = 100.0, zoom = { 0.50, 1.50 } }
local STACK_R = 0.026
local WHY_MS = 2500
local TS = casino.tableSound
local CHIP_KEYS = { 157, 158, 160, 164, 165, 159, 161 }

local function listOf(kind)
    if kind == "roulette" then return casino.roulette and casino.roulette.SCREENS end

    return nil
end

function FS.spot(kind, seat)
    local list, D = listOf(kind), casino.seatDeck

    if not list or not D or not D.SPOTS then return nil end
    if D.SPOTS[kind] ~= list then D.SPOTS[kind] = list end

    return list[seat]
end

function FS.can()
    return casino.seatView ~= nil
end

function FS.open(s, eye, aim, fov, opts)
    local V = casino.seatView

    if not V or not eye or not aim then return false end

    opts = opts or {}

    local f = H.norm(vector3(aim.x - eye.x, aim.y - eye.y, 0.0))
    local r = vector3(f.y, -f.x, 0.0)
    local d = aim - eye

    V.open(s, {
        point = function(v) return eye + r * v.x + f * v.y + UP * v.z end,
        look = vector3(H.dot(d, r), H.dot(d, f), d.z),
        eye = eye,
        fov = fov,
        keys = false,
        swap = false,
        dot = true,
        lock = true,
        zoom = LOOK.zoom,
        yaw = LOOK.yaw,
        head = opts.head,
        pitch = opts.pitch,
        body = opts.body,
    })

    return s.cam ~= nil
end

function FS.leave(s)
    if s.cam and casino.seatLock then casino.seatLock.off() end

    s.cam = nil
end

function FS.input(s)
    local input = casino.seatView.input(s)

    local click = H.input(true)

    input.pressed, input.released, input.drop = click.pressed, click.released, click.drop
    input.cancel = input.cancel or click.cancel

    return input
end

function FS.frame(s)
    if s.cam then casino.seatView.frame(s) end
end

function FS.counted(who)
    return who ~= nil and (who.free or who.held) ~= nil
end

function FS.counts(who, flying, most, room, least)
    local counts

    if who and who.free then
        counts = Pile.countsOf(true, most, room, least)
    elseif who and who.held then
        counts = Pile.exact(who.held)
    else
        counts = Pile.count(who and who.chips or 0, room or 7, most)
    end

    for _, f in ipairs(flying or {}) do
        if f.parts then
            counts = Pile.without(counts, f.parts)
        elseif f.amount then
            counts = Pile.less(counts, f.amount)
        end
    end

    return counts
end

function FS.worth(counts)
    local total = 0

    for index, chip in ipairs(Pile.chips()) do total = total + chip.value * (counts[index] or 0) end

    return total
end

function FS.pile(state, seat, counts, chips)
    if state.refreshing or state.gone then return end

    local sig = table.concat(counts, ",")
    local entry = state.piles[seat]

    if entry and entry.own and entry.sig == sig then return end

    local T = casino.tables
    local _, _, facing = T.seat(state, seat)
    local spots = T.bank(state, seat)

    if not facing or #spots == 0 then return end

    local old = entry and entry.own and entry.pile or nil
    local built, fresh, stale = Pile.update(old, spots, facing, counts)

    if state.piles[seat] ~= entry or state.refreshing then
        Pile.clear({ towers = fresh })

        return
    end

    if entry and not old then Pile.clear(entry.pile) end

    Pile.after(stale)

    state.piles[seat] = { chips = chips, own = true, sig = sig, pile = built }
end

function FS.unpile(state, seat)
    local entry = state and state.piles and state.piles[seat]

    if entry and entry.own then
        Pile.clear(entry.pile)
        state.piles[seat] = nil
    end
end

function FS.make(counts, want)
    local parts, worth = {}, 0

    for index, chip in ipairs(Pile.chips()) do
        local n = math.min(counts[index] or 0, (want - worth) // chip.value)

        if n > 0 then
            parts[chip.value] = n
            worth = worth + n * chip.value
            counts[index] = counts[index] - n
        end
    end

    return worth > 0 and parts or nil, worth
end

function FS.exact(counts, amount, value)
    if value and value > 0 and amount % value == 0 then
        for index, chip in ipairs(Pile.chips()) do
            if chip.value == value and (counts[index] or 0) >= amount // value then return { [value] = amount // value } end
        end
    end

    local copy = {}

    for index, n in ipairs(counts) do copy[index] = n end

    local parts, worth = FS.make(copy, amount)

    return worth == amount and parts or nil
end

function FS.worthOf(parts)
    local total = 0

    for value, n in pairs(parts or {}) do total = total + value * n end

    return total
end

function FS.flying(at, facing, amount, parts)
    local value, n = next(parts or {})

    if value and next(parts, value) == nil then return Pile.lay({ at }, facing, Pile.only(value, n)) end

    return Pile.build({ at }, facing, amount)
end

function FS.towerAt(towers, input)
    local aspect = GetAspectRatio(false)
    local best, bestD = nil, nil

    for _, tower in ipairs(towers or {}) do
        local fx, fy = H.screen(tower.base)
        local tx, ty = H.screen(tower.base + UP * math.max(tower.height, Pile.CHIP))

        if fx and tx then
            local r = 0.0

            for _, d in ipairs({ vector3(STACK_R, 0.0, 0.0), vector3(0.0, STACK_R, 0.0) }) do
                local ex, ey = H.screen(tower.base + d)

                if ex then r = math.max(r, math.sqrt(((ex - fx) * aspect) ^ 2 + (ey - fy) ^ 2)) end
            end

            local vx, vy = (tx - fx) * aspect, ty - fy
            local px, py = (input.x - fx) * aspect, input.y - fy
            local len = vx * vx + vy * vy
            local t = len > 0 and math.max(0.0, math.min(1.0, (px * vx + py * vy) / len)) or 0.0
            local dist = math.sqrt((px - vx * t) ^ 2 + (py - vy * t) ^ 2)

            if dist <= r and (not bestD or dist < bestD) then best, bestD = tower, dist end
        end
    end

    return best
end

local function commas(n)
    local text, k = tostring(math.floor(tonumber(n) or 0)), 0

    repeat text, k = text:gsub("^(-?%d+)(%d%d%d)", "%1,%2") until k == 0

    return text
end

local function money(n)
    return "$" .. commas((tonumber(n) or 0) * casino.chipKinds.unit())
end

local function short(n)
    n = n * casino.chipKinds.unit()

    local function cut(x, unit) return (("%.1f"):format(x):gsub("%.0$", "")) .. unit end

    if n >= 1000000 then return cut(n / 1000000, "M") end
    if n >= 1000 then return cut(n / 1000, "K") end

    return tostring(n)
end

function FS.tray(most)
    local K = casino.chipKinds
    local own = {}

    for _, kind in ipairs(K.list()) do own[#own + 1] = { value = kind.units, slot = kind.slot, color = kind.color } end

    if K.single() == nil or not own[1] then return own end

    local out = {}

    for _, hand in ipairs(K.hands(most)) do out[#out + 1] = { value = own[1].value, slot = own[1].slot, color = own[1].color, hand = hand } end

    return out
end

function FS.amountOf(chip, low, high, left, counted, free)
    if not chip then return 0, nil end

    local step = chip.value * (chip.hand or 1)
    local amount = math.max(1, math.ceil(math.max(1, low) / step)) * step
    local n = amount // chip.value

    if amount > free then return 0, lang:get("rack_no_chips") end
    if amount > high then return 0, lang:get("rack_over") end

    if not counted then return amount, nil, nil end

    if (left[chip.value] or 0) < n then
        return 0, n > 1 and lang:get("rack_no_chips") or lang:get("deck_chip_none", "$" .. short(chip.value))
    end

    return amount, nil, { [chip.value] = n }
end

function FS.click(a, bet, chip, low, high, left)
    if not a.amount then return FS.amountOf(chip, low, high, left, a.counted, a.free or 0) end
    if not chip then return 0, nil end

    local amount, why = a.amount(bet, chip, low, high)

    if amount <= 0 then return 0, why end
    if amount > (a.free or 0) then return 0, lang:get("rack_no_chips") end
    if not a.counted then return amount, nil, nil end

    local parts = FS.exact(a.counts, amount, chip.value)

    if not parts then return 0, lang:get("rack_no_chips") end

    return amount, nil, parts
end

function FS.list(parts)
    return parts and casino.chipKinds.partsList(parts) or nil
end

local function trayAt(pick, value, hand)
    for i, chip in ipairs(pick.tray or {}) do
        if chip.value == value and (chip.hand or 1) == (hand or 1) then return i end
    end
end

local function picked(pick)
    local at = trayAt(pick, pick.value, pick.hand)

    return at and pick.tray[at] or nil
end

local function firstPick(pick, left, least)
    local best, smallest = nil, nil

    for _, chip in ipairs(pick.tray) do
        if (left[chip.value] or 0) >= (chip.hand or 1) then
            smallest = smallest or chip

            if chip.value * (chip.hand or 1) <= math.max(least or 1, 1) or not best then best = chip end
        end
    end

    return best or smallest or pick.tray[1]
end

FS.money, FS.short, FS.firstPick = money, short, firstPick

local function pickChip(pick, chip)
    if not chip then return end

    pick.value, pick.hand = chip.value, chip.hand
    TS.front("DLC_VW_BET_HIGHLIGHT")
end

function FS.why(pick, text)
    pick.why, pick.whyTill = text, GetGameTimer() + WHY_MS
    TS.error()
end

function FS.view(pick, a, left, bet, low, high)
    local view = { mode = "felt" }

    view.label, view.amount = lang:get("deck_your_bet"), money(a.down or 0)
    view.haveLabel, view.have = lang:get("deck_your_chips"), money(a.free or 0)
    view.limit = lang:get("deck_limit", money(a.least or 0), money(a.most or 0))
    view.why = pick.why and GetGameTimer() < (pick.whyTill or 0) and pick.why or nil
    view.chips = {}

    for i, chip in ipairs(pick.tray) do
        local count = left[chip.value] or 0
        local face = chip.hand and ("×" .. commas(chip.hand)) or ("$" .. short(chip.value))
        local few = count < (chip.hand or 1)
        local over, overWhy = false, nil

        if bet ~= nil and a.amount then
            local amount, why = a.amount(bet, chip, low, high)

            over, overWhy = amount <= 0, why
        elseif bet ~= nil then
            over = FS.amountOf(chip, low, high, left, false, math.huge) == 0
        end

        view.chips[i] = {
            slot = chip.slot, color = chip.color, value = face, count = a.counted and not chip.hand and count or (chip.hand and money(chip.value * chip.hand)) or nil,
            off = few or over, picked = chip.value == pick.value and (chip.hand or 1) == (pick.hand or 1),
            help = few and (chip.hand and lang:get("rack_no_chips") or lang:get("deck_chip_none", face)) or over and (overWhy or lang:get("rack_over"))
                or lang:get("felt_help_chip", face),
        }

        if pick.over == i then
            view.focus = {
                slot = chip.slot, color = chip.color, worth = money(chip.value * (chip.hand or 1)), off = view.chips[i].off,
                count = a.counted and lang:get("deck_bet_have", commas(count)) or nil,
            }
        end
    end

    view.acts = {
        { id = "repeat", label = lang:get("rack_again"), off = not a.canAgain, help = lang:get("felt_help_again") },
        { id = "double", label = lang:get("rack_double"), off = not a.canDouble, help = lang:get("felt_help_double") },
        { id = "clear", label = lang:get("rack_clear"), off = not a.canClear, help = lang:get("deck_help_clear") },
    }
    view.clock = a.clock

    return view
end

function FS.step(pick, a, input)
    local D = casino.seatDeck
    local left = {}

    for index, chip in ipairs(Pile.chips()) do left[chip.value] = a.counts[index] or 0 end

    pick.tray = FS.tray(a.most)

    if not picked(pick) then
        local chip = firstPick(pick, left, a.least)

        pick.value, pick.hand = chip and chip.value, chip and chip.hand
    end

    for i, control in ipairs(CHIP_KEYS) do
        if i <= #pick.tray and IsDisabledControlJustPressed(0, control) then pickChip(pick, pick.tray[i]) end
    end

    local origin, dir = H.rayFrom(input)
    local item = a.screen and D and origin and D.under(origin, dir) or nil
    local id = item and item.id or nil
    local stack = not id and FS.towerAt(a.towers, input) or nil
    local bet = not id and not stack and a.under(input) or nil
    local chipAt = id and tonumber(id:match("^chip:(%d+)$")) or nil

    pick.over = chipAt or (stack and trayAt(pick, stack.chip.value, nil)) or nil

    if input.pressed then
        if id then
            D.press(id)

            if chipAt then
                pickChip(pick, pick.tray[chipAt])
            elseif id == "act:repeat" then
                a.again()
            elseif id == "act:double" then
                a.double()
            elseif id == "act:clear" then
                a.clear()
            elseif a.help and casino.tableHelp and id:sub(1, 5) == "help:" and casino.tableHelp.press(a.help.kind, pick, id:sub(6)) then
                TS.front("DLC_VW_BET_HIGHLIGHT")
            end
        elseif stack then
            pickChip(pick, pick.tray[trayAt(pick, stack.chip.value, nil) or 0] or { value = stack.chip.value })
        elseif bet then
            local low, high = a.room(bet)
            local amount, why, parts = FS.click(a, bet, picked(pick), low, high, left)

            if amount > 0 then
                pick.why = nil
                a.ghost(nil, 0)
                a.put(bet, amount, parts, pick.value)
            else
                FS.why(pick, why or lang:get("rack_over"))
            end
        end
    elseif input.drop and bet then
        a.take(bet)
    end

    if IsDisabledControlJustPressed(0, a.keys.again) then
        a.again()
    elseif IsDisabledControlJustPressed(0, a.keys.back) then
        a.clear()
    end

    local low, high, amount = nil, nil, 0

    if bet then
        low, high = a.room(bet)
        amount = FS.click(a, bet, picked(pick), low, high, left)
    end

    a.light(bet, amount > 0)
    a.ghost(bet, amount)

    if stack and D then D.mark(stack, (left[stack.chip.value] or 0) > 0) end

    if a.screen and D then
        local view = FS.view(pick, a, left, bet, low, high)

        if a.help and casino.tableHelp then view = casino.tableHelp.over(a.help.kind, pick, view, a.help.ctx or {}) end

        D.show(a.state, a.seat, view)
    end

    return bet
end

function FS.hide()
    if casino.seatDeck then casino.seatDeck.show(nil) end
end

function FS.done()
    if casino.seatDeck then casino.seatDeck.hide() end
end

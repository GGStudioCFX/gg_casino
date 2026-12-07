casino = casino or {}

local P = casino.phone
local O = casino.originals
local R = P.rounds
local W = P.wallet

local function current(source, game, args)
    local round = R.get(source, game)

    if not round or round.done or round.id ~= args.id then return nil end

    return round
end

local function capped(round, worth)
    return round.top and math.min(worth, round.top) or worth
end

local function stand(round, view)
    view.ok, view.live, view.game, view.id = true, true, round.game, round.id
    view.stake, view.steps = round.stake, round.steps
    view.worth = O.hundredths(capped(round, round.worth))
    view.pay = R.shown(round, round.worth)
    view.commit, view.client, view.nonce = round.commit, round.client, round.nonce

    return view
end

local function started(round, view)
    R.keep(round)

    view = stand(round, view)
    view.balance = W.read(round.identifier)

    return view
end

local function moved(round, worth, last, reveal, view)
    round.steps = round.steps + 1
    round.worth = worth

    if last or (round.top and worth >= round.top) then
        local reply = R.finish(round, R.pay(round, worth), reveal())

        if reply then reply.safe, reply.cashed = true, true end

        return reply or P.no("phone_err_no_round")
    end

    return stand(round, view())
end

local function lost(round, reveal)
    return R.finish(round, 0, reveal()) or P.no("phone_err_no_round")
end

local function cash(round, reveal)
    if round.steps < 1 then return P.no("phone_err_no_step") end

    local reply = R.finish(round, R.pay(round, round.worth), reveal())

    if not reply then return P.no("phone_err_no_round") end

    reply.cashed = true

    return reply
end

local function ladder(top, count, worthOf)
    local pays = {}

    for step = 1, count do
        local worth = worthOf(step)

        pays[step] = O.hundredths(math.min(worth, top))

        if worth >= top then break end
    end

    return pays
end

local function minesCells(round)
    local cells = {}

    for cell in pairs(round.layout) do cells[#cells + 1] = cell end

    table.sort(cells)

    return cells
end

local function minesNext(round)
    local count = round.params.mines

    if round.steps >= O.MINES_CELLS - count then return nil end

    return O.hundredths(capped(round, O.minesPay(count, round.steps + 1, round.edge)))
end

local function minesView(round)
    return { mines = round.params.mines, picked = round.order, next = minesNext(round) }
end

P.VIEWS.mines = minesView

P.SHEETS.mines = function(edge)
    local sheet = { counts = P.MINE_COUNTS, cells = O.MINES_CELLS, pays = {} }

    for _, count in ipairs(P.MINE_COUNTS) do
        sheet.pays["m" .. count] = ladder(P.GAMES.mines.top, O.MINES_CELLS - count, function(picks)
            return O.minesPay(count, picks, edge)
        end)
    end

    return sheet
end

P.on("mines_start", "mines", function(source, args)
    local count = P.oneOf(args.mines, P.MINE_COUNTS)

    if not count then return P.no("phone_err_choice") end

    local round, refused = R.begin(source, "mines", args.stake, { mines = count })

    if not round then return refused end

    round.layout = O.minesLayout(round.draw, count)
    round.picked, round.order = {}, {}

    return started(round, minesView(round))
end)

P.on("mines_pick", "mines", function(source, args)
    local round = current(source, "mines", args)

    if not round then return P.no("phone_err_no_round") end

    local cell = P.whole(args.cell, 1, O.MINES_CELLS)

    if not cell or round.picked[cell] then return P.no("phone_err_choice") end

    round.picked[cell] = true
    round.order[#round.order + 1] = cell

    local function reveal() return { cell = cell, board = minesCells(round), picked = round.order } end

    if round.layout[cell] then
        local reply = lost(round, reveal)

        reply.hit = true

        return reply
    end

    local steps = round.steps + 1
    local view = moved(round, O.minesPay(round.params.mines, steps, round.edge), steps >= O.MINES_CELLS - round.params.mines, reveal, function()
        local view = minesView(round)

        view.cell = cell

        return view
    end)

    return view
end)

P.on("mines_cash", "mines", function(source, args)
    local round = current(source, "mines", args)

    if not round then return P.no("phone_err_no_round") end

    return cash(round, function() return { board = minesCells(round), picked = round.order } end)
end)

local TOWER_LEVELS = { "easy", "medium", "hard", "expert", "master" }

local function towerTraps(round)
    local rows = {}

    for row, set in ipairs(round.layout) do
        local doors = {}

        for door in pairs(set) do doors[#doors + 1] = door end

        table.sort(doors)
        rows[row] = doors
    end

    return rows
end

local function towersNext(round)
    if round.steps >= O.TOWER_ROWS then return nil end

    return O.hundredths(capped(round, O.towerPay(round.params.level, round.steps + 1, round.edge)))
end

local function towersView(round)
    return { level = round.params.level, tiles = O.TOWERS[round.params.level].tiles, doors = round.doors, next = towersNext(round) }
end

P.VIEWS.towers = towersView

P.SHEETS.towers = function(edge)
    local sheet = { rows = O.TOWER_ROWS, levels = {} }

    for index, id in ipairs(TOWER_LEVELS) do
        local def = O.TOWERS[id]

        sheet.levels[index] = {
            id = id, tiles = def.tiles, traps = def.traps,
            pays = ladder(P.GAMES.towers.top, O.TOWER_ROWS, function(row) return O.towerPay(id, row, edge) end),
        }
    end

    return sheet
end

P.on("towers_start", "towers", function(source, args)
    local level = P.oneOf(args.level, TOWER_LEVELS)

    if not level then return P.no("phone_err_choice") end

    local round, refused = R.begin(source, "towers", args.stake, { level = level })

    if not round then return refused end

    round.layout = O.towerLayout(round.draw, level)
    round.doors = {}

    return started(round, towersView(round))
end)

P.on("towers_pick", "towers", function(source, args)
    local round = current(source, "towers", args)

    if not round then return P.no("phone_err_no_round") end

    local level = round.params.level
    local door = P.whole(args.door, 1, O.TOWERS[level].tiles)

    if not door then return P.no("phone_err_choice") end

    local row = round.steps + 1

    round.doors[row] = door

    local function reveal() return { door = door, row = row, traps = towerTraps(round), doors = round.doors } end

    if round.layout[row][door] then
        local reply = lost(round, reveal)

        reply.hit = true

        return reply
    end

    return moved(round, O.towerPay(level, row, round.edge), row >= O.TOWER_ROWS, reveal, function()
        local view = towersView(round)

        view.door, view.row = door, row

        return view
    end)
end)

P.on("towers_cash", "towers", function(source, args)
    local round = current(source, "towers", args)

    if not round then return P.no("phone_err_no_round") end

    return cash(round, function() return { traps = towerTraps(round), doors = round.doors } end)
end)

local CROSS_LEVELS = { "calm", "busy", "rush", "madness" }
local BALLOON_LEVELS = { "gentle", "steady", "wild" }

local function stepper(game, prefix, levels, chanceOf, stepsOf)
    local function view(round)
        local level = round.params.level
        local chance = chanceOf(level)
        local most = stepsOf(level)

        return {
            level = level,
            next = round.steps < most and O.hundredths(capped(round, O.stepPay(chance, round.steps + 1, round.edge))) or nil,
        }
    end

    P.VIEWS[game] = view

    P.SHEETS[game] = function(edge)
        local sheet = { levels = {} }

        for index, id in ipairs(levels) do
            local chance = chanceOf(id)

            sheet.levels[index] = {
                id = id, chance = chance, most = stepsOf(id),
                pays = ladder(P.GAMES[game].top, stepsOf(id), function(step) return O.stepPay(chance, step, edge) end),
            }
        end

        return sheet
    end

    P.on(prefix .. "_start", game, function(source, args)
        local level = P.oneOf(args.level, levels)

        if not level then return P.no("phone_err_choice") end

        local round, refused = R.begin(source, game, args.stake, { level = level })

        if not round then return refused end

        return started(round, view(round))
    end)

    P.on(prefix .. "_step", game, function(source, args)
        local round = current(source, game, args)

        if not round then return P.no("phone_err_no_round") end

        local level = round.params.level
        local chance = chanceOf(level)
        local step = round.steps + 1

        local function reveal() return { step = step } end

        if not O.stepSafe(round.draw, chance) then
            local reply = lost(round, reveal)

            reply.hit = true

            return reply
        end

        return moved(round, O.stepPay(chance, step, round.edge), step >= stepsOf(level), reveal, function()
            local shown = view(round)

            shown.step = step

            return shown
        end)
    end)

    P.on(prefix .. "_cash", game, function(source, args)
        local round = current(source, game, args)

        if not round then return P.no("phone_err_no_round") end

        return cash(round, function() return { step = round.steps } end)
    end)
end

stepper("crosswalk", "cross", CROSS_LEVELS, function(level)
    return O.CROSSWALK[level].p
end, function()
    return O.CROSSWALK_LANES
end)

stepper("balloon", "balloon", BALLOON_LEVELS, function(level)
    return O.BALLOON[level].p
end, function(level)
    return O.BALLOON[level].top
end)

local SKIPS = 3
local CALLS = { "high", "low" }

local function cardOf(card)
    return { rank = O.hiloRank(card), suit = O.hiloSuit(card) }
end

local function hiloWorth(round, call)
    return (1 - round.edge) * round.product * O.hiloStep(O.hiloRank(round.card), call)
end

local function hiloOdds(round)
    local odds = {}

    for _, call in ipairs(CALLS) do
        local worth = hiloWorth(round, call)

        odds[call] = {
            chance = O.hiloChance(O.hiloRank(round.card), call),
            worth = O.hundredths(capped(round, worth)),
            dark = O.hundredths(worth) < 1,
        }
    end

    return odds
end

local function hiloView(round)
    return { card = cardOf(round.card), used = round.used, odds = hiloOdds(round), skips = SKIPS - round.skips }
end

P.VIEWS.hilo = hiloView

P.SHEETS.hilo = function()
    return { top = P.GAMES.hilo.top, skips = SKIPS }
end

P.on("hilo_start", "hilo", function(source, args)
    local round, refused = R.begin(source, "hilo", args.stake)

    if not round then return refused end

    round.card = O.hiloCard(round.draw)
    round.product, round.skips, round.used = 1, 0, {}

    return started(round, hiloView(round))
end)

P.on("hilo_call", "hilo", function(source, args)
    local round = current(source, "hilo", args)

    if not round then return P.no("phone_err_no_round") end

    local call = P.oneOf(args.call, CALLS)

    if not call then return P.no("phone_err_choice") end

    local worth = hiloWorth(round, call)

    if O.hundredths(worth) < 1 then return P.no("phone_err_dark") end

    local rank = O.hiloRank(round.card)
    local drawn = O.hiloCard(round.draw)
    local shown = cardOf(drawn)

    round.used[#round.used + 1] = { card = cardOf(round.card), call = call }

    local function reveal() return { card = shown, call = call, used = round.used } end

    if not O.hiloWins(rank, O.hiloRank(drawn), call) then
        local reply = lost(round, reveal)

        reply.hit = true

        return reply
    end

    round.product = round.product * O.hiloStep(rank, call)
    round.card = drawn

    return moved(round, worth, false, reveal, function()
        local view = hiloView(round)

        view.call = call

        return view
    end)
end)

P.on("hilo_skip", "hilo", function(source, args)
    local round = current(source, "hilo", args)

    if not round then return P.no("phone_err_no_round") end
    if round.skips >= SKIPS then return P.no("phone_err_no_skips") end

    round.skips = round.skips + 1
    round.card = O.hiloCard(round.draw)

    local view = stand(round, hiloView(round))

    view.skipped = true

    return view
end)

P.on("hilo_cash", "hilo", function(source, args)
    local round = current(source, "hilo", args)

    if not round then return P.no("phone_err_no_round") end

    return cash(round, function() return { card = cardOf(round.card), used = round.used } end)
end)

P.steps = {
    current = current, capped = capped, stand = stand, started = started, moved = moved, lost = lost, cash = cash,
    ladder = ladder,
}

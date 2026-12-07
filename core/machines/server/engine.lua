casino = casino or {}

local F = casino.fair

local E = casino.slotEngine or {}
casino.slotEngine = E

E.games = E.games or {}

E.BETS = {
    ember_crown = { 50, 100, 250, 500, 1000 },
    prism_falls = { 20, 50, 100, 250, 500, 1000 },
    vault_row   = { 50, 100, 250, 500, 1000 },
    drop_zone   = { 50, 100, 250, 500, 1000 },
    furnace7    = { 10, 25, 50, 100, 250, 500 },
}

E.PACE = {
    first = 900, gap = 230, anticip = 1500,
    settle = 350,
    slowLand = 600,
    cascade = 950,
    respin = 1100, land = 160, grow = 900, king = 1800,
    collect = 700, collectEach = 120,
    wheelMin = 9000, wheelMax = 13000, wheelRest = 1400,
    door = 2600,
    dropMin = 3200, dropMax = 4800,
    f7First = 1100, f7Gap = 420, furnace = 900,
    intro = 2000,
    beat = 600,
    show = 700,
    highlight = 1500,
}

E.TIERS = {
    { id = "small", from = 1, ms = 1200 },
    { id = "nice", from = 5, ms = 3000 },
    { id = "big", from = 10, ms = 9000 },
    { id = "mega", from = 25, ms = 16000 },
    { id = "epic", from = 100, ms = 26000 },
}

E.JACKPOT_MS = 30000

E.BANK = { MAJOR = true, GRAND = true, POT = true, VAULT_GOLD = true }

E.RANK = { MINI = 1, MINOR = 2, VAULT_BRONZE = 2, VAULT_SILVER = 3, MAJOR = 4, POT = 4, VAULT_GOLD = 4, GRAND = 5 }

function E.tierOf(win, bet, jackpot)
    if jackpot and E.BANK[jackpot] and win > 0 then return "jackpot", E.JACKPOT_MS end

    local times = bet > 0 and win / bet or 0

    for i = #E.TIERS, 1, -1 do
        if times >= E.TIERS[i].from then return E.TIERS[i].id, E.TIERS[i].ms end
    end

    return nil, 0
end

function E.jackpot(round, label)
    if not round.jackpot or (E.RANK[label] or 0) > (E.RANK[round.jackpot] or 0) then round.jackpot = label end
end

local cents = nil

function E.chips(amount)
    local whole = math.floor(amount)

    if amount == whole then return whole end
    if cents then return whole + ((cents() < amount - whole) and 1 or 0) end

    return math.floor(amount + 0.5)
end

local Timeline = {}
Timeline.__index = Timeline

function E.timeline()
    return setmetatable({ list = {}, now = 0 }, Timeline)
end

function Timeline:add(t, fields)
    local event = fields or {}

    event.at, event.t = self.now, t
    self.list[#self.list + 1] = event

    return event
end

function Timeline:wait(ms)
    self.now = self.now + math.floor(ms + 0.5)
end

function E.round(ctx)
    local round = {
        game = ctx.game, machine = ctx.machine, bet = ctx.bet, level = ctx.level,
        win = 0, split = { base = 0, feature = 0, jackpot = 0 },
    }

    return round, E.timeline()
end

function E.pay(round, amount, part)
    round.win = round.win + amount

    if type(part) == "table" then
        for name, chips in pairs(part) do round.split[name] = round.split[name] + chips end
    else
        round.split[part] = round.split[part] + amount
    end
end

function E.win(tl, round, amount, part, hits, dur)
    E.pay(round, amount, part)

    local tier, ms = E.tierOf(round.win, round.bet)
    local hold = dur

    if not dur then
        if not tier then
            dur, hold = 0, E.PACE.show
        elseif ms > E.TIERS[2].ms then
            dur, hold = E.PACE.highlight, E.PACE.highlight
        else
            dur, hold = ms, ms
        end
    end

    tl:add("win", { amount = amount, total = round.win, hits = hits or {}, dur = dur, tier = tier })
    tl:wait(hold)
end

local ROLLUP = { win = true, big = true, ["end"] = true }

function E.close(tl, round)
    local tier, ms = E.tierOf(round.win, round.bet, round.jackpot)

    round.tier = tier

    if ms >= E.TIERS[3].ms then
        tl:add("big", { tier = tier, amount = round.win, dur = ms })
        tl:wait(ms)
    end

    tl:add("end")

    local list = tl.list
    local first = #list

    while first > 1 and ROLLUP[list[first - 1].t] do first = first - 1 end

    round.timeline, round.dur, round.skipFrom = list, tl.now, list[first].at

    return round
end

function E.stops(tl, cols, slow, first, gap, extra)
    first, gap = first or E.PACE.first, gap or E.PACE.gap

    local last = tl.now + first - gap
    local rest = 0

    for reel = 1, #cols do
        local at = last + gap

        if slow and slow[reel] then
            tl.now = last
            tl:add("anticip", { reel = reel })
            at = at + E.PACE.anticip
            rest = at + E.PACE.slowLand
        end

        tl.now = at

        local event = tl:add("stop", { reel = reel, col = table.move(cols[reel], 1, #cols[reel], 1, {}) })

        if extra then extra(reel, event) end

        last = at
    end

    if rest > tl.now then tl.now = rest end
end

function E.weights(list)
    local w = { values = {}, cum = {}, total = 0 }

    for i, entry in ipairs(list) do
        w.total = w.total + entry[2]
        w.values[i], w.cum[i] = entry[1], w.total
    end

    return w
end

function E.pick(next, w)
    local roll = math.floor(next() * w.total) + 1
    local cum = w.cum

    for i = 1, #cum do
        if roll <= cum[i] then return w.values[i], i end
    end
end

function E.chance(next, odds)
    return next() < odds
end

local function fnv(text)
    local h = 2166136261

    for i = 1, #text do h = ((h ~ text:byte(i)) * 16777619) & 0xffffffff end

    return h
end

function E.strip(name, spec)
    local runs = {}

    for _, entry in ipairs(spec) do
        for _ = 1, entry[2] do runs[#runs + 1] = { entry[1], entry[3] or 1 } end
    end

    local state = fnv(name) & 0x7fffffff

    for i = #runs, 2, -1 do
        state = (state * 1103515245 + 12345) & 0x7fffffff

        local j = state % i + 1

        runs[i], runs[j] = runs[j], runs[i]
    end

    local strip = {}

    for _, run in ipairs(runs) do
        for _ = 1, run[2] do strip[#strip + 1] = run[1] end
    end

    return strip
end

function E.window(strip, stop, rows)
    local col, n = {}, #strip

    for row = 1, rows do col[row] = strip[(stop + row - 2) % n + 1] end

    return col
end

function E.spin(next, strips, rows)
    local cols, stops = {}, {}

    for reel, strip in ipairs(strips) do
        stops[reel] = F.int(next, 1, #strip)
        cols[reel] = E.window(strip, stops[reel], rows)
    end

    return cols, stops
end

local function nameOf(cell)
    return type(cell) == "table" and cell.s or cell
end

E.nameOf = nameOf

function E.ways(cols, order, pays, unit, wild)
    local hits, total = {}, 0

    for _, sym in ipairs(order) do
        local ways, count = 1, 0

        for reel = 1, #cols do
            local n = 0

            for _, cell in ipairs(cols[reel]) do
                local name = nameOf(cell)

                if name == sym or (reel > 1 and name == wild) then n = n + 1 end
            end

            if n == 0 then break end

            ways, count = ways * n, count + 1
        end

        local pay = pays[sym][count]

        if pay and pay > 0 then
            local cells = {}

            for reel = 1, count do
                for row, cell in ipairs(cols[reel]) do
                    local name = nameOf(cell)

                    if name == sym or (reel > 1 and name == wild) then cells[#cells + 1] = { reel, row } end
                end
            end

            local chips = E.chips(pay * ways * unit)

            hits[#hits + 1] = { cells = cells, sym = sym, count = count, ways = ways, pay = chips }
            total = total + chips
        end
    end

    return hits, total
end

function E.lines(cols, lines, pays, unit, wild)
    local hits, total = {}, 0

    for index, line in ipairs(lines) do
        local sym = nameOf(cols[1][line[1]])
        local row = pays[sym]

        if row then
            local count = 1

            for reel = 2, #cols do
                local name = nameOf(cols[reel][line[reel]])

                if name ~= sym and name ~= wild then break end

                count = count + 1
            end

            local pay = row[count]

            if pay and pay > 0 then
                local cells = {}

                for reel = 1, count do cells[reel] = { reel, line[reel] } end

                local chips = E.chips(pay * unit)

                hits[#hits + 1] = { cells = cells, sym = sym, count = count, line = index, pay = chips }
                total = total + chips
            end
        end
    end

    return hits, total
end

function E.find(cols, names)
    local cells = {}

    for c, col in ipairs(cols) do
        for r, cell in ipairs(col) do
            if names[nameOf(cell)] then cells[#cells + 1] = { c, r } end
        end
    end

    return cells
end

function E.clusters(grid, w, h, order, least, wild)
    local found, counts, wilds = {}, {}, 0

    for c = 1, w do
        local col = grid[c]

        for r = 1, h do
            local name = col[r]

            if name == wild then wilds = wilds + 1 else counts[name] = (counts[name] or 0) + 1 end
        end
    end

    for _, sym in ipairs(order) do
        local count = counts[sym]

        if count and count + wilds >= least then
            local seen, queue = {}, nil

            local function visit(key, x, y)
                local name = grid[x][y]

                if not seen[key] and (name == sym or name == wild) then
                    seen[key] = true
                    queue[#queue + 1] = key
                end
            end

            for c = 1, w do
                for r = 1, h do
                    local start = c * 16 + r

                    if grid[c][r] == sym and not seen[start] then
                        local head = 1

                        queue = { start }
                        seen[start] = true

                        while queue[head] do
                            local key = queue[head]
                            local x, y = key // 16, key % 16

                            head = head + 1

                            if x > 1 then visit(key - 16, x - 1, y) end
                            if x < w then visit(key + 16, x + 1, y) end
                            if y > 1 then visit(key - 1, x, y - 1) end
                            if y < h then visit(key + 1, x, y + 1) end
                        end

                        if #queue >= least then
                            local cells = {}

                            for i, key in ipairs(queue) do cells[i] = { key // 16, key % 16 } end

                            found[#found + 1] = { sym = sym, cells = cells }
                        end
                    end
                end
            end
        end
    end

    return found
end

function E.cascade(grid, h, remove, refill)
    local gone = {}

    for _, cell in ipairs(remove) do gone[cell[1] * 16 + cell[2]] = true end

    local fall = {}

    for c = 1, #grid do
        local keep = {}

        for r = 1, h do
            if not gone[c * 16 + r] then keep[#keep + 1] = grid[c][r] end
        end

        local col, new = {}, {}

        for i = 1, h - #keep do
            new[i] = refill(c)
            col[i] = new[i]
        end

        for i = 1, #keep do col[#new + i] = keep[i] end

        grid[c], fall[c] = col, new
    end

    return fall
end

function E.board(cols, rows)
    return { cols = cols, rows = rows, held = {}, count = 0 }
end

function E.hold(board, c, r, sym)
    board.held[c * 16 + r] = sym
    board.count = board.count + 1
end

function E.held(board)
    local list = {}

    for c = 1, board.cols do
        for r = 1, board.rows do
            local sym = board.held[c * 16 + r]

            if sym then list[#list + 1] = { c = c, r = r, sym = sym } end
        end
    end

    return list
end

function E.grow(board, n)
    local held = {}

    for key, sym in pairs(board.held) do held[key + n] = sym end

    board.held, board.rows = held, board.rows + n
end

function E.holdSpin(tl, board, opts)
    local respins = opts.respins

    while respins > 0 and board.count < board.cols * board.rows do
        tl:add("hs_spin")
        tl:wait(E.PACE.respin)

        local landed = {}

        for c = 1, board.cols do
            for r = 1, board.rows do
                if not board.held[c * 16 + r] then
                    local sym = opts.land(c, r)

                    if sym then landed[#landed + 1] = { c = c, r = r, sym = sym } end
                end
            end
        end

        for _, item in ipairs(landed) do E.hold(board, item.c, item.r, item.sym) end

        respins = #landed > 0 and opts.respins or respins - 1

        tl:add("hs_land", { [opts.field] = landed, respins = respins })
        tl:wait(E.PACE.land * #landed + E.PACE.settle)

        if opts.after then respins = opts.after(landed, respins) or respins end
    end
end

function E.key(...)
    local parts = { ... }

    for i = 1, #parts do parts[i] = tostring(parts[i]) end

    return table.concat(parts, ":")
end

function E.topOf(ctx, game)
    local count = #game.bets
    local top = math.floor(tonumber(ctx and ctx.top) or count)

    return math.max(E.lowest(game), math.min(count, top))
end

function E.low(list, low)
    for i = 1, #low do list[i - #low] = low[i] end

    return list
end

function E.lowest(game)
    local bets, level = game and game.bets or {}, 1

    while bets[level - 1] ~= nil do level = level - 1 end

    return level
end

function E.levels(game)
    local out = {}

    for level = E.lowest(game), #game.bets do out[#out + 1] = { level = level, bet = game.bets[level] } end

    return out
end

function E.meterKey(ctx, name, level)
    local game = ctx.game

    if game == nil and debug and debug.getinfo then
        local info = debug.getinfo(2, "f")

        for id, def in pairs(E.games) do
            if info and def.meterKey == info.func then game = id end
        end
    end

    if game == nil then error(("meter %s has no game"):format(tostring(name)), 2) end

    local tail = level ~= nil and { name, level } or { name }

    if ctx.bank ~= nil then return E.key(game, "bank", ctx.bank, table.unpack(tail)) end

    return E.key(game, "solo", ctx.machine, table.unpack(tail))
end

local readied = setmetatable({}, { __mode = "k" })

function E.setup(id, ctx)
    ctx.game = ctx.game or id
    E.games[id].setup(ctx)
end

local function prepare(id, ctx)
    local game = E.games[id]

    if not game then error(("no slot game %s"):format(tostring(id)), 3) end

    local level = tonumber(ctx.level) and math.floor(tonumber(ctx.level)) or nil

    if level == nil or not game.bets[level] then
        for _, entry in ipairs(E.levels(game)) do
            if entry.bet == ctx.bet then level = entry.level end
        end
    end

    local bet = level ~= nil and game.bets[level] or nil

    if not bet then error(("%s has no bet level %s"):format(id, tostring(ctx.level)), 3) end
    if ctx.bet and ctx.bet ~= bet then error(("%s level %d is %d chips, not %s"):format(id, level, bet, tostring(ctx.bet)), 3) end

    ctx.game, ctx.level, ctx.bet = id, level, bet
    ctx.save = ctx.save or {}
    ctx.session = ctx.session or {}

    local done = readied[ctx.meters]

    if not done then
        done = {}
        readied[ctx.meters] = done
    end

    local where = id .. ":" .. tostring(ctx.machine) .. ":" .. tostring(ctx.bank) .. ":" .. tostring(ctx.top)

    if not done[where] then
        game.setup(ctx)
        done[where] = true
    end

    return game
end

function E.play(id, ctx)
    local game = prepare(id, ctx)

    if ctx.points then
        local meters, points = ctx.meters, ctx.points

        ctx.meters = setmetatable({ hit = function(key) return meters.hit(key, points) end }, { __index = meters })
    end

    local was = cents

    cents = ctx.cents or (ctx.level < 1 and ctx.next) or nil

    local ok, round = pcall(game.play, ctx)

    cents = was

    if not ok then error(round, 0) end

    round.id = round.id or (casino.rng and casino.rng.roundId())
    round.state = game.state(ctx)

    return round
end

function E.state(id, ctx)
    return prepare(id, ctx).state(ctx)
end

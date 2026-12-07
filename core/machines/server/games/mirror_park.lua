casino = casino or {}

local E = casino.slotEngine
local F = casino.fair

E.BETS.mirror_park = E.BETS.mirror_park or { 50, 100, 250, 500, 1000 }

local G = { id = "mirror_park", cabinet = "grand", bets = E.BETS.mirror_park }

E.games.mirror_park = G

G.REELS = 5
G.ROWS = 3
G.MAX_WIN = 1000
G.TRIGGER = 3
G.FREE = 8
G.UNIT = 50

G.PACE = {
    growFirst = 480,
    grow = 440,
    land = 520,
    five = 900,
    scatter = 1300,
    maxwin = 1500,
    outro = 2600,
}

G.ORDER = { "SKATE", "VINYL", "SWAN", "SHAKE", "SHADES", "A", "K", "Q", "J", "TEN", "NINE" }

G.PAYS = {
    SKATE  = { 0, 0, 12, 36, 130 },
    VINYL  = { 0, 0, 9, 28, 90 },
    SWAN   = { 0, 0, 6, 20, 65 },
    SHAKE  = { 0, 0, 5, 16, 50 },
    SHADES = { 0, 0, 4, 12, 40 },
    A      = { 0, 0, 2, 4, 11 },
    K      = { 0, 0, 2, 4, 11 },
    Q      = { 0, 0, 2, 3, 9 },
    J      = { 0, 0, 2, 3, 9 },
    TEN    = { 0, 0, 1, 2, 7 },
    NINE   = { 0, 0, 1, 2, 7 },
}

local CELLS = {
    { "SKATE", 2, 2 }, { "SKATE", 2 }, { "VINYL", 2, 2 }, { "VINYL", 2 }, { "SWAN", 4, 2 },
    { "SHAKE", 4, 2 }, { "SHADES", 4, 2 },
    { "A", 5, 3 }, { "A", 1 }, { "K", 5, 3 }, { "K", 1 }, { "Q", 5, 3 }, { "Q", 1 }, { "J", 5, 3 }, { "J", 1 },
    { "TEN", 5, 3 }, { "TEN", 1 }, { "NINE", 5, 3 }, { "NINE", 1 },
}

local FREE_CELLS = {
    { "SKATE", 1, 2 }, { "SKATE", 2 }, { "VINYL", 1, 2 }, { "VINYL", 2 }, { "SWAN", 5 }, { "SHAKE", 5 }, { "SHADES", 6 },
    { "A", 7 }, { "K", 7 }, { "Q", 7 }, { "J", 7 }, { "TEN", 7 }, { "NINE", 7 },
}

G.SPEC = {
    base = {
        cells = CELLS, wild = { 0, 2, 2, 2, 2 }, mirror = { 1, 1, 1, 1, 1 },
        pair = { { 1, 1 }, { 2, 1 }, { 3, 1 }, { 4, 1 } },
        link = { { 2, 760 }, { 3, 180 }, { 4, 45 }, { 5, 15 } },
    },
    free = {
        cells = FREE_CELLS, wild = { 0, 2, 2, 2, 2 }, mirror = { 0, 0, 0, 0, 0 },
        pair = { { 1, 1 }, { 2, 1 }, { 3, 1 }, { 4, 1 } },
        link = { { 3, 65 }, { 4, 25 }, { 5, 10 } },
    },
}

local function strip(name, spec, reel)
    local runs = table.move(spec.cells, 1, #spec.cells, 1, {})

    if (spec.wild[reel] or 0) > 0 then runs[#runs + 1] = { "WILD", spec.wild[reel] } end

    local plain = E.strip(name, runs)
    local mirrors = spec.mirror[reel] or 0

    if mirrors == 0 then return plain end

    local out, step, k = {}, #plain / mirrors, 1

    for i, sym in ipairs(plain) do
        out[#out + 1] = sym

        if k <= mirrors and i == math.floor(step * k + 0.5) then
            out[#out + 1] = "MIRROR"
            k = k + 1
        end
    end

    return out
end

G.MODES = {}

function G.build()
    for name, spec in pairs(G.SPEC) do
        local strips = {}

        for c = 1, G.REELS do strips[c] = strip("mirror_park:" .. name .. ":" .. c, spec, c) end

        G.MODES[name] = { strips = strips, pair = E.weights(spec.pair), link = E.weights(spec.link) }
    end
end

G.build()

local function has(col, sym)
    for _, cell in ipairs(col) do
        if cell == sym then return true end
    end

    return false
end

function G.link(ctx, m)
    local s = E.pick(ctx.next, m.pair)
    local len = E.pick(ctx.next, m.link)

    local from = F.int(ctx.next, math.max(1, s + 2 - len), math.min(s, G.REELS - len + 1))
    local to = from + len - 1
    local link = { s = s, from = from, to = to, grows = {} }
    local lo, hi = s, s + 1
    local left, right = s - from, to - s - 1

    local side = "right"

    while left + right > 0 do
        if side == "right" and right == 0 then side = "left" end
        if side == "left" and left == 0 then side = "right" end

        if side == "right" then
            hi, right = hi + 1, right - 1
        else
            lo, left = lo - 1, left - 1
        end

        link.grows[#link.grows + 1] = { from = lo, to = hi, side = side }
        side = side == "right" and "left" or "right"
    end

    return link
end

function G.screen(ctx, m, link)
    local cols = {}

    for c = 1, G.REELS do
        if c > link.from and c <= link.to then
            cols[c] = table.move(cols[link.from], 1, G.ROWS, 1, {})
        else
            local strip = m.strips[c]

            cols[c] = E.window(strip, F.int(ctx.next, 1, #strip), G.ROWS)
        end
    end

    return cols
end

function G.mirrors(cols)
    local cells = {}

    for c, col in ipairs(cols) do
        for r, cell in ipairs(col) do
            if cell == "MIRROR" then cells[#cells + 1] = { c, r } end
        end
    end

    return cells
end

local function units(link)
    local list, c = {}, 1

    while c <= G.REELS do
        if c == link.from then
            list[#list + 1] = { link.from, link.to }
            c = link.to + 1
        else
            list[#list + 1] = { c, c }
            c = c + 1
        end
    end

    return list
end

local function play(tl, cols, link, watch)
    local t0 = tl.now
    local len = link.to - link.from + 1

    tl:add("link", { from = link.s, to = link.s + 1, len = len })

    for i, grow in ipairs(link.grows) do
        tl.now = t0 + G.PACE.growFirst + (i - 1) * G.PACE.grow
        tl:add("grow", { from = grow.from, to = grow.to, side = grow.side })
    end

    local first = E.PACE.first

    if #link.grows > 0 then
        first = math.max(first, G.PACE.growFirst + (#link.grows - 1) * G.PACE.grow + G.PACE.land)
    end

    if len == G.REELS then first = first + G.PACE.five end

    local last, seen = t0 + first - E.PACE.gap, 0

    for _, u in ipairs(units(link)) do
        local size = u[2] - u[1] + 1
        local at = last + E.PACE.gap

        if watch and seen >= 1 and seen < G.TRIGGER and seen + size >= G.TRIGGER then
            tl.now = last
            tl:add("anticip", { reel = u[1], to = u[2] })
            at = at + E.PACE.anticip
        end

        tl.now = at

        for c = u[1], u[2] do
            tl:add("stop", { reel = c, col = table.move(cols[c], 1, G.ROWS, 1, {}), unit = u[1] })
        end

        if has(cols[u[1]], "MIRROR") then seen = seen + size end

        last = at
    end

    tl:wait(E.PACE.settle)
end

local function spin(ctx, tl, round, m, room, fs)
    local link = G.link(ctx, m)
    local cols = G.screen(ctx, m, link)

    if fs then
        tl:add("fs_spin", { n = fs.n, left = fs.left })
    else
        tl:add("spin")
    end

    play(tl, cols, link, not fs)

    local hits, win = E.ways(cols, G.ORDER, G.PAYS, ctx.bet // G.UNIT, "WILD")

    if win == 0 then return 0, false, cols end

    local full = win >= room

    win = math.min(win, room)
    E.win(tl, round, win, fs and "feature" or "base", hits)

    if full then
        tl:add("maxwin", { amount = round.win })
        tl:wait(G.PACE.maxwin)
    end

    return win, full, cols
end

local function freeGames(ctx, tl, round, m, room)
    local fs = { n = 0, left = G.FREE }
    local won, full = 0, false

    round.feature = "free"

    tl:add("fs_start", { spins = G.FREE })
    tl:wait(E.PACE.intro)

    while fs.left > 0 and not full do
        fs.n, fs.left = fs.n + 1, fs.left - 1

        local got

        got, full = spin(ctx, tl, round, m, room - won, fs)
        won = won + got

        if not full then tl:wait(E.PACE.beat) end
    end

    tl:add("fs_end", { total = won, spins = fs.n, max = full or nil })
    tl:wait(G.PACE.outro)

    return won
end

function G.setup()
end

function G.state(ctx)
    return { max = G.MAX_WIN * ctx.bet, ways = 243 }
end

function G.play(ctx)
    local round, tl = E.round(ctx)
    local room = G.MAX_WIN * ctx.bet
    local paid, full, cols = spin(ctx, tl, round, G.MODES.base, room)
    local mirrors = G.mirrors(cols)
    local reels = {}

    for _, cell in ipairs(mirrors) do reels[cell[1]] = true end

    local count = 0

    for _ in pairs(reels) do count = count + 1 end

    if not full and count >= G.TRIGGER then
        tl:add("scatter", { cells = mirrors, count = count })
        tl:wait(G.PACE.scatter)

        freeGames(ctx, tl, round, G.MODES.free, room - paid)
    end

    return E.close(tl, round)
end

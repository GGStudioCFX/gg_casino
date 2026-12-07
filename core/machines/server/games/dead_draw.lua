casino = casino or {}

local E = casino.slotEngine
local F = casino.fair

E.BETS.dead_draw = E.BETS.dead_draw or { 10, 20, 50, 100, 200, 500, 1000 }

local G = { id = "dead_draw", cabinet = "grand", bets = E.BETS.dead_draw }

E.games.dead_draw = G

G.REELS, G.ROWS = 5, 3
G.LINE_BETS = 10
G.MAX_WIN = 10000
G.SPINS = 10
G.Q = 0.328
G.TRIGGER = 200
G.PER_REEL = 2
G.LADDER = { 2, 4, 6, 10, 15, 25, 50, 100 }

G.PACE = { wild = 2100, rung = 900, intro = 2600 }

G.BASE_TABLE = {
    { 0, 63134 }, { 5, 17000 }, { 10, 11000 }, { 20, 5500 }, { 30, 2300 }, { 50, 800 }, { 100, 220 }, { 250, 40 }, { 1000, 6 },
}

G.ROUND = (function()
    local list = { { "SHOWDOWN", 100000 } }

    for _, entry in ipairs(G.BASE_TABLE) do list[#list + 1] = { entry[1], entry[2] * (G.TRIGGER - 1) } end

    return E.weights(list)
end)()

G.WILDS = E.weights({ { 2, 50 }, { 3, 25 }, { 5, 14 }, { 10, 7 }, { 25, 3 }, { 100, 1 } })
G.F = E.weights({ { 0, 500 }, { 5, 200 }, { 10, 140 }, { 20, 90 }, { 50, 50 }, { 100, 15 }, { 250, 4 }, { 1000, 1 } })

G.ORDER = { "DEPUTY", "COYOTE", "RATTLER", "WHISKY", "SPUR", "BOOT", "A", "K", "Q", "J", "TEN" }

G.LINES = {
    { 2, 2, 2, 2, 2 }, { 1, 1, 1, 1, 1 }, { 3, 3, 3, 3, 3 }, { 1, 2, 3, 2, 1 }, { 3, 2, 1, 2, 3 },
    { 1, 1, 2, 3, 3 }, { 3, 3, 2, 1, 1 }, { 2, 1, 1, 1, 2 }, { 2, 3, 3, 3, 2 }, { 1, 2, 2, 2, 1 },
}

G.PAYS = {
    DEPUTY  = { [3] = 50, [4] = 200, [5] = 1000 },
    COYOTE  = { [3] = 30, [4] = 100, [5] = 500 },
    RATTLER = { [3] = 25, [4] = 75, [5] = 250 },
    WHISKY  = { [3] = 20, [4] = 50, [5] = 200 },
    SPUR    = { [3] = 15, [4] = 40, [5] = 150 },
    BOOT    = { [3] = 10, [4] = 30, [5] = 100 },
    A       = { [3] = 5, [4] = 20, [5] = 50 },
    K       = { [3] = 5, [4] = 15, [5] = 50 },
    Q       = { [3] = 5, [4] = 10, [5] = 30 },
    J       = { [3] = 5, [4] = 10, [5] = 25 },
    TEN     = { [3] = 5, [4] = 10, [5] = 20 },
}

G.FILL = {
    { "DEPUTY", 3 }, { "COYOTE", 4 }, { "RATTLER", 4 }, { "WHISKY", 5 }, { "SPUR", 5 }, { "BOOT", 5 },
    { "A", 7 }, { "K", 7 }, { "Q", 8 }, { "J", 8 }, { "TEN", 8 },
}

G.TEASE = 1 / 30
G.ONE = 1 / 5
G.DECOR = 0.3

G.COMBOS = (function()
    local entries = {}

    for _, sym in ipairs(G.ORDER) do
        for count = 3, 5 do entries[#entries + 1] = { sym, count, G.PAYS[sym][count] } end
    end

    local targets = {}

    for _, entry in ipairs(G.BASE_TABLE) do targets[entry[1]] = true end
    for _, value in ipairs(G.F.values) do targets[value] = true end

    local out = {}

    for target in pairs(targets) do
        if target > 0 then
            local list = {}

            for i = 1, #entries do
                local a = entries[i]

                if a[3] == target then list[#list + 1] = { { { a[1], a[2] } }, 8 } end

                for j = i, #entries do
                    local b = entries[j]

                    if a[3] + b[3] == target then list[#list + 1] = { { { a[1], a[2] }, { b[1], b[2] } }, 3 } end

                    for k = j, #entries do
                        local c = entries[k]

                        if a[3] + b[3] + c[3] == target then list[#list + 1] = { { { a[1], a[2] }, { b[1], b[2] }, { c[1], c[2] } }, 1 } end
                    end
                end
            end

            out[target] = E.weights(list)
        end
    end

    return out
end)()

function G.setup()
end

function G.state(ctx)
    return { maxWin = G.MAX_WIN * ctx.bet, ladder = G.LADDER }
end

function G.rungOf(mult)
    local rung = 0

    for k, at in ipairs(G.LADDER) do
        if mult >= at then rung = k end
    end

    return rung
end

local THROUGH = {}

for i, line in ipairs(G.LINES) do
    for c = 1, G.REELS do
        local key = c * 16 + line[c]

        THROUGH[key] = THROUGH[key] or {}
        THROUGH[key][#THROUGH[key] + 1] = i
    end
end

local function nameOf(cell)
    return type(cell) == "table" and cell.s or cell
end

local function copyGrid(grid)
    local out = {}

    for c = 1, G.REELS do
        out[c] = {}

        for r = 1, G.ROWS do out[c][r] = grid[c][r] end
    end

    return out
end

local function copyBan(ban)
    local out = {}

    for key, set in pairs(ban) do
        local s = {}

        for name in pairs(set) do s[name] = true end

        out[key] = s
    end

    return out
end

local function banned(ban, c, r)
    return ban[c * 16 + r] or {}
end

local function place(grid, ban, li, sym, count)
    local line = G.LINES[li]

    for c = 1, count do
        local r = line[c]
        local name = nameOf(grid[c][r])

        if name == nil then
            if banned(ban, c, r)[sym] then return false end

            grid[c][r] = sym
        elseif name ~= sym and name ~= "WILD" then
            return false
        end
    end

    if count < G.REELS then
        local c, r = count + 1, line[count + 1]
        local name = nameOf(grid[c][r])

        if name == sym or name == "WILD" then return false end

        if name == nil then
            local key = c * 16 + r

            ban[key] = ban[key] or {}
            ban[key][sym] = true
        end
    end

    return true
end

local function guard(grid, ban, chosen)
    for li, line in ipairs(G.LINES) do
        if not chosen[li] then
            local a, b = nameOf(grid[1][line[1]]), nameOf(grid[2][line[2]])

            if a ~= nil and a == b and G.PAYS[a] then
                local name = nameOf(grid[3][line[3]])

                if name == a or name == "WILD" then return false end

                if name == nil then
                    local key = 3 * 16 + line[3]

                    ban[key] = ban[key] or {}
                    ban[key][a] = true
                end
            end
        end
    end

    return true
end

local function fillPick(next, no)
    local total = 0

    for _, entry in ipairs(G.FILL) do
        if not no[entry[1]] then total = total + entry[2] end
    end

    local roll = math.floor(next() * total) + 1

    for _, entry in ipairs(G.FILL) do
        if not no[entry[1]] then
            roll = roll - entry[2]

            if roll <= 0 then return entry[1] end
        end
    end

    return G.FILL[#G.FILL][1]
end

local function fill(next, grid, ban)
    for c = 1, G.REELS do
        for r = 1, G.ROWS do
            if grid[c][r] == nil then
                local no = {}

                for name in pairs(banned(ban, c, r)) do no[name] = true end

                if c <= 2 then
                    for _, li in ipairs(THROUGH[c * 16 + r]) do
                        local other = G.LINES[li][3 - c]
                        local name = nameOf(grid[3 - c][other])

                        if name then no[name] = true end
                    end
                end

                grid[c][r] = fillPick(next, no)
            end
        end
    end
end

local function linePay(cols)
    local _, total = E.lines(cols, G.LINES, G.PAYS, 1, "WILD")

    return total
end

local function tryCombo(next, grid0, combo, target, first)
    local wins = combo
    local chosen = {}

    local function rec(i, grid, ban)
        if i > #wins then
            local g2, b2 = copyGrid(grid), copyBan(ban)

            if not guard(g2, b2, chosen) then return nil end

            fill(next, g2, b2)

            if linePay(g2) == target then return g2 end

            return nil
        end

        for k = 0, #G.LINES - 1 do
            local li = (first + k - 1) % #G.LINES + 1

            if not chosen[li] then
                local g2, b2 = copyGrid(grid), copyBan(ban)

                if place(g2, b2, li, wins[i][1], wins[i][2]) then
                    chosen[li] = { wins[i][1], wins[i][2] }

                    local done = rec(i + 1, g2, b2)

                    if done then return done end

                    chosen[li] = nil
                end
            end
        end

        return nil
    end

    local grid = rec(1, grid0, {})

    if not grid then return nil end

    local lines = {}

    for li, win in pairs(chosen) do lines[#lines + 1] = { li, win[1], win[2] } end

    table.sort(lines, function(a, b) return a[1] < b[1] end)
    return grid, lines
end

function G.compose(next, target, grid)
    grid = grid or { {}, {}, {}, {}, {} }

    if target == 0 then
        local g2 = copyGrid(grid)

        fill(next, g2, {})

        if linePay(g2) ~= 0 then error("dead_draw: a no win screen pays", 2) end

        return g2, {}
    end

    local w = G.COMBOS[target]

    if not w then error(("dead_draw: no way to show %s line bets"):format(tostring(target)), 2) end

    local _, start = E.pick(next, w)
    local first = F.int(next, 1, #G.LINES)

    for k = 0, #w.values - 1 do
        local i = (start + k - 1) % #w.values + 1
        local cols, lines = tryCombo(next, grid, w.values[i], target, first)

        if cols then return cols, lines end
    end

    error(("dead_draw: no screen pays %d line bets around these badges"):format(target), 2)
end

local SCATTER_REELS = { 1, 3, 5 }

local function baseScreen(ctx, target, trigger)
    local next = ctx.next
    local grid = { {}, {}, {}, {}, {} }
    local slow = {}

    if trigger then
        for _, c in ipairs(SCATTER_REELS) do grid[c][F.int(next, 1, G.ROWS)] = "SCATTER" end

        slow[5] = true
    else
        local u = next()

        if u < G.TEASE then
            grid[1][F.int(next, 1, G.ROWS)] = "SCATTER"
            grid[3][F.int(next, 1, G.ROWS)] = "SCATTER"
            slow[5] = true
        elseif u < G.TEASE + G.ONE then
            grid[SCATTER_REELS[F.int(next, 1, 3)]][F.int(next, 1, G.ROWS)] = "SCATTER"
        end
    end

    local cols, lines = G.compose(next, target, grid)

    if E.chance(next, G.DECOR) then
        local c, r

        if #lines > 0 and lines[1][3] >= 3 then
            c = F.int(next, 3, lines[1][3])
            r = G.LINES[lines[1][1]][c]
        else
            c, r = F.int(next, 3, G.REELS), F.int(next, 1, G.ROWS)
        end

        local was = cols[c][r]

        if was ~= "SCATTER" then
            cols[c][r] = "WILD"

            if linePay(cols) ~= target then cols[c][r] = was end
        end
    end

    return cols, slow
end

function G.showdownDraws(ctx)
    local spins, mult, total = {}, 1, 0
    local cap = G.MAX_WIN * G.LINE_BETS

    for n = 1, G.SPINS do
        local wild = E.chance(ctx.next, G.Q)
        local value

        if wild then
            value = E.pick(ctx.next, G.WILDS)
            mult = mult + value
        end

        local f = E.pick(ctx.next, G.F)
        local pay = math.min(f * mult, cap - total)

        total = total + pay
        spins[n] = { wild = wild, value = value, f = f, mult = mult, pay = pay }

        if total >= cap then break end
    end

    return spins
end

local function badgeCell(next, badges)
    local open, held = {}, {}

    for c = 3, G.REELS do
        local on = 0

        for r = 1, G.ROWS do
            if badges[c * 16 + r] then on = on + 1 end
        end

        for r = 1, G.ROWS do
            if badges[c * 16 + r] then
                held[#held + 1] = { c, r }
            elseif on < G.PER_REEL then
                open[#open + 1] = { c, r }
            end
        end
    end

    if #open > 0 then return open[F.int(next, 1, #open)] end

    return held[F.int(next, 1, #held)]
end

local function showdown(ctx, tl, round, spins, room)
    local lineBet = ctx.bet // G.LINE_BETS
    local badges = {}
    local before, rung, last = round.win, 0, 1

    round.feature = "showdown"

    tl:add("fs_start", { spins = G.SPINS })
    tl:wait(G.PACE.intro)

    for n, spin in ipairs(spins) do
        tl:add("fs_spin", { n = n, left = G.SPINS - n, mult = last })

        local at

        if spin.wild then
            at = badgeCell(ctx.next, badges)

            local key = at[1] * 16 + at[2]

            badges[key] = (badges[key] or 0) + spin.value
        end

        local grid = { {}, {}, {}, {}, {} }

        for key, v in pairs(badges) do grid[key // 16][key % 16] = { s = "WILD", v = v } end

        local cols = G.compose(ctx.next, spin.f, grid)

        E.stops(tl, cols)
        tl:wait(E.PACE.settle)

        if spin.wild then
            local now = G.rungOf(spin.mult)

            tl:add("wild", { cell = { at[1], at[2] }, value = spin.value, badge = badges[at[1] * 16 + at[2]], mult = spin.mult, rung = now })
            tl:wait(G.PACE.wild)

            if now > rung then
                rung = now
                tl:add("rung", { rung = rung, mult = spin.mult })
                tl:wait(G.PACE.rung)
            end
        end

        last = spin.mult

        if spin.pay > 0 then
            local hits = E.lines(cols, G.LINES, G.PAYS, lineBet, "WILD")
            local amount = math.min(spin.pay * lineBet, room - round.win)

            for _, hit in ipairs(hits) do hit.pay = hit.pay * spin.mult end

            E.win(tl, round, amount, "feature", hits, E.PACE.show)
            tl.list[#tl.list].mult = spin.mult
        end

        if round.win >= room then break end
    end

    tl:add("fs_end", { total = round.win - before, mult = last, max = round.win >= room })
    tl:wait(E.PACE.beat)
end

function G.play(ctx)
    local round, tl = E.round(ctx)
    local bet = ctx.bet
    local room = G.MAX_WIN * bet
    local lineBet = bet // G.LINE_BETS
    local pick = E.pick(ctx.next, G.ROUND)
    local trigger = pick == "SHOWDOWN"
    local spins = trigger and G.showdownDraws(ctx) or nil
    local cols, slow = baseScreen(ctx, trigger and 0 or pick, trigger)

    tl:add("spin")
    E.stops(tl, cols, slow)
    tl:wait(E.PACE.settle)

    if not trigger then
        if pick > 0 then
            local hits, total = E.lines(cols, G.LINES, G.PAYS, lineBet, "WILD")

            E.win(tl, round, total, "base", hits)
        end

        return E.close(tl, round)
    end

    tl:add("scatter", { cells = E.find(cols, { SCATTER = true }), count = 3 })
    tl:wait(E.PACE.beat)

    showdown(ctx, tl, round, spins, room)

    return E.close(tl, round)
end

casino = casino or {}

local E = casino.slotEngine
local F = casino.fair

E.BETS.vespucci_fireworks = E.BETS.vespucci_fireworks or { 50, 100, 250, 500, 1000 }

local G = { id = "vespucci_fireworks", cabinet = "grand", bets = E.BETS.vespucci_fireworks }

E.games.vespucci_fireworks = G

G.REELS = 5
G.ROWS = 3
G.MAX_WIN = 500
G.UNIT = 50
G.WILD = "ROCKET"

G.PACE = {
    rocket = 1300,
    finale = 2800,
    show = 1200,
    first = 800,
    maxwin = 1500,
    outro = 2200,
}

local WILD = G.WILD

G.ORDER = { "SEVEN", "BAR", "PEONY", "CHRYSANTHEMUM", "PALM", "WILLOW", "CROSSETTE" }

G.PAYS = {
    SEVEN         = { 0, 0, 100, 300, 1500 },
    BAR           = { 0, 0, 75, 200, 750 },
    PEONY         = { 0, 0, 50, 120, 350 },
    CHRYSANTHEMUM = { 0, 0, 40, 90, 250 },
    PALM          = { 0, 0, 30, 70, 175 },
    WILLOW        = { 0, 0, 20, 45, 125 },
    CROSSETTE     = { 0, 0, 20, 40, 125 },
}

G.LINES = {
    { 2, 2, 2, 2, 2 }, { 1, 1, 1, 1, 1 }, { 3, 3, 3, 3, 3 }, { 1, 2, 3, 2, 1 }, { 3, 2, 1, 2, 3 },
    { 1, 1, 2, 3, 3 }, { 3, 3, 2, 1, 1 }, { 2, 1, 1, 1, 2 }, { 2, 3, 3, 3, 2 }, { 1, 2, 2, 2, 1 },
}

G.CODE = {
    ["7"] = "SEVEN", B = "BAR", P = "PEONY", C = "CHRYSANTHEMUM", M = "PALM", W = "WILLOW", X = "CROSSETTE",
    R = "ROCKET",
}

G.STRIP_CODES = {
    "P7PCBXXWWCCBCMCWWMMCCXPXPBCCMB",
    "C7XC7BB7MB7PMPWCCPXPPCW7CBWX7MXXWMMWMM7PWBCMB77CMCXPBPXC7XPPCWXRXWBWWBXWW7BMCXCXWXBXXPM",
    "MXPXMWPCPCPWWXXWWXM7XMXX7WWPXPBWXMWBMCMWWPPXMXXMMWBRWMWMMCMCMWWPPMBMMWMMXMCWWPBPMW77PM7",
    "CCPCXBPPWCXMXBXCC7MXPXCPCMWPP7PWWBB7X77BMMXPP7XCWWMX7XCBC7WXBWMCCWXXWWMB7WBBMM77WBRXXPM",
    "M7XBPCCPCCBCBPCWMWMXBMCXCXPCWW",
}

G.STRIPS = {}

for c, code in ipairs(G.STRIP_CODES) do
    local strip = {}

    for ch in code:gmatch(".") do
        strip[#strip + 1] = G.CODE[ch]
    end

    G.STRIPS[c] = strip
end

function G.pays(grid, unit)
    local hits, total = {}, 0
    local n = G.REELS

    local function hit(index, line, sym, count, dir)
        local row = G.PAYS[sym]
        local pay = row and row[count] or 0

        if pay <= 0 then return end

        local cells = {}

        for k = 1, count do
            local c = dir == "left" and k or n + 1 - k

            cells[k] = { c, line[c] }
        end

        local chips = pay * unit

        hits[#hits + 1] = { cells = cells, sym = sym, count = count, line = index, pay = chips, dir = dir }
        total = total + chips
    end

    for index, line in ipairs(G.LINES) do
        local a = grid[1][line[1]]
        local l = 1

        while l < n do
            local s = grid[l + 1][line[l + 1]]

            if s ~= a and s ~= WILD then break end

            l = l + 1
        end

        hit(index, line, a, l, "left")

        if l < n then
            local b = grid[n][line[n]]
            local r = 1

            while r < n do
                local s = grid[n - r][line[n - r]]

                if s ~= b and s ~= WILD then break end

                r = r + 1
            end

            hit(index, line, b, r, "right")
        end
    end

    return hits, total
end

local function hasRocket(col)
    for _, cell in ipairs(col) do
        if cell == WILD then return true end
    end

    return false
end

local function litList(lit)
    local list = {}

    for c = 2, G.REELS - 1 do
        if lit[c] then list[#list + 1] = c end
    end

    return list
end

local function land(ctx, grid, reels)
    for _, c in ipairs(reels) do
        local strip = G.STRIPS[c]
        local stop = F.int(ctx.next, 1, #strip)

        grid[c] = E.window(strip, stop, G.ROWS)
    end
end

local function respinStops(tl, grid, reels, slow)
    local gap = E.PACE.gap
    local last = tl.now + G.PACE.first - gap

    for _, reel in ipairs(reels) do
        local at = last + gap

        if reel == slow then
            tl.now = last
            tl:add("anticip", { reel = reel })
            at = at + E.PACE.anticip
        end

        tl.now = at
        tl:add("stop", { reel = reel, col = table.move(grid[reel], 1, G.ROWS, 1, {}) })
        last = at
    end
end

local function play(ctx, tl, round)
    local room = G.MAX_WIN * ctx.bet
    local unit = ctx.bet // G.UNIT
    local grid, lit = {}, {}
    local paid, full, left = 0, false, 0

    tl:add("spin", { lines = #G.LINES })

    land(ctx, grid, { 1, 2, 3, 4, 5 })

    local slow = (hasRocket(grid[2]) and hasRocket(grid[3])) and { [4] = true } or nil

    E.stops(tl, grid, slow)
    tl:wait(E.PACE.settle)

    local function light()
        for c = 2, G.REELS - 1 do
            if not lit[c] and hasRocket(grid[c]) then
                local row = 1

                for r = 1, G.ROWS do
                    if grid[c][r] == WILD then row = r end
                end

                lit[c], left = true, left + 1

                for r = 1, G.ROWS do grid[c][r] = WILD end

                local list = litList(lit)

                tl:add("rocket", { reel = c, row = row, lit = list, left = left })
                tl:wait(G.PACE.rocket)

                if #list == 3 then
                    tl:add("finale", {})
                    tl:wait(G.PACE.finale)
                end
            end
        end
    end

    local function pay(part, dur)
        local hits, win = G.pays(grid, unit)

        if win <= 0 then return end

        full = win >= room - paid
        win = math.min(win, room - paid)
        paid = paid + win

        E.win(tl, round, win, part, hits, dur)

        if full then
            tl:add("maxwin", { amount = round.win })
            tl:wait(G.PACE.maxwin)
        end
    end

    light()

    local feature = left > 0

    if feature then round.feature = "rockets" end

    pay(feature and "feature" or "base", feature and G.PACE.show or nil)

    local n = 0

    while left > 0 and not full do
        n, left = n + 1, left - 1

        local reels, open = {}, {}

        for c = 1, G.REELS do
            if not lit[c] then
                reels[#reels + 1] = c

                if c > 1 and c < G.REELS then open[#open + 1] = c end
            end
        end

        tl:add("respin", { n = n, left = left, lit = litList(lit) })

        land(ctx, grid, reels)
        respinStops(tl, grid, reels, #open == 1 and open[1] or nil)
        tl:wait(E.PACE.settle)
        light()
        pay("feature", G.PACE.show)
    end

    if feature then
        tl:add("respin_end", { total = round.split.feature, respins = n, lit = #litList(lit), max = full or nil })
        tl:wait(G.PACE.outro)
    end

    return paid
end

function G.setup()
end

function G.state(ctx)
    return { max = G.MAX_WIN * ctx.bet, lines = #G.LINES }
end

function G.play(ctx)
    local round, tl = E.round(ctx)

    play(ctx, tl, round)

    return E.close(tl, round)
end

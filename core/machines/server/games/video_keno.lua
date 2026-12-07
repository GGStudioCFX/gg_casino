casino = casino or {}

local E = casino.slotEngine
local F = casino.fair

E.BETS.video_keno = E.BETS.video_keno or { 5, 10, 25, 50, 100, 250, 500 }

E.low(E.BETS.video_keno, { 1, 2 })

local G = { id = "video_keno", cabinet = "pillar", bets = E.BETS.video_keno }

E.games.video_keno = G

G.NUMBERS = 80
G.BALLS = 20
G.MOST = 10
G.CARDS = 4
G.QUICK = 6
G.COMET = 4
G.LETTERS = { "A", "B", "C", "D" }

G.PAYS = {
    [1]  = { [1] = 3.2 },
    [2]  = { [2] = 12 },
    [3]  = { [2] = 2, [3] = 28 },
    [4]  = { [2] = 1, [3] = 4, [4] = 85 },
    [5]  = { [3] = 2, [4] = 12, [5] = 400 },
    [6]  = { [3] = 1, [4] = 4, [5] = 60, [6] = 1000 },
    [7]  = { [3] = 1, [4] = 2, [5] = 14, [6] = 120, [7] = 2500 },
    [8]  = { [4] = 1, [5] = 8, [6] = 60, [7] = 600, [8] = 8000 },
    [9]  = { [4] = 1, [5] = 3, [6] = 25, [7] = 150, [8] = 1500, [9] = 8000 },
    [10] = { [0] = 2, [5] = 2, [6] = 12, [7] = 75, [8] = 400, [9] = 2000, [10] = 10000 },
}

G.PACE = { first = 520, gap = 140, comet = 900, burst = 600, settle = 350 }

function G.payOf(n, h, bet)
    local x = G.PAYS[n] and G.PAYS[n][h]

    if not x then return 0 end

    return E.chips(bet * x)
end

function G.setup()
end

local function blank()
    return { mode = 1, card = 1, picks = { {}, {}, {}, {} } }
end

local function sittingOf(session)
    session = type(session) == "table" and session or {}

    local vk = session.vk

    if type(vk) ~= "table" or type(vk.picks) ~= "table" then
        vk = blank()
        session.vk = vk
    end

    for k = 1, G.CARDS do vk.picks[k] = type(vk.picks[k]) == "table" and vk.picks[k] or {} end

    return vk
end

local function copy(list)
    return table.move(list, 1, #list, 1, {})
end

local function has(list, n)
    for i, v in ipairs(list) do
        if v == n then return i end
    end

    return nil
end

function G.playing(vk)
    local out = {}

    for k = 1, (vk.mode == 4 and G.CARDS or 1) do
        if #vk.picks[k] > 0 then out[#out + 1] = k end
    end

    if #out == 0 then out[1] = 1 end

    return out
end

function G.costOf(session, bet)
    return bet * #G.playing(sittingOf(session))
end

local function quickPick(count, roll)
    local pool = {}

    for n = 1, G.NUMBERS do pool[n] = n end

    for j = 1, count do
        local k = roll(j, G.NUMBERS)

        pool[j], pool[k] = pool[k], pool[j]
    end

    local out = table.move(pool, 1, count, 1, {})

    table.sort(out)

    return out
end

function G.touch(session, target)
    local vk = sittingOf(session)
    local card = vk.picks[vk.card]

    target = tostring(target)

    local n = tonumber(target:match("^n(%d+)$"))

    if n then
        if n < 1 or n > G.NUMBERS then return false end

        local at = has(card, n)

        if at then
            table.remove(card, at)
        elseif #card < G.MOST then
            card[#card + 1] = n
            table.sort(card)
        else
            return false
        end
    elseif target == "quick" or target:match("^quick%d+$") then
        local count = tonumber(target:match("^quick(%d+)$")) or (#card > 0 and #card or G.QUICK)

        if count < 1 or count > G.MOST then return false end

        vk.picks[vk.card] = quickPick(count, function(lo, hi) return math.random(lo, hi) end)
    elseif target == "erase" then
        if #card == 0 then return false end

        vk.picks[vk.card] = {}
    elseif target == "cards1" or target == "cards4" then
        local mode = target == "cards4" and 4 or 1

        if vk.mode == mode then return false end

        vk.mode = mode

        if mode == 1 then vk.card = 1 end
    else
        local letter = target:match("^card([ABCD])$")
        local k = letter and has(G.LETTERS, letter)

        if not k or (k == vk.card and vk.mode == 4) then return false end

        vk.card, vk.mode = k, 4
    end

    vk.last = nil

    return true
end

function G.state(ctx)
    local vk = sittingOf(ctx.session)
    local picks, last = {}, vk.last

    for k = 1, G.CARDS do picks[k] = #vk.picks[k] > 0 and copy(vk.picks[k]) or false end

    return {
        mode = vk.mode, card = vk.card, picks = picks,
        balls = last and copy(last.balls) or false, hits = last and copy(last.hits) or false,
        pays = last and copy(last.pays) or false, comets = last and copy(last.comets) or false,
        win = last and last.win or 0,
    }
end

local function drawBalls(next)
    local pool = {}

    for n = 1, G.NUMBERS do pool[n] = n end

    for j = 1, G.BALLS do
        local k = F.int(next, j, G.NUMBERS)

        pool[j], pool[k] = pool[k], pool[j]
    end

    return table.move(pool, 1, G.BALLS, 1, {})
end

local function score(vk, cards, balls, bet)
    local drawn = {}

    for _, b in ipairs(balls) do drawn[b] = true end

    local out, total = {}, 0
    local comet = balls[G.BALLS]

    for _, k in ipairs(cards) do
        local picks = vk.picks[k]
        local cells = {}

        for _, n in ipairs(picks) do
            if drawn[n] then cells[#cells + 1] = n end
        end

        local hit = has(picks, comet) ~= nil
        local base = G.payOf(#picks, #cells, bet)
        local pay = hit and base * G.COMET or base

        out[#out + 1] = { card = k, count = #cells, picks = #picks, cells = cells, comet = hit, base = base, pay = pay }
        total = total + pay
    end

    return out, total
end

function G.play(ctx)
    local round, tl = E.round(ctx)
    local vk = sittingOf(ctx.session)

    local any = false

    for k = 1, (vk.mode == 4 and G.CARDS or 1) do
        if #vk.picks[k] > 0 then any = true end
    end

    if not any then vk.picks[1] = quickPick(G.QUICK, function(lo, hi) return F.int(ctx.next, lo, hi) end) end

    local cards = G.playing(vk)

    round.bet = ctx.bet * #cards

    local balls = drawBalls(ctx.next)
    local results, total = score(vk, cards, balls, ctx.bet)

    local picks, marks = {}, {}

    for k = 1, G.CARDS do picks[k] = false end

    for _, k in ipairs(cards) do
        picks[k] = copy(vk.picks[k])

        for _, n in ipairs(vk.picks[k]) do
            marks[n] = marks[n] or {}
            marks[n][#marks[n] + 1] = k
        end
    end

    tl:add("spin", { cards = #cards, mode = vk.mode, picks = picks })

    for i, ball in ipairs(balls) do
        local comet = i == G.BALLS

        if comet then
            tl.now = G.PACE.first + (i - 2) * G.PACE.gap
            tl:add("anticip", { reel = i })
            tl.now = tl.now + G.PACE.gap + G.PACE.comet
        else
            tl.now = G.PACE.first + (i - 1) * G.PACE.gap
        end

        tl:add("stop", { reel = i, ball = ball, hits = marks[ball] and copy(marks[ball]) or false, comet = comet })
    end

    local lit = {}

    for _, r in ipairs(results) do
        if r.comet then lit[#lit + 1] = r.card end
    end

    if #lit > 0 then
        tl:wait(G.PACE.settle)
        tl:add("comet", { cards = lit, mult = G.COMET })
        tl:wait(G.PACE.burst)
    end

    tl:wait(G.PACE.settle)

    if total > 0 then
        local hits = {}

        for _, r in ipairs(results) do
            if r.pay > 0 then
                hits[#hits + 1] = { card = r.card, count = r.count, picks = r.picks, cells = copy(r.cells), mult = r.comet and G.COMET or 1, pay = r.pay }
            end
        end

        E.win(tl, round, total, "base", hits)
    end

    local last = { balls = balls, hits = {}, pays = {}, comets = {}, win = total }

    for k = 1, G.CARDS do last.hits[k], last.pays[k], last.comets[k] = 0, 0, false end

    for _, r in ipairs(results) do
        last.hits[r.card], last.pays[r.card], last.comets[r.card] = r.count, r.pay, r.comet
    end

    vk.last = last
    round.cards = #cards

    return E.close(tl, round)
end

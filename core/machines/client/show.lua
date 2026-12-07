casino = casino or {}

local P = casino.places
local H = casino.hands
local MS = casino.machines
local SF = casino.starfall

local Show = {}

casino.machineShow = Show

local HOLD_MAX = 12000
local GOLD = { 255, 196, 70 }
local WHITE = { 255, 244, 225 }

local runs = {}
local glows = {}
local loop = nil
local ended = setmetatable({}, { __mode = "k" })

local TIER_RANK = { small = 1, nice = 2, big = 3, mega = 4, epic = 5, jackpot = 6 }

local RUNS = { fall = "fall" }

local function runOf(game)
    local def = MS.GAMES[game]

    return def ~= nil and RUNS[def.cabinet] ~= nil
end

local function C() return casino.machineCabinet end
local function Parts() return casino.machineParts end
local function Audio() return casino.machineAudio end
local function own() return Audio() ~= nil and Audio().on() end

local function seatPoint(s, seat, x, y, z)
    return C().seatPoint(s, seat, x, y, z)
end

local function toPage(s, seat, message)
    local view = s.seats[seat]

    if view and view.mode == "lite" then return end

    C().page(s, seat, message)
end

local function wholeOf(run)
    local round = run.round

    if not runOf(round.game) then return round end

    local copy = {}

    for key, value in pairs(round) do copy[key] = value end

    copy.timeline = run.events

    return copy
end

local function colourOf(s)
    return MS.GAMES[s.game].colour
end

local function mine(run)
    return casino.machinePlay and casino.machinePlay.at() == run.s.place.id and casino.machinePlay.seatAt(run.s.place.id) == run.seat
end

local GLOW_RANGE = 35.0

local function glow(s, seat, mode, colour, ms)
    local now = GetGameTimer()

    for i = #glows, 1, -1 do
        if glows[i].s == s and glows[i].seat == seat and glows[i].mode == mode then table.remove(glows, i) end
    end

    glows[#glows + 1] = { s = s, seat = seat, mode = mode, colour = colour or colourOf(s), from = now, till = now + (ms or 1000) }

    if loop then loop.wake() end
end

local function unglow(s, seat, mode)
    for i = #glows, 1, -1 do
        local g = glows[i]

        if g.s == s and (not seat or g.seat == seat) and (not mode or g.mode == mode) then table.remove(glows, i) end
    end
end

local function lamp(at, colour, range, intensity)
    DrawLightWithRange(at.x, at.y, at.z, colour[1], colour[2], colour[3], range, intensity)
end

local function bankOf(s, within)
    local out = {}
    local here = vector3(s.place.x, s.place.y, s.place.z)

    for _, other in pairs(C().all()) do
        if other ~= s and not other.gone and #(here - vector3(other.place.x, other.place.y, other.place.z)) < within then out[#out + 1] = other end
    end

    return out
end

local function chase(s, seat, colour, t, speed, intensity)
    local left = seatPoint(s, seat, -0.36, -0.12, 1.25)
    local right = seatPoint(s, seat, 0.36, -0.12, 1.25)
    local on = math.floor(t * speed) % 2 == 0

    lamp(on and left or right, colour, 1.6, intensity)
    lamp(on and right or left, colour, 1.0, intensity * 0.25)
end

local function draw(g, now)
    local s, seat = g.s, g.seat
    local t = (now - g.from) / 1000.0
    local front = seatPoint(s, seat, 0.0, -0.55, 1.45)

    if g.mode == "spin" then
        lamp(front, g.colour, 1.4, 1.2)
    elseif g.mode == "feature" then
        lamp(front, g.colour, 2.2, 1.6 + math.sin(t * 2.4) * 0.9)
        lamp(seatPoint(s, seat, 0.0, 0.0, 2.3), g.colour, 2.5, 1.4)
    elseif g.mode == "small" then
        lamp(front, g.colour, 1.6, 2.0 * (0.5 + 0.5 * math.cos(t * math.pi * 4.0)))
    elseif g.mode == "nice" then
        local pulse = 0.5 + 0.5 * math.cos(t * math.pi * 6.0)

        lamp(seatPoint(s, seat, -0.36, -0.12, 1.25), g.colour, 1.4, 3.0 * pulse)
        lamp(seatPoint(s, seat, 0.36, -0.12, 1.25), g.colour, 1.4, 3.0 * pulse)
    elseif g.mode == "flash" then
        local fade = math.max(0.0, 1.0 - t / 0.35)

        lamp(seatPoint(s, seat, 0.0, -0.45, 1.05), WHITE, 2.5, 12.0 * fade)
    elseif g.mode == "big" then
        chase(s, seat, g.colour, t, 8.0, 4.0)
    elseif g.mode == "mega" or g.mode == "epic" then
        chase(s, seat, g.colour, t, 10.0, 5.0)

        local top = seatPoint(s, seat, 0.0, -0.9, 3.4)
        local dir = seatPoint(s, seat, 0.0, -0.2, 0.0) - top
        local len = #dir

        DrawSpotLight(top.x, top.y, top.z, dir.x / len, dir.y / len, dir.z / len, g.colour[1], g.colour[2], g.colour[3], 5.0, 12.0, 0.0, 28.0, 1.0)

        if g.mode == "epic" then
            g.bank = g.bank or bankOf(s, 3.2)

            for i, other in ipairs(g.bank) do
                if not other.gone then
                    local on = math.floor(t * 6.0 + i) % 2 == 0

                    lamp(P.toWorld(other.place, 0.0, -0.5, 1.6), g.colour, 1.5, on and 4.0 or 0.6)
                end
            end
        end
    elseif g.mode == "jackpot" then
        local on = math.floor(t * 8.0) % 2 == 0

        lamp(front, GOLD, 3.0, on and 9.0 or 2.0)
        chase(s, seat, GOLD, t, 12.0, 6.0)

        g.bank = g.bank or bankOf(s, 6.0)

        for i, other in ipairs(g.bank) do
            if not other.gone then lamp(P.toWorld(other.place, 0.0, -0.5, 1.8), GOLD, 2.0, (math.floor(t * 8.0 + i) % 2 == 0) and 7.0 or 1.0) end
        end

        local top = seatPoint(s, seat, 0.0, -1.0, 3.8)
        local dir = seatPoint(s, seat, 0.0, -0.3, 0.0) - top
        local len = #dir

        DrawSpotLight(top.x, top.y, top.z, dir.x / len, dir.y / len, dir.z / len, GOLD[1], GOLD[2], GOLD[3], 6.0, 20.0, 0.0, 34.0, 1.0)
    end
end

local function sound(run, name, range)
    if run.fast or own() then return end

    C().sound(run.s, run.seat, name, range)
end

local function fx(run, dict, name, x, y, z, scale)
    if run.fast then return end

    local where = seatPoint(run.s, run.seat, x, y, z)

    CreateThread(function() Parts().ptfx(dict, name, where, scale) end)
end

local function celebrate(run, tier, ms, noFlash)
    if run.fast then return end

    local s, seat = run.s, run.seat
    local colour = tier == "jackpot" and GOLD or colourOf(s)

    ms = math.max(3000, math.min(30000, tonumber(ms) or 9000))

    if not noFlash then glow(s, seat, "flash", WHITE, 400) end
    glow(s, seat, tier == "big" and "big" or tier, colour, ms)

    if own() then
    elseif tier == "jackpot" then
        C().sound(s, seat, "jackpot", 40)
    else
        C().sound(s, seat, "big_win", tier == "big" and 25 or 35)
    end
end

local function cue(run, ev)
    if mine(run) and casino.machinePlay.cue then casino.machinePlay.cue(run, ev) end
end

local ON = {}

local REELED = { f7 = true, s3k = true }

function ON.spin(run, ev)
    local s = run.s

    sound(run, "start_spin")

    if not RUNS[s.cabinet] then sound(run, "spinning") end

    glow(s, run.seat, "spin", nil, 2500)

    if REELED[s.cabinet] then Parts()[s.cabinet].spin(s, ev and ev.held) end
end

function ON.stop(run, ev)
    if ev.card or ev.cards then return sound(run, "place_bet") end
    if ev.ball then return sound(run, (tonumber(ev.hits) or 0) > 0 and "wheel_stop_on_prize" or "place_bet") end

    if run.s.cabinet == "f7" and ev.held then return end

    if REELED[run.s.cabinet] then
        Parts()[run.s.cabinet].stop(run.s, tonumber(ev.reel) or 1, tonumber(ev.stopIndex) or 1, run.fast)
        sound(run, (run.s.cabinet == "f7" and tonumber(ev.reel) == 4) and "wheel_stop_on_prize" or "wheel_stop_clunk")
    else
        sound(run, "wheel_stop_clunk")
    end
end

function ON.anticip(run)
    glow(run.s, run.seat, "nice", nil, 1500)
end

function ON.win(run, ev)
    local tier = ev.tier

    if tier == "small" or tier == "nice" then
        sound(run, "small_win")
        glow(run.s, run.seat, tier, nil, tonumber(ev.dur) or 1200)
    end
end

function ON.big(run, ev)
    celebrate(run, ev.tier or "big", ev.dur)
end

local function feature(run)
    run.featured = true

    sound(run, "spin_wheel_win")
    glow(run.s, run.seat, "feature", nil, 60000)
end

local function featureEnd(run)
    unglow(run.s, run.seat, "feature")
end

ON.hs_start = function(run)
    feature(run)
end
ON.hs_land = function(run) sound(run, "wheel_stop_on_prize") end
ON.hs_grow = function(run) sound(run, "spin_wheel_win") end
ON.hs_king = function(run) sound(run, "big_win") end
ON.hs_end = function(run, ev)
    featureEnd(run)

    if run.s.cabinet == "vault" then SetTimeout(1200, function() if not run.s.gone then Parts().vault.closeAll(run.s) end end) end
end

ON.cascade = function(run) sound(run, "wheel_stop_on_prize") end
ON.fs_start = feature
ON.fs_more = function(run) sound(run, "spin_wheel_win") end
ON.fs_end = featureEnd
ON.pot = function(run, ev) celebrate(run, "mega", 9000) end

ON.deposit = function(run, ev)
    Parts().vault.deposit(run.s, ev.vault, 3)
    sound(run, "place_bet")
end
ON.rattle = function(run, ev)
    Parts().vault.rattle(run.s, ev.vault)
    sound(run, "wheel_stop_clunk")
end
ON.crack = function(run, ev)
    Parts().vault.open(run.s, ev.vault, 2600, run.fast)
    sound(run, "big_win")
end
ON.vault_run = function(run, ev)
    Parts().vault.open(run.s, ev.vault, 3600, run.fast)
    sound(run, "spin_wheel_win")
end

ON.collect = function(run) sound(run, "small_win") end

ON.drops = feature
ON.await = function(run)
    Parts().drop.reset(run.s)
end
ON.drop = function(run, ev)
    Parts().drop.drop(run.s, ev.pocket, ev.path, run.fast)
end
ON.plusball = function(run) sound(run, "place_max_bet") end
ON.double = function(run) sound(run, "spin_wheel_win") end

ON.ball = function(run, ev)
    local s = run.s
    local parts = RUNS[s.cabinet]

    if not parts then return end

    Parts()[parts].drop(s, ev, (run.now or run.clock) - (tonumber(ev.at) or 0), run.skipping, run.seat, run.round)
    sound(run, "place_bet")
    glow(s, run.seat, "spin", nil, 2500)
end
ON.land = function(run, ev)
    local parts = RUNS[run.s.cabinet]

    if not parts then return end

    local tier = ev.tier
    local times = SF.CELEBRATE

    if tier == "nice" then
        glow(run.s, run.seat, "small", nil, 1200)
    elseif tier == "big" then
        glow(run.s, run.seat, "nice", nil, 2000)
    elseif times[tier] then
        celebrate(run, tier, times[tier], true)
    end
end

ON.lock = function(run, ev)
    if run.s.cabinet == "f7" then Parts().f7.lock(run.s, tonumber(ev.reel) or 1, tonumber(ev.left) or 0) end
end
ON.heat = function(run, ev)
    if run.s.cabinet == "f7" then Parts().f7.heat(run.s, ev.level) end
    sound(run, "place_max_bet")
end
ON.meltdown = function(run)
    feature(run)
    fx(run, "core", "ent_brk_steam_burst", 0.0, -0.05, 1.55, 1.0)
    fx(run, "core", "ent_amb_steam_vent_open_hvy", 0.0, 0.0, 1.9, 0.8)
end
ON.fs_spin = function(run)
    sound(run, "start_spin")

    if REELED[run.s.cabinet] then Parts()[run.s.cabinet].spin(run.s) end
end

ON.deal = function(run) sound(run, "start_spin") end
ON.draw = function(run) sound(run, "start_spin") end

ON.comet = function(run)
    sound(run, "spin_wheel_win")
    glow(run.s, run.seat, "feature", nil, 3000)
end

ON.scatter = function(run)
    if run.s.game == "dead_draw" then sound(run, "wheel_stop_on_prize") end
end
ON.wild = function(run)
    sound(run, "place_max_bet")
    glow(run.s, run.seat, "nice", nil, 900)
end
ON.rung = function(run) sound(run, "spin_wheel_win") end

ON.respin = ON.fs_spin
ON.open = function(run) sound(run, "spin_wheel_win") end
ON.charge = function(run) sound(run, "wheel_stop_on_prize") end
ON.swallow = function(run) sound(run, "place_max_bet") end
ON.trigger = function(run) sound(run, "wheel_stop_on_prize") end

ON["end"] = function(run, ev)
    local s = run.s

    unglow(s, run.seat, "spin")

    if s.cabinet == "drop" then featureEnd(run) end

    if (tonumber(run.round.win) or 0) <= 0 and not run.round.deal and not RUNS[s.cabinet] and not run.fast and mine(run) then sound(run, "no_win") end
end

local function fire(run, ev)
    local handler = ON[ev.t]

    if handler then
        local ok, err = pcall(handler, run, ev)

        if not ok then gg.print.error(("Machine event %s: %s"):format(tostring(ev.t), tostring(err))) end
    end

    if Audio() then
        local ok, err = pcall(Audio().event, run, ev)

        if not ok then gg.print.error(("Machine sound %s: %s"):format(tostring(ev.t), tostring(err))) end
    end

    if run.s.piece then casino.machinePiece.event(run, ev) end

    Parts().wake(run.s)
    cue(run, ev)
end

local function clockOf(run, now)
    if run.holdAt then return run.holdAt - run.startAt - run.shift end

    return now - run.startAt - run.shift
end

local function finish(run)
    local s = run.s

    run.done = true

    if Audio() then pcall(Audio().finish, run) end

    if runs[s] and runs[s][run.seat] == run then runs[s][run.seat] = nil end

    ended[s] = ended[s] or {}
    ended[s][run.seat] = run

    local view = s.seats[run.seat]

    if view and view.round == run.round then view.round = nil end

    if view and not run.void and type(run.round.state) == "table" then view.state = run.round.state end

    if view and view.mode == "lite" and view.slot and not s.gone and not run.void then
        local round = wholeOf(run)

        C().page(s, run.seat, { t = "round", result = round, offset = (tonumber(round.dur) or 0) + 1 })
    end

    unglow(s, run.seat, "spin")
    featureEnd(run)

    if s.cabinet == "drop" then Parts().drop.reset(s) end

    if not s.gone then CreateThread(function() C().buttons(s, run.seat) end) end
    if mine(run) and casino.machinePlay.finished then casino.machinePlay.finished(run) end
end

local function step(run, now)
    if run.done then return end

    if run.holdAt then
        if now - run.holdAt < HOLD_MAX then return end

        run.shift = run.shift + (now - run.holdAt)
        run.holdAt = nil
    end

    local clock = clockOf(run, now)

    run.now = clock

    while run.i <= #run.events do
        local ev = run.events[run.i]

        if (tonumber(ev.at) or 0) > clock then break end

        run.i = run.i + 1
        run.clock = tonumber(ev.at) or 0
        run.fast = run.clock < run.fastUntil

        if ev.t == "await" and not run.fast then
            local key = tostring(ev.n or ev.id)

            fire(run, ev)

            if run.early[key] then
                run.early[key] = nil
            else
                run.holdAt, run.held = now, key

                return
            end
        else
            fire(run, ev)
        end
    end

    run.fast = false

    if clock >= (tonumber(run.round.dur) or 0) then finish(run) end
end

-- Rounds step every frame while one is this player's own or within RUN_NEAR (sounds and lights land on their frame);
-- rounds only played further off step at RUN_FAR_MS. Lights are drawn only where their reach can be seen (GLOW_SEEN
-- round the machine; the wide shows of big wins always). Nothing playing and nothing lit: the loop parks (no thread)
-- until Show.play or a light wakes it.
local RUN_NEAR = 15.0
local RUN_FAR_MS = 33
local GLOW_SEEN = 3.5
local WIDE = { big = true, mega = true, epic = true, jackpot = true }

loop = P.loop("Machine rounds", function()
    local now = GetGameTimer()
    local eye = (next(runs) or #glows > 0) and GetFinalRenderedCamCoord() or nil
    local close = false

    for s, seats in pairs(runs) do
        for seat, run in pairs(seats) do
            local ok, err = pcall(step, run, now)

            if not ok then
                casino.machines.fail("Machine rounds", err)

                local ended, why = pcall(finish, run)

                if not ended then
                    casino.machines.fail("Machine rounds", why)
                    run.done = true

                    if mine(run) and casino.machinePlay.finished then pcall(casino.machinePlay.finished, run) end
                end

                if seats[seat] == run then seats[seat] = nil end
            end
        end

        -- A machine whose rounds have all finished leaves the list, so the loop can park.
        if s.gone or not next(seats) then
            runs[s] = nil
        elseif not close then
            local dx, dy, dz = s.place.x - eye.x, s.place.y - eye.y, s.place.z - eye.z

            close = dx * dx + dy * dy + dz * dz <= RUN_NEAR * RUN_NEAR or (casino.machinePlay and casino.machinePlay.at and casino.machinePlay.at() == s.place.id)
        end
    end

    for i = #glows, 1, -1 do
        local g = glows[i]

        if now >= g.till or g.s.gone then
            table.remove(glows, i)
        else
            local p = g.s.place
            local dx, dy = p.x - eye.x, p.y - eye.y

            if dx * dx + dy * dy <= GLOW_RANGE * GLOW_RANGE then
                close = true

                if WIDE[g.mode] or IsSphereVisible(p.x, p.y, p.z + 1.4, GLOW_SEEN) then
                    local ok, err = pcall(draw, g, now)

                    if not ok then
                        casino.machines.fail("Machine lights", err)
                        table.remove(glows, i)
                    end
                end
            end
        end
    end

    if close then return 0 end
    if next(runs) or #glows > 0 then return RUN_FAR_MS end

    return nil
end)

function Show.play(s, seat, round, offset)
    local old = runs[s] and runs[s][seat]

    if old and not old.done then
        old.skipped = true
        finish(old)
    end

    if runOf(round.game) and not round.more then
        local own = {}

        for key, value in pairs(round) do own[key] = value end

        own.win, own.tier = 0, nil

        for _, ev in ipairs(round.timeline) do
            if type(ev) == "table" and ev.t == "land" then
                own.win = own.win + (tonumber(ev.amount) or 0)

                if (TIER_RANK[ev.tier] or 0) > (TIER_RANK[own.tier] or 0) then own.tier = ev.tier end
            end
        end

        round = own
    end

    local events = {}

    for _, ev in ipairs(round.timeline) do
        if type(ev) == "table" and ev.t then events[#events + 1] = ev end
    end

    table.sort(events, function(a, b) return (tonumber(a.at) or 0) < (tonumber(b.at) or 0) end)
    local run = {
        s = s, seat = seat, round = round, events = events, i = 1, startAt = GetGameTimer() - offset, shift = 0,
        fastUntil = offset, early = {}, clock = 0,
    }

    runs[s] = runs[s] or {}
    runs[s][seat] = run
    loop.wake()
    s.seats[seat].round = round

    local pulled = type(round.pull) == "table" and round.pull or nil
    local lead = pulled and tonumber(pulled.lead) or MS.PULL_LEAD
    local down = pulled and tonumber(pulled.down) or MS.PULL_DOWN

    if pulled and offset < lead and REELED[s.cabinet] then
        local pull = mine(run) and casino.machinePlay.pullOf and casino.machinePlay.pullOf(s.place.id)
        local now = GetGameTimer()

        if pull then
            run.startAt, run.fastUntil = pull.bottomAt - lead, 0
        else
            Parts().pull(s, now + math.max(0, lead - offset - down), down)
        end
    end

    toPage(s, seat, { t = "round", result = round, offset = GetGameTimer() - run.startAt })
    CreateThread(function() C().buttons(s, seat) end)
    if mine(run) and casino.machinePlay.started then casino.machinePlay.started(run) end

    step(run, GetGameTimer())
end

function Show.current(s, seat)
    local run = runs[s] and runs[s][seat]

    if not run or run.done then return nil end

    return wholeOf(run), math.max(0, clockOf(run, GetGameTimer()))
end

function Show.last(s, seat)
    local run = ended[s] and ended[s][seat]

    return run and wholeOf(run) or nil
end

local function insert(run, ev)
    local at, pos = tonumber(ev.at) or 0, #run.events + 1

    for i = run.i, #run.events do
        if (tonumber(run.events[i].at) or 0) > at then
            pos = i

            break
        end
    end

    table.insert(run.events, pos, ev)
end

local function ballIn(s, seat, run, step)
    local at = math.max(0, math.floor(tonumber(step.at) or 0))
    local land = math.max(0, math.floor(tonumber(step.land) or 0))
    local dur = math.max(at + land, math.floor(tonumber(step.dur) or 0))
    local amount = math.max(0, math.floor(tonumber(step.amount) or 0))
    local ball = {}

    for key, value in pairs(step) do
        if key ~= "id" and key ~= "dur" then ball[key] = value end
    end

    ball.t, ball.at = "ball", at

    local landed = {
        t = "land", at = at + land, n = step.n, k = step.k, amount = amount, mult = step.mult, gold = step.gold, tier = step.tier,
        c = step.c, chips = step.chips, jackpot = step.jackpot,
    }
    local page = { t = "release", id = "ball" }

    for key, value in pairs(step) do
        if key ~= "t" then page[key] = value end
    end

    if not run or run.done then
        local last = ended[s] and ended[s][seat]
        local bag = s.seats[seat] and s.seats[seat].bag

        if not last or not runOf(last.round.game) or not bag or bag.rid ~= last.round.id then return end

        local offset = math.max(0, math.floor(clockOf(last, GetGameTimer()) - at))

        if offset >= dur - at then return end

        ball.at, landed.at = 0, land

        return Show.play(s, seat, {
            id = last.round.id, game = s.game, machine = s.place.id, seat = seat, bet = last.round.bet, level = last.round.level,
            win = amount, tier = step.tier, dur = dur - at, balls = 1, more = true,
            timeline = { ball, landed, { at = dur - at, t = "end" } },
            state = s.seats[seat].state,
        }, offset)
    end

    toPage(s, seat, page)

    insert(run, ball)
    insert(run, landed)

    for i = #run.events, run.i, -1 do
        if run.events[i].t == "end" then
            local done = table.remove(run.events, i)

            done.at = dur
            insert(run, done)

            break
        end
    end

    local round = run.round

    round.dur = math.max(tonumber(round.dur) or 0, dur)
    round.win = (tonumber(round.win) or 0) + amount
    round.balls = math.max(tonumber(round.balls) or 1, tonumber(step.n) or 1)

    if (TIER_RANK[step.tier] or 0) > (TIER_RANK[round.tier] or 0) then round.tier = step.tier end
end

function Show.release(s, seat, id, n, step)
    local run = runs[s] and runs[s][seat]

    if id == "ball" and type(step) == "table" then return ballIn(s, seat, run, step) end
    if not run or run.done then return end

    local key = tostring(n or id)

    toPage(s, seat, { t = "release", id = id, n = n })

    if run.holdAt and run.held == key then
        run.shift = run.shift + (GetGameTimer() - run.holdAt)
        run.holdAt, run.held = nil, nil
    else
        run.early[key] = true
    end
end

function Show.skip(s, seat)
    local run = runs[s] and runs[s][seat]

    if not run or run.done then return end

    toPage(s, seat, { t = "skip" })

    run.fastUntil = math.huge
    run.holdAt = nil
    run.skipping = true

    if RUNS[s.cabinet] then Parts()[RUNS[s.cabinet]].skip(s) end

    while run.i <= #run.events do
        local ev = run.events[run.i]

        run.i = run.i + 1
        run.clock = tonumber(ev.at) or 0
        run.fast = true
        fire(run, ev)
    end

    run.skipped = true
    finish(run)
end

function Show.void(s, seat)
    local run = runs[s] and runs[s][seat]

    if not run or run.done then return end

    run.void = true

    if REELED[s.cabinet] then
        for i = run.i, #run.events do
            local ev = run.events[i]

            if ev.t == "stop" and ev.reel and not (s.cabinet == "f7" and ev.held) then
                Parts()[s.cabinet].stop(s, tonumber(ev.reel) or 1, tonumber(ev.stopIndex) or 1, true)
            end
        end
    end

    if RUNS[s.cabinet] then Parts()[RUNS[s.cabinet]].skip(s) end

    run.i = #run.events + 1
    run.skipped = true

    toPage(s, seat, { t = "idle" })
    finish(run)
end

function Show.stopAll(s)
    for _, run in pairs(runs[s] or {}) do
        run.done = true
    end

    runs[s] = nil
    unglow(s)

    if Audio() then Audio().stopMachine(s) end
end

function Show.busy(s, seat)
    local run = runs[s] and runs[s][seat]

    return run ~= nil and not run.done
end

function Show.waiting(s, seat)
    local run = runs[s] and runs[s][seat]

    return run ~= nil and not run.done and run.holdAt ~= nil and run.held or nil
end

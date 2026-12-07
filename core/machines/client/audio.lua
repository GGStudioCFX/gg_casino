casino = casino or {}

local MS = casino.machines

local A = {}

casino.machineAudio = A

local PACK = {
    vinewood_sevens = "vegas", fuego7s = "vegas", video_poker = "vegas",
    multi_poker = "vegas", video_keno = "vegas",
    ember_crown = "ember", furnace7 = "ember",
    prism_falls = "crystal", ice_carat = "crystal",
    jade_lantern = "jade",
    solar_scarab = "desert",
    chiliad_storm = "storm",
    leviathan_deep = "ocean", pier_pressure = "ocean",
    event_horizon = "space", starfall = "space", drop_zone = "space",
    neon_overdrive = "neon",
    aurora_howl = "arctic",
    dead_draw = "western",
    vault_row = "heist",
    titan_isle = "island",
    hop_city = "neon",
    penthouse_express = "vegas",
    vespucci_fireworks = "carnival",
    la_mesa_murals = "neon",
    four_corners = "vegas",
    blaine_legends = "western",
    mirror_park = "crystal",
    twelve_moons = "jade",
    hot_plate = "vegas",
    dock_stack = "heist",
    rockford_flip = "vegas",
    chumash_swell = "ocean",
    sandy_saucers = "space",
}

local REACH = { ui = 10, reel = 16, small = 20, nice = 26, feature = 30, big = 38, mega = 46, epic = 54, jackpot = 60 }

local OTHERS = 0.7

local BELL = { epic = 7.0, jackpot = 14.0 }
local RUNS = { fall = true }

local SCENE_EVERY = 100
local WARM_EVERY = 2000
local WARM_RANGE = 34.0

local sounds, groups = nil, nil
local voices = {}
local nextId = 0
local awake = false
local warmed = ""

local function library()
    if sounds ~= nil then return sounds ~= false end

    local raw = LoadResourceFile(GetCurrentResourceName(), "web/audio/manifest.json")
    local ok, data = pcall(json.decode, raw or "")

    if ok and type(data) == "table" and type(data.sounds) == "table" then
        sounds, groups = data.sounds, data.groups or {}
    else
        sounds = false
    end

    return sounds ~= false
end

local function mode()
    local machines = cfg and cfg.settings and cfg.settings.machines or {}
    local value = machines.sound

    if value == "native" or value == "classic" then return value end

    return "3d"
end

function A.on()
    return mode() ~= "classic" and library()
end

function A.packOf(game)
    return PACK[game] or "vegas"
end

local function lengthOf(name)
    local info = sounds and sounds[name]

    return info and tonumber(info.d) or 0
end

local function keyOf(s, seat)
    return ("%s:%s"):format(tostring(s.place.id), tostring(seat or 1))
end

local function pointOf(s, seat)
    if s.point then return s.point end

    return casino.machineCabinet.seatPoint(s, seat or 1, 0.0, -0.4, 1.1)
end

local function sceneOf(v, frame)
    local heard

    if v.s.front then
        heard = { d = 0, x = 0, y = 0, z = 0, occ = 0, room = 0, size = 0 }
    else
        heard = casino.machineAcoustics.heard(v.key, frame or casino.machineAcoustics.frame(), pointOf(v.s, v.seat))
    end

    heard.k = v.key

    return heard
end

local function sfxVolume()
    local level = GetProfileSetting(300)

    if type(level) ~= "number" or level < 0 or level > 10 then return 1.0 end

    return level / 10
end

A.sfx = sfxVolume

local function send(message)
    message.action = "audio"
    SendNUIMessage(message)
end

local VOLUME_KVP = "gg_casino_volume"
local VOLUME_STEPS = { 100, 75, 50, 25, 0 }
local volume = nil
local sentLevel = nil

function A.volume()
    if volume == nil then
        local saved = tonumber(GetResourceKvpString(VOLUME_KVP))

        volume = saved and math.max(0, math.min(100, math.floor(saved))) / 100 or 1.0
    end

    return volume
end

function A.muted()
    return A.volume() <= 0
end

local function pushLevel()
    local level = IsPauseMenuActive() and 0.0 or A.volume() * sfxVolume()

    level = math.floor(level * 100 + 0.5) / 100

    if level == sentLevel then return end

    sentLevel = level
    send({ t = "volume", v = level })
end

local BANK_KEEP = 4
local BANK_IDLE = 60000
local banks = {}

local function bankName(group) return "audiodirectory/ggcasino_" .. group end
local function setName(group) return "ggcasino_" .. group end

local inBank = nil

local function banked(name)
    if inBank == nil then
        local blob = LoadResourceFile(GetCurrentResourceName(), "data/ggcasino_sounds.dat54.rel") or ""

        local found = 0

        inBank = {}

        for key in pairs(sounds or {}) do
            local base = key:match("/(.+)$")

            if base then
                inBank[key] = blob:find(string.pack("<I4", GetHashKey(base) & 0xFFFFFFFF), 1, true) ~= nil
                found = found + (inBank[key] and 1 or 0)
            end
        end

        if found == 0 then
            for key in pairs(inBank) do inBank[key] = true end
        end
    end

    return inBank[name] == true
end

local BANK_RETRY = 30000

local function sounding(group)
    local prefix = group .. "/"

    for _, v in pairs(voices) do
        if v.native and v.name:sub(1, #prefix) == prefix then return true end
    end

    return false
end

local function releaseBank(group)
    local bank = banks[group]

    if bank and bank.ready then ReleaseNamedScriptAudioBank(bankName(group)) end

    banks[group] = nil
end

local function bankFor(group)
    local bank = banks[group]
    local now = GetGameTimer()

    if bank and bank.failed and now - (bank.failedAt or 0) >= BANK_RETRY then
        banks[group], bank = nil, nil
    end

    if bank then
        bank.usedAt = now

        return bank
    end

    local count, oldest = 0, nil

    for name, other in pairs(banks) do
        count = count + 1

        if name ~= "shared" and not sounding(name) and (not oldest or other.usedAt < banks[oldest].usedAt) then oldest = name end
    end

    if count >= BANK_KEEP and oldest then releaseBank(oldest) end

    bank = { usedAt = now }
    banks[group] = bank

    CreateThread(function()
        local till = GetGameTimer() + 5000

        while GetGameTimer() < till do
            if RequestScriptAudioBank(bankName(group), false) then
                bank.ready = true

                return
            end

            Wait(50)
        end

        bank.failed, bank.failedAt = true, GetGameTimer()
    end)

    return bank
end

CreateThread(function()
    while true do
        Wait(15000)

        local now = GetGameTimer()

        for group, bank in pairs(banks) do
            if group ~= "shared" and bank.ready and now - bank.usedAt > BANK_IDLE and not sounding(group) then releaseBank(group) end
        end
    end
end)

AddEventHandler("onResourceStop", function(name)
    if name ~= GetCurrentResourceName() then return end

    for group in pairs(banks) do releaseBank(group) end
end)

local function stopNative(v)
    if v.native then
        StopSound(v.native)
        ReleaseSoundId(v.native)
        v.native = nil
    end
end

local function startNative(v)
    if v.native or v.engine ~= "native" or not voices[v.id] or v.s.gone then return end

    local group, base = v.name:match("^([^/]+)/(.+)$")
    local at = pointOf(v.s, v.seat)
    local id = GetSoundId()

    if id == -1 then return end

    PlaySoundFromCoord(id, base, at.x, at.y, at.z, setName(group), false, v.range, false)
    v.native, v.startedAt = id, GetGameTimer()
end

local function playPage(v, o, waited)
    local delay = tonumber(o.delay) or 0
    local over = math.max(0.0, (waited or 0) - delay)
    local dur = tonumber(o.dur)

    if dur then dur = dur - over end
    if dur and dur <= 0.05 then return end

    local heard = sceneOf(v)

    send({
        t = "play", id = v.id, k = v.key, n = v.name, at = (tonumber(o.at) or 0) + over,
        delay = math.max(0.0, delay - (waited or 0)), dur = dur, loop = v.loop, fi = o.fi, fo = o.fo, range = v.range,
        lv = o.lv or 1.0, times = o.times, scene = heard,
    })
end

local function playNative(v, o)
    local info = sounds[v.name]
    local at = tonumber(o.at) or 0

    if not info.loop and at > 0.3 then return false end
    if not banked(v.name) then return false end

    local group = v.name:match("^([^/]+)/")
    local bank = bankFor(group)

    if bank.failed then return false end

    local times = o.times

    CreateThread(function()
        local asked = GetGameTimer()
        local readyBy = asked + 3000

        while not bank.ready and not bank.failed and GetGameTimer() < readyBy do Wait(25) end

        if not voices[v.id] or v.engine ~= "native" then return end

        if not bank.ready then
            v.engine = nil
            playPage(v, o, (GetGameTimer() - asked) / 1000)

            return
        end

        local delay = math.floor((tonumber(o.delay) or 0) * 1000) - (GetGameTimer() - asked)

        if delay > 0 then Wait(delay) end

        if times then
            local last = 0

            for _, offset in ipairs(times) do
                local gap = math.floor((offset - last) * 1000)

                if gap > 0 then Wait(gap) end
                if not voices[v.id] or v.engine ~= "native" then return end

                stopNative(v)
                startNative(v)
                last = offset
            end
        else
            startNative(v)
        end
    end)

    return true
end

local levels = nil

local function wake()
    if levels then levels.wake() end
    if awake then return end

    awake = true

    CreateThread(function()
        while next(voices) do
            local now = GetGameTimer()
            local frame = nil
            local list, seen = {}, {}

            for id, v in pairs(voices) do
                if v.s.gone then
                    voices[id] = nil

                    if v.native then stopNative(v) else send({ t = "stop", id = id, fo = 0.3 }) end
                elseif v.till and now >= v.till then
                    stopNative(v)
                    voices[id] = nil
                elseif v.engine == "gta" then
                elseif v.engine == "native" then
                    if v.native and v.loop and HasSoundFinished(v.native) and now - (v.startedAt or now) > 200 then
                        stopNative(v)
                        startNative(v)
                    end
                elseif not seen[v.key] then
                    seen[v.key] = true
                    frame = frame or casino.machineAcoustics.frame()
                    list[#list + 1] = sceneOf(v, frame)
                end
            end

            if #list > 0 then send({ t = "scene", list = list }) end

            Wait(SCENE_EVERY)
        end

        awake = false
    end)
end

local function play(s, seat, name, o)
    local info = sounds and sounds[name]

    if not info or s.gone or A.muted() then return nil end

    o = o or {}
    nextId = nextId + 1

    local now = GetGameTimer()
    local delay = tonumber(o.delay) or 0
    local length = tonumber(o.dur)

    if not length and not info.loop then
        local tail = 0

        if o.times then
            for _, offset in ipairs(o.times) do tail = math.max(tail, offset) end
        end

        length = math.max(0.05, tail + (tonumber(info.d) or 0) - (tonumber(o.at) or 0))
    end

    local v = {
        id = nextId, key = keyOf(s, seat), s = s, seat = seat or 1, name = name, range = o.range or REACH.small,
        loop = info.loop == true, till = length and (now + math.floor((delay + length) * 1000) + 250) or nil,
        o = o, askedAt = now,
    }

    voices[v.id] = v

    if mode() == "native" and A.volume() >= 1 and not s.own and not o.page then v.engine = "native" end

    if not (v.engine and playNative(v, o)) then
        v.engine = nil
        pushLevel()
        playPage(v, o, 0)
    end

    wake()

    return v.id
end

local function stop(id, fade)
    local v = id and voices[id]

    if not v then return end

    voices[id] = nil

    if v.native then
        stopNative(v)
    else
        send({ t = "stop", id = id, fo = fade or 0.12 })
    end
end

function A.oneShot(name, at, o)
    if not library() then return nil end

    o = o or {}

    local key = o.key or (at and ("own:%.1f:%.1f:%.1f"):format(at.x, at.y, at.z)) or "own:front"
    local s = { place = { id = key }, own = true, front = at == nil, point = at and vector3(at.x, at.y, at.z) or nil }

    return play(s, 1, name, o)
end

local primed = false

function A.prime()
    if primed or not library() then return end

    primed = true
    send({ t = "warm", groups = { "shared" } })
end

function A.ui(name, s, seat, o)
    if not A.on() then return false end
    if A.muted() then return true end

    o = o or {}
    o.range = o.range or REACH.ui

    if s and not s.gone then
        play(s, seat, "shared/" .. name, o)
    elseif not s then
        A.oneShot("shared/" .. name, nil, o)
    end

    return true
end

function A.stopMachine(s)
    for id, v in pairs(voices) do
        if v.s == s then stop(id, 0.2) end
    end
end

local function nativeToPage()
    local now = GetGameTimer()

    for id, v in pairs(voices) do
        if v.engine == "native" then
            stopNative(v)
            v.engine = nil

            if v.o and v.o.times then
                voices[id] = nil
            else
                playPage(v, v.o or {}, (now - (v.askedAt or now)) / 1000)
            end
        end
    end
end

function A.setVolume(percent, quiet)
    percent = math.max(0, math.min(100, math.floor(tonumber(percent) or 100)))
    volume = percent / 100
    SetResourceKvp(VOLUME_KVP, tostring(percent))

    if percent == 0 then
        for id in pairs(voices) do stop(id, 0.2) end

        send({ t = "off" })
    end

    pushLevel()

    if percent > 0 and percent < 100 then nativeToPage() end

    if quiet then return end

    gg.display.notify({ msg = percent == 0 and lang:get("machine_volume_off") or lang:get("machine_volume_set", percent), status = "info" })
end

RegisterCommand("casinovolume", function(_, args)
    local want = tonumber(args and args[1])

    if want == nil then want = A.muted() and 100 or 0 end

    A.setVolume(want)
end, false)

RegisterCommand("casinovolume_step", function()
    local now = math.floor(A.volume() * 100 + 0.5)
    local want = VOLUME_STEPS[1]

    for _, step in ipairs(VOLUME_STEPS) do
        if step < now then
            want = step

            break
        end
    end

    A.setVolume(want)
end, false)

RegisterKeyMapping("casinovolume_step", lang:get("machine_volume_key"), "keyboard", "")

TriggerEvent("chat:addSuggestion", "/casinovolume", lang:get("machine_volume_help"), { { name = "0-100", help = lang:get("machine_volume_help") } })

-- The level is pushed every 250 ms while a machine sounds; parked (no thread) otherwise and woken as a voice starts.
levels = casino.places.loop("Machine sound levels", function()
    if not next(voices) then return nil end

    pushLevel()

    return 250
end)

-- Sound banks are warmed every WARM_EVERY while a machine is drawn here; parked (no thread) otherwise.
casino.places.loop("Machine sound warm-up", function()
    if not (casino.machineCabinet and next(casino.machineCabinet.all())) then return nil end

    if A.on() and mode() == "3d" then
        local here = GetEntityCoords(PlayerPedId())
        local wanted, list = { shared = true }, { "shared" }

        for _, s in pairs(casino.machineCabinet and casino.machineCabinet.all() or {}) do
            local p = s.place

            if p and not s.gone then
                local dx, dy, dz = p.x - here.x, p.y - here.y, p.z - here.z

                if dx * dx + dy * dy + dz * dz < WARM_RANGE * WARM_RANGE then
                    local pack = A.packOf(s.game)

                    if not wanted[pack] then
                        wanted[pack] = true
                        list[#list + 1] = pack
                    end
                end
            end
        end

        table.sort(list)

        local key = table.concat(list, ",")

        if key ~= warmed and #list > 1 then
            warmed = key
            send({ t = "warm", groups = list })
        end
    end

    return WARM_EVERY
end, true)

local function mine(run)
    local play = casino.machinePlay

    return play and play.at and play.at() == run.s.place.id and play.seatAt(run.s.place.id) == run.seat
end

local function lateOf(run, ev)
    if not run.fast then return 0 end

    return math.max(0, ((tonumber(run.fastUntil) or 0) - (tonumber(ev.at) or 0)) / 1000)
end

local function pick(run, ev, n)
    local seed = tostring(run.round.id or "") .. ":" .. tostring(ev and ev.at or 0)
    local h = 0

    for i = 1, #seed do h = (h * 31 + seed:byte(i)) % 1000003 end

    return h % n + 1
end

local function stateOf(run)
    run.audio = run.audio or { lands = 0, cascades = 0, rungs = 0 }

    return run.audio
end

local function cue(run, name, o)
    o = o or {}
    o.range = o.range or REACH.reel

    if not mine(run) and o.everyday then o.lv = (o.lv or 1.0) * OTHERS end

    return play(run.s, run.seat, name, o)
end

local function packOf(run)
    return A.packOf(run.s.game)
end

local NO_REELS = { video_poker = true, multi_poker = true, video_keno = true }

local function gta(run, name, o)
    local s = run.s

    o = o or {}

    if s.gone or A.muted() or (run.fast and not o.loop) then return nil end

    local id = GetSoundId()

    if id == -1 then return nil end

    local at = pointOf(s, run.seat)
    local range = math.max(4.0, (o.range or REACH.reel) * A.volume())
    local now = GetGameTimer()

    nextId = nextId + 1

    voices[nextId] = {
        id = nextId, key = keyOf(s, run.seat), s = s, seat = run.seat or 1, name = name, range = range,
        loop = o.loop == true, till = now + math.floor((tonumber(o.dur) or 2.0) * 1000), engine = "gta", native = id,
        startedAt = now, askedAt = now, o = o,
    }

    PlaySoundFromCoord(id, name, at.x, at.y, at.z, casino.machines.soundsOf(s.game, not mine(run)), false, range, false)
    wake()

    return nextId
end

local function moreStops(run)
    for i = run.i, #run.events do
        local t = run.events[i].t

        if t == "stop" then return true end
        if t == "spin" or t == "fs_spin" or t == "respin" or t == "win" or t == "big" or t == "end" then return false end
    end

    return false
end

local function quiet(a, ...)
    for _, field in ipairs({ ... }) do
        if a[field] then
            stop(a[field], 0.12)
            a[field] = nil
        end
    end
end

local function celebrate(run, tier, ms, late)
    local secs = math.max(3.0, math.min(30.0, (tonumber(ms) or 9000) / 1000))

    if late >= secs - 0.4 then return end

    local a = stateOf(run)
    local pack = packOf(run)
    local reach = REACH[tier] or REACH.big
    local fanfare = pack .. "/" .. ((tier == "small" or tier == "nice") and "big" or tier)

    if not sounds[fanfare] then fanfare = pack .. "/big" end

    quiet(a, "spinLoop", "anticip", "fan", "bed", "coins", "bell", "feature")

    local fanLength = lengthOf(fanfare)
    local bedFrom = math.max(0.0, fanLength - 0.4)

    if late < fanLength - 0.3 then a.fan = cue(run, fanfare, { at = late, range = reach }) end

    local bed = tier == "big" and (pack .. "/rollup") or (pack .. "/celebrate")
    local bedLength = secs - math.max(late, bedFrom)

    if bedLength > 0.8 then
        a.bed = cue(run, bed, {
            delay = math.max(0.0, bedFrom - late), at = math.max(0.0, late - bedFrom), dur = bedLength,
            fi = 0.3, fo = 0.7, range = reach, lv = 0.9,
        })
    end

    local heavy = tier == "epic" or tier == "jackpot"

    a.coins = cue(run, heavy and "shared/coins_heavy_loop" or "shared/coins_loop", {
        at = late, dur = secs - late, fi = 0.15, fo = 0.5, range = math.min(reach, REACH.mega), lv = heavy and 0.85 or 0.7,
    })

    local ring = BELL[tier]

    if ring and late < ring - 0.5 then
        a.bell = cue(run, "shared/bell_loop", { at = late, dur = ring - late, fi = 0.05, fo = 0.6, range = reach, lv = tier == "jackpot" and 1.0 or 0.75 })
    end

    cue(run, pack .. "/rollup_end", { delay = secs - late - 0.15, range = reach })
    cue(run, "shared/coins_end", { delay = secs - late, range = REACH.nice, lv = 0.8 })

    if tier == "jackpot" then cue(run, "shared/handpay", { delay = secs - late + 0.8, range = REACH.big }) end
end

local function feature(run, ev)
    local late = lateOf(run, ev)
    local a = stateOf(run)
    local sting = packOf(run) .. "/feature"
    local length = lengthOf(sting)

    a.inFeature = true
    quiet(a, "anticip", "feature")

    if late < length - 0.3 then cue(run, sting, { at = late, range = REACH.feature }) end

    local from = math.max(0.0, length - 0.3)

    a.feature = cue(run, packOf(run) .. "/feature_loop", {
        loop = true, delay = math.max(0.0, from - late), at = math.max(0.0, late - from), fi = 0.5, fo = 0.9,
        range = REACH.feature, lv = 0.8,
    })
end

local function featureEnd(run)
    local a = stateOf(run)

    a.inFeature = false
    quiet(a, "feature")
end

local function featureAgain(run)
    local a = stateOf(run)

    if a.inFeature and not a.feature and not run.fast then
        a.feature = cue(run, packOf(run) .. "/feature_loop", { loop = true, fi = 1.0, fo = 0.9, range = REACH.feature, lv = 0.8 })
    end
end

local function land(run, counter, lv)
    local a = stateOf(run)

    a[counter] = (a[counter] or 0) + 1

    return cue(run, ("%s/land_%d"):format(packOf(run), math.min(3, a[counter])), { range = REACH.small, lv = lv })
end

local function spin(run)
    local a = stateOf(run)

    quiet(a, "spinLoop", "anticip")
    a.lands = 0
    featureAgain(run)
    gta(run, "start_spin")

    if not RUNS[run.s.cabinet] and not NO_REELS[run.s.game] and moreStops(run) then
        a.spinLoop = gta(run, "spinning", { loop = true, dur = 8.0 })
    end
end

local CUE = {}

CUE.spin = spin
CUE.fs_spin = spin
CUE.respin = spin

CUE.stop = function(run, ev)
    local a = stateOf(run)
    local s = run.s

    if not run.fast then
        if ev.card or ev.cards then
            cue(run, "shared/card_" .. pick(run, ev, 3), { everyday = true })
        elseif ev.ball then
            cue(run, "shared/ball_" .. pick(run, ev, 3), { everyday = true })

            if (tonumber(ev.hits) or 0) > 0 then land(run, "lands", 0.8) end
        elseif not (s.cabinet == "f7" and ev.held) then
            gta(run, (s.cabinet == "f7" and tonumber(ev.reel) == 4) and "wheel_stop_on_prize" or "wheel_stop_clunk")
        end
    end

    if a.anticipReel and a.anticipReel == tonumber(ev.reel) then
        quiet(a, "anticip")
        a.anticipReel = nil
    end

    if not moreStops(run) then quiet(a, "spinLoop", "anticip") end
end

CUE.anticip = function(run, ev)
    local a = stateOf(run)

    a.anticipReel = tonumber(ev.reel)

    if run.fast or a.anticip then return end

    a.anticip = cue(run, "shared/anticip", { loop = true, dur = 8.0, fi = 0.25, fo = 0.15, range = REACH.small, lv = 0.9 })
end

CUE.win = function(run, ev)
    local a = stateOf(run)
    local tier = ev.tier
    local late = lateOf(run, ev)
    local pack = packOf(run)

    quiet(a, "spinLoop", "anticip")

    if not tier then return end

    if tier == "small" then
        if late < 0.2 then
            local times = (tonumber(ev.amount) or 0) / math.max(1, tonumber(run.round.bet) or 1)

            cue(run, ("%s/win_%d"):format(pack, times >= 3 and 3 or times >= 2 and 2 or 1), { range = REACH.small })
        end
    elseif tier == "nice" then
        local secs = math.max(1.5, (tonumber(ev.dur) or 3000) / 1000)

        if late < lengthOf(pack .. "/win_nice") - 0.3 then cue(run, pack .. "/win_nice", { at = late, range = REACH.nice }) end

        if late < secs - 0.4 then
            a.coins = cue(run, "shared/coins_loop", { at = late, dur = secs - late, fi = 0.1, fo = 0.35, range = REACH.nice, lv = 0.55 })
            cue(run, "shared/coins_end", { delay = secs - late, range = REACH.small, lv = 0.7 })
        end
    elseif late < 0.2 then
        cue(run, pack .. "/win_3", { range = REACH.nice })
    end
end

CUE.big = function(run, ev)
    celebrate(run, ev.tier or "big", ev.dur, lateOf(run, ev))
end

CUE.pot = function(run, ev)
    celebrate(run, "mega", 9000, lateOf(run, ev))
end

CUE.ball = function(run, ev)
    if not run.fast then cue(run, "shared/plink_" .. pick(run, ev, 3), { everyday = true }) end
end

CUE.land = function(run, ev)
    local tier = ev.tier

    if not RUNS[run.s.cabinet] or not tier then return end

    local late = lateOf(run, ev)
    local pack = packOf(run)

    if tier == "small" then
        if late < 0.2 then cue(run, pack .. "/win_1", { range = REACH.small, lv = 0.8 }) end
    elseif tier == "nice" then
        if late < 0.2 then cue(run, pack .. "/win_2", { range = REACH.small }) end
    elseif tier == "big" then
        if late < 2.0 then cue(run, pack .. "/win_nice", { at = late, range = REACH.nice }) end
    else
        local times = casino.starfall.CELEBRATE

        celebrate(run, tier, times and times[tier] or 9000, late)
    end
end

CUE.hs_start = feature
CUE.fs_start = feature
CUE.drops = feature
CUE.meltdown = function(run, ev)
    if not run.fast then cue(run, "shared/boom", { range = REACH.big }) end

    feature(run, ev)
end
CUE.hs_end = featureEnd
CUE.fs_end = featureEnd

local function sting(name, range)
    return function(run)
        if not run.fast then cue(run, name, { range = range or REACH.small }) end
    end
end

CUE.hs_land = function(run) if not run.fast then land(run, "lands") end end
CUE.hs_grow = sting("shared/grow")
CUE.hs_king = function(run)
    if run.fast then return end

    cue(run, "shared/multiplier", { range = REACH.nice })
    cue(run, packOf(run) .. "/win_nice", { range = REACH.nice, delay = 0.3 })
end
CUE.cascade = function(run)
    if run.fast then return end

    local a = stateOf(run)

    a.cascades = (a.cascades or 0) + 1
    cue(run, "shared/cascade_" .. math.min(3, a.cascades), { range = REACH.small })
end
CUE.fs_more = function(run) if not run.fast then cue(run, packOf(run) .. "/land_3", { range = REACH.feature }) end end
CUE.deposit = sting("shared/collect")
CUE.rattle = sting("shared/lock")
CUE.crack = function(run)
    if run.fast then return end

    cue(run, "shared/vault", { range = REACH.big })
    cue(run, packOf(run) .. "/win_nice", { range = REACH.nice, delay = 0.9 })
end
CUE.vault_run = function(run, ev)
    if not run.fast then cue(run, "shared/vault", { range = REACH.big }) end

    feature(run, ev)
end
CUE.collect = sting("shared/collect")
CUE.plusball = sting("shared/multiplier")
CUE.double = sting("shared/multiplier")
CUE.lock = sting("shared/lock")
CUE.heat = sting("shared/grow")
CUE.deal = sting("shared/respin", REACH.reel)
CUE.draw = sting("shared/respin", REACH.reel)
CUE.comet = function(run)
    if run.fast then return end

    cue(run, "shared/zap", { range = REACH.small })
    cue(run, packOf(run) .. "/land_3", { range = REACH.small, delay = 0.25 })
end
CUE.scatter = function(run) if not run.fast then land(run, "lands") end end
CUE.wild = sting("shared/wild")
CUE.rung = function(run) if not run.fast then land(run, "rungs") end end
CUE.open = sting("shared/reveal")
CUE.charge = sting("shared/grow")
CUE.swallow = sting("shared/boom", REACH.nice)
CUE.trigger = function(run) if not run.fast then cue(run, packOf(run) .. "/feature", { range = REACH.feature }) end end

CUE["end"] = function(run, ev)
    local a = stateOf(run)

    quiet(a, "spinLoop", "anticip")

    if (tonumber(run.round.win) or 0) <= 0 and not run.round.deal and not RUNS[run.s.cabinet] and not run.fast and mine(run) then
        cue(run, "shared/no_win", { range = REACH.ui })
    end
end

function A.event(run, ev)
    if not A.on() then return end

    local handler = CUE[ev.t]

    if handler then handler(run, ev) end
end

function A.finish(run)
    local a = run.audio

    if not a or not A.on() then return end

    quiet(a, "spinLoop", "anticip", "feature")

    if run.skipped then
        local was = a.fan or a.bed or a.coins or a.bell

        quiet(a, "fan", "bed", "coins", "bell")

        if was and not run.s.gone and not run.void then
            cue(run, packOf(run) .. "/rollup_end", { range = REACH.nice })
            cue(run, "shared/coins_end", { range = REACH.small, lv = 0.7 })
        end
    end
end

AddEventHandler("onResourceStop", function(name)
    if name ~= GetCurrentResourceName() then return end

    for id, v in pairs(voices) do
        stopNative(v)
        voices[id] = nil
    end
end)

casino = casino or {}

casino.tableSound = casino.tableSound or {}

local TS = casino.tableSound

TS.SOUNDS = "dlc_vw_table_games_sounds"
TS.FRONTEND = "dlc_vw_table_games_frontend_sounds"
TS.HUD = "HUD_FRONTEND_DEFAULT_SOUNDSET"
TS.BANK = "DLC_VINEWOOD/CASINO_GENERAL"

local MEDIUM_STACK, LARGE_STACK = 5, 10
local HEAVY_WORTH = 1000

local function muted()
    local A = casino.machineAudio

    return A ~= nil and A.muted ~= nil and A.muted()
end

function TS.on()
    return not muted() and not IsPauseMenuActive()
end

function TS.front(name, set)
    if not TS.on() then return end

    PlaySoundFrontend(-1, name, set or TS.FRONTEND, true)
end

function TS.at(name, at, set, range)
    if not at or not TS.on() then return end

    PlaySoundFromCoord(-1, name, at.x, at.y, at.z, set or TS.SOUNDS, false, range or 0, false)
end

function TS.entity(name, entity, set)
    if not entity or not DoesEntityExist(entity) or not TS.on() then return end

    PlaySoundFromEntity(-1, name, entity, set or TS.SOUNDS, false, 0)
end

function TS.error()
    TS.front("ERROR", TS.HUD)
end

function TS.speak(ped, line, params)
    if not ped or not DoesEntityExist(ped) or not TS.on() then return end

    PlayPedAmbientSpeechNative(ped, line, params or "SPEECH_PARAMS_STANDARD")
end

local loops = {}
local watching = false

local function watch()
    if watching then return end

    watching = true

    CreateThread(function()
        while next(loops) do
            if muted() then
                for id, sounding in pairs(loops) do
                    if sounding then
                        StopSound(id)
                        loops[id] = false
                    end
                end
            end

            Wait(250)
        end

        watching = false
    end)
end

function TS.loop(name, entity, set)
    if not entity or not DoesEntityExist(entity) or not TS.on() then return nil end

    local id = GetSoundId()

    if not id or id == -1 then return nil end

    PlaySoundFromEntity(id, name, entity, set or TS.SOUNDS, false, 0)
    loops[id] = true
    watch()

    return id
end

function TS.stop(id)
    if not id or id == -1 then return end

    StopSound(id)
    ReleaseSoundId(id)
    loops[id] = nil
end

local asking = false
local ASK_FRAMES = 600

function TS.bank()
    local A = casino.machineAudio

    if A and A.prime then A.prime() end

    if asking then return end

    asking = true

    CreateThread(function()
        for _ = 1, ASK_FRAMES do
            if RequestScriptAudioBank(TS.BANK, false) then break end

            Wait(0)
        end

        asking = false
    end)
end

local function sizeOf(what)
    if type(what) == "number" then return what, 0, false end
    if type(what) ~= "table" then return 1, 0, false end

    if what.towers then
        local count, worth, ticket = 0, 0, false

        for _, tower in ipairs(what.towers) do
            local c, w, t = sizeOf(tower)

            count, worth, ticket = count + c, worth + w, ticket or t
        end

        return count, worth, ticket
    end

    if what.parts then
        local count, worth = 0, 0

        for _, part in ipairs(what.parts) do
            count = count + (part.count or 0)
            worth = worth + (part.count or 0) * (part.chip and part.chip.value or 0)
        end

        return math.max(what.count or 0, count), worth, what.ticket == true
    end

    return what.count or 1, what.worth or 0, what.ticket == true
end

function TS.size(what)
    local count, worth, ticket = sizeOf(what)

    return { count = count, worth = worth, ticket = ticket or nil }
end

function TS.chips(at, what)
    local count, worth, ticket = sizeOf(what)

    if ticket then return TS.at("DLC_VW_CARD_PLACED_DOWN", at) end

    local size = count >= LARGE_STACK and "LARGE" or count >= MEDIUM_STACK and "MEDIUM" or count >= 2 and "SMALL" or "SINGLE"

    TS.at(("DLC_VW_CHIP_BET_%s_%s"):format(worth >= HEAVY_WORTH and "LRG" or "SML", size), at)
end

function TS.push(at, what)
    local count, _, ticket = sizeOf(what)

    if ticket then return TS.at("DLC_VW_CARD_SLIDE_SHORT", at) end

    TS.at(count >= MEDIUM_STACK and "DLC_VW_CHIP_PUSH_STACK_SHORT" or "DLC_VW_CHIP_PUSH_STACK_SMALL_SHORT", at)
end

function TS.drag(at, what)
    local count = sizeOf(what)

    TS.at(count >= 3 * LARGE_STACK and "DLC_VW_CHIP_DRAG_POT_LRG" or count >= LARGE_STACK and "DLC_VW_CHIP_DRAG_POT_MED" or "DLC_VW_CHIP_DRAG_POT_SML", at)
end

local OWN_RANGE = 12.0

function TS.own(name, at, o)
    local A = casino.machineAudio

    if not A or not A.oneShot or not TS.on() then return nil end

    o = o or {}

    return A.oneShot("shared/" .. name, at, { range = o.range or OWN_RANGE, lv = o.lv, delay = o.delay, key = o.key })
end

local clocks = {}
local CLOCK_AWAY = 1500

function TS.clock(owner, key, endsAt, o)
    if key == nil or not endsAt then
        clocks[owner] = nil

        return
    end

    local now = GetGameTimer()
    local left = math.ceil((endsAt - now) / 1000)
    local clock = clocks[owner]

    if not clock or clock.key ~= key or now - clock.seen > CLOCK_AWAY then
        clocks[owner] = { key = key, left = left, seen = now }

        return
    end

    clock.seen = now

    if left == clock.left then return end

    local was = clock.left

    clock.left = left

    local from = o and o.from or 5

    if left > was or left < 1 or left > from then return end

    TS.own(left == from and o and o.first or "clock_tick")
end

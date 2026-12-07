casino = casino or {}

local SU = casino.suites

SU.holds = {}

local pending = {}
local relayed = {}
local TICK = 2000

local function now() return GetGameTimer() end

local function suiteOf(key)
    local s = SU.data()

    return s, s and s.byKey[tostring(key)] or nil
end

SU.TELL = SU.SPAWN + 15.0

local function nearSuites()
    local s = SU.data()
    local out = {}

    if not s then return out end

    for _, id in ipairs(GetPlayers()) do
        local source = tonumber(id)
        local at = functions.PedCoords(source)

        if at and #(at - s.middle) <= SU.TELL then out[#out + 1] = source end
    end

    return out
end

local function snapshot()
    local out = {}
    local EJ = casino.eject
    local near = nil

    for key, hold in pairs(SU.holds) do
        local guests, seen = {}, {}

        for source in pairs(hold.guests) do
            guests[#guests + 1] = source
            seen[source] = true
        end

        if EJ and EJ.letsIn then
            near = near or nearSuites()

            for _, source in ipairs(near) do
                if not seen[source] and EJ.letsIn(source, key) then guests[#guests + 1] = source end
            end
        end

        out[key] = guests
    end

    return out
end

function SU.send(target)
    local parties = snapshot()

    if target and target ~= -1 then return TriggerClientEvent("gg_casino:suites:holds", target, parties) end

    local s = SU.data()

    if not s then return TriggerClientEvent("gg_casino:suites:holds", -1, parties) end

    for _, id in ipairs(GetPlayers()) do
        local source = tonumber(id)
        local at = functions.PedCoords(source)

        if at and #(at - s.middle) <= SU.TELL then TriggerClientEvent("gg_casino:suites:holds", source, parties) end
    end
end

local function welcome(source, suite)
    functions.Notify(source, "suite_held", "success", suite.number)
end

local function holderOf(key)
    local ok, holder = pcall(function() return exports[SU.BUILDING]:suiteHolder(key) end)
    if not ok or holder == nil then return nil end

    return tonumber(holder) or false
end

RegisterNetEvent("gg_casino:suites:lock", function(key, yes)
    local source = source
    local s, suite = suiteOf(key)

    if not suite or type(yes) ~= "boolean" then return end

    local hold = SU.holds[suite.key]

    if not yes then
        if hold then hold.lockers[source] = nil end

        return
    end

    local at = functions.PedCoords(source)

    if not at or not (SU.atDoor(suite, at) or SU.within(s, suite, at)) then return end

    local holder = holderOf(suite.key)

    if holder ~= nil and holder ~= source then return end

    local EJ = casino.eject

    if EJ and EJ.mayLock and not EJ.mayLock(source, suite.key) then return end

    if hold then
        if hold.guests[source] then hold.lockers[source], hold.since = 0, now() end

        return
    end

    hold = { guests = { [source] = true }, lockers = { [source] = 0 }, since = now(), quiet = 0 }

    for other, saidAt in pairs(pending[suite.key] or {}) do
        if now() - saidAt <= SU.LATE and GetPlayerName(other) then hold.guests[other] = true end
    end

    pending[suite.key] = nil
    SU.holds[suite.key] = hold

    for guest in pairs(hold.guests) do welcome(guest, suite) end

    SU.send(-1)
end)

RegisterNetEvent("gg_casino:suites:inside", function(key)
    local source = source
    local s, suite = suiteOf(key)
    local at = suite and functions.PedCoords(source)

    if not at or not SU.within(s, suite, at) then return end

    local hold = SU.holds[suite.key]

    if not hold then
        pending[suite.key] = pending[suite.key] or {}
        pending[suite.key][source] = now()

        return
    end

    if hold.guests[source] or now() - hold.since > SU.LATE then return end

    hold.guests[source] = true
    welcome(source, suite)
    SU.send(-1)
end)

RegisterNetEvent("gg_casino:suites:letIn", function(key, target)
    local source = source
    local s, suite = suiteOf(key)
    local hold = suite and SU.holds[suite.key]

    target = tonumber(target)

    if not hold or not hold.guests[source] or not target or target == source or not GetPlayerName(target) then return end
    if hold.guests[target] then return end

    local mine, theirs = functions.PedCoords(source), functions.PedCoords(target)

    if not mine or not theirs or not SU.onLevel(s, mine) or #(theirs - suite.centre) > SU.LET_IN + 1.0 then return end

    hold.guests[target] = true

    functions.Notify(target, "suite_let_in_you", "success", functions.PlayerName(source), suite.number)
    functions.Notify(source, "suite_let_in_done", "success", functions.PlayerName(target), suite.number)

    SU.send(-1)
end)

RegisterNetEvent("gg_casino:suites:turned", function(key)
    local source = source
    local _, suite = suiteOf(key)
    local at = suite and functions.PedCoords(source)

    if not at or #(at - suite.centre) > SU.WATCH + 2.0 then return end
    if relayed[source] and now() - relayed[source] < 1500 then return end

    relayed[source] = now()

    for _, id in ipairs(GetPlayers()) do
        local other = tonumber(id)
        local there = other ~= source and functions.PedCoords(other)

        if there and #(there - suite.centre) <= SU.SPAWN then
            TriggerClientEvent("gg_casino:suites:turned", other, suite.key, source)
        end
    end
end)

local WANT_GAP = 1000
local wantAt = {}

RegisterNetEvent("gg_casino:suites:want", function()
    local source = source
    local at = now()

    if wantAt[source] and at - wantAt[source] < WANT_GAP then return end

    wantAt[source] = at

    SU.send(source)
end)

AddEventHandler("playerDropped", function()
    local source = source
    local changed = false

    relayed[source], wantAt[source] = nil, nil

    for _, hold in pairs(SU.holds) do
        if hold.guests[source] then hold.guests[source], hold.lockers[source], changed = nil, nil, true end
    end

    for _, list in pairs(pending) do list[source] = nil end

    if changed then SU.send(-1) end
end)

AddEventHandler("onResourceStop", function(resource)
    if resource ~= SU.BUILDING then return end

    SU.holds, pending = {}, {}
    SU.send(-1)
end)

function SU.step(ms)
    local s = SU.data()
    local changed = false

    for key, hold in pairs(SU.holds) do
        local suite = s and s.byKey[key]
        local kept = false

        for guest in pairs(hold.guests) do
            local at = suite and GetPlayerName(guest) and functions.PedCoords(guest)

            if not GetPlayerName(guest) then
                hold.guests[guest], hold.lockers[guest] = nil, nil
            elseif at then
                if SU.onLevel(s, at) then kept = true end

                local away = hold.lockers[guest]

                if away then
                    away = #(at - suite.centre) > SU.AWAY and away + ms or 0
                    hold.lockers[guest] = away < SU.AWAY_MS and away or nil

                    if hold.lockers[guest] then kept = true end
                end
            end
        end

        hold.quiet = kept and 0 or hold.quiet + ms

        if not suite or hold.quiet >= SU.GRACE or next(hold.guests) == nil then
            SU.holds[key], changed = nil, true
        end
    end

    for key, list in pairs(pending) do
        for source, saidAt in pairs(list) do
            if now() - saidAt > SU.LATE then list[source] = nil end
        end

        if next(list) == nil then pending[key] = nil end
    end

    return changed
end

CreateThread(function()
    while true do
        Wait(TICK)

        if next(SU.holds) ~= nil or next(pending) ~= nil then
            local ok, changed = pcall(SU.step, TICK)

            if not ok then
                gg.print.error(("Suites: %s"):format(tostring(changed)))
            elseif changed then
                SU.send(-1)
            end
        end
    end
end)

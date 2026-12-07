casino = casino or {}

local X = {}

casino.escape = X

X.ASK_MS = 6000
X.CONFIRM = { 191, 201 }

local GONE_MS = 300

local LOSE = {
    spin = "escape_lose_spin", bonus = "escape_lose_bonus", hand = "escape_lose_hand", round = "escape_lose_round",
    race = "escape_lose_race", drop = "escape_lose_drop", play = "escape_lose_play",
}

local ask = nil

local function cue(name)
    local TS = casino.tableSound

    if TS and TS.front then TS.front(name) end
end

local function send(data)
    SendNUIMessage({ action = "escape", data = data or false })
end

local function close()
    if not ask then return end

    ask = nil
    send(false)
end

local function capOf(control, fallback)
    local K = casino.keys

    return K and K.cap and K.cap(control, fallback) or fallback
end

local function open(owner, what, now)
    ask = { owner = owner, what = what, endsAt = now + X.ASK_MS, seen = now }

    send({
        title = lang:get("escape_title"),
        lose = lang:get(LOSE[what] or LOSE.round),
        leave = { key = capOf(X.CONFIRM[1], lang:get("key_enter")), text = lang:get("escape_key_leave") },
        stay = { key = lang:get("key_esc"), text = lang:get("escape_key_stay") },
        ms = X.ASK_MS,
    })

    CreateThread(function()
        local mine = ask

        while ask == mine do
            local t = GetGameTimer()

            if t >= mine.endsAt or t - mine.seen > GONE_MS then
                close()

                break
            end

            Wait(100)
        end
    end)
end

local function confirmed()
    for _, control in ipairs(X.CONFIRM) do
        if IsDisabledControlJustPressed(0, control) or IsControlJustPressed(0, control) then return true end
    end

    return false
end

function X.open()
    return ask ~= nil
end

function X.forfeit()
    TriggerServerEvent("gg_casino:escape:forfeit")
end

function X.step(owner, cancel, inPlay, what)
    local now = GetGameTimer()

    if ask and ask.owner ~= owner then close() end

    if not inPlay then
        close()

        return cancel and "stand" or nil
    end

    if ask then
        ask.seen = now

        if confirmed() then
            close()
            cue("DLC_VW_REMOVE_BET")
            X.forfeit()

            return "forfeit"
        end

        if cancel or now >= ask.endsAt then close() end

        return nil
    end

    if cancel then open(owner, what or "round", now) end

    return nil
end

function X.close()
    close()
end

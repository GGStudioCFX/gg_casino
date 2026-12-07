casino = casino or {}

local B = {}

casino.machinePay = B

B.CONFIRM = { 191, 201 }

local HOLD_MS = 400
local ask = nil
local closedAt = -HOLD_MS

local function send(data)
    SendNUIMessage({ action = "escape", data = data or false })
end

local function capOf(control, fallback)
    local K = casino.keys

    return K and K.cap and K.cap(control, fallback) or fallback
end

local function confirmed()
    for _, control in ipairs(B.CONFIRM) do
        if IsDisabledControlJustPressed(0, control) or IsControlJustPressed(0, control) then return true end
    end

    return false
end

local function declined()
    if IsDisabledControlJustPressed(0, 200) or IsControlJustPressed(0, 200) then return true end

    return (IsDisabledControlJustPressed(0, 177) or IsControlJustPressed(0, 177))
        and not (IsDisabledControlPressed(0, 25) or IsControlPressed(0, 25))
end

local function close()
    if not ask then return end

    ask = nil
    closedAt = GetGameTimer()
    send(false)
end

local function answer(yes)
    local mine = ask

    if not mine then return end

    close()
    TriggerServerEvent("gg_casino:machines:bankAnswer", mine.place, mine.id, yes == true)
end

RegisterNetEvent("gg_casino:machines:bankAsk", function(placeId, id, ms)
    if id == false then
        if ask and ask.place == placeId then close() end

        return
    end

    if type(id) ~= "number" then return end

    ms = math.floor(math.max(2000, math.min(20000, tonumber(ms) or 8000)))

    local mine = { place = placeId, id = id, endsAt = GetGameTimer() + ms }

    ask = mine

    send({
        title = lang:get("machine_bank_ask_title"),
        lose = lang:get("machine_bank_ask_text"),
        leave = { key = capOf(B.CONFIRM[1], lang:get("key_enter")), text = lang:get("machine_bank_ask_yes") },
        stay = { key = lang:get("key_esc"), text = lang:get("machine_bank_ask_no") },
        ms = ms,
        tone = "go",
    })

    CreateThread(function()
        while ask == mine do
            if confirmed() then
                answer(true)
            elseif declined() or GetGameTimer() >= mine.endsAt then
                answer(false)
            end

            Wait(0)
        end
    end)
end)

function B.open()
    return ask ~= nil
end

function B.holds()
    return ask ~= nil or GetGameTimer() - closedAt < HOLD_MS
end

AddEventHandler("onResourceStop", function(resource)
    if resource == GetCurrentResourceName() then close() end
end)

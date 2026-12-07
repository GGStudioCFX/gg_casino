casino = casino or {}

local P = casino.places

local TEXTURE = "gg_cas_dk_caps_d"
local TXDS = { "gg_cas_slots_deck", "gg_cas_slots_video", "gg_cas_vparts" }
local RUNTIME = "gg_casino_caps"
local PAGE = { 1024, 1024 }
local NAMES = { "spin", "max", "betup", "betdown", "help", "cashout", "auto" }
local BAKED = { spin = "SPIN", max = "MAX BET", betup = "BET +", betdown = "BET -", help = "HELP", cashout = "CASH OUT", auto = "AUTO" }

local caps = { dui = nil, ready = false, sent = nil, made = 0, replaced = false }

local function labels()
    local out = {}

    for _, name in ipairs(NAMES) do out[name] = lang:get("machine_cap_" .. name) end

    return out
end

local function signOf(words)
    local parts = {}

    for _, name in ipairs(NAMES) do parts[#parts + 1] = tostring(words[name]) end

    return table.concat(parts, "|")
end

local BAKED_SIGN = signOf(BAKED)

local function send(words)
    caps.sent = signOf(words)
    SendDuiMessage(caps.dui, json.encode({ t = "draw", labels = words }))
end

local function close()
    if caps.replaced then
        for _, txd in ipairs(TXDS) do RemoveReplaceTexture(txd, TEXTURE) end
    end

    for _, txd in ipairs(TXDS) do SetStreamedTextureDictAsNoLongerNeeded(txd) end

    if caps.dui then DestroyDui(caps.dui) end

    caps.dui, caps.ready, caps.sent, caps.replaced = nil, false, nil, false
end

local function open(words)
    if caps.dui then return end

    local dui = CreateDui(("nui://%s/web/stage/caps.html"):format(GetCurrentResourceName()), PAGE[1], PAGE[2])

    caps.dui, caps.ready, caps.sent = dui, false, nil

    for _, txd in ipairs(TXDS) do RequestStreamedTextureDict(txd, false) end

    local waited = 0

    while caps.dui == dui and (not IsDuiAvailable(dui) or not HasStreamedTextureDictLoaded(TXDS[1])) and waited < 5000 do
        Wait(50)
        waited = waited + 50
    end

    if caps.dui ~= dui then return end
    if not caps.runtime then caps.runtime = CreateRuntimeTxd(RUNTIME) end

    caps.made = caps.made + 1

    local name = ("caps_%d"):format(caps.made)

    CreateRuntimeTextureFromDuiHandle(caps.runtime, name, GetDuiHandle(dui))

    SetTimeout(400, function()
        if caps.dui ~= dui then return end

        caps.ready = true
        send(words)

        SetTimeout(600, function()
            if caps.dui ~= dui then return end

            for _, txd in ipairs(TXDS) do AddReplaceTexture(txd, TEXTURE, RUNTIME, name) end

            caps.replaced = true
        end)
    end)
end

-- Looks every 2 s while a casino piece is drawn here or the page is open; parked (no thread) otherwise.
P.loop("Deck caps", function()
    local near = P.anyDrawn()

    if not near and not caps.dui then return nil end

    local words = labels()
    local want = near and signOf(words) ~= BAKED_SIGN

    if want and not caps.dui then
        open(words)
    elseif not want and caps.dui then
        close()
    elseif caps.dui and caps.ready and caps.sent ~= signOf(words) then
        send(words)
    end

    return 2000
end, true)

AddEventHandler("onResourceStop", function(resource)
    if resource == GetCurrentResourceName() and caps.dui then close() end
end)

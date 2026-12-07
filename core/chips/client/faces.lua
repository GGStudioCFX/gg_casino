casino = casino or {}

local P = casino.places
local K = casino.chipKinds

local TXD = "vw_prop_casinochips"
local TXDS = { "vw_prop_casinochips", "vw_prop_casinochips+hi" }
local FACE = "prop_casino_chips_01"
local DECAL = "prop_chips_decal_dprop_chips_decal_a"
local RUNTIME = "gg_casino_chips"
local PAGE = { 512, 1024 }

local faces = { dui = nil, ready = false, sent = nil, made = 0, replaced = false }

local function signOf()
    local f = lang.moneyFormat()

    return ("%s|%s|%s"):format(tostring(K.sign()), f.pre, f.post)
end

function casino.chipFaces()
    local chips = {}

    for _, kind in ipairs(K.list()) do
        chips[#chips + 1] = { slot = kind.slot, color = kind.color, value = kind.dollars }
    end

    return { t = "draw", chips = chips, money = lang.moneyFormat() }
end

local function send()
    faces.sent = signOf()
    SendDuiMessage(faces.dui, json.encode(casino.chipFaces()))
end

local function blank()
    if faces.blank then return faces.blank end

    local texture = CreateRuntimeTexture(faces.runtime, "blank", 4, 4)

    for x = 0, 3 do
        for y = 0, 3 do SetRuntimeTexturePixel(texture, x, y, 0, 0, 0, 0) end
    end

    CommitRuntimeTexture(texture)
    faces.blank = "blank"

    return faces.blank
end

local function close()
    if faces.replaced then
        for _, txd in ipairs(TXDS) do RemoveReplaceTexture(txd, FACE) end

        RemoveReplaceTexture(TXD, DECAL)
    end

    if faces.dui then DestroyDui(faces.dui) end

    faces.dui, faces.ready, faces.sent, faces.replaced = nil, false, nil, false
end

local function open()
    if faces.dui then return end

    local dui = CreateDui(("nui://%s/web/stage/chips.html"):format(GetCurrentResourceName()), PAGE[1], PAGE[2])

    faces.dui, faces.ready, faces.sent = dui, false, nil

    P.load(K.MODELS[1].one)

    local waited = 0

    while faces.dui == dui and not IsDuiAvailable(dui) and waited < 5000 do
        Wait(50)
        waited = waited + 50
    end

    if faces.dui ~= dui then return end
    if not faces.runtime then faces.runtime = CreateRuntimeTxd(RUNTIME) end

    faces.made = faces.made + 1

    local name = ("chips_%d"):format(faces.made)

    CreateRuntimeTextureFromDuiHandle(faces.runtime, name, GetDuiHandle(dui))

    SetTimeout(400, function()
        if faces.dui ~= dui then return end

        faces.ready = true
        send()

        SetTimeout(600, function()
            if faces.dui ~= dui then return end

            for _, txd in ipairs(TXDS) do AddReplaceTexture(txd, FACE, RUNTIME, name) end

            AddReplaceTexture(TXD, DECAL, RUNTIME, blank())
            faces.replaced = true
        end)
    end)
end

-- Looks every 2 s while a casino piece is drawn here or the page is open; parked (no thread) otherwise.
P.loop("Chip faces", function()
    local near = P.anyDrawn()

    if not near and not faces.dui then return nil end

    local want = near and #K.list() > 0

    if want and not faces.dui then
        open()
    elseif not want and faces.dui then
        close()
    elseif faces.dui and faces.ready and faces.sent ~= signOf() then
        send()
    end

    return 2000
end, true)

AddEventHandler("onResourceStop", function(resource)
    if resource == GetCurrentResourceName() then close() end
end)

local function commas(value)
    local text = tostring(math.max(0, math.floor(tonumber(value) or 0)))

    return (text:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end

settings.rowAction("chip_face", function(row, done)
    row = type(row) == "table" and row or {}

    local unit = K.unit()
    local value = math.max(0, math.floor(tonumber(row.value) or 0))
    local units = value // unit
    local note, warn

    if units < 1 then
        note, warn = ("Worth less than the Chip Value ($%s): this chip is left out."):format(commas(unit)), true
    elseif value % unit ~= 0 then
        note, warn = ("Not a whole step of the Chip Value ($%s): it counts as $%s."):format(commas(unit), commas(units * unit)), true
    elseif K.single() ~= nil then
        note = "Not used: Chip Kinds is One Chip"
    else
        note = ("$%s chip, item %s"):format(commas(value), tostring(row.item or ""))
    end

    done(true, { shown = units * unit, note = note, warn = warn })
end)

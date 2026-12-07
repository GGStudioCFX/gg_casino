local RESOURCE = GetCurrentResourceName()
local APP = "gg_casino"
local LABEL = "Casino"
local TIMEOUT_MS = 8000
local ADD_TRIES = 6
local ADD_RETRY_MS = 5000

local PLACES = { off = true, phone = true, tablet = true, both = true }

local function where()
    local phone = cfg.settings.phone or {}

    if PLACES[phone.location] then return phone.location end

    return phone.enabled == false and "off" or "phone"
end

local function bridge(slot)
    local api = gg[slot]

    if type(api) ~= "table" or type(api.app) ~= "table" then return nil end

    return api
end

local function wanted()
    local place  = where()
    local phone  = bridge("phone")
    local tablet = bridge("tablet")

    local onPhone  = place == "phone"  or place == "both"
    local onTablet = place == "tablet" or place == "both"

    local want = {}

    if phone and tablet and tablet.shared ~= nil and tablet.shared == phone.resource then
        local devices = {}

        if onPhone  then devices[#devices + 1] = "phone" end
        if onTablet then devices[#devices + 1] = "tablet" end

        if #devices > 0 then
            want.tablet = { sig = ("%s:%s"):format(tablet.resource, table.concat(devices, "+")), devices = devices }
        end

        return want
    end

    if onPhone and phone and phone.resource then
        want.phone = { sig = phone.resource }
    end

    if onTablet and tablet and tablet.resource then
        want.tablet = { sig = ("%s:tablet"):format(tablet.resource), devices = { "tablet" } }
    end

    return want
end

local function spec(devices)
    return {
        key = APP,
        identifier = APP,
        devices = devices,

        name = LABEL,
        labelLangs = {
            en = LABEL, de = LABEL, es = LABEL, fr = LABEL, nl = LABEL, ru = LABEL, ja = LABEL,
            ["pt-br"] = LABEL, ["pt-BR"] = LABEL, ["pt-PT"] = LABEL, ["zh-cn"] = LABEL, ["zh-CN"] = LABEL,
        },
        description = lang:get("phone_app_description"),
        developer = "GG Studio",

        defaultApp = true,
        size = 2400,
        iconBackground = "#111315",

        ui = "https://cfx-nui-" .. RESOURCE .. "/web/phone/index.html",
        icon = "https://cfx-nui-" .. RESOURCE .. "/web/phone/icon.png",

        fixBlur = true,
    }
end

local slots = {
    phone  = { added = nil, waiting = nil },
    tablet = { added = nil, waiting = nil },
}

local function drop(slot)
    local state = slots[slot]

    if not state.added then return end

    state.added = nil

    local api = bridge(slot)

    if api then api.app.remove(APP) end
end

local function addLater(slot, sig)
    local state = slots[slot]

    if state.waiting == sig then return end

    state.waiting = sig

    CreateThread(function()
        local up = false
        local tries = 0

        while true do
            local want = wanted()[slot]

            if not want or want.sig ~= sig or state.added or state.waiting ~= sig then break end

            local api = bridge(slot)

            if up and api.app.ready() then
                local ok, why = api.app.add(spec(want.devices))

                if ok == true then
                    state.added = sig

                    break
                end

                tries = tries + 1

                if tries >= ADD_TRIES then
                    gg.print.warn(("Casino app: %s did not add it after %d tries (%s)"):format(api.resource or slot, tries, tostring(why)))

                    break
                end

                Wait(ADD_RETRY_MS)
            else
                up = api.app.ready()

                Wait(1000)
            end
        end

        if state.waiting == sig then state.waiting = nil end
    end)
end

local function ensure()
    if not settings.isResolved() then return end

    local want = wanted()

    for slot, state in pairs(slots) do
        if state.added and (not want[slot] or want[slot].sig ~= state.added) then drop(slot) end
    end

    for slot, state in pairs(slots) do
        if want[slot] and not state.added then addLater(slot, want[slot].sig) end
    end
end

CreateThread(function()
    while not settings.isResolved() do Wait(250) end

    ensure()

    AddEventHandler("onClientResourceStart", function(resource)
        for slot, state in pairs(slots) do
            local api = bridge(slot)

            if state.added and api and (resource == api.resource or resource == api.shared) then
                state.added = nil
            end
        end

        ensure()
    end)
end)

settings.onChange(ensure)

AddEventHandler("onClientResourceStop", function(resource)
    if resource ~= RESOURCE then return end

    for slot in pairs(slots) do drop(slot) end
end)

local waitingFor = {}
local nextSeq = 0

RegisterNUICallback("phone_casino_act", function(data, cb)
    nextSeq = nextSeq + 1

    local seq = nextSeq

    waitingFor[seq] = cb

    TriggerServerEvent("gg_casino:phone:act", seq, type(data) == "table" and data.action or nil, type(data) == "table" and data.args or nil)

    SetTimeout(TIMEOUT_MS, function()
        local late = waitingFor[seq]

        if not late then return end

        waitingFor[seq] = nil

        late({ ok = false, why = "phone_err_timeout", text = lang:get("phone_err_timeout") })
    end)
end)

RegisterNetEvent("gg_casino:phone:reply", function(seq, reply)
    local cb = waitingFor[seq]

    if not cb then return end

    waitingFor[seq] = nil

    cb(reply)
end)

RegisterNetEvent("gg_casino:phone:push", function(action, data)
    for slot in pairs(wanted()) do
        bridge(slot).app.send(APP, action, data)
    end
end)

local WORD_SETS = { phone_ = true, wedit_ = true }

RegisterNUICallback("phone_casino_words", function(data, cb)
    local prefix = type(data) == "table" and WORD_SETS[data.prefix] and data.prefix or "phone_"
    local words = {}

    for key, text in pairs(lang.strings) do
        if key:sub(1, #prefix) == prefix then words[key] = text end
    end

    cb(words)
end)

RegisterNUICallback("phone_casino_drain", function(_, cb)
    local phone = bridge("phone")

    cb(phone and phone.app.drain(APP) or {})
end)

RegisterNUICallback("phone_casino_focus", function(data, cb)
    local phone = bridge("phone")

    if type(data) == "table" and data.device == "tablet" or not phone or not phone.app.focus then return cb(false) end

    cb(phone.app.focus(type(data) == "table" and data.focused == true))
end)

RegisterNUICallback("phone_casino_volume", function(data, cb)
    local audio = casino.machineAudio

    if not audio then return cb({ volume = 100 }) end

    local want = type(data) == "table" and tonumber(data.set) or nil

    if want then audio.setVolume(want, true) end

    cb({ volume = math.floor(audio.volume() * 100 + 0.5), sfx = audio.sfx and audio.sfx() or 1 })
end)

local SPOTS_MOST = 200

local function areaOf(x, y, z)
    local street = GetStreetNameFromHashKey((GetStreetNameAtCoord(x, y, z)))
    local zone = GetLabelText(GetNameOfZone(x, y, z))

    return street ~= "" and street or nil, zone ~= "" and zone ~= "NULL" and zone or nil
end

RegisterNUICallback("phone_casino_where", function(data, cb)
    local spots = type(data) == "table" and type(data.spots) == "table" and data.spots or {}
    local from = GetEntityCoords(PlayerPedId())
    local out = {}

    for index, spot in ipairs(spots) do
        if index > SPOTS_MOST then break end

        local x, y, z = tonumber(spot.x), tonumber(spot.y), tonumber(spot.z)

        if x and y and z then
            local street, zone = areaOf(x, y, z)

            out[#out + 1] = { id = spot.id, street = street, zone = zone, dist = math.floor(#(from - vector3(x, y, z)) + 0.5) }
        end
    end

    cb(out)
end)

RegisterNUICallback("phone_casino_waypoint", function(data, cb)
    local x, y = type(data) == "table" and tonumber(data.x), type(data) == "table" and tonumber(data.y)

    if not x or not y or math.abs(x) > 20000 or math.abs(y) > 20000 then return cb({ ok = false }) end

    SetNewWaypoint(x + 0.0, y + 0.0)

    cb({ ok = true })
end)

casino.bizWheelsClient = casino.bizWheelsClient or {}

local BC = casino.bizWheelsClient
local LK = casino.lucky
local TB = casino.tablet
local PN = casino.panel

local TIMEOUT_MS = 8000
local WATCH_MS = 250

local mine = {}
local open = false
local placing = false
local waitingFor = {}
local nextSeq = 0

local function notify(key, status)
    gg.display.notify({ msg = lang:get(key), status = status or "error" })
end

local function refused(why)
    return { ok = false, why = why, text = lang:get(why) }
end

function BC.roleAt(placeId)
    return mine[tonumber(placeId)]
end

RegisterNetEvent("gg_casino:bizwheel:mine", function(list, on, gifts)
    mine = {}

    for _, entry in ipairs(type(list) == "table" and list or {}) do
        if type(entry) == "table" and tonumber(entry.place) and (entry.role == "owner" or entry.role == "helper") then
            mine[tonumber(entry.place)] = entry.role
        end
    end

    local n = 0

    for _ in pairs(mine) do n = n + 1 end

    SendNUIMessage({ action = "bizwheels:mine", data = { count = n, on = on == true, gifts = gifts == true } })
end)

RegisterNetEvent("gg_casino:bizwheel:place", function(crate)
    if placing or open or type(crate) ~= "table" then return end
    if casino.owners and casino.owners.placing and casino.owners.placing() then return end
    if casino.machinePlay and casino.machinePlay.busy and casino.machinePlay.busy() then return end

    placing = true

    local spot = casino.owners.pickSpot({
        model = LK.PREVIEW.model,
        with = LK.PREVIEW.with,
        label = crate.label or lang:get("bizwheel_place_title"),
        placeLabel = lang:get("bizwheel_place_label"),
    })

    placing = false

    if spot then TriggerServerEvent("gg_casino:bizwheel:place", crate.slot, spot) end
end)

local function unable(ped)
    return IsEntityDead(ped) or IsPedDeadOrDying(ped, true) or IsPedRagdoll(ped) or IsPedSwimming(ped)
end

local function close(tell)
    if not open then return end

    open = false

    SetNuiFocus(false, false)
    SendNUIMessage({ action = "bizwheels:close" })

    if TB and TB.putAway then TB.putAway() end

    for seq, cb in pairs(waitingFor) do
        waitingFor[seq] = nil
        cb(refused("tablet_put_away"))
    end

    if tell ~= false then TriggerServerEvent("gg_casino:bizwheel:closed") end
end

BC.close = close

local function watch()
    local ped = PlayerPedId()

    while open do
        Wait(WATCH_MS)

        if not open then return end

        local now = PlayerPedId()

        if now ~= ped or unable(now) then return close() end

        if TB and TB.ANIM and HasAnimDictLoaded(TB.ANIM.dict) and not IsEntityPlayingAnim(now, TB.ANIM.dict, TB.ANIM.clip, 3) then
            TaskPlayAnim(now, TB.ANIM.dict, TB.ANIM.clip, 3.0, -3.0, -1, 49, 0.0, false, false, false)
        end
    end
end

function BC.open(how)
    how = type(how) == "table" and how or {}

    local want = { id = tonumber(how.id), place = tonumber(how.place), setup = how.setup == true or nil }

    if TB and TB.isOut and TB.isOut() then
        SendNUIMessage({ action = "tablet:wheels", data = want })

        return
    end

    if open then
        SendNUIMessage({ action = "bizwheels:show", data = want })

        return
    end

    if unable(PlayerPedId()) or IsPauseMenuActive() then return notify("tablet_cannot_now") end
    if BC.stockClose then BC.stockClose() end

    TriggerServerEvent("gg_casino:tablet:wheels", want)
end

RegisterNetEvent("gg_casino:bizwheel:open", function(how)
    BC.open(how)
end)

RegisterNetEvent("gg_casino:bizwheel:changed", function(wheelId, gone)
    if open or TB and TB.isOut and TB.isOut() then SendNUIMessage({ action = "bizwheels:changed", data = { id = wheelId, gone = gone == true } }) end
    if BC.stocking and BC.stocking() then SendNUIMessage({ action = "bizstock:changed", data = { id = wheelId, gone = gone == true } }) end
end)

RegisterNUICallback("bizwheel_act", function(data, cb)
    nextSeq = nextSeq + 1

    local seq = nextSeq

    waitingFor[seq] = cb

    TriggerServerEvent("gg_casino:bizwheel:act", seq, type(data) == "table" and data.action or nil, type(data) == "table" and data.args or nil)

    SetTimeout(TIMEOUT_MS, function()
        local late = waitingFor[seq]

        if not late then return end

        waitingFor[seq] = nil
        late(refused("phone_err_timeout"))
    end)
end)

RegisterNetEvent("gg_casino:bizwheel:reply", function(seq, reply)
    local cb = waitingFor[seq]

    if not cb then return end

    waitingFor[seq] = nil
    cb(reply)
end)

RegisterNUICallback("bizwheel_close", function(_, cb)
    cb({ ok = true })
    close()
end)

RegisterNUICallback("bizwheel_pin", function(data, cb)
    cb({ ok = true })

    local x, y = type(data) == "table" and tonumber(data.x), type(data) == "table" and tonumber(data.y)

    if x and y then
        SetNewWaypoint(x + 0.0, y + 0.0)
        notify("bizwheel_waypoint", "success")
    end
end)

RegisterNUICallback("bizwheel_words", function(_, cb)
    local words = {}

    for key, text in pairs(lang.strings or {}) do
        if key:sub(1, 9) == "bizwheel_" or key:sub(1, 9) == "bizstock_" or key:sub(1, 15) == "lucky_template_" or key:sub(1, 11) == "lucky_auto_" or key:sub(1, 17) == "owners_ui_colour_" then words[key] = text end
    end

    cb(words)
end)

RegisterNUICallback("bizwheel_home", function(_, cb)
    cb({ ok = true })
    close()

    SetTimeout(150, function() TriggerServerEvent("gg_casino:bizwheel:home") end)
end)

RegisterNUICallback("bizwheel_face", function(data, cb)
    data = type(data) == "table" and data or {}

    local row = type(data.row) == "table" and data.row or {}
    local found = nil

    for _, template in ipairs(LK.TEMPLATES or {}) do
        if template.id == data.template or template.id == data.preset then found = template end
    end

    if found then
        local look = LK.templateRow(found)
        local keys = data.preset and LK.FACE_KEYS or LK.LOOK_KEYS

        for _, key in ipairs(keys) do
            if look[key] ~= nil then row[key] = look[key] end
        end

        if data.preset and found.prizes and type(look.slots) == "table" then row.slots = look.slots end
    end

    if type(data.hub) == "table" then
        if type(data.hub.logo) == "string" then row.hub_logo = data.hub.logo end
        if type(data.hub.text) == "string" then row.hub_text = data.hub.text end
    end

    if type(data.over) == "table" then
        for _, key in ipairs(LK.LOOK_KEYS) do
            if data.over[key] ~= nil then row[key] = data.over[key] end
        end
    end

    local ok, face = pcall(casino.luckyWheel.faceData, row)

    if not ok or type(face) ~= "table" then return cb({}) end

    face.paint = {
        fill_mode = row.fill_mode, fill_all = row.fill_all, fill_a = row.fill_a, fill_b = row.fill_b,
        back = row.back, back_panels = row.back_panels, band = row.band,
    }

    cb(face)
end)

AddEventHandler("onResourceStop", function(resource)
    if resource ~= GetCurrentResourceName() or not open then return end

    open = false

    SetNuiFocus(false, false)

    if TB and TB.putAway then TB.putAway() end
end)

local HAND = { dict = "mp_common", clip = "givetake1_a" }

local stocking = nil

function BC.stocking()
    return stocking ~= nil
end

local function stockClose(tell)
    if not stocking then return end

    stocking = nil

    SetNuiFocus(false, false)
    SendNUIMessage({ action = "bizstock:close" })

    if tell ~= false then TriggerServerEvent("gg_casino:bizwheel:closed") end
end

BC.stockClose = stockClose

RegisterNUICallback("bizstock_close", function(data, cb)
    cb({ ok = true })

    local why = type(data) == "table" and type(data.why) == "string" and data.why ~= "" and data.why or nil

    stockClose()

    if why then gg.display.notify({ msg = why, status = "error" }) end
end)

RegisterNUICallback("bizstock_handed", function(_, cb)
    cb({ ok = true })

    CreateThread(function()
        local ped = PlayerPedId()

        RequestAnimDict(HAND.dict)

        local waited = 0

        while not HasAnimDictLoaded(HAND.dict) and waited < 1000 do
            Wait(10)
            waited = waited + 10
        end

        if not HasAnimDictLoaded(HAND.dict) then return end

        TaskPlayAnim(ped, HAND.dict, HAND.clip, 4.0, -4.0, 1400, 48, 0.0, false, false, false)
        RemoveAnimDict(HAND.dict)
    end)
end)

AddEventHandler("onResourceStop", function(resource)
    if resource ~= GetCurrentResourceName() or not stocking then return end

    stocking = nil

    SetNuiFocus(false, false)
end)

local function confirmed(header, content, extra)
    local opts = { header = header, content = content }

    for key, value in pairs(extra or {}) do opts[key] = value end

    local ok, yes = pcall(PN.confirm, opts)

    return ok and yes == true
end

RegisterNetEvent("gg_casino:bizwheel:invite", function(token, from, wheel)
    local function plain(text) return (tostring(text or ""):gsub("[%c<>%[%]%*_`#|~\\]", ""):sub(1, 64)) end

    local yes = confirmed(lang:get("bizwheel_helper_invite_title"), lang:get("bizwheel_helper_invite_ask", plain(from), plain(wheel)), {
        tag = ("bizwheel_invite_%s"):format(tostring(token)), confirm = lang:get("owners_invite_accept"), cancel = lang:get("owners_invite_decline"),
    })

    TriggerServerEvent("gg_casino:bizwheel:invited", token, yes)
end)

local function take(placeId, how)
    CreateThread(function()
        if not confirmed(lang:get("bizwheel_" .. how .. "_title"), lang:get("bizwheel_" .. how .. "_ask"), { danger = how ~= "pickup" }) then return end

        TriggerServerEvent("gg_casino:bizwheel:take", placeId, how)
    end)
end

local CF_MENU = "gg_casino_bizwheel_cf"

local function ask(action, args)
    local p = promise.new()

    nextSeq = nextSeq + 1

    local seq = nextSeq

    waitingFor[seq] = function(reply) p:resolve(reply) end

    TriggerServerEvent("gg_casino:bizwheel:act", seq, action, args)

    SetTimeout(TIMEOUT_MS, function()
        local late = waitingFor[seq]

        if not late then return end

        waitingFor[seq] = nil
        late(refused("phone_err_timeout"))
    end)

    return Citizen.Await(p)
end

local function refusedSaid(reply)
    if type(reply) == "table" and reply.ok == false and type(reply.text) == "string" and reply.text ~= "" then
        gg.display.notify({ msg = reply.text, status = "error" })
    end
end

local function areaHere()
    local at = GetEntityCoords(PlayerPedId())
    local streetHash = GetStreetNameAtCoord(at.x, at.y, at.z)
    local street = streetHash and GetStreetNameFromHashKey(streetHash) or ""
    local zone = GetLabelText(GetNameOfZone(at.x, at.y, at.z))

    if zone == "NULL" then zone = "" end
    if street ~= "" and zone ~= "" then return ("%s, %s"):format(street, zone) end

    return street ~= "" and street or zone
end

local function cfStep(fn)
    CreateThread(function()
        local ok, err = pcall(fn)

        if not ok then gg.print.error(("Confiscating: %s"):format(tostring(err))) end
    end)
end

local cfOpen

local function cfSend(state, all)
    local items = {}
    local total, lines = 0, {}

    for _, entry in ipairs(state.items) do
        local n = all and entry.count or state.picked[entry.item] or 0

        if n > 0 then
            items[entry.item] = n
            total = total + n
            lines[#lines + 1] = ("%dx %s"):format(n, entry.label)
        end
    end

    if total == 0 then return end
    if not confirmed(lang:get("bizwheel_cf_title"), lang:get("bizwheel_cf_ask", table.concat(lines, ", "), state.name), { danger = true }) then return end

    local reply = ask("confiscate", { place = state.place, all = all or nil, items = not all and items or nil, area = areaHere() })

    if type(reply) == "table" and reply.ok then return PN.close() end

    refusedSaid(reply)
end

local function cfPick(state, entry)
    if state.picked[entry.item] then
        state.picked[entry.item] = nil
    elseif entry.count <= 1 then
        state.picked[entry.item] = 1
    else
        local value = tonumber(PN.input({
            title = entry.label, type = "number", label = lang:get("bizwheel_cf_count"),
            description = lang:get("bizwheel_cf_count_desc"), default = entry.count,
            min = 1, max = entry.count, quick = true,
        }))

        if not value or value < 1 or value > entry.count or value ~= math.floor(value) then return end

        state.picked[entry.item] = math.floor(value)
    end

    cfOpen(state)
end

cfOpen = function(state)
    local options = {}
    local picked, total = 0, 0

    for _, entry in ipairs(state.items) do
        total = total + entry.count
        picked = picked + (state.picked[entry.item] or 0)
    end

    options[#options + 1] = {
        title = lang:get("bizwheel_cf_all"), description = lang:get("bizwheel_cf_all_desc", total), icon = "fa-solid fa-boxes-stacked",
        danger = true,
        onSelect = function() cfSend(state, true) end,
    }

    for _, entry in ipairs(state.items) do
        local n = state.picked[entry.item] or 0

        options[#options + 1] = {
            title = entry.label,
            description = n > 0 and lang:get("bizwheel_cf_row_picked", n, entry.count) or lang:get("bizwheel_cf_row", entry.count),
            checked = n > 0,
            onSelect = function() cfPick(state, entry) end,
        }
    end

    options[#options + 1] = {
        title = lang:get("bizwheel_cf_take", picked), description = lang:get("bizwheel_cf_take_desc"), icon = "fa-solid fa-handcuffs",
        disabled = picked == 0, danger = picked > 0,
        onSelect = function() cfSend(state, false) end,
    }

    PN.open({ id = CF_MENU, title = state.name ~= "" and state.name or lang:get("bizwheel_target_confiscate"), kick = lang:get("bizwheel_target_confiscate"), icon = "fa-solid fa-box-archive" }, options)
end

local function confiscate(placeId)
    cfStep(function()
        local reply = ask("cf_stock", { place = placeId })

        if type(reply) ~= "table" or not reply.ok then return refusedSaid(reply) end

        local items = type(reply.items) == "table" and reply.items or {}

        if #items == 0 then return notify("bizwheel_cf_empty", "info") end

        cfOpen({ place = placeId, name = tostring(reply.name or ""), items = items, picked = {} })
    end)
end

function BC.options(place)
    if type(place) ~= "table" or not place.biz then return {} end

    local id = place.id

    return {
        {
            name     = "gg_casino_bizwheel_manage",
            label    = lang:get("bizwheel_target_manage"),
            icon     = "fa-solid fa-sliders",
            distance = 3.0,
            canInteract = function() return mine[id] ~= nil end,
            onSelect = function() BC.open({ place = id }) end,
        },
        {
            name     = "gg_casino_bizwheel_pickup",
            label    = lang:get("bizwheel_target_pickup"),
            icon     = "fa-solid fa-hand",
            distance = 3.0,
            canInteract = function() return mine[id] == "owner" end,
            onSelect = function() take(id, "pickup") end,
        },
        {
            name     = "gg_casino_bizwheel_seize",
            label    = lang:get("bizwheel_target_seize"),
            icon     = "fa-solid fa-handcuffs",
            distance = 3.0,
            canInteract = function() return mine[id] == nil and casino.owners and casino.owners.seizer and casino.owners.seizer() == true end,
            onSelect = function() take(id, "seize") end,
        },
        {
            name     = "gg_casino_bizwheel_confiscate",
            label    = lang:get("bizwheel_target_confiscate"),
            icon     = "fa-solid fa-box-archive",
            distance = 3.0,
            canInteract = function() return mine[id] == nil and casino.owners and casino.owners.seizer and casino.owners.seizer() == true end,
            onSelect = function() confiscate(id) end,
        },
        {
            name     = "gg_casino_bizwheel_remove",
            label    = lang:get("bizwheel_target_remove"),
            icon     = "fa-solid fa-trash",
            distance = 3.0,
            canInteract = function() return mine[id] ~= "owner" and casino.me and casino.me.staff == true end,
            onSelect = function() take(id, "remove") end,
        },
    }
end

local reading = false

RegisterNetEvent("gg_casino:receipt:show", function(note)
    if type(note) ~= "table" or open or stocking then return end

    local words = {}

    for key, text in pairs(lang.strings or {}) do
        if key:sub(1, 11) == "receipt_ui_" then words[key] = text end
    end

    reading = true

    SendNUIMessage({ action = "receipt:show", data = { note = note, words = words } })
    SetNuiFocus(true, true)
end)

RegisterNUICallback("receipt_close", function(_, cb)
    cb({ ok = true })

    if not reading then return end

    reading = false
    SetNuiFocus(false, false)
end)

casino = casino or {}

local CG = casino.cage
local P = casino.places

local CASHIER = {
    model = "u_f_m_casinocash_01",
    voice = "U_F_M_CASINOCASH_01",
    idle  = { dict = "anim@amb@casino@shop@ped_female@01a@base", clip = "base" },
    idles = { dict = "anim@amb@casino@shop@ped_female@01a@idles", clips = { "idle_a", "idle_b", "idle_c" } },
    sit   = { dict = "amb@prop_human_seat_chair@female@proper@base", clip = "base", lift = 0.08 },
    sits  = { dict = "amb@prop_human_seat_chair@female@proper@idle_a", clips = { "idle_a", "idle_b", "idle_c" } },
}

local TILL = "vw_prop_casino_till"
local TRAY = "vw_prop_casino_chip_tray_01"
local MACHINE = "bkr_prop_money_counter"

CG.CASHIER = CASHIER

local function loadDict(dict)
    RequestAnimDict(dict)

    local waited = 0

    while not HasAnimDictLoaded(dict) and waited < 5000 do
        Wait(20)
        waited = waited + 20
    end

    return HasAnimDictLoaded(dict)
end

CG.loadDict = loadDict

local seated = {}

function CG.seated(ped)
    return seated[ped] == true
end

function CG.idle(ped)
    if not ped or not DoesEntityExist(ped) then return end

    if seated[ped] then
        if not IsEntityPlayingAnim(ped, CASHIER.sit.dict, CASHIER.sit.clip, 3) then
            TaskPlayAnim(ped, CASHIER.sit.dict, CASHIER.sit.clip, 2.0, -2.0, -1, 1, 0.0, false, false, false)
        end

        return
    end

    TaskPlayAnim(ped, CASHIER.idle.dict, CASHIER.idle.clip, 2.0, -2.0, -1, 1, 0.0, false, false, false)
end

local function standsAlone(place)
    return place.kind == "cage" and place.counter ~= true
end

local function spawnCashier(place, state)
    local L = CG.LAYOUT.cage
    local at = standsAlone(place) and P.toWorld(place, 0.0, 0.0, 0.0) or P.toWorld(place, L.cashier.x, L.cashier.y, 0.0)
    local seat = place.counter == true and tonumber(place.seat) or nil
    local ped = casino.staff.spawn(place, { female = true, at = at, heading = (place.h or 0.0) + L.cashier.heading, stock = CASHIER.model })

    if not ped then return end
    if state.gone then return DeletePed(ped) end

    SetAmbientVoiceName(ped, CASHIER.voice)
    FreezeEntityPosition(ped, true)

    state.ped = ped

    if seat and loadDict(CASHIER.sit.dict) then
        seated[ped] = true
        SetEntityCollision(ped, false, false)
        SetEntityCoordsNoOffset(ped, at.x, at.y, at.z + seat + CASHIER.sit.lift, false, false, false)
        SetEntityHeading(ped, (place.h or 0.0) + L.cashier.heading)
        CG.idle(ped)
    elseif loadDict(CASHIER.idle.dict) then
        CG.idle(ped)
    end

    local shifts = seated[ped] and CASHIER.sits or CASHIER.idles

    loadDict(shifts.dict)

    CreateThread(function()
        while not state.gone and DoesEntityExist(ped) do
            Wait(math.random(9000, 16000))

            local clip = shifts.clips[math.random(#shifts.clips)]

            if not state.gone and not state.serving and DoesEntityExist(ped) and GetAnimDuration(shifts.dict, clip) > 0.0 then
                TaskPlayAnim(ped, shifts.dict, clip, 2.0, -2.0, -1, 0, 0.0, false, false, false)
                Wait(4000)

                if not state.serving then CG.idle(ped) end
            end
        end
    end)
end

local function atCounter(place)
    return place.kind == "cage" and place.counter == true
end

local TARGET = {
    cage     = { name = "gg_casino_cage_use", label = "cage_target", icon = "fa-solid fa-money-bill-wave" },
    kiosk    = { name = "gg_casino_kiosk_use", label = "kiosk_target", icon = "fa-solid fa-ticket" },
    counting = { name = "gg_casino_counting_use", label = "counting_target", icon = "fa-solid fa-sack-dollar" },
}

local function addTarget(state)
    local place = state.place
    local target = TARGET[place.kind] or TARGET.cage
    local options = {
        {
            name     = target.name,
            label    = lang:get(target.label),
            icon     = target.icon,
            distance = 2.5,
            canInteract = function() return casino.cageWindow.free() end,
            onSelect = function() casino.cageWindow.open(place.id) end,
        },
    }

    if standsAlone(place) then
        local B = casino.builder
        local size = B.zoneOf("cage", place.zone)
        local mx, my, mz = B.zoneMiddle("cage", size)

        state.zone = gg.target.addBoxZone({
            name = ("gg_casino_cage_%d"):format(place.id),
            coords = P.toWorld(place, mx, my, mz),
            size = vector3(size.w, size.d, size.h),
            rotation = place.h or 0.0,
            radius = math.max(size.w, size.d) * 0.5,
            options = options,
        })
        state.size = ("%.1f %.1f %.1f"):format(size.w, size.d, size.h)

        return
    end

    if not state.body then
        local L = CG.layoutOf(place)

        state.zone = gg.target.addSphereZone({
            name = ("gg_casino_cage_%d"):format(place.id),
            coords = P.toWorld(place, 0.0, L.mine, L.top + 0.15),
            radius = 0.7,
            options = options,
        })

        return
    end

    gg.target.addEntity(state.body, { distance = 2.5, options = options })
end

local handler = {}

function handler.spawn(place)
    local L = CG.layoutOf(place)
    local body = nil

    if not atCounter(place) and not standsAlone(place) then
        local model = place.model

        if not model or (CG.RETIRED and CG.RETIRED[model]) then model = P.KINDS[place.kind].model end

        body = P.object(model, P.toWorld(place, 0.0, 0.0, L.lift or 0.0), place.h)
    end

    local state = { place = place, body = body, props = {} }

    if place.kind == "cage" then
        if not standsAlone(place) and not (atCounter(place) and place.dressed == true) then
            local till = P.object(TILL, P.toWorld(place, L.till.x, L.till.y, L.top + 0.0015), (place.h or 0.0) + 180.0)
            local tray = P.object(TRAY, P.toWorld(place, L.tray.x, L.tray.y, L.top + 0.035), (place.h or 0.0) + 180.0)

            if till then state.props[#state.props + 1] = till end
            if tray then state.props[#state.props + 1] = tray end
        end

        spawnCashier(place, state)
    end

    if place.kind == "counting" then
        local m = L.machine
        local machine = P.object(MACHINE, P.toWorld(place, m.x, m.y, L.top), (place.h or 0.0) + m.heading)

        if machine then state.props[#state.props + 1] = machine end

        for _, bill in ipairs(L.bills) do
            local prop = P.object(bill.model, P.toWorld(place, bill.x, bill.y, L.top + (bill.z or 0.0)), (place.h or 0.0) + bill.heading)

            if prop then state.props[#state.props + 1] = prop end
        end
    end

    addTarget(state)

    return state
end

function handler.changed(place, state)
    state.place = place

    if standsAlone(place) and state.size then
        local size = casino.builder.zoneOf("cage", place.zone)

        if ("%.1f %.1f %.1f"):format(size.w, size.d, size.h) ~= state.size then
            if state.zone then gg.target.removeZone(state.zone) end

            state.zone = nil
            addTarget(state)
        end
    end
end

function handler.despawn(place, state)
    state.gone = true

    casino.cageWindow.gone(place.id)

    if state.body and DoesEntityExist(state.body) then gg.target.removeEntity(state.body) end
    if state.zone then gg.target.removeZone(state.zone) end

    for _, prop in ipairs(state.props) do P.delete(prop) end

    if state.ped then seated[state.ped] = nil end
    if state.ped and DoesEntityExist(state.ped) then DeletePed(state.ped) end

    state.props, state.ped, state.zone = {}, nil, nil

    if state.body then P.delete(state.body) end
end

P.handlers.cage = handler
P.handlers.kiosk = handler
P.handlers.counting = handler

casino = casino or {}

casino.counter = casino.counter or {}

local BR = casino.bar
local P = casino.places
local CT = casino.counter

local SPEECH = "SPEECH_PARAMS_FORCE_NORMAL_CLEAR"

local STAFF = {
    {
        model = "s_f_y_clubbar_01", female = true, nod = "female_acknowledge_p02",
        idle  = { dict = "anim@amb@casino@shop@ped_female@01a@base", clip = "base" },
        idles = { dict = "anim@amb@casino@shop@ped_female@01a@idles", clips = { "idle_a", "idle_b", "idle_c" } },
    },
    {
        model = "s_m_y_barman_01", nod = "acknowledge_p02",
        idle  = { dict = "anim@amb@casino@shop@ped_male@01a@base", clip = "base" },
        idles = { dict = "anim@amb@casino@shop@ped_male@01a@idles", clips = { "idle_a", "idle_b", "idle_c", "idle_d" } },
    },
}

local NOD_DICT = "anim_casino_b@amb@casino@games@shared@dealer@"

local DRINK_DICT = "mp_player_intdrink"
local HAND = 60309
local SIPS = 2

local EAT_DICT = "mp_player_inteat@burger"
local EAT_ENTER = "mp_player_int_eat_burger_enter"
local EAT_CLIP = "mp_player_int_eat_burger"
local EAT_EXIT = "mp_player_int_eat_exit_burger"
local BITES = 2

local function chain(ped, dict, clip, loopMs, blendIn)
    local length = GetAnimDuration(dict, clip)

    if length <= 0.0 then return false end

    TaskPlayAnim(ped, dict, clip, blendIn or 8.0, -8.0, -1, loopMs and 49 or 50, 0.0, false, false, false)

    local stop = GetGameTimer() + (loopMs or math.floor(length * 1000.0)) + 100

    Wait(0)

    while GetGameTimer() < stop do
        if not loopMs and IsEntityPlayingAnim(ped, dict, clip, 3) and GetEntityAnimCurrentTime(ped, dict, clip) >= 0.99 then break end

        Wait(0)
    end

    return true
end

local function loadDict(dict)
    RequestAnimDict(dict)

    local stop = GetGameTimer() + 5000

    while not HasAnimDictLoaded(dict) and GetGameTimer() < stop do Wait(20) end

    return HasAnimDictLoaded(dict)
end

local function staffOf(place)
    return STAFF[(math.floor(tonumber(place.id) or 0) % #STAFF) + 1]
end

local function behind(place)
    local back = BR.BEHIND[place.model] or BR.BEHIND[BR.TROLLEY]
    local at = P.toWorld(place, 0.0, back, 0.0)

    if place.model ~= BR.TILL then return at end

    for _, extra in ipairs({ 0.0, 0.35 }) do
        local spot = P.toWorld(place, 0.0, back + extra, 0.0)
        local found, ground = GetGroundZFor_3dCoord(spot.x, spot.y, place.z + 0.3, false)

        if found and ground < place.z - 0.4 then
            if ground > place.z - 1.6 then return vector3(spot.x, spot.y, ground) end

            break
        end
    end

    return vector3(at.x, at.y, place.z - BR.COUNTER)
end

local function idle(ped, staff)
    if ped and DoesEntityExist(ped) then TaskPlayAnim(ped, staff.idle.dict, staff.idle.clip, 2.0, -2.0, -1, 1, 0.0, false, false, false) end
end

local spots = {}

local function spotOf(place)
    return ("%.1f:%.1f:%.1f:%d"):format(place.x, place.y, place.z, math.floor(tonumber(place.bucket) or 0))
end

local function standing(state)
    local here = state and state.spot and spots[state.spot]

    return here and here.by or state
end

local spawnBartender

local function release(place, state)
    local here = state.spot and spots[state.spot]

    if not here then return end

    here.all[place.id] = nil

    if here.by == state then
        here.by = nil

        for _, other in pairs(here.all) do
            if not other.gone then
                CreateThread(function() spawnBartender(other.place, other) end)
                break
            end
        end
    end

    if not next(here.all) then spots[state.spot] = nil end
end

function spawnBartender(place, state)
    local key = spotOf(place)
    local here = spots[key] or { all = {} }

    spots[key] = here
    here.all[place.id] = state
    state.spot = key

    if here.by and here.by ~= state and not here.by.gone then return end

    here.by = state

    local staff = staffOf(place)
    local at = behind(place)
    local ped = casino.staff.spawn(place, {
        female = staff.female, at = at, heading = (place.h or 0.0) + 180.0, stock = staff.model,
    })

    if not ped then return end
    if state.gone then return DeletePed(ped) end

    FreezeEntityPosition(ped, true)

    state.ped, state.staff = ped, staff

    if loadDict(staff.idle.dict) then idle(ped, staff) end

    loadDict(staff.idles.dict)

    CreateThread(function()
        while not state.gone and DoesEntityExist(ped) do
            Wait(math.random(9000, 16000))

            local clip = staff.idles.clips[math.random(#staff.idles.clips)]

            if not state.gone and not state.serving and DoesEntityExist(ped) and GetAnimDuration(staff.idles.dict, clip) > 0.0 then
                TaskPlayAnim(ped, staff.idles.dict, clip, 2.0, -2.0, -1, 0, 0.0, false, false, false)
                Wait(4000)

                if not state.serving then idle(ped, staff) end
            end
        end
    end)
end

local function serve(place)
    local state = standing(P.drawn(place.id))
    local ped = state and state.ped

    if not ped or not DoesEntityExist(ped) then return end

    casino.tableSound.speak(ped, "GENERIC_THANKS", SPEECH)

    if not loadDict(NOD_DICT) then return end

    state.serving = true
    TaskPlayAnim(ped, NOD_DICT, state.staff.nod, 3.0, -3.0, -1, 0, 0.0, false, false, false)

    SetTimeout(math.max(600, math.floor(GetAnimDuration(NOD_DICT, state.staff.nod) * 1000.0) - 200), function()
        state.serving = false
        idle(ped, state.staff)
    end)
end

local drinking = false

local function eat(ped, hash)
    local prop = nil

    if hash and loadDict(EAT_DICT) then
        local at = GetEntityCoords(ped)

        prop = CreateObject(hash, at.x, at.y, at.z + 0.2, false, false, false)
        SetModelAsNoLongerNeeded(hash)
        SetEntityCollision(prop, false, false)
        AttachEntityToEntity(prop, ped, GetPedBoneIndex(ped, HAND), 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, true, true, false, false, 2, true)

        chain(ped, EAT_DICT, EAT_ENTER, nil, 4.0)
        chain(ped, EAT_DICT, EAT_CLIP, BITES * math.floor(GetAnimDuration(EAT_DICT, EAT_CLIP) * 1000.0))

        local last = chain(ped, EAT_DICT, EAT_EXIT) and EAT_EXIT or EAT_CLIP

        StopAnimTask(ped, EAT_DICT, last, 2.0)
    end

    return prop
end

local function drink(item)
    if drinking then return end

    drinking = true

    CreateThread(function()
        local ped = PlayerPedId()
        local hash = P.load(item.model)
        local bottle = item.use == "bottle" or (item.use == nil and item.bottle == true)
        local prop = nil

        if item.use == "eat" then
            prop = eat(ped, hash)
        elseif hash and loadDict(DRINK_DICT) then
            local at = GetEntityCoords(ped)

            prop = CreateObject(hash, at.x, at.y, at.z + 0.2, false, false, false)
            SetModelAsNoLongerNeeded(hash)
            SetEntityCollision(prop, false, false)
            local low, high = GetModelDimensions(hash)
            local centre = -((low.z + high.z) * 0.5)

            AttachEntityToEntity(prop, ped, GetPedBoneIndex(ped, HAND), 0.0, 0.0, centre, 0.0, 0.0, 0.0, true, true, false, false, 2, true)

            local suffix = bottle and "_bottle" or ""
            local function name(clip)
                return GetAnimDuration(DRINK_DICT, clip .. suffix) > 0.0 and clip .. suffix or clip
            end

            chain(ped, DRINK_DICT, name("intro"), nil, 4.0)
            chain(ped, DRINK_DICT, name("loop"), SIPS * math.floor(GetAnimDuration(DRINK_DICT, name("loop")) * 1000.0))
            chain(ped, DRINK_DICT, name("outro"))
            StopAnimTask(ped, DRINK_DICT, name("outro"), 2.0)
        end

        if prop and DoesEntityExist(prop) then
            DetachEntity(prop, true, false)
            DeleteObject(prop)
        end

        drinking = false
    end)
end

local function money(value)
    return lang.money(value)
end

local function keyOf(place)
    return ("bar:%d"):format(math.floor(tonumber(place.id) or 0))
end

local ICON = {
    beer = "beer", whisky = "martini",
}

local function viewOf(place, answer)
    local cash, bank = math.floor(tonumber(answer.cash) or 0), math.floor(tonumber(answer.bank) or 0)
    local rows, food = {}, {}

    for _, item in ipairs(answer.drinks or {}) do
        local price = math.floor(tonumber(item.price) or 0)
        local can = cash >= price or bank >= price
        local name = lang:get(("bar_item_%s"):format(item.id))
        local cost = price > 0 and money(price) or lang:get("bar_free")
        local eats = item.kind == "food" or item.use == "eat"
        local icon = ICON[item.id] or (eats and "utensils" or item.use == "bottle" and "beer" or "wine")
        local list = eats and food or rows

        list[#list + 1] = {
            id = tostring(item.id), icon = icon, title = name, price = cost,
            sub = not can and lang:get("bar_short", lang.money(price)) or nil,
            disabled = drinking or not can,
            go = { icon = icon, label = lang:get("counter_order", name), total = cost },
        }
    end

    local title = lang:get("bar_menu_title")

    if type(answer.casino) == "string" and answer.casino ~= "" then title = lang:get("bar_menu_title_at", answer.casino) end

    local tabs = {}

    if #rows > 0 then tabs[#tabs + 1] = { id = "drinks", label = lang:get("bar_tab_drinks"), rows = rows } end
    if #food > 0 then tabs[#tabs + 1] = { id = "food", label = lang:get("bar_tab_food"), rows = food } end

    return {
        key = keyOf(place), icon = "martini", title = title,
        money = {
            { id = "cash", icon = "cash", label = lang:get("counter_cash"), value = money(cash) },
            { id = "bank", icon = "bank", label = lang:get("owners_ui_bank"), value = money(bank) },
        },
        tabs = tabs,
    }
end

local function menuOf(place)
    local ok, answer = pcall(gg.rpc.call, "bar:menu", place.id)

    return ok and type(answer) == "table" and answer or nil
end

local function refresh(place, key, held)
    if not CT.is(key) then return end

    local answer = menuOf(place)

    if not answer or not CT.is(key) then return end

    if not answer.ok then
        CT.close(key)

        return gg.display.notify({ msg = answer.why or "", status = "error" })
    end

    held.answer = answer
    CT.view(viewOf(place, answer))
end

local function itemOf(answer, id)
    for _, item in ipairs(answer and answer.drinks or {}) do
        if tostring(item.id) == id then return item end
    end

    return nil
end

local function buy(place, key, id, held)
    local item = itemOf(held.answer, id)

    if not item then return CT.result(key, false, lang:get("bar_not_sold")) end
    if drinking then return CT.result(key, false, lang:get("bar_wait")) end

    local done, reply = pcall(gg.rpc.call, "bar:buy", place.id, item.id)

    if not done or type(reply) ~= "table" then reply = { ok = false, why = lang:get("cage_failed") } end

    CT.result(key, reply.ok == true, reply.ok and reply.text or reply.why or "")

    if reply.ok then
        serve(place)
        drink(reply.drink or item)
    end

    refresh(place, key, held)

    while drinking and CT.is(key) do Wait(250) end

    refresh(place, key, held)
end

local function order(place)
    if CT.is() then return end

    CreateThread(function()
        local answer = menuOf(place)

        if not answer then return end
        if not answer.ok then return gg.display.notify({ msg = answer.why or "", status = "error" }) end
        if #(answer.drinks or {}) == 0 then return gg.display.notify({ msg = lang:get("bar_menu_empty"), status = "error" }) end
        if CT.is() then return end

        local key = keyOf(place)
        local held = { answer = answer }
        local working = false

        local opened = CT.open(viewOf(place, answer), {
            act = function(data)
                if working then return CT.result(key, false, lang:get("bar_wait")) end

                working = true

                CreateThread(function()
                    local ok, err = pcall(buy, place, key, tostring(data.row or ""), held)

                    if not ok then gg.print.error(("Bar: %s"):format(tostring(err))) end

                    working = false
                end)
            end,
        })

        if not opened then return end

        while CT.is(key) do
            Wait(250)

            local state = P.drawn(place.id)
            local at = state and not state.gone and state.place

            if not at or #(GetEntityCoords(PlayerPedId()) - vector3(at.x, at.y, at.z)) > BR.REACH + 1.5 then
                CT.close(key)
            end
        end
    end)
end

local handler = {}

function handler.spawn(place)
    local heading = (place.h or 0.0) + (place.model == BR.TILL and 180.0 or 0.0)
    local body = P.object(place.model or BR.TROLLEY, vector3(place.x, place.y, place.z), heading)
    local state = { place = place, body = body }

    if not body then return state end

    gg.target.addEntity(body, {
        distance = 2.5,
        options = {
            {
                name     = "gg_casino_bar_order",
                label    = lang:get("bar_target"),
                icon     = "fa-solid fa-martini-glass",
                canInteract = function() return not drinking and not CT.is() end,
                onSelect = function() order(state.place) end,
            },
        },
    })

    spawnBartender(place, state)

    return state
end

function handler.changed(place, state)
    state.place = place
end

function handler.despawn(place, state)
    state.gone = true

    if state.ped and DoesEntityExist(state.ped) then DeletePed(state.ped) end
    if state.body and DoesEntityExist(state.body) then pcall(gg.target.removeEntity, state.body) end
    if state.body then P.delete(state.body) end

    state.ped, state.body = nil, nil

    release(place, state)

    CT.close(keyOf(place))
end

P.handlers.bar = handler

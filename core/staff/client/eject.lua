casino = casino or {}

casino.staff = casino.staff or {}

local EJ = casino.eject
local BD = casino.bounds
local BN = casino.bouncer
local ST = casino.staff

local zones = {}
local watch = EJ.watch()
local busy = false
local made = {}
local hidden = {}
local cam = nil
local ragdoll = nil
local god = nil

local KEEP = { 199, 200, 245, 249 }

local function noControl()
    DisableAllControlActions(0)

    for _, control in ipairs(KEEP) do EnableControlAction(0, control, true) end
end

local function hold(ms, done)
    local stop = GetGameTimer() + ms

    while GetGameTimer() < stop and not (done and done()) do
        noControl()
        Wait(0)
    end
end

local function loadDict(dict)
    RequestAnimDict(dict)

    local stop = GetGameTimer() + 3000

    while not HasAnimDictLoaded(dict) and GetGameTimer() < stop do
        noControl()
        Wait(0)
    end

    return HasAnimDictLoaded(dict)
end

local function fadeOut()
    if IsScreenFadedOut() then return end

    DoScreenFadeOut(EJ.FADE_MS)
    hold(EJ.FADE_MS + 600, IsScreenFadedOut)
end

local function fadeIn()
    if IsScreenFadedIn() then return end

    DoScreenFadeIn(EJ.FADE_MS)
end

local function free(ped)
    if not DoesEntityExist(ped) or IsEntityDead(ped) or IsPedDeadOrDying(ped, true) then return false end
    if IsPedInAnyVehicle(ped, true) or IsPedRagdoll(ped) or IsPedFalling(ped) or IsPedSwimming(ped) then return false end
    if IsPedCuffed(ped) or IsPlayerSwitchInProgress() or IsScreenFadedOut() or IsScreenFadingOut() then return false end

    local D = casino.down

    if D and ((D.now and D.now()) or (D.atAny and D.atAny()) or (D.busy and D.busy())) then return false end

    return true
end

local function floorAt(at)
    RequestCollisionAtCoord(at.x, at.y, at.z)

    for _ = 1, 10 do
        local found, z = GetGroundZFor_3dCoord(at.x, at.y, at.z + 1.5, false)

        if found and math.abs(z - at.z) <= 2.5 then return z end

        Wait(0)
    end

    return at.z
end

local function put(ped, land, floor)
    SetEntityCoords(ped, land.x, land.y, floor + 1.0, false, false, false, false)
    SetEntityHeading(ped, land.h)
    SetGameplayCamRelativeHeading(0.0)
    SetGameplayCamRelativePitch(0.0, 1.0)
end

local function cleanup()
    for _, ped in ipairs(made) do
        if DoesEntityExist(ped) then DeletePed(ped) end
    end

    for _, ped in ipairs(hidden) do
        if DoesEntityExist(ped) then SetEntityVisible(ped, true, false) end
    end

    made, hidden = {}, {}

    if cam then
        RenderScriptCams(false, false, 0, true, false)
        DestroyCam(cam, false)
        cam = nil
    end
end

local function restore()
    local ped = PlayerPedId()

    if ragdoll ~= nil then SetPedCanRagdoll(ped, ragdoll) end
    if god == false then SetEntityInvincible(ped, false) end

    ragdoll, god = nil, nil
end

local function pathOf(S)
    local path = {}

    for i = 0, EJ.SAMPLES do
        local phase = i / EJ.SAMPLES
        local at = GetAnimInitialOffsetPosition(S.dict, S.victim, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, phase, 2)

        path[#path + 1] = { phase = phase, x = at.x, y = at.y, z = at.z }
    end

    return path
end

local function clearTo(from, to)
    local ray = StartExpensiveSynchronousShapeTestLosProbe(from.x, from.y, from.z, to.x, to.y, to.z, 1 + 16, 0, 7)
    local _, hit, at = GetShapeTestResult(ray)

    if hit ~= 1 and hit ~= true then return to end

    local dx, dy, dz = at.x - from.x, at.y - from.y, at.z - from.z
    local d = math.sqrt(dx * dx + dy * dy + dz * dz)
    local keep = math.max(0.4, d - 0.3) / math.max(d, 0.001)

    return vector3(from.x + dx * keep, from.y + dy * keep, from.z + dz * keep)
end

local function camera(how, sceneId, scene, land, floor, S)
    if how == "scene" then
        cam = CreateCam("DEFAULT_ANIMATED_CAMERA", true)
        PlaySynchronizedCamAnim(cam, sceneId, S.cam, S.dict)
        SetCamActive(cam, true)
        RenderScriptCams(true, false, 0, true, false)

        return
    end

    if how ~= "porch" then return end

    local r = math.rad(land.h)
    local fx, fy = -math.sin(r), math.cos(r)
    local look = vector3(land.x - fx * EJ.RUN * 0.5, land.y - fy * EJ.RUN * 0.5, floor + 0.9)
    local want = vector3(land.x + fx * EJ.CAM_BACK + fy * EJ.CAM_SIDE, land.y + fy * EJ.CAM_BACK - fx * EJ.CAM_SIDE, floor + EJ.CAM_UP)
    local at = clearTo(look, want)

    cam = CreateCamWithParams("DEFAULT_SCRIPTED_CAMERA", at.x, at.y, at.z, 0.0, 0.0, 0.0, 50.0, false, 2)
    PointCamAtCoord(cam, look.x, look.y, look.z)
    SetCamActive(cam, true)
    RenderScriptCams(true, false, 0, true, false)
end

local function lookOf(zone, land, floor, n)
    return { id = 920000 + n, x = land.x, y = land.y, z = floor, h = land.h, casino = zone.casino }
end

local function throw(ped, zone, land, floor, opts)
    local S = EJ.SCENE

    if not loadDict(S.dict) or GetAnimDuration(S.dict, S.victim) <= 0.0 then return false end

    local length = GetAnimDuration(S.dict, S.victim)
    local scene = EJ.solve(pathOf(S), { x = land.x, y = land.y, z = floor, h = land.h }, opts.to, opts.from, opts.run)
    local men = {}

    for n, clip in ipairs(S.bouncers) do
        local start = GetAnimInitialOffsetPosition(S.dict, clip, scene.x, scene.y, scene.z, 0.0, 0.0, scene.h, scene.from, 2)
        local man = ST.spawn(lookOf(zone, land, floor, n), {
            role = "security", female = false, at = vector3(start.x, start.y, start.z), heading = land.h, seed = n, stock = BN.STOCK,
        })

        if man then
            made[#made + 1] = man
            men[#men + 1] = { ped = man, clip = clip }
            SetAmbientVoiceName(man, BN.VOICE.male)
        end
    end

    if #men == 0 then return false end

    local id = CreateSynchronizedScene(scene.x, scene.y, scene.z, 0.0, 0.0, scene.h, 2)

    SetSynchronizedSceneLooped(id, false)
    SetSynchronizedSceneHoldLastFrame(id, true)
    TaskSynchronizedScene(ped, id, S.dict, S.victim, 1000.0, -4.0, 13, 16, 1000.0, 0)

    for _, man in ipairs(men) do
        TaskSynchronizedScene(man.ped, id, S.dict, man.clip, 1000.0, -4.0, 13, 16, 1000.0, 0)
    end

    SetSynchronizedScenePhase(id, scene.from)
    Wait(0)
    SetSynchronizedScenePhase(id, scene.from)

    camera(opts.cam or EJ.CAM, id, scene, land, floor, S)

    local TS = casino.tableSound

    if TS then TS.speak(men[1].ped, "GENERIC_NO", "SPEECH_PARAMS_FORCE_NORMAL") end

    hold(80)
    fadeIn()

    local ms = math.min(EJ.MAX_MS, math.floor((scene.to - scene.from) * length * 1000) + 1500)

    hold(ms, function()
        return not IsSynchronizedSceneRunning(id) or GetSynchronizedScenePhase(id) >= scene.to
    end)

    fadeOut()

    return true
end

local function shove(ped, land, floor)
    local C = EJ.SHOVED

    if not loadDict(C.dict) or GetAnimDuration(C.dict, C.clip) <= 0.0 then return false end

    local r = math.rad(land.h)
    local fx, fy = -math.sin(r), math.cos(r)

    SetEntityCoords(ped, land.x - fx * C.back, land.y - fy * C.back, floor + 1.0, false, false, false, false)
    SetEntityHeading(ped, (land.h + 180.0) % 360.0)
    SetGameplayCamRelativeHeading(0.0)
    hold(100)
    TaskPlayAnim(ped, C.dict, C.clip, 1000.0, -4.0, -1, 0, 0.0, false, false, false)
    fadeIn()
    hold(math.floor(GetAnimDuration(C.dict, C.clip) * 1000), function()
        return not IsEntityPlayingAnim(ped, C.dict, C.clip, 3)
    end)
    ClearPedTasks(ped)
    SetEntityHeading(ped, land.h)

    return true
end

EJ.CARD_MS = 4500

local function cardOf(zone, opts)
    if type(opts.card) == "table" then return opts.card end

    if zone.kind == "suite" then
        return { icon = "lock", kicker = lang:get("thrown_suite_kicker"), title = zone.name or "", line = lang:get("thrown_suite_line") }
    end

    return { icon = "bar", kicker = lang:get("thrown_casino_kicker"), title = zone.name or "", line = lang:get("thrown_casino_line") }
end

local function screen(data)
    pcall(SendNUIMessage, { action = "thrown", data = data })
end

local function play(zone, opts)
    local ped = PlayerPedId()
    local p = GetEntityCoords(ped)
    local land = opts.land or EJ.landing(zone, p, watch.last[zone.key])

    if not land then return false end

    fadeOut()

    if not opts.quiet then screen({ bars = true }) end

    ragdoll, god = CanPedRagdoll(ped), GetPlayerInvincible(PlayerId())
    SetPedCanRagdoll(ped, false)
    if not god then SetEntityInvincible(ped, true) end
    SetCurrentPedWeapon(ped, joaat("WEAPON_UNARMED"), true)
    ClearPedTasksImmediately(ped)

    for _, other in ipairs(opts.hide or {}) do
        if DoesEntityExist(other) then
            SetEntityVisible(other, false, false)
            hidden[#hidden + 1] = other
        end
    end

    local floor = floorAt(land)
    local how = opts.how or EJ.HOW
    local done = false

    if how == "throw" then
        put(ped, land, floor)

        local ok, played = pcall(throw, ped, zone, land, floor, opts)

        if not ok then gg.print.error(("Throw-out scene: %s"):format(tostring(played))) end

        done = ok and played == true

        ClearPedTasksImmediately(ped)
        cleanup()

        if done then
            put(ped, land, floor)
            hold(150)
            fadeIn()
        end
    end

    if not done and how ~= "cut" then
        if not IsScreenFadedOut() then fadeOut() end

        local ok, played = pcall(shove, ped, land, floor)

        if not ok then gg.print.error(("Throw-out shove: %s"):format(tostring(played))) end

        done = ok and played
    end

    if not done then
        if not IsScreenFadedOut() then fadeOut() end

        ClearPedTasksImmediately(ped)
        put(ped, land, floor)
        hold(150)
    end

    return true
end

function EJ.play(zone, opts)
    if busy or type(zone) ~= "table" then return false end

    opts = type(opts) == "table" and opts or {}
    busy = true
    EJ.thrown(watch, zone, GetGameTimer())

    local ok, ran = pcall(play, zone, opts)

    if not ok then gg.print.error(("Throw-out: %s"):format(tostring(ran))) end

    pcall(cleanup)
    pcall(restore)

    if not IsScreenFadedIn() and not IsScreenFadingIn() then DoScreenFadeIn(EJ.FADE_MS) end

    if not opts.quiet then
        local made, card = false, nil

        if ok and ran then made, card = pcall(cardOf, zone, opts) end

        screen({ bars = false, card = made and card or nil, ms = EJ.CARD_MS })
    end

    watch.at = GetGameTimer()
    busy = false

    return ok and ran == true
end

function EJ.busy()
    return busy
end

local AWAY_RANGE = 60.0
local AWAY_MS = 1500

RegisterNetEvent("gg_casino:eject:zones", function(list)
    local out = {}

    for _, zone in ipairs(type(list) == "table" and list or {}) do
        zone = BD.finish(zone)

        if zone and type(zone.key) == "string" then out[#out + 1] = zone end
    end

    zones = out
end)

RegisterNetEvent("gg_casino:door:forget", function()
    TriggerServerEvent("gg_casino:eject:want")
end)

CreateThread(function()
    Wait(2000)
    TriggerServerEvent("gg_casino:eject:want")

    while true do
        local wait = 1000

        if #zones > 0 and not busy then
            local ped = PlayerPedId()
            local p = GetEntityCoords(ped)
            local zone = EJ.step(watch, zones, p, GetGameTimer(), free(ped))

            if zone then EJ.play(zone) end

            -- Every WATCH_MS within AWAY_RANGE of a casino this player is barred from, every AWAY_MS further off.
            wait = AWAY_MS

            for _, z in ipairs(zones) do
                if BD.near(z, p, AWAY_RANGE) then
                    wait = EJ.WATCH_MS

                    break
                end
            end
        end

        Wait(wait)
    end
end)

local SPAWN = 60.0
local RECEPTIONIST = "s_f_y_casino_01"
casino.counter = casino.counter or {}

local CT = casino.counter
local KEY = "casino_suite_desk"

local staff = {}
local people = {}
local fronts = {}
local madeAt = {}

local function spotsOf(s)
    local function at(c) return type(c) == "table" and ("%.2f,%.2f,%.2f,%.1f"):format(c.x or 0, c.y or 0, c.z or 0, c.h or 0) or "-" end

    local which = {}
    local f = type(s.front) == "table" and s.front or nil

    for _, each in ipairs(type(s.suites) == "table" and s.suites or {}) do which[#which + 1] = tostring(each.id) end

    return ("%s|%s|%s|%s|%s|%s"):format(tostring(s.id), tostring(s.casino or ""), at(s.guard), at(s.desk), table.concat(which, ","),
        f and ("%s,%.1f,%.1f,%.1f,%.1f"):format(at(f), f.heading or 0, f.w or 0, f.d or 0, f.h or 0) or "-")
end

local function clearPeople(id)
    local p = people[id]

    if fronts[id] then
        pcall(gg.target.removeZone, fronts[id])
        fronts[id] = nil
    end

    if not p then return end

    for _, ped in pairs(p) do
        if DoesEntityExist(ped) then
            pcall(gg.target.removeEntity, ped)
            DeletePed(ped)
        end
    end

    people[id] = nil
    madeAt[id] = nil
end

local function clearAll()
    for id in pairs(people) do clearPeople(id) end
end

local openDesk

local function stand(ped, guard)
    if guard and HasAnimDictLoaded(BN.CLIPS.dict) then
        TaskPlayAnim(ped, BN.CLIPS.dict, BN.CLIPS.stand, 2.0, -2.0, -1, 1, 0.0, false, false, false)
    end
end

local function spawnPeople(s, p)
    local place = { id = 930000 + (s.index or 0), x = 0.0, y = 0.0, z = 0.0, h = 0.0, casino = s.casino }

    if s.guard then
        place.x, place.y, place.z, place.h = s.guard.x, s.guard.y, s.guard.z, s.guard.h
        RequestAnimDict(BN.CLIPS.dict)

        local ped = ST.spawn(place, { role = "security", female = false, at = vector3(s.guard.x, s.guard.y, s.guard.z), heading = s.guard.h, seed = 1, stock = BN.STOCK })

        if ped then
            p.guard = ped
            SetAmbientVoiceName(ped, BN.VOICE.male)
            FreezeEntityPosition(ped, true)
            stand(ped, true)
        end
    end

    if s.desk then
        place.x, place.y, place.z, place.h = s.desk.x, s.desk.y, s.desk.z, s.desk.h

        local ped = ST.spawn(place, { role = "floor", female = true, at = vector3(s.desk.x, s.desk.y, s.desk.z), heading = s.desk.h, seed = 2, stock = RECEPTIONIST })

        if ped then
            p.desk = ped
            FreezeEntityPosition(ped, true)
            stand(ped, false)

            local free = function()
                return not (CT.is and CT.is()) and not (casino.panel and casino.panel.active and casino.panel.active())
            end
            local kept = (type(s.suites) == "table" and #s.suites > 0) and s.suites or { { id = s.id, name = s.name } }
            local options = { {
                name = "gg_casino_suite_desk",
                label = #kept == 1 and lang:get("suite_desk_target_of", tostring(kept[1].name or "")) or lang:get("suite_desk_target"),
                icon = "fa-solid fa-clipboard-list",
                canInteract = free,
                onSelect = function() openDesk(s) end,
            } }

            gg.target.addEntity(ped, { distance = 2.5, options = options })

            local f = s.front

            if type(f) == "table" and tonumber(f.x) and tonumber(f.w) and tonumber(f.d) and tonumber(f.h) then
                local ok, zone = pcall(gg.target.addBoxZone, {
                    name = ("gg_casino_suite_desk_%s"):format(tostring(s.id)),
                    coords = vector3(f.x, f.y, f.z),
                    size = vector3(f.w, f.d, f.h),
                    rotation = f.heading or 0.0,
                    distance = 2.5,
                    options = options,
                })

                if ok and zone ~= nil then fronts[s.id] = zone end
            end
        end
    end

    return p
end

RegisterNetEvent("gg_casino:eject:staff", function(list)
    staff = type(list) == "table" and list or {}

    local now = {}

    for _, s in ipairs(staff) do now[s.id] = spotsOf(s) end

    for id in pairs(people) do
        if now[id] ~= madeAt[id] then clearPeople(id) end
    end
end)

CreateThread(function()
    while true do
        local me = GetEntityCoords(PlayerPedId())

        for _, s in ipairs(staff) do
            local spot = s.desk or s.guard
            local near = spot and #(me - vector3(spot.x, spot.y, spot.z)) <= SPAWN

            if near and not people[s.id] then
                local p = {}
                local ok, err = pcall(spawnPeople, s, p)

                if not ok then gg.print.error(("Suite %s people: %s"):format(tostring(s.id), tostring(err))) end

                people[s.id] = p
                madeAt[s.id] = spotsOf(s)
            elseif not near and people[s.id] then
                clearPeople(s.id)
            end
        end

        Wait(1500)
    end
end)

local PAGE = "gg_casino_suite_"
local LEAVE = 8.0

local function panel() return casino.panel end

local function commas(value)
    local text = tostring(math.floor(tonumber(value) or 0))

    while true do
        local out, n = text:gsub("^(-?%d+)(%d%d%d)", "%1,%2")

        text = out

        if n == 0 then return text end
    end
end

local function money(value)
    return "$" .. commas(value)
end

local function ask(name, ...)
    local ok, reply = pcall(gg.rpc.call, name, ...)

    if not ok or type(reply) ~= "table" then return { ok = false, why = lang:get("ban_failed") } end

    return reply
end

local function tell(reply)
    if reply.ok then
        if reply.text and reply.text ~= "" then gg.display.notify({ msg = reply.text, status = "success" }) end

        return
    end

    gg.display.notify({ msg = (reply.why and reply.why ~= "") and reply.why or lang:get("ban_failed"), status = "error" })
end

local suitePage, addPage, openReception

local function again(desk, id)
    local answer = ask("suites:desk", id)

    if not answer.ok then
        tell(answer)

        return panel().close()
    end

    suitePage(desk, answer)
end

local function done(desk, id, reply)
    tell(reply)

    if reply.ok then return suitePage(desk, reply) end

    again(desk, id)
end

local function pay(amount, what, bank)
    return panel().confirm({
        header = lang:get("phone_confirm_buy_title"), amount = amount, content = what, confirm = lang:get("suite_desk_pay_yes"),
        payWord = lang:get("phone_confirm_pay_from"), shortWord = lang:get("phone_confirm_short"),
        pay = { { id = "bank", label = lang:get("phone_confirm_pay_bank"), have = bank, icon = "bank" } }, choose = "bank",
    }) == "bank"
end

local function standing(answer)
    if answer.listed then return lang:get("suite_desk_you_listed"), lang:get("suite_desk_guest_sub"), "check" end
    if answer.busy then return lang:get("suite_desk_in_use_short"), lang:get("suite_desk_in_use"), "lock" end
    if not answer.holder and type(answer.offer) == "table" and (answer.offer.rent or answer.offer.buy) then
        return lang:get("suite_desk_free"), lang:get("suite_desk_for_rent"), "calendar"
    end
    if answer.open then return lang:get("suite_desk_open_short"), lang:get("suite_desk_is_open"), "unlock" end

    return lang:get("suite_desk_guests_only"), lang:get("suite_desk_ask"), "lock"
end

local function heldBy(answer)
    if answer.busy then return lang:get("suite_desk_in_use_short") end

    return answer.holder or lang:get("suite_desk_nobody_holds")
end

local function confirmAdd(desk, answer, who, byId, holder)
    local name = who.name or "?"

    if not panel().confirm({
        header = lang:get(holder and "suite_desk_add_holder_q" or "suite_desk_add_q", name, answer.name or ""),
        content = lang:get(holder and "suite_desk_add_holder_what" or "suite_desk_add_what"),
        confirm = lang:get("suite_desk_add_yes"),
    }) then return end

    done(desk, answer.id, ask("suites:add", answer.id, who.src, holder, byId == true))
end

local function addAs(desk, answer, who, byId)
    if answer.power ~= "staff" then return confirmAdd(desk, answer, who, byId, false) end

    panel().open({ id = PAGE .. "as", kick = answer.name, title = who.name or "?", icon = "user", back = function() addPage(desk, answer) end }, {
        {
            title = lang:get("suite_desk_guest"), description = lang:get("suite_desk_guest_sub"), icon = "user", arrow = true,
            onSelect = function() confirmAdd(desk, answer, who, byId, false) end,
        },
        {
            title = lang:get("suite_desk_holder"), description = lang:get("suite_desk_holder_sub"), icon = "shield", arrow = true,
            onSelect = function() confirmAdd(desk, answer, who, byId, true) end,
        },
    })
end

local function byId(desk, answer)
    local n = panel().input({
        title = lang:get("suite_desk_add_id"), kick = answer.name, label = lang:get("suite_desk_id_label"),
        description = lang:get("suite_desk_add_id_sub"), type = "number", min = 1, max = 65535, required = true,
    })

    if not n then return end

    local who = ask("suites:who", answer.id, n)

    if not who.ok then return tell(who) end

    if who.listed then
        return gg.display.notify({ msg = lang:get("suite_desk_already", who.name or "?", answer.name or ""), status = "info" })
    end

    addAs(desk, answer, who, true)
end

local function removeOne(desk, answer, guest)
    local name = guest.name ~= "" and guest.name or "?"

    if not panel().confirm({
        header = lang:get("suite_desk_remove_q", name, answer.name or ""), content = lang:get("suite_desk_remove_what"),
        confirm = lang:get("suite_desk_remove_yes"), danger = true,
    }) then return end

    done(desk, answer.id, ask("suites:remove", answer.id, guest.n))
end

addPage = function(desk, answer)
    local rows = {
        {
            title = lang:get("suite_desk_add_id"), description = lang:get("suite_desk_add_id_sub"), icon = "pencil", arrow = true,
            onSelect = function() byId(desk, answer) end,
        },
    }

    for _, who in ipairs(answer.near or {}) do
        rows[#rows + 1] = {
            title = who.name or "?", description = lang:get("suite_desk_near_sub"), value = lang:get("suite_desk_id_value", who.src),
            icon = "user", arrow = true, onSelect = function() addAs(desk, answer, who, false) end,
        }
    end

    if #rows == 1 then rows[2] = { title = lang:get("suite_desk_nobody_near"), icon = "users", readOnly = true } end

    panel().open({
        id = PAGE .. "add", kick = answer.name, title = lang:get("suite_desk_add_row"), icon = "plus",
        back = function() again(desk, answer.id) end, foot = lang:get("suite_desk_add_foot"),
    }, rows)
end

suitePage = function(desk, answer)
    local name = answer.name or ""
    local offer = type(answer.offer) == "table" and answer.offer or nil
    local mine = offer and (offer.bought and lang:get("suite_desk_yours") or offer.ends and lang:get("suite_desk_yours_till", offer.ends)) or nil
    local rows = {
        { title = lang:get("suite_desk_held_by"), description = mine, value = heldBy(answer), icon = "shield", readOnly = true },
    }

    if answer.power then
        local guests = answer.guests or {}

        rows[#rows + 1] = {
            title = lang:get("suite_desk_add_row"), description = lang:get("suite_desk_add_row_sub"), icon = "plus", arrow = true,
            onSelect = function() addPage(desk, answer) end,
        }
        rows[#rows + 1] = {
            title = lang:get("suite_desk_list_n"), value = tostring(#guests), icon = "users", readOnly = true,
            description = #guests == 0 and lang:get(answer.private and "suite_desk_private" or "suite_desk_open") or nil,
        }

        for _, guest in ipairs(guests) do
            local can = answer.power == "staff" or not guest.holder

            rows[#rows + 1] = {
                title = guest.name ~= "" and guest.name or "?", value = lang:get(guest.holder and "suite_desk_holder" or "suite_desk_guest"),
                description = can and lang:get("suite_desk_tap_remove") or nil, icon = "user", readOnly = not can,
                onSelect = can and function() removeOne(desk, answer, guest) end or nil,
            }
        end
    else
        local word, line, icon = standing(answer)

        rows[#rows + 1] = { title = word, description = line, icon = icon, readOnly = true }
    end

    if offer and offer.rent then
        local more = offer.holds == true

        rows[#rows + 1] = {
            title = lang:get(more and "suite_desk_more" or "suite_desk_rent"), description = lang:get("suite_desk_rent_sub"),
            value = money(offer.rent), icon = "calendar",
            onSelect = function()
                if not pay(offer.rent, lang:get(more and "suite_desk_more_go" or "suite_desk_rent_go", name), answer.bank) then return end

                done(desk, answer.id, ask("suites:rent", answer.id, "rent"))
            end,
        }
    end

    if offer and offer.buy then
        rows[#rows + 1] = {
            title = lang:get("suite_desk_buy"), description = lang:get("suite_desk_buy_sub"), value = money(offer.buy), icon = "home",
            onSelect = function()
                if not pay(offer.buy, lang:get("suite_desk_buy_go", name), answer.bank) then return end

                done(desk, answer.id, ask("suites:rent", answer.id, "buy"))
            end,
        }
    end

    local vip = type(answer.vip) == "table" and answer.vip or nil

    if vip then
        rows[#rows + 1] = {
            title = lang:get("vip_pass"), value = vip.price and money(vip.price) or nil, icon = "star", readOnly = not vip.price,
            description = vip.ends and lang:get("vip_till", vip.ends) or lang:get("vip_pass_sub", vip.times or 1, vip.casino or ""),
            onSelect = vip.price and function()
                if not pay(vip.price, lang:get(vip.ends and "vip_more_go" or "vip_go"), answer.bank) then return end

                done(desk, answer.id, ask("suites:vip", answer.id))
            end or nil,
        }
    end

    panel().open({
        id = PAGE .. "page", kick = lang:get("suite_desk_reception"), title = name, icon = "door",
        back = #desk.suites > 1 and function() openReception(desk) end or nil,
        foot = lang:get(answer.power and "suite_desk_foot_holder" or "suite_desk_foot_what"),
    }, rows)
end

openReception = function(desk)
    local rows, refused = {}, nil

    for _, each in ipairs(desk.suites) do
        local answer = ask("suites:desk", each.id)

        if answer.ok then
            local id = answer.id or each.id
            local about = answer.busy and lang:get("suite_desk_in_use_short")
                or answer.holder and lang:get("suite_desk_held_by_name", answer.holder)
                or (answer.offer and answer.offer.rent) and lang:get("suite_desk_free_rent")
                or lang:get("suite_desk_free")

            rows[#rows + 1] = {
                title = answer.name or each.name or "?", description = about, icon = "door", arrow = true,
                value = answer.power and lang:get("suite_desk_list_count", answer.count or 0) or (answer.listed and lang:get("suite_desk_on_list")) or nil,
                onSelect = function() again(desk, id) end,
            }
        else
            refused = refused or answer
        end
    end

    if #rows == 0 then
        tell(refused or { ok = false })

        return panel().close()
    end

    panel().open({
        id = PAGE .. "desk", kick = lang:get("suite_desk_reception"), title = lang:get("suite_desk_suites"), icon = "building",
        foot = lang:get("suite_desk_foot_what"),
    }, rows)
end

openDesk = function(s)
    local PN = panel()

    if not PN or (CT.is and CT.is()) or PN.active() then return end

    local desk = { id = s.id, suites = (type(s.suites) == "table" and #s.suites > 0) and s.suites or { { id = s.id, name = s.name } } }

    if #desk.suites > 1 then openReception(desk) else again(desk, desk.suites[1].id) end

    if not PN.active(PAGE) then return end

    local from = GetEntityCoords(PlayerPedId())

    CreateThread(function()
        while PN.active(PAGE) do
            Wait(500)

            if #(GetEntityCoords(PlayerPedId()) - from) > LEAVE then PN.close() end
        end
    end)
end

AddEventHandler("onResourceStop", function(resource)
    if resource ~= GetCurrentResourceName() then return end

    clearAll()
    pcall(cleanup)
    pcall(restore)

    if busy then
        DoScreenFadeIn(0)

        local ped = PlayerPedId()

        ClearPedTasksImmediately(ped)
    end
end)

casino = casino or {}

casino.office = casino.office or {}
casino.officeView = casino.officeView or {}

local OF = casino.office
local OV = casino.officeView
local H = casino.hands

local SHOW_AT, HIDE_AT = 6.0, 9.0
local WHO_MS = 30000
local ASK_STALE_MS = 10000
local SEND_MS = 100
local REFRESH_MS = 20000
local FLASH_MS = 3500
local LOOK_MS = 2000
local EYE, FOV = 0.72, 40.0
local SIT_MS = 15000
local RUN_SPEED = 7.0
local AWAY_MS = 2000
local FRONTEND = "dlc_vw_table_games_frontend_sounds"
local RUNTIME = "gg_casino_office"

local desks = {}
local who = {}
local page = nil
local working = nil
local rt = nil
local runtime = nil
local made = 0

local function nearest(me)
    local best, far = nil, math.huge

    local function try(pc)
        local d = #(me - pc.at)

        if d < far then best, far = pc, d end
    end

    for _, pc in pairs(desks) do try(pc) end

    local V = casino.venues

    for _, venue in pairs(V and V.all() or {}) do
        for _, seat in ipairs(venue.seats or {}) do
            if seat.computer and seat.computer.at then try(seat.computer) end
        end
    end

    return best, far
end

local function monitorOf(pc)
    if pc.entity and DoesEntityExist(pc.entity) then return pc.entity end
    if pc.desk then return nil end

    local now = GetGameTimer()

    if pc.lookedAt and now - pc.lookedAt < LOOK_MS then return nil end

    pc.lookedAt = now

    local found = GetClosestObjectOfType(pc.at.x, pc.at.y, pc.at.z, 0.6, joaat(OF.MONITOR.model), false, false, false)

    pc.entity = found ~= 0 and found or nil

    return pc.entity
end

local function frameOf(pc)
    local entity = monitorOf(pc)
    local s = OF.MONITOR.screen
    local right, forward, up, origin

    if entity then
        right, forward, up, origin = H.frame(entity)
    else
        local h = math.rad(pc.heading or 0.0)

        right, forward, up, origin = vector3(math.cos(h), math.sin(h), 0.0), vector3(-math.sin(h), math.cos(h), 0.0), vector3(0.0, 0.0, 1.0), pc.at
    end

    local tilt = math.rad(s.tilt)
    local along = forward * math.sin(tilt) + up * math.cos(tilt)

    return {
        mid = origin + right * s.x + forward * s.y + up * s.z, right = right, up = along, out = H.cross(right, along),
        w = s.w, h = s.h, entity = entity,
    }
end

local function pointAt(frame, input)
    local origin, dir = H.rayFrom(input)
    local hit = H.onPlane(origin, dir, frame.mid, frame.out)

    if not hit then return nil end

    local u = H.dot(hit - frame.mid, frame.right) / frame.w + 0.5
    local v = 0.5 - H.dot(hit - frame.mid, frame.up) / frame.h

    if u < 0.0 or u > 1.0 or v < 0.0 or v > 1.0 then return nil end

    return u * OF.W, v * OF.H
end

local function openPage(pc)
    local dui = CreateDui(("nui://%s/web/stage/office.html"):format(GetCurrentResourceName()), OF.W, OF.H)

    if not dui then return nil end

    made = made + 1

    local self = { dui = dui, pc = pc, queue = {}, live = true, name = ("page_%d"):format(made) }

    CreateThread(function()
        local waited = 0

        while self.live and not IsDuiAvailable(dui) and waited < 5000 do
            Wait(50)
            waited = waited + 50
        end

        if not self.live then return end
        if not runtime then runtime = CreateRuntimeTxd(RUNTIME) end

        CreateRuntimeTextureFromDuiHandle(runtime, self.name, GetDuiHandle(dui))

        SetTimeout(400, function()
            if not self.live then return end

            self.txn = self.name

            for _, message in ipairs(self.queue) do SendDuiMessage(dui, json.encode(message)) end

            self.queue = {}
        end)
    end)

    return self
end

local function send(message)
    if not page or not page.live then return end

    message.lang = lang.code

    if not page.txn then
        page.queue[#page.queue + 1] = message

        return
    end

    SendDuiMessage(page.dui, json.encode(message))
end

local function show(model)
    if not page then return end

    local key = json.encode(model)

    if key == page.key then return end

    page.key, page.lock = key, nil
    send(model.lock and { t = "lock", lock = model.lock } or { t = "screen", screen = model })
end

local function releaseTarget()
    if rt and IsNamedRendertargetRegistered(OF.MONITOR.target) then ReleaseNamedRendertarget(OF.MONITOR.target) end

    rt = nil
end

local function closePage()
    if not page then return end

    page.live = false
    DestroyDui(page.dui)
    page = nil
    releaseTarget()
end

local function renderId()
    if rt then return rt end

    local name = OF.MONITOR.target

    if not IsNamedRendertargetRegistered(name) then RegisterNamedRendertarget(name, false) end

    local hash = joaat(OF.MONITOR.model)

    if not IsNamedRendertargetLinked(hash) then LinkNamedRendertarget(hash) end

    rt = GetNamedRendertargetRenderId(name)

    return rt
end

local function quad(frame)
    local hw, hh, lift = frame.w * 0.5, frame.h * 0.5, frame.out * 0.004
    local tl = frame.mid - frame.right * hw + frame.up * hh + lift
    local tr = frame.mid + frame.right * hw + frame.up * hh + lift
    local br = frame.mid + frame.right * hw - frame.up * hh + lift
    local bl = frame.mid - frame.right * hw - frame.up * hh + lift
    local txd, txn = RUNTIME, page.txn

    DrawSpritePoly(tr.x, tr.y, tr.z, tl.x, tl.y, tl.z, br.x, br.y, br.z, 255, 255, 255, 255, txd, txn, 1.0, 0.0, 1.0, 0.0, 0.0, 1.0, 1.0, 1.0, 1.0)
    DrawSpritePoly(tl.x, tl.y, tl.z, bl.x, bl.y, bl.z, br.x, br.y, br.z, 255, 255, 255, 255, txd, txn, 0.0, 0.0, 1.0, 0.0, 1.0, 1.0, 1.0, 1.0, 1.0)
    DrawSpritePoly(tl.x, tl.y, tl.z, tr.x, tr.y, tr.z, br.x, br.y, br.z, 255, 255, 255, 255, txd, txn, 0.0, 0.0, 1.0, 1.0, 0.0, 1.0, 1.0, 1.0, 1.0)
    DrawSpritePoly(tl.x, tl.y, tl.z, br.x, br.y, br.z, bl.x, bl.y, bl.z, 255, 255, 255, 255, txd, txn, 0.0, 0.0, 1.0, 1.0, 1.0, 1.0, 0.0, 1.0, 1.0)
end

local function draw(frame)
    if not page or not page.txn then return end

    if not frame.entity then return quad(frame) end

    SetTextRenderId(renderId())
    SetScriptGfxDrawOrder(4)
    SetScriptGfxDrawBehindPausemenu(true)
    DrawSprite(RUNTIME, page.txn, 0.5, 0.5, 1.0, 1.0, 0.0, 255, 255, 255, 255)
    SetTextRenderId(GetDefaultScriptRendertargetRenderId())
end

local function askWho(pc, force)
    local mine = who[pc.id]
    local now = GetGameTimer()

    if mine and mine.asking and now - mine.at < ASK_STALE_MS then return end
    if mine and not force and not mine.asking and now - mine.at < WHO_MS then return end

    who[pc.id] = { at = now, asking = true, ok = mine and mine.ok, name = mine and mine.name, role = mine and mine.role, why = mine and mine.why }

    gg.rpc.callAsync("office", function(out)
        local entry = who[pc.id]

        if not entry then return end

        local ok = type(out) == "table" and out.ok == true

        entry.asking, entry.at, entry.ok = false, GetGameTimer(), ok
        entry.name = ok and out.name or (type(out) == "table" and out.name) or entry.name
        entry.role = ok and out.role or nil
        entry.why = not ok and type(out) == "table" and out.why or nil
    end, pc.id, "who")
end

local function lockOf(pc)
    local entry = who[pc.id]
    local name = entry and entry.name or pc.name or (pc.venue and pc.venue.name) or ""

    if not entry or entry.ok == nil then return name, lang:get("phone_owner_loading") end
    if entry.ok and entry.role then return name, lang:get("office_lock_sit"), "good" end
    if entry.why == "office_none" then return name, lang:get("office_none") end

    return name, lang:get("office_lock_staff")
end

local function showLock(pc)
    if not page then return end

    local name, line, tone = lockOf(pc)
    local last = page.lock

    if last and last[1] == name and last[2] == line and last[3] == tone then return end

    show(OV.lock(name, line, tone))

    if page then page.lock = { name, line, tone } end
end

CreateThread(function()
    while true do
        local pc, d

        if working then
            pc, d = working.pc, 0.0
        else
            pc, d = nearest(GetEntityCoords(PlayerPedId()))
        end

        local up = pc and (d <= SHOW_AT or (page ~= nil and page.pc == pc and d <= HIDE_AT))

        if up then
            if page and page.pc ~= pc then closePage() end
            if not page then page = openPage(pc) end

            if not working then
                askWho(pc)
                showLock(pc)
            end

            draw(frameOf(pc))
            Wait(0)
        else
            closePage()
            -- Off from every office computer: look again once the player could have run to the nearest (RUN_SPEED),
            -- every 500 ms at the soonest and AWAY_MS at the latest.
            Wait(math.max(500, math.min(AWAY_MS, math.floor(((d or math.huge) - SHOW_AT) / RUN_SPEED * 1000.0))))
        end
    end
end)

local function nowOf(s)
    return (s.data and s.data.now or 0) + (GetGameTimer() - (s.gotAt or 0)) / 1000
end

local function flash(s, words, tone)
    s.flash = { text = words, tone = tone, till = GetGameTimer() + FLASH_MS }
end

local function ask(s, a)
    gg.rpc.callAsync("office", function(out)
        if working ~= s then return end

        if a.action == "power" then s.sel.busy[a.place] = nil end

        if type(out) ~= "table" or out.ok ~= true then
            flash(s, type(out) == "table" and out.text or lang:get("phone_err_refused"), "bad")

            if type(out) == "table" and (out.why == "office_locked" or out.why == "office_none" or out.why == "seat_too_far") then s.leave = true end
            if type(out) == "table" and out.why == "phone_owner_gone" and s.sel.place == a.place then s.sel.place, s.page = nil, nil end

            s.dirty = true

            return
        end

        if a.action == "open" then
            s.data, s.gotAt = out, GetGameTimer()
        elseif s.sel.place == a.place then
            s.page = out
        end

        if a.action == "power" then
            local name = out.machine and out.machine.name or ""

            flash(s, lang:get(a.on and "office_on_done" or "office_off_done", name), "good")
            ask(s, { action = "open" })
        end

        s.dirty = true
    end, s.pc.id, a.action, a.place, a.on)
end

local function work(s, alive)
    local V = casino.venues
    local frame = frameOf(s.pc)

    V.hold(true)
    H.view.open(frame.mid + frame.out * EYE, frame.mid, FOV, 900)
    H.reset(0.5, 0.5)

    if casino.keys then
        casino.keys.show({
            { keys = { "ESC" }, text = lang:get("office_key_leave") },
            { keys = { casino.keys.cap(24, "LMB") }, text = lang:get("office_key_press") },
        })
    end

    ask(s, { action = "open" })
    s.askedAt = GetGameTimer()

    local sentAt = 0

    while alive() and not s.leave do
        local input = H.input()

        if input.cancel then break end

        local now = GetGameTimer()

        frame = frameOf(s.pc)

        if s.flash and now > s.flash.till then
            s.flash, sentAt = nil, 0
        end

        local model = OV.build(s.data, s.sel, s.page, nowOf(s), s.flash)
        local x, y = pointAt(frame, input)
        local over, col = nil, nil

        if x then over, col = OV.hit(model, x, y) end

        H.cursor(over and "press" or nil)

        local hover = over and over.id or nil

        if hover ~= s.sel.hover or col ~= s.sel.hoverCol then
            s.sel.hover, s.sel.hoverCol, sentAt = hover, col, 0
        end

        if over and input.pressed then
            local a = OV.press(s.sel, over, col, s.data, s.page)

            casino.tableSound.front("DLC_VW_BET_HIGHLIGHT", FRONTEND)

            if a then
                if a.action == "place" then s.page = nil end
                if a.action == "open" then s.askedAt = now end

                ask(s, a)
            end

            sentAt = 0
        end

        if s.floor or now - s.askedAt >= REFRESH_MS then
            s.floor, s.askedAt = false, now
            ask(s, { action = "open" })

            if s.sel.place then ask(s, { action = "place", place = s.sel.place }) end
        end

        if s.dirty then s.dirty, sentAt = false, 0 end

        if now - sentAt >= SEND_MS then
            show(OV.build(s.data, s.sel, s.page, nowOf(s), s.flash))
            sentAt = now
        end

        Wait(0)
    end
end

local function finish(s, alive)
    H.cursor(nil)
    H.view.close(900)

    if casino.keys then casino.keys.hide() end

    working = nil

    gg.rpc.callAsync("office", function() end, s.pc.id, "leave")
    local V = casino.venues

    V.hold(false)

    if alive() then V.standUp(false) end
end

function OF.sat(seat, s, alive)
    local pc = seat.computer

    if not pc or working then return end

    CreateThread(function()
        local stop = GetGameTimer() + SIT_MS

        while alive() and not s.sat and GetGameTimer() < stop do Wait(50) end

        if not alive() or not s.sat then return end

        local out = gg.rpc.call("office", pc.id, "who")

        if not alive() then return end

        local ok = type(out) == "table" and out.ok == true

        who[pc.id] = {
            at = GetGameTimer(), ok = ok, name = type(out) == "table" and out.name or nil, role = ok and out.role or nil,
            why = not ok and type(out) == "table" and out.why or nil,
        }

        if not ok or not out.role then return end

        local w = { pc = pc, sel = OV.fresh(), askedAt = 0 }

        working = w

        local fine, err = pcall(work, w, alive)

        if not fine then gg.print.error(("Office computer: %s"):format(tostring(err))) end

        finish(w, alive)
    end)
end

function OF.busy()
    return working ~= nil
end

RegisterNetEvent("gg_casino:office:floor", function()
    if working then working.floor = true end
end)

AddEventHandler("onResourceStop", function(resource)
    if resource ~= GetCurrentResourceName() then return end

    if page then
        page.live = false
        DestroyDui(page.dui)
    end

    releaseTarget()
end)

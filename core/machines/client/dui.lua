casino = casino or {}

local MS = casino.machines
local P = casino.places

local D = {}

casino.machineDui = D

local RUNTIME = "gg_cas_dui_rt"
local READY_MS = 700
local DRAW_MS = 800
local REDRAW_MS = 200
local IDLE_MS = 60000
-- A page left on about:blank goes altogether (its browser and its memory) after FREE_AWAY_MS once no casino piece is
-- drawn here, or after FREE_MS anyway; walking round a floor reuses the pool and never makes or ends a browser.
local FREE_AWAY_MS = 30000
local FREE_MS = 300000
-- A browser made again needs a new runtime texture name (a name can't be made twice) and the old entry stays in the
-- runtime dictionary; whether it still holds the freed browser's surface can't be seen from here. So a slot frees its
-- browser at most MAKES_MAX - 1 times; after that it keeps it, blank and asleep (as before browsers were freed).
local MAKES_MAX = 3

local runtime = nil
local slots = {}
local pages, retries = nil, nil
local held = {}
local FAIL_MS = 30000
local FAIL_MAX = 300000

local function backoffOf(slot)
    return math.min(FAIL_MAX, FAIL_MS * 2 ^ math.max(0, (slot.fails or 1) - 1))
end

local POOLS = {
    play  = { size = MS.PLAY_SLOTS, name = "gg_cas_dui_p%02d", w = MS.ATLAS[1], h = MS.ATLAS[2], txd = MS.TXD },
    sign  = { size = 2, name = "gg_cas_dui_s%02d", w = MS.SIGN_ATLAS[1], h = MS.SIGN_ATLAS[2], txd = MS.TXD },
    vplay = { size = MS.PLAY_SLOTS, name = "gg_cas_vdui_p%02d", w = MS.VEGAS_ATLAS[1], h = MS.VEGAS_ATLAS[2], txd = MS.VEGAS_TXD },
    vatt  = { size = MS.ATTRACT_SLOTS, name = "gg_cas_vdui_a%02d", w = MS.VEGAS_ATLAS[1], h = MS.VEGAS_ATLAS[2], txd = MS.VEGAS_TXD },
    bank  = { size = MS.BANK_SLOTS, name = "gg_cas_vdui_b%02d", w = MS.BANK_ATLAS[1], h = MS.BANK_ATLAS[2], txd = MS.VEGAS_TXD },
}

D.POOLS = POOLS

D.ATTRACT = 0
D.LIVE = 2 + MS.WATCH.full + MS.WATCH.lite

function D.attractCount()
    return math.max(0, math.min(POOLS.vatt.size, D.ATTRACT))
end

function D.liveCount(pool)
    return math.max(1, math.min(POOLS[pool].size, D.LIVE))
end

local function encode(value)
    return (tostring(value):gsub("[^%w%-_%.~]", function(c) return ("%%%02X"):format(c:byte()) end))
end

local function page(path, query)
    local parts = {}

    query = query or {}

    if lang then
        query.oos = query.oos or lang:get("machine_out_of_service")
        query.att = query.att or lang:get("machine_see_attendant")
        query.lang = query.lang or lang.code

        local money = lang.moneyFormat()

        query.mpre, query.mgrp, query.mpost, query.mdec = money.pre, money.group, money.post, money.dec
    end

    for key, value in pairs(query) do parts[#parts + 1] = ("%s=%s"):format(key, encode(value)) end

    table.sort(parts)

    return ("nui://%s/web/slots/%s%s"):format(GetCurrentResourceName(), path, #parts > 0 and "?" .. table.concat(parts, "&") or "")
end

function D.playUrl(game, cabinetName)
    local cabinet = MS.CABINETS[cabinetName] or MS.cabinetOf(game)

    return page("index.html", { game = game, mode = "play", h = cabinet and cabinet.h or 1024 })
end

function D.attractUrl(game)
    local cabinet = MS.cabinetOf(game)

    return page("index.html", { game = game, mode = "attract", h = cabinet and cabinet.h or 1024 })
end

function D.vegasUrl(slot, family, game, mode, topper, trim)
    return page("vegas.html", { slot = slot, family = family, game = game, mode = mode or "play", topper = topper, trim = trim })
end

function D.bankUrl(slot, game, bank, mode)
    return page("bank.html", { slot = slot, game = game, bank = bank, mode = mode or "play" })
end

local flush

local function later(name, slot, at)
    if slot.flushAt and slot.flushAt <= at then return end

    slot.flushAt = at

    SetTimeout(math.max(0, at - GetGameTimer()), function()
        if slot.flushAt == at then slot.flushAt = nil end

        flush(name)
    end)
end

local function cover(name, slot, again)
    if slot.replaced and not again then return end

    if not slot.replaced and slot.want and GetGameTimer() < (slot.liveAt or 0) then
        slot.cover = true
        later(name, slot, slot.liveAt)

        return
    end

    if not held[slot.txd] then
        held[slot.txd] = true
        RequestStreamedTextureDict(slot.txd, false)
    end

    if slot.replaced then RemoveReplaceTexture(slot.txd, name) end

    AddReplaceTexture(slot.txd, name, RUNTIME, slot.txn or name)
    slot.replaced, slot.cover, slot.lost = true, nil, nil
end

flush = function(name)
    local slot = slots[name]

    if not slot or not slot.dui then return end

    local now = GetGameTimer()

    if #slot.queue > 0 then
        if now < (slot.readyAt or 0) then return later(name, slot, slot.readyAt) end

        for _, message in ipairs(slot.queue) do SendDuiMessage(slot.dui, json.encode(message)) end

        slot.queue = {}
    end

    if slot.cover then
        if now < (slot.liveAt or 0) then return later(name, slot, slot.liveAt) end

        cover(name, slot)
    end
end

local function open(name, url, w, h, txd)
    local slot = slots[name]

    if slot and slot.dui then
        if slot.url ~= url then
            SetDuiUrl(slot.dui, url)
            slot.url, slot.readyAt, slot.queue, slot.fps, slot.blankAt = url, GetGameTimer() + READY_MS, {}, nil, nil
            slot.liveAt = slot.readyAt + DRAW_MS
        else
            slot.liveAt = math.max(slot.liveAt or 0, GetGameTimer() + REDRAW_MS)
        end

        cover(name, slot, not slot.want)
        slot.usedAt = GetGameTimer()

        return slot
    end

    slot = slot or { name = name, queue = {}, holders = 0 }
    slot.txd = txd or MS.TXD
    slots[name] = slot

    if slot.failedAt and GetGameTimer() - slot.failedAt < backoffOf(slot) then
        slot.retry = { url = url, w = w, h = h, txd = txd }
        if retries then retries.wake() end

        return nil
    end

    if slot.making then
        while slot.making do Wait(50) end

        return slot.dui and open(name, url, w, h, txd) or nil
    end

    slot.making = true

    local dui = CreateDui(url, w, h)
    local waited = 0

    while not IsDuiAvailable(dui) and waited < 5000 do
        Wait(50)
        waited = waited + 50
    end

    slot.making = nil

    if not IsDuiAvailable(dui) then
        DestroyDui(dui)
        slot.failedAt, slot.fails = GetGameTimer(), (slot.fails or 0) + 1
        slot.retry = { url = url, w = w, h = h, txd = txd }
        if retries then retries.wake() end
        gg.print.error(("Machine screen %s did not start: its page was not up after 5 s (%s). The machine shows its still picture; tried again in %d s."):format(name, url, backoffOf(slot) // 1000))

        return nil
    end

    slot.failedAt, slot.fails, slot.retry = nil, nil, nil

    if not runtime then runtime = CreateRuntimeTxd(RUNTIME) end

    -- A runtime texture can't be made twice under one name: a page made again after its browser was freed draws
    -- under name_2, name_3, ...
    slot.made = (slot.made or 0) + 1
    slot.txn = slot.made == 1 and name or ("%s_%d"):format(name, slot.made)

    CreateRuntimeTextureFromDuiHandle(runtime, slot.txn, GetDuiHandle(dui))

    slot.dui, slot.url, slot.readyAt, slot.usedAt, slot.blankAt = dui, url, GetGameTimer() + READY_MS, GetGameTimer(), nil

    if pages then pages.wake() end
    slot.liveAt = slot.readyAt + DRAW_MS
    cover(name, slot)

    return slot
end

function D.send(name, message)
    local slot = slots[name]

    if not slot or not slot.dui then return end

    if GetGameTimer() < (slot.readyAt or 0) or #slot.queue > 0 then
        slot.queue[#slot.queue + 1] = message
        later(name, slot, slot.readyAt or 0)

        return
    end

    SendDuiMessage(slot.dui, json.encode(message))
end

function D.sendChanged(name, message)
    local slot = slots[name]

    if not slot or not slot.dui then return end

    local body = json.encode(message)

    if slot.sent and slot.sent.url == slot.url and slot.sent[message.t] == body then return end
    if not slot.sent or slot.sent.url ~= slot.url then slot.sent = { url = slot.url } end

    slot.sent[message.t] = body
    D.send(name, message)
end

local checkAt = 0

local function keepSwaps(now)
    if now < checkAt then return end

    checkAt = now + 1000

    for txd in pairs(held) do
        local used = false

        for _, slot in pairs(slots) do
            if slot.replaced and slot.txd == txd then
                used = true

                break
            end
        end

        if not used then
            held[txd] = nil
            SetStreamedTextureDictAsNoLongerNeeded(txd)
        elseif not HasStreamedTextureDictLoaded(txd) then
            RequestStreamedTextureDict(txd, false)

            for _, slot in pairs(slots) do
                if slot.replaced and slot.txd == txd then slot.lost = true end
            end
        end
    end

    for name, slot in pairs(slots) do
        if slot.lost and slot.replaced and HasStreamedTextureDictLoaded(slot.txd) then cover(name, slot, true) end
    end
end

local reconcile

local RATES = { { 3.0, 30 }, { 9.0, 20 }, { 18.0, 10 } }
-- Out of view a page draws once a second (it was twice): the next pass (500 ms) raises it when the screen comes into
-- view, and the page takes a new rate at once.
local FAR_FPS, UNSEEN_FPS = 5, 1
local SEEN_RADIUS = 1.6

function D.spots(name, list)
    slots[name] = slots[name] or { name = name, queue = {}, holders = 0 }
    slots[name].spots = list
end

local function rateOf(slot, here)
    if not slot.owner and slot.holders <= 0 then return 0 end

    local spots = slot.spots

    if not spots then return nil end
    if #spots == 0 then return 0 end

    local nearest, seen = math.huge, false

    for i = 1, #spots do
        local at = spots[i]
        local d = #(here - at)

        if d < nearest then nearest = d end
        if not seen and IsSphereVisible(at.x, at.y, at.z, SEEN_RADIUS) then seen = true end
    end

    if nearest <= RATES[1][1] then return RATES[1][2] end
    if not seen then return UNSEEN_FPS end

    for _, rate in ipairs(RATES) do
        if nearest <= rate[1] then return rate[2] end
    end

    return FAR_FPS
end

local function rate(name, slot, fps)
    if fps ~= nil and slot.cap and fps > slot.cap then fps = slot.cap end
    if fps == nil or fps == slot.fps then return end

    slot.fps = fps
    D.send(name, { t = "rate", fps = fps })
end

function D.cap(name, fps)
    local slot = name and slots[name]

    if not slot or slot.cap == fps then return end

    slot.cap = fps

    if fps and slot.fps and slot.fps > fps then rate(name, slot, fps) end

    if not fps then slot.fps = nil end
end

local function freeOf(name, slot)
    if slot.replaced then RemoveReplaceTexture(slot.txd, name) end

    DestroyDui(slot.dui)
    slot.dui, slot.url, slot.queue, slot.fps, slot.sent, slot.replaced, slot.cover, slot.lost, slot.blankAt = nil, nil, {}, nil, nil, false, nil, nil, nil
end

local names = {}

-- One pass every 500 ms over the screen pages: queued messages, covers, pages put to sleep, frame rates by distance and
-- view, browsers freed. With no page open and none wanted it parks (no thread) until a page is held or opened, or
-- a casino piece is drawn here.
pages = P.loop("Machine screen pages", function()
    local now = GetGameTimer()
    local any, live = false, false

    for _, slot in pairs(slots) do
        -- A blank browser kept for good (MAKES_MAX), held and wanted by nobody, needs no pass.
        local kept = slot.dui and slot.url == "about:blank" and (slot.made or 0) >= MAKES_MAX and not slot.owner
            and slot.holders <= 0 and #slot.queue == 0 and not slot.cover

        if (slot.dui and not kept) or slot.making or (slot.want and slot.holders > 0) then any = true end
        if slot.dui and slot.url ~= "about:blank" then live = true end
    end

    if not any and not next(held) then return nil end

    for name, slot in pairs(slots) do
        if slot.dui and #slot.queue > 0 and now >= (slot.readyAt or 0) then
            for _, message in ipairs(slot.queue) do SendDuiMessage(slot.dui, json.encode(message)) end

            slot.queue = {}
        end

        if slot.cover and slot.dui and now >= (slot.liveAt or 0) then cover(name, slot) end

        if slot.dui and not slot.owner and slot.holders <= 0 and slot.url ~= "about:blank" and now - (slot.usedAt or now) > IDLE_MS then
            SetDuiUrl(slot.dui, "about:blank")
            slot.url, slot.queue, slot.fps, slot.blankAt = "about:blank", {}, nil, now

            if slot.replaced then
                RemoveReplaceTexture(slot.txd, name)
                slot.replaced = false
            end
        end

        if slot.dui and slot.url == "about:blank" and not slot.owner and slot.holders <= 0 and not slot.making then
            local blank = now - (slot.blankAt or now)

            slot.blankAt = slot.blankAt or now

            if (slot.made or 0) < MAKES_MAX and (blank >= FREE_MS or (blank >= FREE_AWAY_MS and not P.anyDrawn())) then freeOf(name, slot) end
        end
    end

    keepSwaps(now)

    local here = live and GetFinalRenderedCamCoord() or nil
    local n = 0

    for name in pairs(slots) do
        n = n + 1
        names[n] = name
    end

    for i = 1, n do
        local name = names[i]
        local slot = slots[name]

        names[i] = nil

        if slot.want then reconcile(name, slot) end

        if here and slot.dui and slot.url ~= "about:blank" then rate(name, slot, (slot.want and not slot.replaced and not slot.cover) and 0 or rateOf(slot, here)) end
    end

    return 500
end, true)

-- Pages that would not start are tried again (with a growing back-off) while they are still wanted; parked otherwise.
retries = P.loop("Machine screen retries", function()
    local list = nil

    for name, slot in pairs(slots) do
        if slot.retry then
            -- Up already, or no longer wanted (no owner, no holder): nothing left to try again.
            if slot.dui or (slot.owner == nil and (slot.holders or 0) <= 0) then
                slot.retry = nil
            else
                list = list or {}
                list[#list + 1] = name
            end
        end
    end

    if not list then return nil end

    for _, name in ipairs(list) do
        local slot = slots[name]
        local want = slot.retry

        if want and not slot.dui and not slot.making and (slot.owner ~= nil or (slot.holders or 0) > 0)
            and GetGameTimer() - (slot.failedAt or 0) >= backoffOf(slot) then
            local ok, err = pcall(open, name, want.url, want.w, want.h, want.txd)

            if not ok then casino.machines.fail("Machine screens", err) end
        end
    end

    return 5000
end)

function D.held(pool, key)
    local def = POOLS[pool]

    for n = 0, def.size - 1 do
        local name = def.name:format(n)
        local slot = slots[name]

        if slot and slot.owner == key then return name, n end
    end

    return nil
end

function D.claim(pool, key, urlOf)
    local name, n = D.held(pool, key)

    if name then return name, n end

    local def = POOLS[pool]

    local best, bestN, bestAt, bestSame = nil, nil, -1, false

    for i = 0, def.size - 1 do
        local candidate = def.name:format(i)
        local slot = slots[candidate]

        if not slot or not slot.owner then
            local at = slot and slot.usedAt or 0
            local same = urlOf ~= nil and slot ~= nil and slot.dui ~= nil and slot.url == urlOf(i)

            if (same and not bestSame) or (same == bestSame and at > bestAt) then
                best, bestN, bestAt, bestSame = candidate, i, at, same
            end
        end
    end

    if not best then return nil end

    slots[best] = slots[best] or { name = best, queue = {}, holders = 0 }
    slots[best].owner = key
    pages.wake()

    if slots[best].dui then rate(best, slots[best], 30) end

    return best, bestN
end

function D.point(pool, name, url)
    local def = POOLS[pool]

    return open(name, url, def.w, def.h, def.txd)
end

function D.release(pool, key)
    local name = D.held(pool, key)

    if not name then return end

    local slot = slots[name]

    slot.owner, slot.spots, slot.cap = nil, nil, nil
    slot.usedAt = GetGameTimer()
    D.send(name, { t = "idle" })

    rate(name, slot, 0)
end

local function unshare(name, slot)
    slot.cover = nil

    if slot.replaced then
        RemoveReplaceTexture(slot.txd or MS.TXD, name)
        slot.replaced = false
    end

    if slot.dui then rate(name, slot, 0) end
end

function D.hold(name, url, w, h, txd, always)
    local slot = slots[name] or { name = name, queue = {}, holders = 0 }

    slots[name] = slot
    slot.holders = slot.holders + 1
    slot.want = { url = url, w = w, h = h, txd = txd or MS.TXD }
    slot.txd = slot.txd or slot.want.txd
    slot.always = slot.always or always == true
    pages.wake()

    if slot.always or D.attractCount() > 0 then
        open(name, url, w, h, txd)

        if slot.fps == 0 then rate(name, slot, 30) end
    end

    return slot
end

function D.drop(name)
    local slot = slots[name]

    if not slot then return end

    slot.holders = math.max(0, slot.holders - 1)
    slot.usedAt = GetGameTimer()

    if slot.holders <= 0 then unshare(name, slot) end
end

reconcile = function(name, slot)
    if not slot.want or slot.holders <= 0 or slot.making then return end

    if slot.always or D.attractCount() > 0 then
        if not slot.dui or not (slot.replaced or slot.cover) or slot.url ~= slot.want.url then open(name, slot.want.url, slot.want.w, slot.want.h, slot.want.txd) end
    elseif slot.replaced or slot.cover then
        unshare(name, slot)
    end
end

function D.holders(name)
    local slot = slots[name]

    return slot and slot.holders or 0
end

function D.ready(name)
    local slot = slots[name]

    return slot ~= nil and slot.dui ~= nil and GetGameTimer() >= (slot.readyAt or 0)
end

function D.live(name)
    local slot = slots[name]

    return slot ~= nil and slot.dui ~= nil and slot.replaced == true and GetGameTimer() >= (slot.liveAt or 0)
end

function D.whenLive(name, keep, fn)
    CreateThread(function()
        while not D.live(name) do
            if not keep() then return end

            Wait(50)
        end

        if keep() then fn() end
    end)
end

AddEventHandler("onResourceStop", function(resource)
    if resource ~= GetCurrentResourceName() then return end

    for name, slot in pairs(slots) do
        if slot.replaced then RemoveReplaceTexture(slot.txd or MS.TXD, name) end

        if slot.dui then DestroyDui(slot.dui) end

        slot.dui, slot.replaced, slot.cover, slot.queue = nil, false, nil, {}
    end

    for txd in pairs(held) do SetStreamedTextureDictAsNoLongerNeeded(txd) end
end)

RegisterNUICallback("machineFault", function(data, cb)
    local function clip(value) return tostring(value or "?"):sub(1, 240) end

    data = type(data) == "table" and data or {}
    gg.print.error(("Machine screen %s (%s) is out of service, code %s: %s"):format(clip(data.slot), clip(data.game), clip(data.code), clip(data.reason)))
    cb({})
end)

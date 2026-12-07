casino = casino or {}

local LK = casino.lucky
local W = casino.wheel
local P = casino.places

casino.luckyWheel = casino.luckyWheel or {}

local LW = casino.luckyWheel

local RESOURCE = GetCurrentResourceName()

function LW.has()
    return IsModelInCdimage(joaat(LK.STAND:format(0))) and IsModelInCdimage(joaat(LK.WHEEL:format(0)))
end

local function shownOf(state)
    return state.preview or (state.place and state.place.wheel)
end

local function standOf(place)
    return { x = place.x, y = place.y, z = place.z, heading = place.h or 0.0 }
end

local function keeps(state)
    return state.spin ~= nil or state.held == true or state.preview ~= nil
end

local Face = {}

LW.face = Face

local URL = ('nui://%s/web/wheel/face/index.html'):format(RESOURCE)
local RUNTIME = 'gg_cas_lw_dui'

local PAGE_WAIT = 400
local DRAW_WAIT = 600
local REDRAW_WAIT = 250

local IDLE_MS = 15000

local pages = {}
local owners = {}
local heldTxd = false
local runtime = nil
local made = 0

local function send(page, action, data)
    if page.dui then SendDuiMessage(page.dui, json.encode({ action = action, data = data or false })) end
end

local function holdDictionary()
    if not heldTxd then
        heldTxd = true
        RequestStreamedTextureDict(LK.TXD, false)
    end

    local giveUp = GetGameTimer() + 10000

    while not HasStreamedTextureDictLoaded(LK.TXD) and GetGameTimer() < giveUp do Wait(50) end

    return HasStreamedTextureDictLoaded(LK.TXD)
end

local function swap(page)
    if page.swapped or not page.drawn or not page.txn or not HasStreamedTextureDictLoaded(LK.TXD) then return end

    AddReplaceTexture(LK.TXD, LK.FACE_TEXTURE:format(page.pair), RUNTIME, page.txn)
    page.swapped = true
end

local function close(page)
    if page.swapped then RemoveReplaceTexture(LK.TXD, LK.FACE_TEXTURE:format(page.pair)) end
    if page.dui then DestroyDui(page.dui) end

    page.dui, page.txn, page.born, page.drawn, page.swapped, page.face, page.built = nil, nil, nil, nil, nil, nil, nil

    if pages[page.pair] == page then pages[page.pair] = nil end
end

local function open(page)
    holdDictionary()

    local dui = CreateDui(URL, LK.FACE_SIZE[1], LK.FACE_SIZE[2])

    if not dui then return false end

    page.dui = dui

    local giveUp = GetGameTimer() + 10000

    while page.dui == dui and not IsDuiAvailable(dui) and GetGameTimer() < giveUp do Wait(0) end

    if page.dui ~= dui then return false end

    if not IsDuiAvailable(dui) then
        close(page)

        return false
    end

    runtime = runtime or CreateRuntimeTxd(RUNTIME)

    made = made + 1
    page.txn = ('face_%02d_%d'):format(page.pair, made)

    CreateRuntimeTextureFromDuiHandle(runtime, page.txn, GetDuiHandle(dui))
    page.born = GetGameTimer()

    return true
end

local function warm(page, owner, face)
    page.warming = true

    local ok = page.dui ~= nil or open(page)

    while ok and page.owner == owner and page.dui and GetGameTimer() < (page.born or 0) + PAGE_WAIT do Wait(50) end

    ok = ok and page.owner == owner and page.dui ~= nil

    if ok then
        local body = face and json.encode(face)
        local drawn = page.drawn

        if body and body ~= page.face then
            page.built, page.face = face, body
            SendDuiMessage(page.dui, ('{"action":"face","data":%s}'):format(body))
            Wait(drawn and REDRAW_WAIT or DRAW_WAIT)
        elseif not drawn then
            Wait(DRAW_WAIT)
        end

        ok = page.owner == owner and page.dui ~= nil
    end

    if ok then
        page.drawn = true
        swap(page)
    end

    page.warming = nil

    return ok
end

local function pick(owner)
    local idle, unopened = nil, nil

    for pair = 1, LK.POOL do
        local page = pages[pair]

        if not page then
            unopened = unopened or pair
        elseif not page.owner and not page.warming and page.dui then
            if page.last == owner then return pair end

            idle = idle or pair
        end
    end

    return idle or unopened
end

function Face.claim(owner, face)
    local held = owners[owner]

    if held then
        local page = pages[held]

        while page and page.warming and page.owner == owner do Wait(50) end

        return owners[owner] or 0
    end

    local pair = pick(owner)

    if not pair then return 0 end

    local page = pages[pair]

    if not page then
        page = { pair = pair }
        pages[pair] = page

        if Face.beat then Face.beat.wake() end
    end

    page.owner, page.last, page.idle = owner, owner, nil
    page.prompt, page.rate = nil, nil
    owners[owner] = pair

    if warm(page, owner, face) then return pair end

    if owners[owner] == pair then owners[owner] = nil end

    if page.owner == owner then page.owner, page.idle = nil, GetGameTimer() end
    if not page.dui and pages[pair] == page then pages[pair] = nil end

    return 0
end

function Face.release(owner)
    local pair = owners[owner]

    owners[owner] = nil

    local page = pair and pages[pair]

    if page and page.owner == owner then
        page.owner, page.idle = nil, GetGameTimer()
        send(page, 'prompt', false)
        send(page, 'won', false)
        send(page, 'rate', 0)
        page.prompt, page.rate = nil, 0
    end
end

local RATES = { { 8.0, 30 }, { 20.0, 20 }, { 40.0, 10 } }
local FAR_RATE = 4

function Face.rateFor(distance)
    for _, step in ipairs(RATES) do
        if distance <= step[1] then return step[2] end
    end

    return FAR_RATE
end

function Face.rate(owner, fps)
    local page = pages[owners[owner] or 0]

    if not page or page.rate == fps then return end

    page.rate = fps
    send(page, 'rate', fps)
end

function Face.spin(owner, spin, elapsed)
    local page = pages[owners[owner] or 0]

    if not page or type(spin) ~= 'table' then return end

    local grab = type(spin.grab) == 'table' and tonumber(spin.grab.ms) or 0

    send(page, 'spin', { ms = tonumber(spin.ms) or LK.SPIN_MS, grab = grab, elapsed = tonumber(elapsed) or 0 })
end

function Face.free()
    local count = 0

    for pair = 1, LK.POOL do
        local page = pages[pair]

        if not page or (not page.owner and not page.warming) then count = count + 1 end
    end

    return count
end

function Face.vehicleName(model)
    if type(model) ~= 'string' or model == '' then return '' end

    local label = GetLabelText(GetDisplayNameFromVehicleModel(joaat(model)))

    if not label or label == '' or label == 'NULL' then return model end

    return label
end

local function itemPicture(name)
    local ok, url = pcall(function() return gg.items.image(name) end)
    return ok and type(url) == 'string' and url ~= '' and url or nil
end

local function pageIcon(icon)
    if type(icon) ~= 'string' then return '' end

    local item = icon:match('^item:(.+)$')

    if item then
        local url = itemPicture(item)

        return url and ('url:' .. url) or 'lib:box'
    end

    return icon
end

Face.pageIcon = pageIcon

local function slotText(slot)
    local text = LK.faceText(slot, Face.vehicleName)
    local own = type(slot.text) == 'string' and slot.text:match('%S')

    if text == '' or own or slot.kind ~= 'cash' then return text, false end

    return LK.money(slot.amount or 0), true
end

function Face.build(segments, look)
    local slots = {}

    look = look or {}

    for index, slot in ipairs(segments or {}) do
        local text, amount = slotText(slot)

        slots[index] = {
            text = text,
            icon = pageIcon(LK.faceIcon(slot)),
            size = slot.icon_size and slot.icon_size ~= 100 and slot.icon_size or nil,
            outline = slot.outline and slot.outline ~= 'wheel' and slot.outline or nil,
            outline_color = slot.outline_color and slot.outline_color ~= '' and slot.outline_color or nil,
            fill = slot.fill,
            ink = slot.ink ~= '' and slot.ink or nil,
            amount = amount or nil,
            gone = slot.gone or nil,
        }
    end

    return {
        slots = slots,
        hub = { logo = pageIcon(look.logo or LK.HUB_LOGO), size = look.logo_size, text = LK.hubText(look.text), fit = look.logo_fit },
        look = {
            design = look.design, picture = look.picture, a = look.a, b = look.b, ink = look.ink, ink_own = look.ink_own,
            light = look.light, dark = look.dark, upper = look.upper ~= false,
            fills = look.fills, back = look.back, back_panels = look.back_panels, brightness = look.brightness,
            band = look.band, band_color = look.band_color, hub = look.hub,
            font = look.font, amount_font = look.amount_font,
            icon_size = look.icon_size, outline = look.outline, outline_color = look.outline_color, outline_words = look.outline_words,
            motion = look.motion,
            chase = look.chase,
        },
        shares = look.shares,
        select = look.select,
    }
end

function Face.paint(owner, face)
    local page = pages[owners[owner] or 0]

    if not page or page.built == face then return end

    page.built = face

    local body = json.encode(face)

    if body == page.face then return end

    page.face = body
    if page.dui then SendDuiMessage(page.dui, ('{"action":"face","data":%s}'):format(body)) end
end

function Face.prompt(owner, prompt)
    local page = pages[owners[owner] or 0]

    if not page then return end

    local body = prompt and json.encode(prompt) or 'false'

    if body == page.prompt then return end

    page.prompt = body
    if page.dui then SendDuiMessage(page.dui, ('{"action":"prompt","data":%s}'):format(body)) end
end

function Face.won(owner, won)
    local page = pages[owners[owner] or 0]

    if page then send(page, 'won', won) end
end

local function darkness()
    local hour = GetClockHours() + GetClockMinutes() / 60
    local dark = hour >= 21 and 1 or hour < 5 and 1 or hour >= 19 and (hour - 19) / 2 or hour < 7 and (7 - hour) / 2 or 0

    return math.floor(dark * 10 + 0.5) / 10
end

-- Each face page once a second while any is open: idle ones closed, texture swaps, night light; parked (no thread)
-- while there is none.
local beat = 0

Face.beat = P.loop("Lucky wheel faces", function()
    if not next(pages) then return nil end

    local now = GetGameTimer()
    local dark = darkness()

    beat = beat + 1

    for _, page in pairs(pages) do
        if not page.owner and not page.warming and page.dui and page.idle and now - page.idle >= IDLE_MS then
            close(page)
        else
            swap(page)
        end

        if page.owner and page.dui and page.born then
            local young = now - page.born < 12000

            if page.face and (young or beat % 10 == 0) then
                SendDuiMessage(page.dui, ('{"action":"face","data":%s}'):format(page.face))
            end

            if young and page.prompt then SendDuiMessage(page.dui, ('{"action":"prompt","data":%s}'):format(page.prompt)) end
            if young and page.rate then send(page, 'rate', page.rate) end

            if young or page.night ~= dark then
                page.night = dark
                send(page, 'night', dark)
            end
        end
    end

    return 1000
end)

local Frame = {}

LW.frame = Frame

local RT = 'gg_cas_lw_rt'
local SIZE = 64
local RING_EDGE = 1.31 / 1.32
local TAU = math.pi * 2

local MAPS = {
    frame = { d = 'gg_lw_frame_%02d', n = 'gg_lw_frame_n_%02d', s = 'gg_lw_frame_s_%02d', e = 'gg_lw_frame_e_%02d' },
    over = { d = 'gg_lw_over_%02d', n = 'gg_lw_over_n_%02d', s = 'gg_lw_over_s_%02d' },
}
local GLOW = 'gg_lw_glow_%02d'

local rtTxd = nil
local textures = {}
local painted = {}
local wanted = {}
local requested = {}
local swapped = {}
local keys = setmetatable({}, { __mode = 'k' })

local function byte(value) return math.max(0, math.min(255, math.floor(value + 0.5))) end

local function rgb(hex)
    local r, g, b = tostring(hex):match('^#(%x%x)(%x%x)(%x%x)$')

    return { tonumber(r or 'ff', 16), tonumber(g or 'ff', 16), tonumber(b or 'ff', 16) }
end

local function hue(h)
    local k = (h % 1) * 6
    local f = k - math.floor(k)
    local i = math.floor(k)
    local q, t = 255 * (1 - f), 255 * f

    if i == 0 then return 255, t, 0 end
    if i == 1 then return q, 255, 0 end
    if i == 2 then return 0, 255, t end
    if i == 3 then return 0, q, 255 end
    if i == 4 then return t, 0, 255 end

    return 255, 0, q
end

local function sampler(fill)
    if fill.kind == 'off' then return function() return 0, 0, 0, 0 end end

    if fill.kind == 'rainbow' then
        return function(x, z)
            local r, g, b = hue((math.atan(x, z) % TAU) / TAU)

            return r, g, b, 255
        end
    end

    local a = rgb(fill.a)

    if fill.kind ~= 'round' and fill.kind ~= 'across' then return function() return a[1], a[2], a[3], 255 end end

    local b = rgb(fill.b)
    local share

    if fill.kind == 'across' then
        local angle = math.rad(tonumber(fill.angle) or 90)
        local sx, sz = math.sin(angle), math.cos(angle)

        share = function(x, z) return math.max(0, math.min(1, 0.5 + (x * sx + z * sz) / (2 * RING_EDGE))) end
    else
        share = function(x, z) return (1 - math.cos(math.atan(x, z))) / 2 end
    end

    return function(x, z)
        local k = share(x, z)

        return a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k, a[3] + (b[3] - a[3]) * k, 255
    end
end

local function texture(name)
    local tex = textures[name]

    if tex then return tex end

    rtTxd = rtTxd or CreateRuntimeTxd(RT)

    local handle = CreateRuntimeTexture(rtTxd, name, SIZE, SIZE)
    local pitch = GetRuntimeTexturePitch(handle)

    if not pitch or pitch < SIZE * 4 then pitch = SIZE * 4 end

    tex = { handle = handle, pad = string.rep('\0', pitch - SIZE * 4) }
    textures[name] = tex

    return tex
end

local function draw(name, fill)
    local tex = texture(name)
    local color = sampler(fill)
    local rows = {}

    for row = 1, SIZE do
        local z = 1 - (row - 0.5) / SIZE * 2
        local line = {}

        for column = 1, SIZE do
            local r, g, b, alpha = color((column - 0.5) / SIZE * 2 - 1, z)

            line[column] = string.char(byte(b), byte(g), byte(r), alpha)
        end

        rows[row] = table.concat(line) .. tex.pad
    end

    local data = table.concat(rows)

    if not SetRuntimeTextureArgbData(tex.handle, data, #data) then
        local stride = SIZE * 4 + #tex.pad

        for y = 0, SIZE - 1 do
            for x = 0, SIZE - 1 do
                local b, g, r, alpha = data:byte(y * stride + x * 4 + 1, y * stride + x * 4 + 4)

                SetRuntimeTexturePixel(tex.handle, x, y, r, g, b, alpha)
            end
        end
    end

    CommitRuntimeTexture(tex.handle)
end

local function swapTexture(name, from, source)
    AddReplaceTexture(LK.TXD, name, from, source)
    swapped[name] = true
end

local function unswap(name)
    if not swapped[name] then return end

    RemoveReplaceTexture(LK.TXD, name)
    swapped[name] = nil
end

local function ready(dictionary)
    if not requested[dictionary] then
        RequestStreamedTextureDict(dictionary, false)
        requested[dictionary] = true
    end

    return HasStreamedTextureDictLoaded(dictionary)
end

local function tidy()
    local used = {}

    for _, list in pairs(wanted) do
        for dictionary in pairs(list) do used[dictionary] = true end
    end

    for dictionary in pairs(requested) do
        if not used[dictionary] then
            SetStreamedTextureDictAsNoLongerNeeded(dictionary)
            requested[dictionary] = nil
        end
    end
end

local function frameKey(look)
    local key = keys[look]

    if not key then
        key = json.encode({ look.frame, look.lights })
        keys[look] = key
    end

    return key
end

function Frame.paint(pair, look)
    if pair < 1 or type(look) ~= 'table' or type(look.frame) ~= 'table' or type(look.lights) ~= 'table' then return end

    local key = frameKey(look)

    if painted[pair] == key or not HasStreamedTextureDictLoaded(LK.TXD) then return end

    local frame, lights = look.frame, look.lights
    local finish = 'gg_lw_m_' .. frame.finish
    local pattern = frame.pattern and ('gg_lw_m_' .. frame.pattern) or nil

    wanted[pair] = { [finish] = true }

    if pattern then wanted[pair][pattern] = true end

    local loaded = ready(finish)

    if pattern then loaded = ready(pattern) and loaded end

    if not loaded then return end

    if frame.finish == 'paint' then
        local name = ('paint_%02d'):format(pair)

        draw(name, frame.fill or { kind = 'solid', a = '#9e1218' })
        swapTexture(MAPS.frame.d:format(pair), RT, name)
    else
        swapTexture(MAPS.frame.d:format(pair), finish, finish .. '_d')
    end

    for _, map in ipairs({ 'n', 's', 'e' }) do swapTexture(MAPS.frame[map]:format(pair), finish, finish .. '_' .. map) end

    for _, map in ipairs({ 'd', 'n', 's' }) do
        local name = MAPS.over[map]:format(pair)

        if pattern then swapTexture(name, pattern, pattern .. '_' .. map) else unswap(name) end
    end

    if lights.kind == 'solid' and lights.a == LK.LIGHT_STOCK then
        unswap(GLOW:format(pair))
    else
        local name = ('glow_%02d'):format(pair)

        draw(name, lights)
        swapTexture(GLOW:format(pair), RT, name)
    end

    painted[pair] = key
    tidy()
end

local faces = setmetatable({}, { __mode = 'k' })
local FACE_REBUILD_MS = 30000

if settings and settings.generic and settings.generic.onChange then
    settings.generic.onChange(function()
        for wheel in pairs(faces) do faces[wheel] = nil end
    end)
end

local function faceOf(wheel)
    local entry = faces[wheel]
    local now = GetGameTimer()

    if not entry or now - entry.at > FACE_REBUILD_MS then
        local list, _, look = LK.faceOf(wheel)

        entry = { face = Face.build(list, look), look = look, at = now }
        faces[wheel] = entry
    end

    return entry
end

function LW.paint(state)
    local pair = state.pair or 0
    local shown = shownOf(state)

    if pair < 1 or not shown then return end

    local entry = faceOf(shown)

    Face.paint(state.place.id, entry.face)
    Frame.paint(pair, entry.look)
end

local function count(shown)
    local segments = shown and shown.segments

    return math.max(LK.MIN_SLOTS, math.min(LK.MAX_SLOTS, type(segments) == 'table' and #segments or 0))
end

local function byChance(shown)
    return shown ~= nil and type(shown.lucky) == 'table' and shown.lucky.slot_width == 'chance'
end

function LW.keyOf(state)
    local shown = shownOf(state)

    return ('lucky:%d:%s'):format(state.pair or 0, byChance(shown) and 'chance' or tostring(count(shown)))
end

function LW.build(state)
    local place = state.place
    local pair = state.pair or 0
    local at = standOf(place)
    local base = P.object(LK.STAND:format(pair), vector3(at.x, at.y, at.z), at.heading)

    if not base then return false end

    local hub = LK.hub(at)
    local wheel = P.object(LK.WHEEL:format(pair), hub, at.heading)

    if not wheel then
        P.delete(base)

        return false
    end

    state.base, state.wheel = base, wheel
    state.axle, state.centre, state.hinge = hub, hub, hub

    local shown = shownOf(state)

    if not byChance(shown) then
        local hash = P.load(LK.RING:format(count(shown)))

        if hash then
            local ring = CreateObjectNoOffset(hash, hub.x, hub.y, hub.z, false, false, false)

            AttachEntityToEntity(ring, wheel, 0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, false, false, false, false, 2, true)
            SetModelAsNoLongerNeeded(hash)

            state.ring = ring
        end
    end

    local pivot = LK.offset(at, LK.PIVOT.x, LK.PIVOT.y, LK.PIVOT.z)

    state.lwPointer = P.object(LK.POINTER:format(pair), pivot, at.heading)
    state.lwSwing = { angle = 0.0, speed = 0.0 }

    if state.lwPointer then SetEntityRotation(state.lwPointer, 0.0, 0.0, at.heading, 2, false) end

    return true
end

function LW.clear(state)
    P.delete(state.ring)
    P.delete(state.lwPointer)

    state.ring, state.lwPointer = nil, nil
end

function LW.pose(state, angle)
    if state.wheel and DoesEntityExist(state.wheel) then
        SetEntityRotation(state.wheel, 0.0, LK.fold(-angle), state.place.h or 0.0, 2, false)
    end
end

local function rebuild(state)
    if casino.wheels and casino.wheels.rebuild then casino.wheels.rebuild(state.place.id) end
end

local function lucky()
    local list = {}

    for _, state in pairs(casino.wheels and casino.wheels.each and casino.wheels.each() or {}) do
        if state.plan and state.plan.type == 'lucky' and state.centre then list[#list + 1] = state end
    end

    return list
end

function LW.release(state)
    Face.release(state.place.id)
    state.pair = 0
end

local function drop(state)
    LW.release(state)
    rebuild(state)
end

function LW.claim(state)
    local shown = shownOf(state)

    state.pair = Face.claim(state.place.id, shown and faceOf(shown).face or nil)

    if state.pair > 0 then
        LW.paint(state)

        local spin = state.spin
        local elapsed = spin and spin.start and GetGameTimer() - spin.start

        if elapsed and elapsed < (tonumber(spin.ms) or LK.SPIN_MS) then Face.spin(state.place.id, spin, elapsed) end
    end

    return state.pair
end

local function farthest(me, except)
    local far, farDistance = nil, -1.0

    for _, state in ipairs(lucky()) do
        if state ~= except and (state.pair or 0) > 0 and not keeps(state) then
            local distance = #(me - state.centre)

            if distance > farDistance then far, farDistance = state, distance end
        end
    end

    return far
end

function LW.ensure(state)
    if (state.pair or 0) > 0 then return true end

    if Face.free() == 0 then
        local far = farthest(casino.here(), state)

        if not far then return false end

        drop(far)
    end

    if LW.claim(state) == 0 then return false end

    rebuild(state)

    return true
end

local function rebalance()
    local me = casino.here()
    local list = lucky()

    table.sort(list, function(a, b) return #(me - a.centre) < #(me - b.centre) end)
    for rank, state in ipairs(list) do
        if (state.pair or 0) == 0 and rank <= LK.POOL then
            local pair = LW.claim(state)

            if pair == 0 then
                for back = #list, LK.POOL + 1, -1 do
                    local other = list[back]

                    if (other.pair or 0) > 0 and not keeps(other) then
                        drop(other)
                        pair = LW.claim(state)
                        break
                    end
                end
            end

            if pair > 0 then rebuild(state) end
        end

        LW.paint(state)

        if (state.pair or 0) > 0 then Face.rate(state.place.id, Face.rateFor(#(me - state.centre))) end
    end
end

-- Which lucky wheels hold a face page, once a second while a casino piece is drawn here or a face is held; parked
-- (no thread) otherwise.
P.loop("Lucky wheel pages", function()
    if not P.anyDrawn() and not next(owners) then return nil end

    local ok, err = pcall(rebalance)

    if not ok then gg.print.error(('Lucky wheel faces: %s'):format(tostring(err))) end

    return 1000
end, true)

local SWING = LK.SWING
local HEIGHT = LK.PIVOT.z - LK.HUB.z
local REACH = 9.0
local STEP = 1.0 / 60.0

local function pegsOf(state)
    local shown = shownOf(state)

    if state.pegsFor == shown and state.pegAngles then return state.pegAngles end

    local list = {}

    for index, wedge in ipairs(W.wedges(shown or {})) do list[index] = wedge.from end

    state.pegsFor, state.pegAngles = shown, list

    return list
end

local function bounds(list, roll, at)
    local lo, hi = -SWING.MAX, SWING.MAX

    for _, angle in ipairs(list) do
        local phi = LK.fold(angle + roll)

        if phi > -REACH and phi < REACH then
            local r = math.rad(phi)
            local x, z = SWING.PEGS * math.sin(r), SWING.PEGS * math.cos(r) - HEIGHT
            local d = math.sqrt(x * x + z * z)

            if d < SWING.LENGTH + SWING.CLEAR then
                local toward = math.deg(math.atan(x, -z))
                local edge = math.sqrt(d * d - SWING.CLEAR * SWING.CLEAR) <= SWING.LENGTH
                    and math.deg(math.asin(SWING.CLEAR / d))
                    or math.deg(math.acos((SWING.LENGTH ^ 2 + d * d - SWING.CLEAR ^ 2) / (2 * SWING.LENGTH * d)))

                if toward > at then hi = math.min(hi, toward - edge) else lo = math.max(lo, toward + edge) end
            end
        end
    end

    if lo > hi then
        local between = (lo + hi) / 2

        lo, hi = between, between
    end

    return lo, hi
end

local function stepBlade(s, lo, hi, dt, still)
    if not still and (s.angle > hi or s.angle < lo) then
        local pushed = math.max(lo, math.min(hi, s.angle))

        s.speed = math.max(-SWING.FLING, math.min(SWING.FLING, (pushed - s.angle) / dt))
        s.angle = pushed
    end

    local left = dt

    while left > 0 do
        local h = math.min(STEP, left)
        local before = s.angle

        s.speed = s.speed - (SWING.SPRING * s.angle + SWING.DAMP * s.speed) * h
        s.angle = s.angle + s.speed * h

        if s.angle > hi and before <= hi then
            s.angle, s.speed = hi, math.min(0.0, s.speed)
        elseif s.angle < lo and before >= lo then
            s.angle, s.speed = lo, math.max(0.0, s.speed)
        end

        left = left - h
    end
end

function LW.swing(state, dt)
    local pointer = state.lwPointer

    if not pointer or not DoesEntityExist(pointer) then return false end

    local s = state.lwSwing or { angle = 0.0, speed = 0.0 }

    state.lwSwing = s

    local still = state.spin == nil and state.nudge == nil
    local lo, hi = bounds(pegsOf(state), -(state.angle or 0.0), still and 0.0 or s.angle)

    if still and math.abs(s.speed) < 0.5 and (s.angle > hi or s.angle < lo) then s.angle = math.max(lo, math.min(hi, s.angle)) end

    stepBlade(s, lo, hi, math.max(0.001, math.min(0.1, dt)), still)

    local rest = math.max(lo, math.min(hi, 0.0))
    local settled = still and math.abs(s.speed) < 0.5 and math.abs(s.angle - rest) < 0.05

    if settled then s.angle, s.speed = rest, 0.0 end

    SetEntityRotation(pointer, 0.0, -s.angle, state.place.h or 0.0, 2, false)

    return not settled
end

local function me()
    return GetPlayerServerId(PlayerId())
end

local function notify(text, status)
    pcall(gg.display.notify, { title = LK.L('title'), msg = text, status = status or 'info', timeout = 6000 })
end

function LW.winSound(shown, index, kind)
    local segment = shown and type(shown.segments) == 'table' and shown.segments[index]
    local face = segment and type(segment.face) == 'table' and segment.face or {}
    local sound = face.sound or 'auto'

    if sound == 'none' then return nil end

    if sound ~= 'auto' and sound ~= '' then
        local name = LK.PLAY_SOUND[sound] or sound

        if LK.GAME_SOUNDS[name] then return name end
    end

    kind = kind or (segment and segment.kind)

    return LK.AUTO_SOUND[kind == 'money' and 'cash' or kind]
end

function LW.hears()
    if IsPauseMenuActive() then return false end

    local A = casino.machineAudio

    return not (A and A.muted and A.muted())
end

function LW.spinStart(state, elapsed)
    if not LW.hears() or (tonumber(elapsed) or 0) >= LK.JOIN_QUIET_MS then return false end

    local at = state.centre

    PlaySoundFromCoord(-1, 'Spin_Start', at.x, at.y, at.z, LK.SOUNDS, false, 25, false)

    return true
end

local TICK_MS = 150

function LW.pegsPassed(state, before, after)
    local turned = LK.fold(after - before)

    if turned == 0 then return 0 end

    local count = 0

    for _, peg in ipairs(pegsOf(state)) do
        local was = LK.fold(peg - before)
        local now = was - turned

        if (turned > 0 and was > 0 and now <= 0) or (turned < 0 and was < 0 and now >= 0) then count = count + 1 end
    end

    return count
end

function LW.tickStop(state)
    if state.tickId then
        StopSound(state.tickId)
        ReleaseSoundId(state.tickId)
    end

    state.tickId, state.tickMark = nil, nil
end

function LW.tick(state, angle, speed)
    local before = state.tickAngle

    state.tickAngle = angle

    if before == nil then return 0 end

    local passed = LW.pegsPassed(state, before, angle)

    if passed == 0 then return 0 end

    if not LW.hears() then
        LW.tickStop(state)

        return passed
    end

    if state.tickId then
        StopSound(state.tickId)
    else
        local id = GetSoundId()

        if not id or id == -1 then return passed end

        state.tickId = id
    end

    local id, at, mark = state.tickId, state.centre, {}

    state.tickMark = mark
    PlaySoundFromCoord(id, 'Spin_Single_Ticks', at.x, at.y, at.z, LK.SOUNDS, false, 25, false)
    SetVariableOnSound(id, 'spinSpeed', math.max(0.0, math.min(1.0, tonumber(speed) or 1.0)))

    SetTimeout(TICK_MS, function()
        if state.tickMark == mark then LW.tickStop(state) end
    end)

    return passed
end

function LW.boost(state, boost)
    local shown = shownOf(state)
    local segment = shown and shown.segments and shown.segments[boost.segment]

    if segment then Face.won(state.place.id, { title = '', prize = ('%s x%d'):format(segment.label or '', boost.mult or 2), ms = 3000 }) end
end

function LW.landed(state, placeId, result)
    local mine = result.by == me()
    local inner = type(result.inner) == 'table' and result.inner or nil
    local nothing = result.kind == 'nothing'

    if state then
        local sound = LW.winSound(shownOf(state), result.segment, inner and 'mystery' or result.kind)

        if sound and LW.hears() and #(casino.here() - state.centre) < 30.0 then
            PlaySoundFromCoord(-1, sound, state.centre.x, state.centre.y, state.centre.z, LK.SOUNDS, false, 25, false)
        end
    end

    local title = mine and LK.L('hub_you_won') or LK.L('hub_landed')

    if result.failed then
        Face.won(placeId, { title = LK.L('hub_landed'), prize = result.label or '', ms = 5000 })

        return
    end

    if nothing then
        if mine then
            Face.won(placeId, { title = '', prize = LK.L('hub_no_luck'), ms = 5000 })
            notify(LK.L('won_nothing'), 'info')
        end

        return
    end

    if result.kind == 'respin' then
        Face.won(placeId, { title = title, prize = result.label or LK.L('auto_respin'), ms = 4000 })

        return
    end

    if inner then
        Face.won(placeId, { title = LK.L('auto_mystery'), prize = '?', ms = W.REVEAL_MS })

        SetTimeout(W.REVEAL_MS, function()
            Face.won(placeId, { title = title, prize = inner.label or '', ms = 7000 })

            if mine then notify(LK.L('won_mystery', { message = LK.L('won_custom', { prize = inner.label or '' }) }), 'success') end
        end)

        return
    end

    Face.won(placeId, { title = title, prize = result.label or '', ms = mine and 7000 or 5000 })

    if mine then notify(LK.L('won_custom', { prize = result.label or '' }), 'success') end
end

local oddsOpen = false
local ODDS_BACK = 202
local ODDS_PAUSE = 200
local ODDS_WALK = 6.0

local function percentOf(chance)
    local pct = chance * 100

    if pct >= 10 then return ('%d%%'):format(math.floor(pct + 0.5)) end
    if pct >= 1 then return ('%.1f%%'):format(pct) end
    if pct >= 0.01 then return ('%.2f%%'):format(pct) end

    return '<0.01%'
end

local function slotPaint(list, look, k)
    local n = #list
    local fill = LK.activeFill(list[k] and list[k].fill)
    local fills = look.fills or {}
    local between = n > 1 and n % 2 == 1 and k == n
    local first = between or k % 2 == 1

    fill = fill or (first and fills.a or not first and fills.b) or fills.all

    if not fill then
        local color = first and look.a or look.b

        return type(color) == 'string' and color ~= '' and { color = color } or nil
    end

    local swatch = { color = fill.color ~= '' and fill.color or nil }

    if fill.type == 'gradient' then
        swatch.color2, swatch.angle = fill.color2 ~= '' and fill.color2 or nil, fill.style == 'linear' and fill.angle or nil
    elseif fill.type == 'material' and type(fill.map) == 'string' and fill.map:match('^[%w_]+$') then
        local tint = LK.MATERIAL_TINTS[fill.map]

        if not swatch.color and type(tint) == 'string' and tint ~= '' then swatch.color = tint end
    elseif fill.type == 'picture' and fill.picture ~= '' then
        swatch.picture, swatch.dim = fill.picture, (tonumber(fill.dim) or 0) > 0 and fill.dim or nil
    end

    return swatch
end

function LW.oddsRows(wheel)
    local total = 0
    local list, _, look = LK.faceOf(wheel)

    local function weightOf(segment)
        return segment.gone and 0 or math.max(0, tonumber(segment.weight) or 0)
    end

    for _, segment in ipairs(wheel.segments) do total = total + weightOf(segment) end

    local rows, byKey = {}, {}

    for index, segment in ipairs(wheel.segments) do
        local label = tostring(segment.label or '?')
        local key = ('%s|%s'):format(label, tostring(segment.kind or ''))
        local row = byKey[key]

        if not row then
            local icon = pageIcon(LK.faceIcon(list[index] or LK.slotOf(segment)))

            row = { label = label, weight = 0, gone = true, order = index, icon = icon ~= '' and icon or nil, swatch = slotPaint(list, look or {}, index) }
            byKey[key] = row
            rows[#rows + 1] = row
        end

        row.weight = row.weight + weightOf(segment)
        row.gone = row.gone and segment.gone == true

        if tonumber(segment.left) then row.left = (row.left or 0) + math.max(0, math.floor(tonumber(segment.left))) end
    end

    local most = 0

    for _, row in ipairs(rows) do
        row.chance = total > 0 and row.weight / total or 0
        if row.chance > most then most = row.chance end
    end

    local function rank(row)
        if row.gone then return 2 end
        if row.chance <= 0 then return 1 end

        return 0
    end

    table.sort(rows, function(a, b)
        local ra, rb = rank(a), rank(b)

        if ra ~= rb then return ra < rb end
        if ra == 0 and a.chance ~= b.chance then return a.chance < b.chance end

        return a.order < b.order
    end)

    local out = {}

    for index, row in ipairs(rows) do
        local entry = { label = row.label, share = most > 0 and row.chance / most or 0, icon = row.icon, swatch = row.swatch }

        if row.gone then
            entry.chance, entry.gone = lang:get('wheel_odds_gone'), true
        elseif row.chance <= 0 then
            entry.chance, entry.never = lang:get('wheel_odds_never'), true
        else
            local n = 1 / row.chance
            local shown = n < 9.95 and ('%.1f'):format(n):gsub('%.0$', '') or LK.grouped(casino.odds.oneIn(row.chance))

            entry.chance = lang:get('wheel_odds_one_in', shown)
            entry.pct = percentOf(row.chance)
        end

        if row.left and not row.gone then entry.left = lang:get('wheel_odds_left', row.left) end

        out[index] = entry
    end

    return out
end

function LW.odds(wheel)
    if type(wheel) ~= 'table' or type(wheel.segments) ~= 'table' then return end
    if oddsOpen or IsNuiFocused() then return end

    local price = tonumber(wheel.price) or 0
    local ret = tonumber(wheel.ret) or 0

    oddsOpen = true

    SendNUIMessage({
        action = 'odds:open',
        data = {
            kick = lang:get('wheel_odds_head'),
            title = wheel.label or LK.L('title'),
            rows = LW.oddsRows(wheel),
            foot = price > 0 and ret > 0 and lang:get('wheel_odds_return', math.floor(ret * 100 + 0.5)) or nil,
            key = LW.keyLabel('odds'),
            words = { close = lang:get('counter_close') },
        },
    })

    SetNuiFocus(true, true)

    local from = GetEntityCoords(PlayerPedId())

    CreateThread(function()
        while oddsOpen do
            DisableControlAction(0, ODDS_PAUSE, true)

            if IsControlJustPressed(0, ODDS_BACK) or IsDisabledControlJustPressed(0, ODDS_PAUSE)
                or #(GetEntityCoords(PlayerPedId()) - from) > ODDS_WALK then
                LW.closeOdds()
            end

            Wait(0)
        end
    end)
end

function LW.closeOdds()
    if not oddsOpen then return end

    oddsOpen = false

    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'odds:close' })
end

RegisterNUICallback('odds_close', function(_, cb)
    cb({ ok = true })

    if oddsOpen then SetNuiFocus(false, false) end

    oddsOpen = false
end)

local KEYS = {
    spin = { command = 'gg_casino_wheel_use', setting = 'spin_key', fallback = 'E', words = 'key_use' },
    odds = { command = 'gg_casino_wheel_odds', setting = 'odds_key', fallback = 'G', words = 'key_odds' },
}

local pressed = false
local oddsPressed = false
local commands = {}
local registered = {}

local function keyOf(which)
    local s = cfg and cfg.settings and cfg.settings.wheels
    local key = s and s[KEYS[which].setting]

    key = type(key) == 'string' and key:upper():gsub('%s+', '') or ''

    return key:match('^[%w_]+$') and key or KEYS[which].fallback
end

local function bind(which)
    local spec = KEYS[which]
    local key = keyOf(which)
    local command = key == spec.fallback and spec.command or ('%s_%s'):format(spec.command, key:lower())

    commands[which] = command

    if registered[command] then return command end

    registered[command] = true

    RegisterCommand(command, function()
        if LocalPlayer.state.ggTool or commands[which] ~= command then return end

        if which == 'spin' then pressed = true else oddsPressed = true end
    end, false)

    RegisterKeyMapping(command, LK.L(spec.words), 'keyboard', key)

    return command
end

bind('spin')
bind('odds')

function LW.took()
    local was = pressed

    pressed = false

    return was
end

function LW.clearPress()
    pressed = false
end

function LW.keyLabel(which)
    which = KEYS[which] and which or 'spin'

    local command = bind(which)
    local fallback = keyOf(which)

    if casino.keys and casino.keys.cap then return casino.keys.cap(joaat(command) | 0x80000000, fallback) end

    return fallback
end

function LW.useTarget()
    local s = cfg and cfg.settings and cfg.settings.wheels

    if not s or s.interact ~= 'target' then return false end

    local status = gg.bridge_status and gg.bridge_status.target

    return status ~= nil and not status.stub
end

local function priceOf(price, pay, item)
    if pay == 'cash' or pay == 'bank' then return LK.money(price) end
    if pay == 'item' then return LK.prizeName({ kind = 'item', item = item, amount = price }) end

    return LK.L(tonumber(price) == 1 and 'auto_chip' or 'auto_chips', { amount = LK.grouped(price) })
end

LW.priceOf = priceOf

local function basePrompt(status, targeted)
    local rows = targeted and {} or {
        { key = LW.keyLabel('spin'), text = LK.L('hint_spin') },
        { key = LW.keyLabel('odds'), text = LK.L('hint_odds') },
    }

    if not status then return { rows = rows, line = targeted and LK.L('hint_target') or nil } end

    if status.busy then return { rows = {}, line = LK.L('hint_busy'), tone = 'muted' } end
    if status.closed then return { rows = {}, line = LK.L('hint_closed'), tone = 'muted' } end
    if status.soldout then
        return { rows = targeted and {} or { rows[2] }, line = status.why or LK.L('hint_sold_out'), tone = 'muted' }
    end
    if status.limit then
        local line = status.wait and status.wait ~= '' and LK.L('hint_limit', { time = status.wait }) or lang:get('wheel_hub_limit')

        return { rows = {}, line = line, tone = 'muted' }
    end

    if status.wait and not status.free and not status.price then
        local wait = LK.L('hint_wait', { time = status.wait })

        return { rows = {}, line = status.spent and (LK.L('hint_spent') .. '. ' .. wait) or wait, tone = 'muted' }
    end

    local line = nil

    if status.again then
        line = LK.L('hint_again')
    elseif status.free then
        line = targeted and LK.L('hint_target_free') or LK.L('hint_free')
    elseif status.price then
        line = LK.L(targeted and 'hint_target_price' or 'hint_price', { price = priceOf(status.price, status.pay, status.item) })
    elseif targeted then
        line = LK.L('hint_target')
    end

    return { rows = rows, line = line, tone = status.free and 'free' or nil }
end

local function idlePrompt(status, targeted)
    return basePrompt(status, targeted)
end

LW.idlePrompt = idlePrompt

function LW.say(placeId, content)
    Face.prompt(placeId, content)
end

local near = nil

local function say(entry, content)
    if entry then LW.say(entry.id, content) end
end

local function ask(entry, targeted)
    entry.askedAt = GetGameTimer()

    gg.rpc.callAsync("wheel:status", function(status)
        if near ~= entry or (casino.wheelSpin and casino.wheelSpin.busy()) then return end

        entry.status = type(status) == 'table' and status or nil

        if entry.busyUntil and entry.busyUntil > GetGameTimer() and entry.status then entry.status.busy = true end

        say(entry, idlePrompt(entry.status, targeted))
    end, entry.id)
end

local function usable(ped)
    if IsPedInAnyVehicle(ped, false) or IsEntityDead(ped) then return nil end

    local at = GetEntityCoords(ped)
    local best, bestDistance = nil, 4.0

    for _, state in ipairs(lucky()) do
        if state.base and DoesEntityExist(state.base) then
            local distance = #(at - vector3(state.place.x, state.place.y, state.place.z))

            if distance < bestDistance then best, bestDistance = state, distance end
        end
    end

    if not best then return nil end

    local front = LK.front(standOf(best.place), 1.0)

    if #(vector2(at.x, at.y) - vector2(front.x, front.y)) > LK.USE_RANGE then return nil end
    if math.abs(at.z - (best.place.z + 1.0)) > 1.5 then return nil end

    return best
end

local function leave()
    if near then say(near, nil) end

    near = nil
end

local AWAY_SLEEP = 1500

CreateThread(function()
    while true do
        local sleep = 500
        local spin = casino.wheelSpin

        bind('spin')
        bind('odds')

        -- No casino piece drawn here, so no wheel to stand at: look again in AWAY_SLEEP.
        if not near and not P.anyDrawn() then
            pressed, oddsPressed = false, false
            sleep = AWAY_SLEEP
        elseif spin and spin.busy() then
            near = nil
            pressed, oddsPressed = false, false
        elseif LocalPlayer.state.ggTool then
            leave()
            pressed, oddsPressed = false, false
        else
            local state = usable(PlayerPedId())
            local targeted = LW.useTarget()

            if oddsPressed then
                oddsPressed = false

                if oddsOpen then LW.closeOdds() elseif state then LW.odds(shownOf(state)) end
            end

            if state and state.spin then
                if near and near.state ~= state then say(near, nil) end

                near = nil
                pressed = false
            elseif state then
                sleep = 50

                if not near or near.state ~= state then
                    leave()

                    near = { state = state, id = state.place.id }
                    say(near, idlePrompt(nil, targeted))
                    ask(near, targeted)
                elseif GetGameTimer() - (near.askedAt or 0) > 20000 or (near.busyUntil and GetGameTimer() > near.busyUntil) then
                    near.busyUntil = nil
                    ask(near, targeted)
                end

                local status = near.status

                if LW.took() and not targeted and not (status and (status.busy or status.closed)) and spin then
                    spin.start(state.place.id)
                end
            else
                leave()
                pressed, oddsPressed = false, false
            end
        end

        Wait(sleep)
    end
end)

RegisterNetEvent('gg_casino:wheel:ready', function(placeId, by)
    if not near or near.id ~= tonumber(placeId) or by == me() then return end

    near.busyUntil = GetGameTimer() + 4000

    if near.status then near.status.busy = true end

    say(near, idlePrompt(near.status or { busy = true }, LW.useTarget()))
end)

RegisterNetEvent('gg_casino:wheel:free', function(placeId)
    if near and near.id == tonumber(placeId) then near.askedAt = 0 end
end)

local blips = {}
local blipKey = nil

local function refreshBlips()
    local list, parts = {}, {}

    for id, place in pairs(P.each()) do
        local wheel = place.kind == 'prize_wheel' and place.wheel or nil
        local blip = wheel and type(wheel.blip) == 'table' and not wheel.off and wheel.blip or nil

        if blip then
            list[#list + 1] = { id = id, place = place, blip = blip, label = tostring(wheel.label or LK.L('title')) }
            parts[#parts + 1] = ('%s:%.1f:%.1f:%s:%s:%s'):format(tostring(id), place.x, place.y, list[#list].label, tostring(blip.sprite), tostring(blip.color))
        end
    end

    table.sort(parts)

    local key = table.concat(parts, '|')

    if key == blipKey then return end

    blipKey = key

    for id, handle in pairs(blips) do
        if DoesBlipExist(handle) then RemoveBlip(handle) end

        blips[id] = nil
    end

    for _, entry in ipairs(list) do
        local handle = AddBlipForCoord(entry.place.x, entry.place.y, entry.place.z)

        SetBlipSprite(handle, tonumber(entry.blip.sprite) or 681)
        SetBlipColour(handle, tonumber(entry.blip.color) or 5)
        SetBlipScale(handle, 0.8)
        SetBlipAsShortRange(handle, true)
        BeginTextCommandSetBlipName('STRING')
        AddTextComponentSubstringPlayerName(entry.label)
        EndTextCommandSetBlipName(handle)

        blips[entry.id] = handle
    end
end

CreateThread(function()
    while true do
        local ok, err = pcall(refreshBlips)

        if not ok then gg.print.error(('Wheel blips: %s'):format(tostring(err))) end

        Wait(5000)
    end
end)

local function names(segments)
    local out = {}

    for index, slot in ipairs(segments) do
        out[index] = slot.kind == 'nothing' and LK.L('hub_no_luck') or LK.prizeName(slot, Face.vehicleName)
    end

    return out
end

local function rowPrompt(row)
    local line, tone = nil, nil

    if row.daily ~= false then
        line, tone = LK.L('hint_free'), 'free'
    elseif row.paid == true and row.account == 'item' then
        local item = type(row.pay_item) == 'string' and row.pay_item:match('^%s*(.-)%s*$') or ''

        line = LK.L('hint_price', { price = priceOf(math.max(1, math.floor(tonumber(row.pay_count) or 1)), 'item', item ~= '' and item or nil) })
    elseif row.paid == true then
        line = LK.L('hint_price', { price = priceOf(math.max(0, math.floor(tonumber(row.price) or 0)), row.account) })
    end

    return { rows = { { key = 'E', text = LK.L('hint_spin') } }, line = line, tone = tone }
end

local designing = nil

local function logoWords()
    local words = { say = LK.L('logo_space') }

    for _, side in ipairs({ 'all', 'lr', 'tb', 'left', 'right', 'top', 'bottom', 'and' }) do
        words[side] = LK.L('logo_where_' .. side)
    end

    return words
end

local function faceData(row)
    row = type(row) == 'table' and row or {}

    local segments = LK.segments(row.slots)
    local look = LK.look(row)

    look.shares = row.slot_width == 'chance' and LK.shares(segments) or nil

    local weights = {}

    for index, slot in ipairs(segments) do weights[index] = slot.weight end

    return {
        face = Face.build(segments, look),
        frame = look.frame,
        lights = look.lights,
        names = names(segments),
        weights = weights,
        prompt = rowPrompt(row),
        won = LK.L('hub_you_won'),
        landed = LK.L('hub_landed'),
        logo = logoWords(),
    }
end

LW.faceData = faceData

settings.rowAction('designer_face', function(row, done)
    row = type(row) == 'table' and row or {}
    designing = row

    done(true, faceData(row))
end)

local logoAsks, logoAsked = {}, 0

RegisterNUICallback('wheel_logo', function(data, cb)
    cb({})

    local id = type(data) == 'table' and tonumber(data.id) or nil
    local waiting = id and logoAsks[id]

    if not waiting then return end

    logoAsks[id] = nil
    waiting(data)
end)

local function measureLogo(spec, answer)
    logoAsked = logoAsked + 1

    local id = logoAsked

    logoAsks[id] = answer
    SendNUIMessage({ action = 'wheel:logo', data = { id = id, logo = spec } })

    SetTimeout(15000, function()
        local waiting = logoAsks[id]

        if not waiting then return end

        logoAsks[id] = nil
        waiting({ ok = false, why = 'load' })
    end)
end

local function pictureLogo(row)
    local spec = row and row.hub_logo

    if spec == nil then spec = LK.HUB_LOGO end

    spec = pageIcon(spec)

    return (spec:match('^url:') or spec:match('^img:') or spec:match('^pack:')) and spec or nil
end

settings.rowAction('lucky_logo_trim', function(_, done)
    local spec = pictureLogo(designing)

    if not spec then return done(false, LK.L('logo_trim_picture')) end

    measureLogo(spec, function(got)
        if type(got) ~= 'table' or got.ok ~= true then
            return done(false, LK.L(type(got) == 'table' and got.why == 'blocked' and 'logo_trim_blocked' or 'logo_trim_load'))
        end

        local crop = LK.cropText(LK.cropOf(got.crop))

        if crop == '' then return done(false, LK.L('logo_trim_none')) end

        done(true, { crop = crop })
    end)
end)

settings.rowAction('lucky_logo_untrim', function(_, done)
    done(true, { crop = '' })
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= RESOURCE then return end

    for pair, page in pairs(pages) do
        RemoveReplaceTexture(LK.TXD, LK.FACE_TEXTURE:format(pair))

        if page.dui then DestroyDui(page.dui) end
        page.dui = nil
    end

    for name in pairs(swapped) do RemoveReplaceTexture(LK.TXD, name) end
    for dictionary in pairs(requested) do SetStreamedTextureDictAsNoLongerNeeded(dictionary) end

    if heldTxd then SetStreamedTextureDictAsNoLongerNeeded(LK.TXD) end

    for _, handle in pairs(blips) do
        if DoesBlipExist(handle) then RemoveBlip(handle) end
    end
end)

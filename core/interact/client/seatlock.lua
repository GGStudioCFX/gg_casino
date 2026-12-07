casino = casino or {}

local L = {}

casino.seatLock = L

local NATIVE = {
    justPressed = IsDisabledControlJustPressed,
    pressed = IsDisabledControlPressed,
    justReleased = IsDisabledControlJustReleased,
    normal = GetDisabledControlNormal,
    keyboard = IsUsingKeyboard,
    disableAll = DisableAllControlActions,
}

local VOICE = { 249, 137, 20 }
local VOICE_MAPPINGS = {
    "+radiotalk", "+secondary_ptt", "cycleproximity",
    "+primaryRadio", "+secondaryRadio", "+proximityRange",
    "+yaca_radio", "+yaca_radio_secondary", "yaca_range",
}

local KEYS = {
    { id = "main",       key = "SPACE",  controls = { 22 },            words = "seat_bind_main" },
    { id = "confirm",    key = "RETURN", controls = { 201, 191, 18 },  words = "seat_bind_confirm", typed = true },
    { id = "leave",      key = "BACK",   controls = { 177, 194, 202 }, words = "seat_bind_leave", typed = true },
    { id = "up",         key = "UP",     controls = { 172, 188 },      words = "seat_bind_up" },
    { id = "down",       key = "DOWN",   controls = { 173, 187 },      words = "seat_bind_down" },
    { id = "left",       key = "LEFT",   controls = { 174, 189 },      words = "seat_bind_left" },
    { id = "right",      key = "RIGHT",  controls = { 175, 190 },      words = "seat_bind_right" },
    { id = "look_up",    key = "W",      controls = { 32 },            words = "seat_bind_look_up" },
    { id = "look_down",  key = "S",      controls = { 33 },            words = "seat_bind_look_down" },
    { id = "turn_left",  key = "A",      controls = { 34 },            words = "seat_bind_turn_left" },
    { id = "turn_right", key = "D",      controls = { 35 },            words = "seat_bind_turn_right" },
    { id = "use",        key = "E",      controls = { 38, 51 },        words = "seat_bind_use" },
    { id = "help",       key = "H",      controls = { 74 },            words = "seat_bind_help" },
    { id = "split",      key = "G",      controls = { 47 },            words = "seat_bind_split" },
    { id = "again",      key = "R",      controls = { 45 },            words = "seat_bind_again" },
    { id = "clear",      key = "C",      controls = { 26 },            words = "seat_bind_clear" },
    { id = "fold",       key = "F",      controls = { 23 },            words = "seat_bind_fold" },
    { id = "keys",       key = "Q",      controls = { 44 },            words = "seat_bind_keys" },
    { id = "view",       key = "V",      controls = { 0 },             words = "seat_bind_view" },
    { id = "ticket",     key = "LSHIFT", controls = { 21 },            words = "seat_bind_ticket" },
}

for n, control in ipairs({ 157, 158, 160, 164, 165, 159, 161 }) do
    KEYS[#KEYS + 1] = { id = "chip" .. n, key = tostring(n), controls = { control }, words = "seat_bind_chip", n = n, typed = true }
end

L.KEYS = KEYS

local BY_CONTROL = {}

for _, spec in ipairs(KEYS) do
    for _, control in ipairs(spec.controls) do BY_CONTROL[control] = spec end
end

local made = {}

local FIVEM_KEY = {
    ENTER = "RETURN", BACKSPACE = "BACK", SHIFT = "LSHIFT", CONTROL = "LCONTROL", ALT = "LMENU", CAPSLOCK = "CAPITAL",
    ARROWUP = "UP", ARROWDOWN = "DOWN", ARROWLEFT = "LEFT", ARROWRIGHT = "RIGHT",
}

local function keyOf(spec)
    local s = cfg and cfg.settings and cfg.settings.keybinds
    local raw = s and s[spec.id]

    if type(raw) ~= "string" or raw == "" then return spec.key end
    if raw:match("^%s+$") then return "SPACE" end

    local key = raw:upper():gsub("%s+", "")

    key = FIVEM_KEY[key] or key

    return key:match("^[%w_]+$") and key or spec.key
end

local held = nil
local broken = false
local queue = {}
local down, just, gone = {}, {}, {}
local frame = -1
local typing = false
local typed = {}
local TYPED_AFTER_MS = 200
local typedUntil = 0

local function typingNow()
    return typing or GetGameTimer() < typedUntil
end

local function press(spec, on)
    if held then queue[#queue + 1] = { m = spec, d = on } end
end

local function bind(spec)
    local key = keyOf(spec)
    local command = key == spec.key and ("gg_casino_seat_" .. spec.id) or ("gg_casino_seat_%s_%s"):format(spec.id, key:lower())

    spec.command = command

    if made[command] then return end

    made[command] = true

    RegisterCommand("+" .. command, function() if spec.command == command then press(spec, true) end end, false)
    RegisterCommand("-" .. command, function() if spec.command == command then press(spec, false) end end, false)
    RegisterKeyMapping("+" .. command, lang:get(spec.words, spec.n), "keyboard", key)
end

local function bindAll()
    for _, spec in ipairs(KEYS) do bind(spec) end
end

bindAll()

local NAMED = {
    { 201, "key_enter" }, { 202, "key_esc" }, { 194, "key_backspace" }, { 22, "key_space" }, { 21, "key_shift" },
    { 172, "key_up" }, { 173, "key_down" }, { 174, "key_left" }, { 175, "key_right" },
    { 36, "Ctrl" }, { 19, "Alt" }, { 37, "Tab" },
}

local names = nil

local hashes = {}

local function buttonOf(spec)
    local ok, button = pcall(function()
        local command = spec.command
        local hash = hashes[command]

        if not hash then
            hash = joaat("+" .. command) | 0x80000000
            hashes[command] = hash
        end

        return GetControlInstructionalButton(0, hash, true)
    end)

    return ok and type(button) == "string" and button or nil
end

local function nameOf(button)
    if not button then return nil end

    local key = button:match("^t_(.+)$")

    if key then return #key <= 12 and key:upper() or nil end

    if not names then
        names = {}

        for _, it in ipairs(NAMED) do
            local ok, code = pcall(GetControlInstructionalButton, 0, it[1], true)

            if ok and type(code) == "string" and code:match("^b_") and not names[code] then
                names[code] = it[2]:match("^key_") and lang:get(it[2]) or it[2]
            end
        end
    end

    return names[button]
end

local version = 0
local bound = nil
local labels = {}

function L.label(control)
    local spec = BY_CONTROL[control]

    if not spec then return false end

    local name = labels[spec]

    if name == nil then
        name = nameOf(buttonOf(spec)) or false
        labels[spec] = name
    end

    return true, name or nil
end

function L.version()
    return version
end

local TYPED = { Enter = "enter", NumpadEnter = "enter", Escape = "cancel", Backspace = "back", Delete = "back" }

for d = 0, 9 do
    TYPED["Digit" .. d] = tostring(d)
    TYPED["Numpad" .. d] = tostring(d)
end

local BUTTONS = { [0] = { 24, 237 }, [2] = { 25, 238 } }
local WHEEL_UP, WHEEL_DOWN = 241, 242
local PAGE_MOUSE = { [24] = true, [237] = true, [25] = true, [238] = true, [241] = true, [242] = true }
local LOOK_X, LOOK_Y, CURSOR_X, CURSOR_Y = 1, 2, 239, 240

local LOST_MS = 500
local READY_MS = 1500
local BOUND_MS = 500
local MOVED_M = 8.0
local moved = nil

local function here()
    local ok, at = pcall(function() return GetEntityCoords(PlayerPedId()) end)
    return ok and at or nil
end

local function far(from)
    local now = here()
    local ok, d = pcall(function() return #(now - from) end)
    return now ~= nil and from ~= nil and ok and d > MOVED_M
end

local function away()
    if not moved then return false end

    local now = GetGameTimer()

    if now - moved.asked > LOST_MS or not far(moved.at) then
        moved = nil

        return false
    end

    moved.asked = now

    return true
end

local function each(controls, fn)
    for _, control in ipairs(controls or {}) do fn(control) end
end

local function voiceButtons()
    local set = {}

    pcall(function()
        local function add(button)
            if type(button) == "string" and button:match("^t_%w$") then set[button] = true end
        end

        add(GetControlInstructionalButton(0, 249, true))

        for _, command in ipairs(VOICE_MAPPINGS) do
            add(GetControlInstructionalButton(0, joaat(command) | 0x80000000, true))
        end
    end)

    return set
end

local function readBound()
    local voice = voiceButtons()
    local skip, all, digit = {}, {}, {}

    for i, spec in ipairs(KEYS) do
        local button = buttonOf(spec)

        all[i] = button or "-"
        skip[spec] = button ~= nil and voice[button] == true or nil
        digit[spec] = button ~= nil and button:match("^t_%d$") ~= nil or nil
    end

    held.skip = skip
    held.digit = digit

    local joined = table.concat(all, ",")

    if bound ~= nil and joined ~= bound then version = version + 1 end
    if joined ~= bound then labels = {} end

    bound = joined
end

local function read()
    local now = GetFrameCount()

    if now == frame then return end

    frame = now
    just, gone, typed = {}, {}, {}

    local list = queue

    queue = {}

    for _, e in ipairs(list) do
        local spec = e.m

        if spec then
            local skipped = held.skip[spec] or (typingNow() and (spec.typed or held.digit[spec]))

            if e.d and not skipped then
                each(spec.controls, function(c) just[c], down[c] = true, true end)
            elseif not e.d then
                each(spec.controls, function(c) if down[c] then down[c], gone[c] = nil, true end end)
            end
        elseif e.k then
            local key = typing and TYPED[e.k] or nil

            if key and e.d then typed[#typed + 1] = key end
        elseif e.b and BUTTONS[e.b] then
            if e.d then
                each(BUTTONS[e.b], function(c) just[c], down[c] = true, true end)
            else
                each(BUTTONS[e.b], function(c) down[c], gone[c] = nil, true end)
            end
        elseif e.w then
            just[e.w > 0 and WHEEL_UP or WHEEL_DOWN] = true
        end
    end
end

local BUSY = { "invBusy", "inv_busy" }
local PHONES = {
    { name = "lb-phone", off = function(on) exports["lb-phone"]:ToggleDisabled(on) end, is = function() return exports["lb-phone"]:IsDisabled() end },
    { name = "sd-phone", off = function(on) exports["sd-phone"]:setDisabled(on) end, is = function() return exports["sd-phone"]:isDisabled() end },
    { name = "npwd", off = function(on) exports.npwd:setPhoneDisabled(on) end, is = function() return exports.npwd:isPhoneDisabled() end },
}

local shutBy = {}

local function started(name)
    return GetResourceState(name) == "started"
end

local function bag()
    local ok, state = pcall(function() return LocalPlayer.state end)
    return ok and state or nil
end

local function shut(on)
    local state = bag()

    if on then
        if not shutBy.target then
            shutBy.target = pcall(gg.target.disable, true)
        end

        for _, key in ipairs(BUSY) do
            if state and not shutBy[key] and not state[key] then
                shutBy[key] = pcall(state.set, state, key, true, false)
            end
        end

        for _, phone in ipairs(PHONES) do
            if not shutBy[phone.name] and started(phone.name) then
                local ok, was = pcall(phone.is)

                if not (ok and was == true) then shutBy[phone.name] = pcall(phone.off, true) end
            end
        end

        return
    end

    if shutBy.target then pcall(gg.target.disable, false) end

    for _, key in ipairs(BUSY) do
        if shutBy[key] and state then pcall(state.set, state, key, false, false) end
    end

    for _, phone in ipairs(PHONES) do
        if shutBy[phone.name] and started(phone.name) then pcall(phone.off, false) end
    end

    shutBy = {}
end

local function guard()
    DisableAllControlActions(0)
    DisableControlAction(0, 199, true)
    DisableControlAction(0, 200, true)
    HideHudComponentThisFrame(19)
    HideHudComponentThisFrame(20)
end

local function focus()
    local want = held ~= nil and not broken and (held.pointer or typing)
    local pointer = want and held.pointer == true

    if held then
        if want == held.page and pointer == held.pagePointer then return end

        if want and not held.page then held.pageAt, held.ready = GetGameTimer(), false end

        held.page, held.pagePointer = want, pointer
        held.kind = nil
    end

    SetNuiFocus(want, pointer)
    SetNuiFocusKeepInput(want)
    SendNUIMessage({ action = "seatLock", data = { on = want, pointer = pointer, typing = want and typing } })
end

local function release()
    local had = held

    held, queue, down, just, gone = nil, {}, {}, {}, {}
    typing, typed = false, {}

    if had and had.page then
        SetNuiFocus(false, false)
        SetNuiFocusKeepInput(false)
        SendNUIMessage({ action = "seatLock", data = { on = false } })
    end

    shut(false)
end

local function start()
    local now = GetGameTimer()

    held = { at = now, since = now, skip = {}, digit = {}, page = false, pagePointer = false, origin = here() }
    queue, down, just, gone = {}, {}, {}, {}

    bindAll()
    readBound()
    shut(true)
    guard()

    local mine = held

    CreateThread(function()
        local readAt = GetGameTimer()

        while held == mine do
            local t = GetGameTimer()

            if t - mine.at > LOST_MS then
                release()

                break
            end

            if (mine.look or mine.pointer) and t - (mine.viewAt or 0) > LOST_MS then
                mine.look, mine.pointer = false, false
                focus()
            end

            if mine.page and not mine.ready and t - mine.pageAt > READY_MS then
                broken = true
                gg.print.warn("The seat page did not answer, so the seat uses the game's own cursor")
                focus()
            end

            if t - readAt > BOUND_MS then
                readAt = t

                if far(mine.origin) then
                    moved = { at = mine.origin, asked = t }
                    release()

                    break
                end

                readBound()
            end

            guard()
            Wait(0)
        end
    end)
end

function L.hold(scale, pointer)
    if not held and away() then return end
    if not held then start() end

    local now = GetGameTimer()

    held.at, held.viewAt = now, now

    pointer = pointer == true

    if held.pointer ~= pointer or not held.look then
        held.look, held.pointer = not pointer, pointer
        focus()
    end
end

function L.seat()
    if not held and away() then return end
    if not held then start() end

    held.at = GetGameTimer()
end

function L.off()
    if held then release() end
end

function L.held()
    return held ~= nil
end

function L.typing(on)
    local want = on == true and held ~= nil and not broken

    if want ~= typing then
        if typing and not want then typedUntil = GetGameTimer() + TYPED_AFTER_MS end

        typing, typed = want, {}
        focus()
    end

    return typing
end

function L.typed()
    if not held or not typing then return {} end

    read()

    return typed
end

local TYPE_MOST = 9

function L.amount(t)
    if not L.typing(true) then return "lost" end

    for _, key in ipairs(L.typed()) do
        if key == "enter" or key == "cancel" then return key end

        if key == "back" then
            t.text = t.text:sub(1, -2)
        elseif #t.text < TYPE_MOST and not (t.text == "" and key == "0") then
            t.text = t.text .. key
        end
    end

    return nil
end

function L.amountText(t)
    local text = (t and t.text or ""):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")

    return "$" .. text
end

function L.pointing()
    return held ~= nil and held.page == true and held.pagePointer == true
end

function L.cursor(kind)
    if not L.pointing() or held.kind == (kind or "arrow") then return end

    held.kind = kind or "arrow"
    SendNUIMessage({ action = "seatCursor", data = { kind = held.kind } })
end

RegisterNUICallback("seat_ready", function(_, cb)
    cb(1)

    if held then held.ready = true end
end)

RegisterNUICallback("seat_input", function(data, cb)
    cb(1)

    if not held or not held.page or type(data) ~= "table" then return end

    held.ready = true

    for _, e in ipairs(type(data.events) == "table" and data.events or {}) do
        if type(e) == "table" and (e.k == nil or typing) then queue[#queue + 1] = { k = e.k, b = e.b, d = e.d, w = e.w } end
    end
end)

AddEventHandler("onResourceStop", function(name)
    if name == GetCurrentResourceName() then L.off() end
end)

function DisableAllControlActions(pad)
    NATIVE.disableAll(pad)

    for _, control in ipairs(VOICE) do EnableControlAction(pad, control, true) end
end

local ESC = { [200] = true, [322] = true }

local function ours(control)
    return BY_CONTROL[control] ~= nil or (PAGE_MOUSE[control] and L.pointing()) or (ESC[control] and typingNow())
end

function IsDisabledControlJustPressed(pad, control)
    if not held or not ours(control) then return NATIVE.justPressed(pad, control) end

    read()

    return just[control] == true
end

function IsDisabledControlPressed(pad, control)
    if not held or not ours(control) then return NATIVE.pressed(pad, control) end

    read()

    return down[control] == true or just[control] == true
end

function IsDisabledControlJustReleased(pad, control)
    if not held or not ours(control) then return NATIVE.justReleased(pad, control) end

    read()

    return gone[control] == true
end

function GetDisabledControlNormal(pad, control)
    if not held then return NATIVE.normal(pad, control) end

    local pointing = L.pointing()

    if (control == LOOK_X or control == LOOK_Y) and pointing then return 0.0 end

    if control == CURSOR_X or control == CURSOR_Y then
        if pointing then
            local x, y = GetNuiCursorPosition()
            local w, h = GetActiveScreenResolution()
            local n = control == CURSOR_X and x / math.max(1, w) or y / math.max(1, h)

            return math.max(0.0, math.min(1.0, n))
        end

        if held.look then return 0.5 end
    end

    return NATIVE.normal(pad, control)
end

function IsUsingKeyboard(pad)
    if L.pointing() then return true end

    return NATIVE.keyboard(pad)
end

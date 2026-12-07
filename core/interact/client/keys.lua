casino = casino or {}

local K = {}

casino.keys = K

local FOLD = 44
local FOLDED_KVP = "keys_folded"

local sent = nil
local last = nil
local folded = nil
local watching = false

function K.cap(control, fallback)
    local lock = casino.seatLock

    if lock and lock.label then
        local mine, name = lock.label(control)

        if mine then return name or fallback end
    end

    local ok, button = pcall(GetControlInstructionalButton, 0, control, true)
    local key = ok and type(button) == "string" and button:match("^t_(.+)$")

    return key and #key <= 12 and key:upper() or fallback
end

local function isFolded()
    if folded == nil then folded = GetResourceKvpInt(FOLDED_KVP) == 1 end

    return folded
end

local function payload(data)
    if data.plain then return { rows = data.rows or {}, line = data.line, tone = data.tone, head = data.head, folded = false, over = data.over } end

    local fold = { keys = { K.cap(FOLD, "Q") }, fold = true }

    if isFolded() then
        fold.text = lang:get("seat_key_unfold")

        return { rows = { fold }, line = data.line, tone = data.tone, head = data.head, folded = true, over = data.over }
    end

    local rows = {}

    for i, row in ipairs(data.rows or {}) do rows[i] = row end

    fold.text = lang:get("seat_key_fold")
    rows[#rows + 1] = fold

    return { rows = rows, line = data.line, tone = data.tone, head = data.head, folded = false, over = data.over }
end

local function same(a, b)
    if a == b or (a ~= a and b ~= b) then return true end
    if type(a) ~= "table" or type(b) ~= "table" then return false end

    for k, v in pairs(a) do
        if not same(v, b[k]) then return false end
    end

    for k in pairs(b) do
        if a[k] == nil then return false end
    end

    return true
end

local function copy(t)
    if type(t) ~= "table" then return t end

    local out = {}

    for k, v in pairs(t) do out[k] = copy(v) end

    return out
end

local function send()
    if not last then return end

    local data = payload(last)

    if sent ~= nil and same(data, sent) then return end

    sent = copy(data)
    SendNUIMessage({ action = "keys", data = data })
end

local function watch()
    if watching then return end

    watching = true

    CreateThread(function()
        while last do
            DisableControlAction(0, FOLD, true)

            if IsDisabledControlJustPressed(0, FOLD) and not IsPauseMenuActive() then
                folded = not isFolded()
                SetResourceKvpInt(FOLDED_KVP, folded and 1 or 0)
                send()
            end

            Wait(0)
        end

        watching = false
    end)
end

function K.show(rows, line, tone, head, plain, over)
    last = { rows = rows, line = line, tone = tone, head = head, plain = plain == true, over = over == true }
    send()

    if not plain then watch() end

    return last
end

function K.owns(shown)
    return shown ~= nil and last == shown
end

function K.free()
    return last == nil
end

function K.hide(shown)
    if shown ~= nil and last ~= shown then return end

    last = nil

    if sent == nil then return end

    sent = nil
    SendNUIMessage({ action = "keys", data = false })
end

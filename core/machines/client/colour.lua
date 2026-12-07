casino = casino or {}

local MS = casino.machines
local MC = {}

casino.machineColour = MC

local RTXD = "gg_cas_vcs_rt"
local ROWS_PER_FRAME = 64

local grey
local tex = {}
local txdState = {}
local slots = {}
local held = {}
local jobs = {}
local working = false
local waiting = {}

local function D()
    return GGCasinoMachineColourData
end

local function byte(v) return math.max(0, math.min(255, math.floor(v + 0.5))) end

local function rgbOf(hex)
    return tonumber(hex:sub(2, 3), 16), tonumber(hex:sub(4, 5), 16), tonumber(hex:sub(6, 7), 16)
end

local function presetBody(family, trim)
    return ("gg_cas_v%s_%s"):format(family, trim)
end

function MC.has(family)
    local d = D()

    return d ~= nil and d.families[family] == true
end

function MC.model(family, slot)
    return D().model:format(family, slot)
end

local function greyMap()
    if grey then return grey end

    local info = D().map
    local text = LoadResourceFile(GetCurrentResourceName(), info.file)

    if not text or #text < info.w * info.h then return nil end

    grey = text

    return grey
end

local function txdReady(txd)
    if txdState[txd] then return txdState[txd] == "ready" end

    RequestStreamedTextureDict(txd, false)

    local deadline = GetGameTimer() + 15000

    while not HasStreamedTextureDictLoaded(txd) and GetGameTimer() < deadline do Wait(50) end

    txdState[txd] = HasStreamedTextureDictLoaded(txd) and "ready" or "failed"

    return txdState[txd] == "ready"
end

local function textureOf(slot)
    if tex[slot] then return tex[slot] end

    local info, name = D().map, D().texture:format(slot)

    MC.txd = MC.txd or CreateRuntimeTxd(RTXD)

    local handle = CreateRuntimeTexture(MC.txd, name, info.w, info.h)
    local pitch = GetRuntimeTexturePitch(handle)

    if not pitch or pitch < info.w * 4 then pitch = info.w * 4 end

    local t = { handle = handle, w = info.w, h = info.h, pad = string.rep("\0", pitch - info.w * 4), txds = {}, name = name }

    tex[slot] = t

    for _, txd in ipairs(D().txds) do
        if txdReady(txd) then
            AddReplaceTexture(txd, name, RTXD, name)
            t.txds[#t.txds + 1] = txd
        end
    end

    return t
end

local function commit(t, bytes)
    if not SetRuntimeTextureArgbData(t.handle, bytes, #bytes) then
        local stride = t.w * 4 + #t.pad

        for y = 0, t.h - 1 do
            for x = 0, t.w - 1 do
                local at = y * stride + x * 4 + 1
                local b, g, r = bytes:byte(at, at + 2)

                SetRuntimeTexturePixel(t.handle, x, y, r, g, b, 255)
            end
        end
    end

    CommitRuntimeTexture(t.handle)
end

local function paintSlot(slot, hex, still)
    local text = greyMap()

    if not text then return false end

    local t = textureOf(slot)
    local info = D().map
    local r, g, b = rgbOf(hex)
    local lut = {}

    for v = 1, 255 do
        local k = v / 255 * (info.mul or 1)

        lut[string.char(v)] = string.char(byte(b * k), byte(g * k), byte(r * k), 255)
    end

    local rows, w = {}, info.w

    for y = 0, info.h - 1, ROWS_PER_FRAME do
        local last = math.min(info.h, y + ROWS_PER_FRAME) - 1

        if t.pad == "" then
            rows[#rows + 1] = text:sub(y * w + 1, (last + 1) * w):gsub(".", lut)
        else
            for row = y, last do rows[#rows + 1] = text:sub(row * w + 1, (row + 1) * w):gsub(".", lut) .. t.pad end
        end

        Wait(0)

        if not still() then return false end
    end

    commit(t, table.concat(rows))

    return true
end

local function wake()
    if next(waiting) == nil then return end

    local due = {}

    for fn in pairs(waiting) do due[#due + 1] = fn end

    waiting = {}

    for _, fn in ipairs(due) do CreateThread(function() pcall(fn) end) end
end

local function work()
    if working then return end

    working = true

    CreateThread(function()
        while #jobs > 0 do
            local job = table.remove(jobs, 1)
            local s = slots[job.slot]

            if s and s.key == job.key then
                local ok = paintSlot(job.slot, job.key, function() return s.key == job.key end)
                if ok and s.key == job.key then
                    s.painted, s.painting = job.key, nil
                    wake()
                elseif not ok and s.key == job.key then
                    s.failed = true
                end
            end
        end

        working = false
    end)
end

local function queue(slot, key)
    for i = #jobs, 1, -1 do
        if jobs[i].slot == slot then table.remove(jobs, i) end
    end

    jobs[#jobs + 1] = { slot = slot, key = key }
    work()
end

function MC.release(owner)
    local slot = held[owner]

    if not slot then return end

    held[owner] = nil

    local s = slots[slot]

    if not s then return end

    s.owners[owner] = nil

    if next(s.owners) == nil then wake() end
end

function MC.take(owner, colour)
    local d = D()
    local hex = MS.trimHex(colour)

    if not d or not hex or MS.TRIM_HEX[MS.trimOf(hex)] then
        MC.release(owner)

        return nil
    end

    local mineSlot = held[owner]
    local mine = mineSlot and slots[mineSlot] or nil

    if mine and mine.key == hex then return mineSlot, (mine.painted == hex or mine.painting == "own") and not mine.failed end

    for slot = 1, d.slots do
        local s = slots[slot]

        if s and s.key == hex and not s.failed then
            MC.release(owner)
            s.owners[owner] = true
            held[owner] = slot

            return slot, s.painted == hex
        end
    end

    if mine and next(mine.owners) == owner and next(mine.owners, owner) == nil and mine.painted and not mine.failed then
        mine.key, mine.painting = hex, "own"
        queue(mineSlot, hex)

        return mineSlot, true
    end

    MC.release(owner)

    for slot = 1, d.slots do
        local s = slots[slot]

        if not s or next(s.owners) == nil then
            slots[slot] = { key = hex, owners = { [owner] = true }, painted = s and s.painted == hex and hex or nil }
            held[owner] = slot

            if slots[slot].painted ~= hex then queue(slot, hex) end

            return slot, slots[slot].painted == hex
        end
    end

    return nil
end

function MC.ghostModel(family, colour, owner)
    if not MS.isVegas(family) then return nil end

    owner = owner or "ghost"

    local trim = MS.trimOf(colour) or MS.TRIM

    if MS.TRIM_HEX[trim] or not MC.has(family) then
        MC.release(owner)

        return presetBody(family, MS.nearestTrim(trim)), MS.TRIM_HEX[trim] ~= nil
    end

    local slot, shows = MC.take(owner, trim)

    if slot and shows then return MC.model(family, slot), true end

    return presetBody(family, MS.nearestTrim(trim)), false
end

function MC.paint(entity, family, colour, owner)
    local model, _ = MC.ghostModel(family, colour, owner)

    if not model then return nil, false end

    local same = entity ~= nil and DoesEntityExist(entity) and GetEntityModel(entity) == joaat(model)

    return model, same
end

function MC.whenPainted(fn)
    waiting[fn] = true
end

function MC.usage()
    local used = 0

    for _, s in pairs(slots) do
        if next(s.owners) ~= nil then used = used + 1 end
    end

    return used, D() and D().slots or 0
end

AddEventHandler("onResourceStop", function(name)
    if name ~= GetCurrentResourceName() then return end

    for _, t in pairs(tex) do
        for _, txd in ipairs(t.txds) do RemoveReplaceTexture(txd, t.name) end
    end

    for txd, state in pairs(txdState) do
        if state == "ready" then SetStreamedTextureDictAsNoLongerNeeded(txd) end
    end
end)

casino = casino or {}

local LK = casino.looks
local TC = {}

casino.tableColours = TC

local RTXD = "gg_cas_tcs_rt"
local ROWS_PER_FRAME = 64

local data
local greys = {}
local textures = {}
local txdState = {}
local slots = {}
local held = {}
local jobs = {}
local working = false
local waiting = {}

local function D()
    data = data or GGCasinoColourData

    return data
end

function TC.poolOf(model)
    local d = D()

    return d and d.models[model] or nil
end

function TC.model(model, slot)
    return ("%s_c%d"):format(model, slot)
end

function TC.overlay(pool)
    return type(pool) == "string" and pool:sub(1, 5) == "body_"
end

function TC.row(pool, part, hex)
    if pool == "felt" then return LK.nearest("felt", hex) end
    if pool == "pocket" then return LK.lightness(hex) > 0.55 and 1 or 0 end

    return 0
end

local function byte(v) return math.max(0, math.min(255, math.floor(v + 0.5))) end

local function colourOf(def, hex)
    if def.role == "base" then return LK.baseOf(hex) end

    return hex
end

local function grey(map)
    if greys[map] then return greys[map] end

    local info = D().maps[map]
    local text = info and info.file and LoadResourceFile(GetCurrentResourceName(), info.file) or nil

    if not text or #text < info.w * info.h then return nil end

    greys[map] = text

    return text
end

local function txdReady(txd)
    if txdState[txd] == "ready" then return true end
    if txdState[txd] == "failed" then return false end

    txdState[txd] = "loading"
    RequestStreamedTextureDict(txd, false)

    local deadline = GetGameTimer() + 15000

    while not HasStreamedTextureDictLoaded(txd) and GetGameTimer() < deadline do Wait(50) end

    txdState[txd] = HasStreamedTextureDictLoaded(txd) and "ready" or "failed"

    return txdState[txd] == "ready"
end

local function texture(def, name)
    local tex = textures[name]

    if tex then return tex end

    local info = D().maps[def.map]

    TC.txd = TC.txd or CreateRuntimeTxd(RTXD)

    local handle = CreateRuntimeTexture(TC.txd, name, info.w, info.h)
    local pitch = GetRuntimeTexturePitch(handle)

    if not pitch or pitch < info.w * 4 then pitch = info.w * 4 end

    tex = { handle = handle, w = info.w, h = info.h, pad = string.rep("\0", pitch - info.w * 4), txds = {} }
    textures[name] = tex

    for _, txd in ipairs(def.txds) do
        if txdReady(txd) then
            AddReplaceTexture(txd, name, RTXD, name)
            tex.txds[#tex.txds + 1] = txd
        end
    end

    return tex
end

local function commit(tex, bytes)
    if not SetRuntimeTextureArgbData(tex.handle, bytes, #bytes) then
        local stride = tex.w * 4 + #tex.pad

        for y = 0, tex.h - 1 do
            for x = 0, tex.w - 1 do
                local at = y * stride + x * 4 + 1
                local b, g, r = bytes:byte(at, at + 2)

                SetRuntimeTexturePixel(tex.handle, x, y, r, g, b, 255)
            end
        end
    end

    CommitRuntimeTexture(tex.handle)
end

local KNEE = 0.06

local function kneed(m)
    local from = 1.0 - KNEE

    if m <= from then return m end

    return from + KNEE * (1.0 - math.exp(-(m - from) / KNEE))
end

function TC.normed(v, mean, top)
    local k = v / mean
    local m = top * k

    if m <= 0 then return k end

    return k * kneed(m) / m
end

local function paintTexture(def, name, hex, still)
    local tex = texture(def, name)
    local info = D().maps[def.map]
    local r, g, b = LK.rgb(colourOf(def, hex))
    local mul = def.mul or 1
    local norm = def.norm and (info.mean or 0) > 0 and info.mean or nil
    local top = math.max(r, g, b) / 255
    local rows = {}

    if info.solid then
        local line = string.rep(string.char(byte(b * mul), byte(g * mul), byte(r * mul), 255), info.w) .. tex.pad

        for y = 1, info.h do rows[y] = line end
    else
        local text = grey(def.map)

        if not text then return false end

        local lut = {}

        for v = 1, 255 do
            local k = norm and TC.normed(v, norm, top) or v / 255 * mul

            lut[string.char(v)] = string.char(byte(b * k), byte(g * k), byte(r * k), 255)
        end

        local w = info.w

        for y = 0, info.h - 1, ROWS_PER_FRAME do
            local last = math.min(info.h, y + ROWS_PER_FRAME) - 1

            if tex.pad == "" then
                rows[#rows + 1] = text:sub(y * w + 1, (last + 1) * w):gsub(".", lut)
            else
                for row = y, last do rows[#rows + 1] = text:sub(row * w + 1, (row + 1) * w):gsub(".", lut) .. tex.pad end
            end

            Wait(0)

            if not still() then return false end
        end
    end

    commit(tex, table.concat(rows))

    return true
end

local function work()
    if working then return end

    working = true

    CreateThread(function()
        while #jobs > 0 do
            local job = table.remove(jobs, 1)
            local slot = slots[job.pool] and slots[job.pool][job.slot]

            if slot and slot.key == job.key then
                local still = function() return slot.key == job.key end
                local done = true

                for _, def in ipairs(D().pools[job.pool].textures) do
                    if not paintTexture(def, def.name:format(job.slot), job.key, still) then done = false break end
                end

                if done and slot.key == job.key then
                    slot.painted, slot.painting = job.key, nil

                    local due = {}

                    for fn in pairs(waiting) do due[#due + 1] = fn end

                    waiting = {}

                    for _, fn in ipairs(due) do CreateThread(function() pcall(fn) end) end
                end
            end
        end

        working = false
    end)
end

local function queue(pool, slot, key)
    for index = #jobs, 1, -1 do
        if jobs[index].pool == pool and jobs[index].slot == slot then table.remove(jobs, index) end
    end

    jobs[#jobs + 1] = { pool = pool, slot = slot, key = key }
    work()
end

function TC.release(owner)
    local had = held[owner]

    if not had then return end

    held[owner] = nil

    local slot = slots[had.pool] and slots[had.pool][had.slot]

    if slot then slot.owners[owner] = nil end
end

function TC.take(owner, model, part, hex)
    local pool = TC.poolOf(model)

    hex = LK.hex(part, hex)

    if not pool or not hex or LK.preset(part, hex) then
        TC.release(owner)

        return nil
    end

    local list = slots[pool] or {}

    slots[pool] = list

    local count = D().pools[pool].slots
    local had = held[owner]
    local mine = had and had.pool == pool and list[had.slot] or nil

    if mine and mine.key == hex then return had.slot, mine.painted == hex or mine.painting == "own" end

    for slot = 1, count do
        if list[slot] and list[slot].key == hex then
            TC.release(owner)
            list[slot].owners[owner] = true
            held[owner] = { pool = pool, slot = slot }

            return slot, list[slot].painted == hex
        end
    end

    if mine and next(mine.owners) == owner and next(mine.owners, owner) == nil and mine.painted then
        mine.key, mine.painting = hex, "own"
        queue(pool, had.slot, hex)

        return had.slot, true
    end

    TC.release(owner)

    for slot = 1, count do
        local s = list[slot]

        if not s or next(s.owners) == nil then
            list[slot] = { key = hex, owners = { [owner] = true }, painted = s and s.painted == hex and hex or nil }
            held[owner] = { pool = pool, slot = slot }

            if list[slot].painted ~= hex then queue(pool, slot, hex) end

            return slot, list[slot].painted == hex
        end
    end

    return nil
end

function TC.whenPainted(fn)
    waiting[fn] = true
end

function TC.usage(pool)
    local used, list = 0, slots[pool] or {}

    for _, s in pairs(list) do
        if next(s.owners) ~= nil then used = used + 1 end
    end

    return used, D() and D().pools[pool] and D().pools[pool].slots or 0
end

AddEventHandler("onResourceStop", function(name)
    if name ~= GetCurrentResourceName() then return end

    for texName, tex in pairs(textures) do
        for _, txd in ipairs(tex.txds) do RemoveReplaceTexture(txd, texName) end
    end

    for txd, state in pairs(txdState) do
        if state == "ready" then SetStreamedTextureDictAsNoLongerNeeded(txd) end
    end
end)

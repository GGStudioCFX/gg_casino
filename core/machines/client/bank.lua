casino = casino or {}

local P = casino.places
local MS = casino.machines

local Bank = {}

casino.machineBank = Bank

local ATTRACT = "gg_cas_vdui_b_att"
local RANGE = 30.0
local REFRESH_MS = 2000

local RELAY_MS = 250
local REPEAT_MS = 1500

local LEVELS = { "grand", "major", "minor", "mini" }
local RANK = { none = 0, idle = 1, near = 2, play = 3, feature = 4, handpay = 5 }

local signs = {}
local attractMark = nil
local jackpots = {}

local function panelOf(s, slot)
    return s.base .. "_" .. slot
end

local function setPanel(s, model)
    if s.panelModel == model and s.panel and DoesEntityExist(s.panel) then return end

    local entity = casino.machineCabinet.object(model, vector3(s.place.x, s.place.y, s.place.z), s.place.h)

    if entity then SetEntityCollision(entity, false, false) end

    if s.gone then
        P.delete(entity)

        return
    end

    P.delete(s.panel)
    s.panel, s.panelModel = entity, model
end

local function membersOf(s)
    local out = {}
    local bank = tonumber(s.place.bank)

    if not bank then return out end

    for _, m in pairs(casino.machineCabinet.all()) do
        if not m.gone and tonumber(m.place.bank) == bank then out[#out + 1] = m end
    end

    table.sort(out, function(a, b)
        local x, y = tonumber(a.place.bankIndex) or a.place.id, tonumber(b.place.bankIndex) or b.place.id

        if x ~= y then return x < y end

        return a.place.id < b.place.id
    end)

    return out
end

local function featureOf(round)
    if type(round) ~= "table" then return false end
    if round.feature or round.jackpot then return true end

    for _, ev in ipairs(type(round.timeline) == "table" and round.timeline or {}) do
        if type(ev.t) == "string" and ev.t:find("_start$") then return true end
    end

    return false
end

local function statusOf(m)
    local who = casino.seats.who(m.place.id)
    local near = casino.machineNear and casino.machineNear.current()
    local best = "idle"

    for seat, view in ipairs(m.seats) do
        local handpay = view.floor and view.floor.handpay
        local status = "idle"

        if handpay and handpay.phase == "wait" then
            status = "handpay"
        elseif featureOf(view.round) then
            status = "feature"
        elseif who[seat] or view.round then
            status = "play"
        elseif near and near.id == m.place.id and near.seat == seat then
            status = "near"
        end

        if RANK[status] > RANK[best] then best = status end
    end

    return best
end

local function metersOf(members)
    local out, any = {}, false

    for _, m in ipairs(members) do
        for _, view in ipairs(m.seats) do
            local jackpots = type(view.state) == "table" and type(view.state.jackpots) == "table" and view.state.jackpots or {}

            for _, level in ipairs(LEVELS) do
                local value = tonumber(jackpots[level])
                local key = level:upper()

                if value and value > (out[key] or -1) then
                    out[key], any = value, true
                end
            end
        end
    end

    return any and out or nil
end

local function stripsOf(s)
    for _, m in ipairs(s.members or {}) do casino.machineCabinet.setStrip(m, s.stripSlot or "b_att") end
end

local function colourOf(s)
    local def = MS.GAMES[s.place.game]

    return def and def.colour or nil
end

local function initOf(s)
    local house = MS.houseLight and MS.houseLight(s.place)

    return {
        t = "init", game = s.place.game, bank = s.place.bank, index = s.size or 0, colour = house or colourOf(s),
        house = house ~= nil, meters = s.meters, machines = s.machines,
    }
end

local function refresh(s, now)
    local D = casino.machineDui
    local members = membersOf(s)
    local size = 0
    local machines = {}
    local active = false

    for _, m in ipairs(members) do size = math.max(size, tonumber(m.place.bankSize) or 0, tonumber(m.place.bankIndex) or 0) end

    for i = 1, size do machines[i] = "none" end

    for _, m in ipairs(members) do
        local i = tonumber(m.place.bankIndex)
        local status = statusOf(m)

        if i and machines[i] then machines[i] = status end

        active = active or status == "play" or status == "feature" or status == "handpay"
    end

    s.dirty, s.refreshedAt = false, now
    s.members, s.size, s.machines, s.meters, s.active = members, size, machines, metersOf(members), active
    stripsOf(s)

    if not s.slot then return end

    local house = MS.houseLight and MS.houseLight(s.place)
    local houseMark = house and table.concat(house, ",") or "-"

    if s.houseMark ~= nil and s.houseMark ~= houseMark then D.send(s.slot, initOf(s)) end

    s.houseMark = houseMark

    local mark = json.encode({ s.meters or false, machines })

    if mark == s.sentMark then return end

    s.sentMark = mark

    if s.meters then
        local message = { t = "meters" }

        for key, value in pairs(s.meters) do message[key] = value end

        D.send(s.slot, message)
    end

    D.send(s.slot, { t = "state", machines = machines })
end

function Bank.touched(m)
    local bank = m and tonumber(m.place.bank)

    if not bank then return end

    for _, s in pairs(signs) do
        if tonumber(s.place.bank) == bank then s.dirty = true end
    end
end

local function hitOn(s, hit)
    local messages = { { t = "bank", effect = hit.effect or "strobe", from = 0, colour = hit.colour, dur = tonumber(hit.dur) } }

    if hit.label then
        local m = casino.machineCabinet.get(hit.machine)

        messages[#messages + 1] = {
            t = "hit", level = tostring(hit.label), amount = tonumber(hit.amount) or 0, bank = s.place.bank,
            machine = m and tonumber(m.place.bankIndex) or nil,
        }
    end

    s.dirty = true

    if not s.slot then
        s.waiting = messages

        return
    end

    for _, message in ipairs(messages) do casino.machineDui.send(s.slot, message) end
end

RegisterNetEvent("gg_casino:machines:bankHit", function(signId, hit)
    local s = signs[tonumber(signId)]

    if not s or type(hit) ~= "table" then return end

    s.heardAt = GetGameTimer()
    hitOn(s, hit)
end)

local function podOf(placeId)
    local m = casino.machineCabinet.get(placeId)
    local bank = m and tonumber(m.place.bank)

    if not bank then return nil end

    for _, s in pairs(signs) do
        if s.pod and not s.gone and tonumber(s.place.bank) == bank then return s, m end
    end

    return nil
end

function Bank.round(placeId, seat, round)
    if type(round) ~= "table" or not podOf(placeId) then return end

    local id = tonumber(placeId)

    jackpots[id] = jackpots[id] or {}
    jackpots[id][tonumber(seat) or 1] = round.jackpot or false
end

RegisterNetEvent("gg_casino:machines:page", function(placeId, seat, message)
    if type(message) ~= "table" or message.t ~= "bank" or message.effect ~= "strobe" then return end

    local s = podOf(placeId)
    local now = GetGameTimer()

    if not s or now - (s.relayedAt or -REPEAT_MS) < REPEAT_MS then return end

    s.relayedAt = now

    local hit = { effect = "strobe", colour = message.colour, dur = message.dur }

    for _, m in ipairs(membersOf(s)) do
        for i, view in ipairs(m.seats) do
            local handpay = view.floor and view.floor.handpay

            if handpay and handpay.phase == "wait" then
                hit.machine, hit.amount = m.place.id, handpay.amount
                hit.label = jackpots[m.place.id] and jackpots[m.place.id][i] or nil
            end
        end
    end

    SetTimeout(RELAY_MS, function()
        if not s.gone and (s.heardAt or -1) < now then hitOn(s, hit) end
    end)
end)

local function spawnSign(place, base)
    local body = casino.machineCabinet.object(base, vector3(place.x, place.y, place.z), place.h)

    if not body then return nil end

    local D = casino.machineDui
    local s = { place = place, body = body, base = base, dirty = true }

    D.hold(ATTRACT, D.bankUrl("att", nil, nil, "attract"), MS.BANK_ATLAS[1], MS.BANK_ATLAS[2], MS.VEGAS_TXD, true)
    attractMark = nil
    setPanel(s, panelOf(s, "b_att"))

    signs[place.id] = s

    return s
end

local function despawn(place, s)
    s.gone = true
    signs[place.id] = nil

    if s.slot then casino.machineDui.release("bank", place.id) end

    for _, m in ipairs(s.members or {}) do jackpots[m.place.id] = nil end

    casino.machineDui.drop(ATTRACT)
    P.delete(s.panel)
    P.delete(s.body)
end

local pod = { despawn = despawn }

function pod.spawn(place)
    local s = spawnSign(place, P.fits("bank_pod", place.model) and place.model or MS.podModel(place.family))

    if s then s.pod = true end

    return s
end

P.handlers.bank_pod = pod

local function toAttract(nearest)
    local s = nearest.s
    local house = MS.houseLight and MS.houseLight(s.place)
    local message = {
        t = "attract", game = s.place.game, bank = s.place.bank, meters = s.meters,
        colour = house or colourOf(s), house = house ~= nil,
    }
    local mark = json.encode(message)

    if mark == attractMark then return end

    attractMark = mark
    casino.machineDui.send(ATTRACT, message)
end

local function tick()
    local D = casino.machineDui
    local here = casino.here()
    local now = GetGameTimer()
    local wanted, nearest = {}, nil

    for _, s in pairs(signs) do
        if not s.gone then
            if s.dirty or now - (s.refreshedAt or 0) > REFRESH_MS then refresh(s, now) end

            local d = #(here - vector3(s.place.x, s.place.y, s.place.z))

            if s.active and d < RANGE then wanted[#wanted + 1] = { s = s, d = d } end
            if not nearest or d < nearest.d then nearest = { s = s, d = d } end
        end
    end

    if nearest then toAttract(nearest) end

    table.sort(wanted, function(a, b) return a.d < b.d end)
    local keep = {}

    for i = 1, math.min(#wanted, D.POOLS.bank.size) do keep[wanted[i].s] = true end

    for _, s in pairs(signs) do
        if s.slot and not keep[s] then
            s.slot, s.stripSlot = nil, nil
            setPanel(s, panelOf(s, "b_att"))
            stripsOf(s)
            D.release("bank", s.place.id)
        end
    end

    for s in pairs(keep) do
        if not s.slot then
            local name, n = D.claim("bank", s.place.id)

            if name then
                local slot = ("b%02d"):format(n)
                local model = panelOf(s, slot)

                if casino.machineCabinet.has(model) then P.load(model) end

                D.point("bank", name, D.bankUrl(slot, s.place.game, s.place.bank, "play"))

                if s.gone then
                    D.release("bank", s.place.id)
                else
                    s.slot, s.sentMark = name, nil
                    D.send(name, initOf(s))

                    for _, message in ipairs(s.waiting or {}) do D.send(name, message) end

                    s.waiting = nil
                    D.whenLive(name, function() return not s.gone and s.slot == name end, function()
                        s.stripSlot = slot
                        setPanel(s, model)
                        stripsOf(s)
                    end)
                end
            end
        end
    end

    local idle = {}

    for _, s in pairs(signs) do
        if not s.gone then
            local list = s.slot and {} or idle

            list[#list + 1] = s.panel and DoesEntityExist(s.panel) and GetEntityCoords(s.panel) or vector3(s.place.x, s.place.y, s.place.z + 2.5)

            for _, m in ipairs(s.members or {}) do list[#list + 1] = vector3(m.place.x, m.place.y, m.place.z + 1.0) end

            if s.slot then D.spots(s.slot, list) end
        end
    end

    D.spots(ATTRACT, idle)
end

-- Parked (no thread) while no bank sign is drawn here.
P.loop("Bank signs", function()
    if not next(signs) then return nil end

    local ok, err = pcall(tick)

    if not ok then gg.print.error(("Bank signs: %s"):format(tostring(err))) end

    return 500
end, true)

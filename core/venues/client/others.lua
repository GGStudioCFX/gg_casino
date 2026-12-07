casino = casino or {}

local B = casino.builder

local TICK = 1000
local STEP_MAX = 2000
local FAR_SPEED = 70.0
local NEAR = 200.0
local WITHIN = 1.0
local LIFT = 1.0

local SCAN = 5000
local QUICK = 6

local FAR = 5000

local held = {}
local watch = {}
local away = GlobalState.gg_casino_away or {}

local function rows()
    local list = cfg.settings and cfg.settings.casinos and cfg.settings.casinos.list

    return type(list) == "table" and list or {}
end

local ONE = 0.5

local function u32(n)
    n = math.tointeger(n)

    return n and (n & 0xFFFFFFFF) or 0
end

local function hideAt(h, x, y, z, r, hash)
    CreateModelHide(x, y, z, r, hash, true)

    local key = ("%d@%.2f,%.2f,%.2f/%.2f"):format(hash, x, y, z, r)
    local done = h.hides[key] or { x = x, y = y, z = z, r = r, hash = hash, n = 0 }

    done.n = done.n + 1
    h.hides[key] = done
end

local function hideProp(h, obj, hash)
    SetEntityVisible(obj, false, false)
    SetEntityCollision(obj, false, false)
    h.ents[obj] = u32(hash)
end

local function hashOf(model)
    if type(model) == "number" then return model end
    if type(model) ~= "string" or not model:match("%S") then return nil end

    model = model:match("^%s*(.-)%s*$")

    return tonumber(model) or joaat(model)
end

local function makePlan(row)
    local s = B.SHIPPED_BY_ID and B.SHIPPED_BY_ID[tostring(row.id)]
    local t = s and s.takeover
    local c = type(row.centre) == "table" and tonumber(row.centre.x) and row.centre or nil
    local plan = { sets = {}, hide = {} }

    if type(row.sets_off) == "table" then
        for _, set in ipairs(row.sets_off) do
            local name = type(set) == "table" and set.name or set

            if type(name) == "string" and name:match("%S") then plan.sets[#plan.sets + 1] = name:match("^%s*(.-)%s*$") end
        end
    elseif t then
        for _, name in ipairs(t.sets_off or {}) do plan.sets[#plan.sets + 1] = name end
    end

    if type(row.hide) == "table" then
        for _, m in ipairs(row.hide) do
            local hash = type(m) == "table" and hashOf(m.model) or nil
            local at = hash and type(m.at) == "table" and tonumber(m.at.x) and m.at or nil

            if at then
                plan.hide[#plan.hide + 1] = { hash = hash, x = at.x + 0.0, y = at.y + 0.0, z = at.z + 0.0, r = (tonumber(m.r) or WITHIN) + 0.0 }
            elseif hash and c then
                local reach = (tonumber(row.reach) or B.REACH.default) + 0.0

                plan.hide[#plan.hide + 1] = { hash = hash, x = c.x + 0.0, y = c.y + 0.0, z = c.z + 0.0, r = reach, wide = true }
            end
        end
    elseif t then
        for _, m in ipairs(t.hide or {}) do
            if m.x then
                plan.hide[#plan.hide + 1] = { hash = joaat(m.model), x = m.x, y = m.y, z = m.z, r = m.r or WITHIN }
            elseif c then
                local reach = (tonumber(row.reach) or B.REACH.default) + 0.0

                plan.hide[#plan.hide + 1] = { hash = joaat(m.model), x = c.x + 0.0, y = c.y + 0.0, z = c.z + 0.0, r = reach, wide = true }
            end
        end
    end

    if #plan.sets == 0 and #plan.hide == 0 then return nil end

    local home = not t and c and B.shippedAt and B.shippedAt(c) or nil
    local inner = (t and t.interior) or (home and home.takeover and home.takeover.interior) or nil

    plan.interior = inner or (c and { x = c.x + 0.0, y = c.y + 0.0, z = c.z + LIFT }) or nil

    if not plan.interior then return nil end

    plan.building = (type(row.building) == "string" and row.building:match("%S") and row.building:match("^%s*(.-)%s*$"))
        or (s and s.building) or nil

    local parts = { table.concat(plan.sets, ",") }

    for _, m in ipairs(plan.hide) do parts[#parts + 1] = ("%d@%.2f,%.2f,%.2f/%.2f"):format(m.hash, m.x, m.y, m.z, m.r) end

    plan.sig = table.concat(parts, ";")

    return plan
end

local plans = setmetatable({}, { __mode = "k" })

local function planOf(row)
    local kept = plans[row]

    if kept and kept.id == row.id and kept.sets_off == row.sets_off and kept.hide == row.hide and kept.centre == row.centre
        and kept.reach == row.reach and kept.building == row.building then
        return kept.plan
    end

    local plan = makePlan(row)

    plans[row] = { plan = plan, id = row.id, sets_off = row.sets_off, hide = row.hide, centre = row.centre, reach = row.reach, building = row.building }

    return plan
end

local function wanted(row, plan)
    if row.present == "off" or (row.present == "hand" and row.world == false) then return false end

    local building = plan.building

    if building then
        if GetResourceState(building) ~= "started" then return false end
        if type(away) == "table" and away[building] then return false end
    end

    return true
end

local function take(id, plan, w)
    local p = plan.interior
    local interior = GetInteriorAtCoords(p.x, p.y, p.z)

    if interior == 0 or not IsInteriorReady(interior) then return end

    local h = held[id]

    if not h then
        h = { sets = {}, hides = {}, ents = {} }
        held[id] = h
    end

    h.interior, h.building, h.sig = interior, plan.building, plan.sig

    local changed = false

    for _, name in ipairs(plan.sets) do
        if IsInteriorEntitySetActive(interior, name) then
            DeactivateInteriorEntitySet(interior, name)
            h.sets[name] = true
            changed = true
        end
    end

    if changed then
        RefreshInterior(interior)
        w.quick = QUICK
    end

    local inside = GetInteriorFromEntity(PlayerPedId()) == interior

    if inside and not w.inside then w.quick = QUICK end

    w.inside = inside

    local now = GetGameTimer()

    if w.quick <= 0 and now < w.at then return end

    if w.quick > 0 then w.quick = w.quick - 1 end

    w.at = now + SCAN

    for obj, hash in pairs(h.ents) do
        if not DoesEntityExist(obj) or u32(GetEntityModel(obj)) ~= hash then h.ents[obj] = nil end
    end

    local wide = {}

    for _, m in ipairs(plan.hide) do
        if m.wide then wide[u32(m.hash)] = m end
    end

    if next(wide) then
        for _, obj in ipairs(GetGamePool("CObject")) do
            local m = wide[u32(GetEntityModel(obj))]

            if m and IsEntityVisible(obj) and not IsEntityAMissionEntity(obj) then
                local at = GetEntityCoords(obj)

                if #(at - vector3(m.x, m.y, m.z)) <= m.r then
                    hideAt(h, at.x, at.y, at.z, ONE, m.hash)
                    hideProp(h, obj, m.hash)
                end
            end
        end
    end

    for _, m in ipairs(plan.hide) do
        local prop = GetClosestObjectOfType(m.x, m.y, m.z, m.r, m.hash, false, false, false)

        if prop ~= 0 and IsEntityVisible(prop) and not IsEntityAMissionEntity(prop) then
            hideAt(h, m.x, m.y, m.z, m.r, m.hash)
            hideProp(h, prop, m.hash)
        end
    end
end

local function give(id)
    local h = held[id]

    watch[id] = nil

    if not h then return end

    held[id] = nil

    if h.interior ~= 0 and IsValidInterior(h.interior) and (not h.building or GetResourceState(h.building) == "started") then
        local any = false

        for name in pairs(h.sets) do
            ActivateInteriorEntitySet(h.interior, name)
            any = true
        end

        if any then RefreshInterior(h.interior) end
    end

    for _, done in pairs(h.hides) do
        for _ = 1, done.n do RemoveModelHide(done.x, done.y, done.z, done.r, done.hash, false) end
    end

    for obj, hash in pairs(h.ents or {}) do
        if DoesEntityExist(obj) and u32(GetEntityModel(obj)) == hash and not IsEntityAMissionEntity(obj) then
            SetEntityVisible(obj, true, false)
            SetEntityCollision(obj, true, true)
        end
    end
end

local function pass(fresh)
    local me = casino.here()
    local seen = {}
    local nearest = math.huge

    for _, row in ipairs(rows()) do
        if type(row) == "table" and row.id ~= nil then
            local id = tostring(row.id)
            local plan = planOf(row)

            seen[id] = true

            if plan then
                local dx, dy = me.x - plan.interior.x, me.y - plan.interior.y

                nearest = math.min(nearest, math.sqrt(dx * dx + dy * dy) - NEAR)
            end

            if held[id] and (not plan or held[id].sig ~= plan.sig) then give(id) end

            if plan and wanted(row, plan) then
                local dx, dy = me.x - plan.interior.x, me.y - plan.interior.y

                if dx * dx + dy * dy <= NEAR * NEAR then
                    local w = watch[id]

                    if not w then
                        w = { quick = QUICK, at = 0 }
                        watch[id] = w
                    elseif fresh then
                        w.quick = QUICK
                    end

                    take(id, plan, w)
                else
                    watch[id] = nil
                end
            elseif plan then
                give(id)
            else
                watch[id] = nil
            end
        end
    end

    for id in pairs(held) do
        if not seen[id] then give(id) end
    end

    for id in pairs(watch) do
        if not seen[id] then watch[id] = nil end
    end

    return nearest
end

local poked = false

CreateThread(function()
    while true do
        local ok, gap = pcall(pass)

        if not ok then gap = 0 end

        poked = false

        if type(gap) == "number" and gap > 0 then
            local from = casino.here()
            local half = gap / 2
            local untilAt = GetGameTimer() + FAR
            -- Far off it looks again once a fast car (FAR_SPEED) could have covered half the gap, every TICK at the
            -- soonest and STEP_MAX at the latest.
            local step = math.max(TICK, math.min(STEP_MAX, math.floor(half / FAR_SPEED * 1000.0)))

            repeat
                Wait(step)

                local now = casino.here()
                local dx, dy = now.x - from.x, now.y - from.y
            until poked or GetGameTimer() >= untilAt or dx * dx + dy * dy >= half * half
        else
            Wait(TICK)
        end
    end
end)

AddStateBagChangeHandler("gg_casino_away", "global", function(_, _, value)
    away = type(value) == "table" and value or {}
    poked = true

    CreateThread(function() pcall(pass, true) end)
end)

for _, s in ipairs(B.SHIPPED or {}) do
    for _, key in ipairs(s.takeover and s.takeover.bags or {}) do
        AddStateBagChangeHandler(key, "global", function()
            poked = true

            SetTimeout(250, function() pcall(pass, true) end)
        end)
    end
end

settings.onChange(function(changed)
    for _, path in ipairs(type(changed) == "table" and changed or {}) do
        if path == "settings.casinos.list" then
            for row in pairs(plans) do plans[row] = nil end

            poked = true

            SetTimeout(250, function() pcall(pass, true) end)
            return
        end
    end
end)

AddEventHandler("onClientResourceStop", function(res)
    if res ~= GetCurrentResourceName() then return end

    for id in pairs(held) do pcall(give, id) end
end)

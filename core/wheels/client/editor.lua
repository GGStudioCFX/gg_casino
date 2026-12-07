casino = casino or {}

local W = casino.wheel
local P = casino.places
local H = casino.hands

local E = {}

casino.wheelEditor = E

local editing = nil

function E.busy()
    return editing ~= nil
end

local function aim(e, ms)
    local place = P.get(e.id)

    if not place then return end

    local plan, A = casino.wheels.plan(e.id)

    A = A or W.anchorsOf(W.cleanLook(e.def))
    e.built = plan and (plan.type .. ":" .. plan.size) or nil

    local view = A.edit

    H.view.open(P.toWorld(place, view.eye.x, view.eye.y, view.eye.z), P.toWorld(place, view.aim.x, view.aim.y, view.aim.z), view.fov, ms or 900)
end

local function close(saved)
    local e = editing

    if not e then return end

    editing = nil

    SetNuiFocus(false, false)
    SendNUIMessage({ action = "wheel:close" })
    casino.wheels.preview(e.id, nil)
    H.view.close(800)

    if not saved then TriggerServerEvent("gg_casino:wheel:editDone", e.id) end
end

E.close = close

RegisterNetEvent("gg_casino:wheel:editing", function(placeId, def, rules, extra)
    local place = P.get(placeId)

    if editing or not place or type(def) ~= "table" then
        TriggerServerEvent("gg_casino:wheel:editDone", placeId)

        return
    end

    extra = type(extra) == "table" and extra or {}
    editing = { id = place.id, def = def, images = {} }

    for _, item in ipairs(type(extra.items) == "table" and extra.items or {}) do
        if type(item) == "table" and type(item.name) == "string" and type(item.image) == "string" then editing.images[item.name] = item.image end
    end

    casino.wheels.ensureFace(place.id)
    aim(editing)

    SetNuiFocus(true, true)
    SendNUIMessage({
        action = "wheel:edit",
        data = {
            def       = def,
            rules     = rules or {},
            kinds     = W.KINDS,
            colors    = W.COLORS,
            glyphs    = W.GLYPHS,
            looks     = extra.looks or W.LOOKS,
            templates = extra.templates or W.readyWheels(),
            items     = extra.items,
        },
    })
end)

RegisterNetEvent("gg_casino:wheel:saved", function(placeId, ok, message)
    if not editing or editing.id ~= placeId then return end

    SendNUIMessage({ action = "wheel:saved", data = { ok = ok == true, message = message } })

    if ok then
        local e = editing

        SetTimeout(700, function()
            if editing == e then close(true) end
        end)
    end
end)

local function iconOf(prize, images)
    if type(prize) ~= "table" then return "nothing" end
    if prize.kind == "item" then return images[prize.item] or W.imageOf(prize.item) or "star" end

    return W.iconOf(prize)
end

local function whole(value, least, fallback)
    return math.max(least, math.floor(tonumber(value) or fallback))
end

local function draftOf(def, ret, images)
    local segments = {}
    local top, topWorth = nil, 0

    for index, segment in ipairs(type(def.segments) == "table" and def.segments or {}) do
        if index > W.MOST then break end
        if type(segment) ~= "table" then break end

        local prize = type(segment.prize) == "table" and segment.prize or { kind = "nothing" }
        local box = nil

        if prize.kind == "mystery" and type(prize.box) == "table" then
            box = {}

            for i, entry in ipairs(prize.box) do
                if i > 24 or type(entry) ~= "table" then break end

                local inner = type(entry.prize) == "table" and entry.prize or { kind = "nothing" }

                box[i] = { label = tostring(entry.label or "?"):sub(1, 24), kind = tostring(inner.kind or "nothing"), icon = iconOf(inner, images) }
            end
        end

        segments[index] = {
            label  = tostring(segment.label or ""):sub(1, 24),
            color  = type(segment.color) == "string" and segment.color:match("^#%x%x%x%x%x%x$") and segment.color:lower() or nil,
            weight = whole(segment.weight, 1, 1),
            kind   = tostring(prize.kind or "nothing"),
            icon   = iconOf(prize, images),
            item   = prize.kind == "item" and tostring(prize.item or "") or nil,
            count  = prize.kind == "item" and whole(prize.count, 1, 1) or nil,
            box    = box,
            boost  = def.boost == true and casino.odds.boostable({ prize = prize }) or nil,
        }

        local ok, worth = pcall(casino.odds.worth, prize)

        if ok and (tonumber(worth) or 0) > topWorth then top, topWorth = segments[index].label, worth end
    end

    local draft = W.cleanLook(def)

    draft.label    = tostring(def.label or ""):sub(1, 40)
    draft.price    = whole(def.price, 0, 0)
    draft.every    = whole(def.every, 0, 0)
    draft.boost    = def.boost == true or nil
    draft.top      = top
    draft.ret      = tonumber(ret) or 0
    draft.segments = segments

    return draft
end

RegisterNUICallback("wheel_preview", function(data, cb)
    cb(true)

    if not editing or type(data) ~= "table" or type(data.def) ~= "table" then return end

    local draft = draftOf(data.def, data.ret, editing.images)

    if #draft.segments == 0 then return end

    editing.def = data.def
    casino.wheels.preview(editing.id, draft)

    local plan = casino.wheels.plan(editing.id)

    if plan and plan.type .. ":" .. plan.size ~= editing.built then aim(editing, 700) end
end)

RegisterNUICallback("wheel_save", function(data, cb)
    cb(true)

    if not editing or type(data) ~= "table" or type(data.def) ~= "table" then return end

    TriggerServerEvent("gg_casino:wheel:save", editing.id, data.def)
end)

RegisterNUICallback("wheel_close", function(_, cb)
    cb(true)
    close(false)
end)

AddEventHandler("onResourceStop", function(resource)
    if resource ~= GetCurrentResourceName() or not editing then return end

    SetNuiFocus(false, false)
end)

casino = casino or {}

local P = casino.places
local LK = casino.looks

function P.real(model)
    local def = LK.of(model)

    return def and def.body or model
end

local function part(model, body, alpha, spins)
    local hash = P.load(model)

    if not hash or not DoesEntityExist(body) then return nil end

    local at = GetEntityCoords(body)
    local entity = CreateObjectNoOffset(hash, at.x, at.y, at.z, false, false, false)
    local bone = spins and GetEntityBoneIndexByName(body, LK.SPIN.bone) or -1

    SetEntityCollision(entity, false, false)

    if bone ~= -1 then
        local o, r = LK.SPIN.offset, LK.SPIN.rot

        AttachEntityToEntity(entity, body, bone, o[1], o[2], o[3], r[1], r[2], r[3], false, false, false, false, 2, true)
    else
        AttachEntityToEntity(entity, body, 0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, false, false, false, false, 2, true)
    end

    SetEntityLodDist(entity, GetEntityLodDist(body))

    if alpha then SetEntityAlpha(entity, alpha, false) end

    SetModelAsNoLongerNeeded(hash)

    return entity
end

local function ownerOf(look, field)
    return ("%s:%s"):format(tostring(look), field)
end

local function choose(look, field, model, part, hex)
    local TC = casino.tableColours
    local slot, shows

    if TC and hex then slot, shows = TC.take(ownerOf(look, field), model, part, hex) end

    if slot and shows then return TC.model(model, slot), TC.row(TC.poolOf(model), part, hex), true end

    if slot then look.waiting = true end

    return model, LK.row(part, hex), false
end

function LK.dress(body, model, alpha, cash, colors)
    local def = LK.of(model)

    if not def or not body or not DoesEntityExist(body) then return nil end

    local look = { model = model, body = body, cash = cash == true, alpha = alpha, props = {}, models = {} }
    local shown = type(colors) == "table" and colors or {}

    look.models.felt = choose(look, "felt", def.felt, "felt", shown.felt)
    look.models.chairs = choose(look, "chairs", def.chairs, "chairs", shown.chairs)
    look.felt = part(look.models.felt, body, alpha)
    look.chairs = part(look.models.chairs, body, alpha)

    if def.tray then look.tray = part(look.cash and def.trayCash or def.tray, body, alpha) end

    for index, prop in ipairs(def.props or {}) do
        local name = choose(look, "prop" .. index, LK.propModel(prop, colors), prop.part, shown[prop.part])

        look.props[index] = { prop = prop, model = name, entity = part(name, body, alpha, prop.spins) }
    end

    if not DoesEntityExist(body) then
        LK.strip(look)

        return nil
    end

    return look
end

local function remove(entity)
    if entity and DoesEntityExist(entity) then
        DetachEntity(entity, false, false)
        SetEntityAsMissionEntity(entity, false, true)
        DeleteObject(entity)
    end
end

local function swap(look, entity, name, spins)
    local made = name and part(name, look.body, look.alpha, spins) or nil

    if look.stripped then
        remove(made)
        made = nil
    end

    remove(entity)

    return made
end

local paintNow

function LK.paint(look, colors)
    if not look or look.stripped then return end

    if look.busy then
        look.again = colors

        return
    end

    look.busy = true

    local ok, err = pcall(paintNow, look, colors)

    while ok and look.again and not look.stripped do
        local again = look.again

        look.again = nil
        ok, err = pcall(paintNow, look, again)
    end

    look.busy, look.again = nil, nil

    if not ok then error(err, 0) end
end

paintNow = function(look, colors)
    if not look or look.stripped then return end

    local function tint(entity, row)
        if entity and DoesEntityExist(entity) then SetObjectTextureVariation(entity, row) end
    end

    local def = LK.of(look.model) or {}

    look.models = look.models or {}
    look.waiting = nil

    for _, field in ipairs({ "felt", "chairs" }) do
        if def[field] then
            local name, row = choose(look, field, def[field], field, colors[field])

            if name ~= look.models[field] then
                look[field], look.models[field] = swap(look, look[field], name), name
            end

            tint(look[field], row)
        end
    end

    tint(look.body, LK.row("body", colors.body))

    local overlay, row, slotted = choose(look, "overlay", def.body, "body", colors.body)

    overlay = slotted and overlay or nil

    if overlay ~= look.models.overlay then
        look.overlay, look.models.overlay = swap(look, look.overlay, overlay), overlay
    end

    tint(look.overlay, row)

    for index, held in ipairs(look.props or {}) do
        local name, propRow = choose(look, "prop" .. index, LK.propModel(held.prop, colors), held.prop.part, colors[held.prop.part])

        if name ~= held.model then
            held.model, held.entity = name, swap(look, held.entity, name, held.prop.spins)
        end

        tint(held.entity, propRow)
    end

    look.key, look.colors = LK.key(colors), colors

    if look.waiting and casino.tableColours and not look.onPainted then
        look.onPainted = function()
            look.onPainted = nil

            if not look.stripped and look.colors then LK.paint(look, look.colors) end
        end

        casino.tableColours.whenPainted(look.onPainted)
    end
end

function LK.strip(look)
    if not look then return end

    look.stripped = true

    for _, field in ipairs({ "felt", "chairs", "tray", "overlay" }) do
        local entity = look[field]

        look[field] = nil
        remove(entity)
    end

    local props = look.props or {}

    look.props = {}

    for _, held in ipairs(props) do remove(held.entity) end

    local TC = casino.tableColours

    if TC then
        for _, field in ipairs({ "felt", "chairs", "overlay" }) do TC.release(ownerOf(look, field)) end

        for index in ipairs(props) do TC.release(ownerOf(look, "prop" .. index)) end
    end
end

function P.dress(place, state)
    local def = LK.of(place.model)
    local body = type(state) == "table" and state.table or nil

    if not def or type(body) ~= "number" or not DoesEntityExist(body) or state.tableLookGone then return end

    local look = state.tableLook
    local cash = def.tray ~= nil and casino.cashTables ~= nil and casino.cashTables.at(place) == true

    local colors = LK.colours(place.model, place.colors)

    if not look or look.body ~= body or look.model ~= place.model or look.cash ~= cash then
        P.undress(state, true)

        look = LK.dress(body, place.model, nil, cash, colors)

        if not look then return end

        if state.tableLookGone then
            LK.strip(look)

            return
        end

        state.tableLook = look
    end

    if look.key ~= LK.key(colors) then LK.paint(look, colors) end
end

function P.undress(state, again)
    if type(state) ~= "table" then return end

    if not again then state.tableLookGone = true end

    local look = state.tableLook

    state.tableLook = nil
    LK.strip(look)
end

function P.dressGhost(entity, model, colors, alpha)
    local shown = LK.colours(model, colors)
    local look = LK.dress(entity, model, alpha, nil, shown)

    if look then LK.paint(look, shown) end

    return look
end

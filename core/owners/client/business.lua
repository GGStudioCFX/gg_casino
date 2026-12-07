casino = casino or {}

local BZ = casino.business
local P = casino.places
local OF = casino.office

local handler = {}

local function addZone(state)
    local place = state.place
    local B = casino.builder
    local size = B.zoneOf(BZ.DESK, place.zone)
    local mx, my, mz = B.zoneMiddle(BZ.DESK, size, place.own)
    local at = P.toWorld(place, mx, my, mz)

    if type(place.own) == "table" and place.own.auto then at = state.screenAt + vector3(0.0, 0.0, 0.3) end

    state.zone = gg.target.addBoxZone({
        name = ("gg_casino_office_%d"):format(place.id), coords = at, size = vector3(size.w, size.d, size.h),
        rotation = state.screenH, radius = math.max(size.w, size.d) * 0.5, options = state.options,
    })
    state.size = ("%.1f %.1f %.1f"):format(size.w, size.d, size.h)
end

function handler.spawn(place)
    local L = BZ.LAYOUT
    local def = P.KINDS[BZ.DESK]
    local h = place.h or 0.0
    local own = type(place.own) == "table" and place.own or nil
    local screenH = (h + L.monitor.turn) % 360.0
    local desk, screenAt

    if own and own.auto then
        screenAt = P.toWorld(place, 0.0, 0.0, L.monitor.z - L.top)
    elseif own then
        screenAt = P.toWorld(place, 0.0, own.screen or BZ.OWN.screen, (own.top or BZ.OWN.top) + (L.monitor.z - L.top))
    else
        desk = P.object(place.model or def.model, P.toWorld(place, 0.0, 0.0, L.lift), h)
        screenAt = P.toWorld(place, L.monitor.x, L.monitor.y, L.monitor.z)
    end

    local monitor = P.object(OF.MONITOR.model, screenAt, screenH)
    local state = { place = place, table = desk, monitor = monitor }

    local options = {
        {
            name        = "gg_casino_office_menu",
            label       = lang:get("office_menu_target"),
            icon        = "fa-solid fa-tablet-screen-button",
            distance    = L.reach,
            canInteract = function()
                local ped = PlayerPedId()

                return casino.tablet ~= nil and not casino.tablet.isOut() and not IsPedInAnyVehicle(ped, false) and not IsEntityDead(ped)
            end,
            onSelect    = function() casino.tablet.openDesk(state.place.id) end,
        },
    }

    state.options, state.screenAt, state.screenH = options, screenAt, screenH
    addZone(state)

    return state
end

function handler.changed(place, state)
    state.place = place

    local size = casino.builder.zoneOf(BZ.DESK, place.zone)

    if size and ("%.1f %.1f %.1f"):format(size.w, size.d, size.h) ~= state.size then
        if state.zone then gg.target.removeZone(state.zone) end

        state.zone = nil
        addZone(state)
    end
end

function handler.despawn(place, state)
    if state.zone then gg.target.removeZone(state.zone) end

    P.delete(state.monitor)
    P.delete(state.table)

    state.monitor, state.table, state.zone = nil, nil, nil
end

P.handlers[BZ.DESK] = handler

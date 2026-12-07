casino = casino or {}

local P = casino.places
local Pile = casino.pile

local T = {}

casino.tables = T

T.KINDS = { "blackjack", "roulette", "baccarat" }

T.ownPiles = T.ownPiles or {}

T.offFelt = { roulette = true }

function T.seat(state, seat)
    local def = P.KINDS[state.place.kind]
    local prop = state.table

    if not def or not prop or not DoesEntityExist(prop) then return nil end

    local bone = GetEntityBoneIndexByName(prop, def.seat:format(seat))

    if bone == -1 then return nil end

    local rot = GetEntityBoneRotation(prop, bone)
    local at, facing = GetWorldPositionOfEntityBone(prop, bone), rot.z - 90.0
    local layout = Pile.byHand[state.place.kind] and casino.layout[state.place.kind]
    local sit = layout and layout.sit

    if sit then
        local h = math.rad(facing)

        at = at + vector3(math.sin(h) * sit.back, -math.cos(h) * sit.back, sit.up)
    end

    return at, rot, facing
end

function T.onFelt(state, x, y)
    local felt = state.feltAt

    if not felt or felt.table ~= state.table or felt.kind ~= state.place.kind then
        felt = { table = state.table, kind = state.place.kind }
        state.feltAt = felt
    end

    local row = felt[x]
    local at = row and row[y]

    if at then return at end

    local layout = casino.layout[state.place.kind]

    at = GetOffsetFromEntityInWorldCoords(state.table, x, y, layout and layout.felt or 0.948)

    if not row then
        row = {}
        felt[x] = row
    end

    row[y] = at

    return at
end

function T.bank(state, seat)
    local layout = casino.layout[state.place.kind]
    local list = layout and layout.seats[seat] and layout.seats[seat].bank or {}
    local spots = {}

    local from, count = 1, #list

    if Pile.byHand[state.place.kind] and layout and layout.stacks then
        list = layout.stacks[seat] or list
        count = #list

        local chips = casino.pile and #casino.pile.chips() or 0

        if chips > 1 and chips < #list then from, count = (#list - chips) // 2 + 1, chips end
    end

    for index = 1, count do
        local spot = list[from + index - 1]

        spots[index] = T.onFelt(state, spot[1], spot[2])
    end

    return spots
end

function T.spot(state, seat)
    local _, _, facing = T.seat(state, seat)
    local spots = T.bank(state, seat)

    if not facing or #spots == 0 then return nil end

    local sum = vector3(0.0, 0.0, 0.0)

    for _, spot in ipairs(spots) do sum = sum + spot end

    return sum / #spots, facing
end

local function inside(outline, x, y)
    local hit = false
    local j = #outline

    for i = 1, #outline do
        local a, b = outline[i], outline[j]

        if (a[2] > y) ~= (b[2] > y) and x < (b[1] - a[1]) * (y - a[2]) / (b[2] - a[2]) + a[1] then hit = not hit end

        j = i
    end

    return hit
end

local EDGE = 0.0355

function T.fits(state, at)
    local layout = casino.layout[state.place.kind]

    if not layout then return false end

    local own = GetOffsetFromEntityGivenWorldCoords(state.table, at.x, at.y, at.z)

    for k = 0, 7 do
        local a = k * math.pi / 4

        if not inside(layout.outline, own.x + math.cos(a) * EDGE, own.y + math.sin(a) * EDGE) then return false end
    end

    return true
end

function T.pileOf(placeId, seat)
    local state = P.drawn(placeId)
    local entry = state and state.piles and state.piles[seat]

    return entry and entry.pile or nil
end

local function heldSig(held)
    if held == true then return "house" end

    local parts = {}

    for i, kind in ipairs(held) do parts[i] = kind.units .. ":" .. kind.count end

    return table.concat(parts, ",")
end

local function refresh(state)
    if T.ownPiles[state.place.kind] then return end

    if state.refreshing then
        state.again = true

        return
    end

    state.refreshing = true

    repeat
        state.again = false

        local who = casino.seats.who(state.place.id)
        local def = P.KINDS[state.place.kind]
        local cash = casino.cashTables ~= nil and casino.cashTables.at(state.place) == true
        local bare = cash or T.offFelt[state.place.kind] == true

        for seat = 1, def.seats do
            local entry = who[seat]
            local chips = entry and entry.chips or 0
            local have = state.piles[seat]
            local held = Pile.byHand[state.place.kind] and entry and (entry.free or entry.held) or nil
            local sig = held and ("%d|%s"):format(chips, heldSig(held)) or tostring(chips)

            if not (have and have.own) then
                if have and (bare or (have.sig or tostring(have.chips)) ~= sig) then
                    Pile.clear(have.pile)
                    state.piles[seat] = nil
                end

                if chips > 0 and not bare and not state.piles[seat] and not state.gone then
                    local _, _, facing = T.seat(state, seat)
                    local spots = T.bank(state, seat)

                    if facing and #spots > 0 then
                        local most = Pile.most(def.game)
                        local counts = held and (held == true and Pile.countsOf(held, most, #spots) or Pile.exact(held))
                        local pile = held and Pile.lay(spots, facing, counts) or Pile.build(spots, facing, chips, most)

                        state.piles[seat] = { chips = chips, sig = sig, pile = pile }
                    end
                end
            end
        end
    until not state.again or state.gone

    state.refreshing = false
end

AddEventHandler("gg_casino:client:seats", function(placeId)
    local state = P.drawn(placeId)

    if state and state.table then refresh(state) end
end)

local function addTarget(state)
    local id = state.place.id

    gg.target.addEntity(state.table, {
        distance = 2.5,
        options = {
            {
                name     = "gg_casino_table_sit",
                label    = lang:get("table_target_sit"),
                icon     = "fa-solid fa-chair",
                distance = 2.5,
                canInteract = function() return not casino.seats.busy() end,
                onSelect = function() casino.seats.sit(id) end,
            },
        },
    })
end

local handler = {}

function handler.spawn(place)
    local prop = P.object(place.model, vector3(place.x, place.y, place.z), place.h)

    if not prop then return nil end

    local state = { place = place, table = prop, piles = {} }

    addTarget(state)
    refresh(state)

    return state
end

function handler.changed(place, state)
    refresh(state)
end

function handler.despawn(place, state)
    state.gone = true

    if casino.seats.at() == place.id then casino.seats.stand(true) end

    if state.table and DoesEntityExist(state.table) then gg.target.removeEntity(state.table) end

    for _, entry in pairs(state.piles) do Pile.clear(entry.pile) end

    state.piles = {}
    P.delete(state.table)
end

for _, kind in ipairs(T.KINDS) do P.handlers[kind] = handler end

T.handler = handler

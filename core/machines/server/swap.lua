casino = casino or {}

local P = casino.places
local MS = casino.machines

local LOOK = { "family", "trim", "stool", "topper" }

local NEAR = 4.0

local function copy(t)
    local out = {}

    for k, v in pairs(type(t) == "table" and t or {}) do out[k] = v end

    return out
end

MS.SWAP_SHROUD = "it is wider or taller than the room its pod's middle leaves"

local function middleOf(bank)
    for _, place in pairs(P.all()) do
        if place.kind == "bank_pod" and type(place.data) == "table" and tonumber(place.data.bank) == tonumber(bank) then return place end
    end
end

local function modelFor(game, look)
    local def = MS.GAMES[game]
    local model = look.vegas and MS.bodiesOf(look)[1] or (def and def.body)

    return model and P.fits(game, model) and model or P.KINDS[game].model
end

function MS.swapPlan(id, game, look)
    local place = P.get(id)

    if not place then return nil, "no such place" end

    local from, fromKey = MS.footOf(place.kind, place.data, place.model)

    if not from then return nil, "that place is not a machine" end
    if not MS.GAMES[game] or not P.KINDS[game] then return nil, "no such machine" end

    look = type(look) == "table" and look or {}

    local data = copy(place.data)

    for _, key in ipairs(LOOK) do data[key] = nil end

    local drawn = { vegas = false }

    if MS.LOOKS and MS.LOOKS[game] then
        for _, key in ipairs(LOOK) do data[key] = look[key] end

        drawn = MS.lookOf(game, data, nil)

        if drawn.family == "crest" then
            for _, key in ipairs(LOOK) do data[key] = nil end
        else
            for _, key in ipairs(LOOK) do data[key] = drawn[key] end
        end
    end

    local model = modelFor(game, drawn)
    local to, toKey = MS.footOf(game, data, model)

    if not to then return nil, "that machine has no floor box" end

    local middle = data.pod == true and tonumber(data.bank) and middleOf(data.bank) or nil

    local own = middle and (type(middle.data) == "table" and MS.POD_ROOM[middle.data.family] and middle.data.family or tostring(middle.model):match("^gg_cas_bank_pod_(%w+)$"))
    local room = own and MS.POD_ROOM[own]

    if room and toKey ~= own and (-to.l > room.side + MS.FOOT_TOUCH or to.r > room.side + MS.FOOT_TOUCH or to.h > room.roof + MS.FOOT_TOUCH) then
        return nil, MS.SWAP_SHROUD
    end

    local at = MS.swapAt(place, from, to)

    data.spot = at.spot

    local box = MS.footCorners(at, to)
    local hits = {}

    for _, other in pairs(P.all()) do
        if other.id ~= place.id and (other.bucket or 0) == (place.bucket or 0) and not (casino.builder and casino.builder.placeAway and casino.builder.placeAway(other)) then
            local dx, dy = other.x - place.x, other.y - place.y

            if dx * dx + dy * dy <= NEAR * NEAR and math.abs((other.z or 0) - (place.z or 0)) < 2.0 then
                local foot = MS.footOf(other.kind, other.data, other.model)
                local depth = foot and MS.footOverlap(box, MS.footCorners(other, foot)) or 0.0

                if depth > MS.touchOf(data, other.data) then hits[#hits + 1] = { id = other.id, kind = other.kind, depth = math.floor(depth * 1000 + 0.5) / 1000 } end
            end
        end
    end

    table.sort(hits, function(a, b) return a.depth > b.depth end)
    return {
        place = place, kind = game, model = model, data = data, at = at, from = fromKey, to = toKey,
        by = math.floor((from.back - to.back) * 1000 + 0.5) / 1000, hits = hits,
    }
end

function MS.swap(id, game, look, opts)
    local plan, why = MS.swapPlan(id, game, look)

    if not plan then return nil, why end

    local seated = casino.seats and casino.seats.at and casino.seats.at(plan.place.id) or {}

    if next(seated) ~= nil then return nil, "someone is playing it", plan end

    if #plan.hits > 0 and not (opts and opts.force) then
        local hit = plan.hits[1]

        return nil, ("it would stand %.3f m into place %d (%s)"):format(hit.depth, hit.id, hit.kind), plan
    end

    local at = plan.at
    local place, err = P.retype(plan.place.id, { kind = plan.kind, model = plan.model, x = at.x, y = at.y, z = at.z, heading = at.heading, data = plan.data })

    if not place then return nil, err, plan end

    return place, plan
end

exports("swapMachine", function(id, game, look, opts)
    local place, plan = MS.swap(id, game, look, opts)

    if not place then return false, plan end

    return true, { id = place.id, kind = place.kind, model = place.model, x = place.x, y = place.y, z = place.z, heading = place.heading, by = plan.by }
end)

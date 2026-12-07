casino = casino or {}

local S = casino.wheels
local P = casino.places
local W = casino.wheel

local WP = {}

casino.wheelPanel = WP

local function builds(source)
    local B = casino.builder

    if B and B.allowed then return B.allowed(source) == true end

    return S.staff(source)
end

local function workOf(place)
    local BZ = casino.business
    local ok, c = pcall(function() return BZ and BZ.of and BZ.of(place) end)
    return ok and c or nil
end

local function whoAt(source, place)
    if builds(source) then return "staff" end

    local BZ = casino.business
    local c = workOf(place)

    if c and BZ.WHEELS and BZ.WHEELS[BZ.roleIn(source, c)] == true then return "owner" end

    return nil
end

local OWNER_TABS = { "prizes", "look", "hub" }
local STAFF_KINDS = {}

for _, kind in ipairs(W.KINDS) do
    if kind.staff then STAFF_KINDS[#STAFF_KINDS + 1] = kind.id end
end

local function shown(place)
    return place.kind == "prize_wheel" and type(place.data) == "table" and place.data.wheel ~= nil
        and place.data.biz ~= true
end

function WP.listOf(c)
    local BZ = casino.business
    local out = {}

    if not c or not BZ or not BZ.placesOf then return out end

    for _, place in ipairs(BZ.placesOf(c)) do
        local wheel = shown(place) and S.get(place.data.wheel)

        if wheel then
            local row = casino.wheelStudio.rowOf(place)

            local design = row and type(row.design) == "string" and row.design or "classic"
            local own = design == "picture" and row and type(row.picture) == "string" and row.picture ~= "" and row.picture or nil

            out[#out + 1] = {
                place = place.id, label = wheel.label, slots = type(wheel.segments) == "table" and #wheel.segments or 0,
                picture = own or ("wheel/designs/%s.jpg"):format(design == "picture" and "classic" or design),
            }
        end
    end

    table.sort(out, function(a, b)
        if a.label ~= b.label then return tostring(a.label):lower() < tostring(b.label):lower() end

        return a.place < b.place
    end)

    return out
end

local function standing(id)
    local place = P.get(tonumber(id))

    if not place or place.kind ~= "prize_wheel" or type(place.data) ~= "table" then return nil, "wheel_gone" end
    if place.data.biz == true then return nil, "bizwheel_use_app" end

    return place
end

local function refused(key, ...)
    return { ok = false, why = lang:get(key, ...) }
end

local function framing(answer, place, who)
    answer.casino = casino.wheelStudio.casinoOf(place)

    if who == "owner" then
        answer.tabs = OWNER_TABS
        answer.locked_kinds = STAFF_KINDS
    end

    return answer
end

gg.rpc.handle("wheelpanel:open", function(source, id)
    local place, why = standing(id)

    if not place then return refused(why) end

    local who = whoAt(source, place)

    if not who then return refused("wheel_not_yours") end

    local row = casino.wheelStudio.rowOf(place)

    if not row then return refused("wheel_gone") end

    return framing({ ok = true, row = row }, place, who)
end)

gg.rpc.handle("wheelpanel:save", function(source, id, row)
    local place, why = standing(id)

    if not place then return refused(why) end

    local who = whoAt(source, place)

    if not who then return refused("wheel_not_yours") end
    if type(row) ~= "table" then return refused("wheel_no_segments") end

    local ok, key, missing = casino.wheelStudio.save(row, place, who == "staff")

    if not ok then return refused(key) end

    return framing({
        ok = true,
        row = casino.wheelStudio.rowOf(place),
        missing = missing and lang:get("wheel_unknown_item", missing) or nil,
    }, place, who)
end)

gg.rpc.handle("wheelpanel:items", function(source)
    if builds(source) then return S.itemList() end

    local BZ = casino.business

    if BZ and BZ.housesOf and BZ.WHEELS then
        for _, entry in ipairs(BZ.housesOf(source)) do
            if BZ.WHEELS[entry.role] == true then return S.itemList() end
        end
    end

    return {}
end)

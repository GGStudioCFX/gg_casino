casino = casino or {}

local V = setmetatable({}, { __index = function(_, key) return casino.venues[key] end })
local R = {}

casino.patrons = R

R.KINDS = {
    stool   = { sit = true,                                                                             stay = { 70, 200 } },
    chair   = { sit = true,                                                                             stay = { 60, 180 } },
    rocker  = { sit = true,                                                                             stay = { 60, 180 } },
    bench   = { sit = true,                                                                             stay = { 60, 180 } },
    piano   = { sit = true,                                                                             stay = { 60, 150 } },
    smoke   = { scenario = { "WORLD_HUMAN_SMOKING" },                                                   stay = { 40, 90 } },
    jukebox = { scenario = { "PROP_HUMAN_ATM" },                                                        stay = { 15, 30 } },
    lean    = { lean = true,                                                                            stay = { 40, 120 } },
    pool    = { lean = true,                                                                            stay = { 40, 100 } },
    cashier = { clip = { "mp_common", "givetake1_a" }, every = { 6, 10 },                               stay = { 15, 30 } },
}

R.WEIGHT = { stool = 5, piano = 5, jukebox = 3, cashier = 3, pool = 1.5, lean = 1.5, bench = 1, chair = 0.5, rocker = 0.5, smoke = 0.5 }
R.MOST = { piano = 1, jukebox = 1, cashier = 1, smoke = 1, rocker = 1, pool = 2, bench = 2 }

local CLOSE = 4.0
local EYE = 1.4
local GAP = 1.2

local function pick(list) return list[math.random(#list)] end

local function between(range) return range[1] + math.random() * (range[2] - range[1]) end

local function seen(at)
    local me = PlayerPedId()

    if #(GetEntityCoords(me) - at) < CLOSE then return true end

    local eye = at + vector3(0.0, 0.0, EYE)

    if not IsSphereVisible(eye.x, eye.y, eye.z, 0.6) then return false end

    local cam = GetFinalRenderedCamCoord()
    local ray = StartExpensiveSynchronousShapeTestLosProbe(cam.x, cam.y, cam.z, eye.x, eye.y, eye.z, 1 | 16, me, 7)
    local _, hit = GetShapeTestResult(ray)

    return hit == 0 or hit == false
end

local function spots(venue)
    local all = {}

    for _, seat in ipairs(venue.seats or {}) do
        if not seat.staff then all[#all + 1] = seat end
    end

    for _, station in ipairs(venue.stations or {}) do
        if R.KINDS[station.kind] then all[#all + 1] = station end
    end

    return all
end

local function loadModel(model)
    local hash = joaat(model)

    if not IsModelInCdimage(hash) then return nil end

    RequestModel(hash)

    local stop = GetGameTimer() + 5000

    while not HasModelLoaded(hash) do
        if GetGameTimer() > stop then return nil end

        Wait(0)
    end

    return hash
end

local function act(patron)
    local ped, spot, kind = patron.ped, patron.spot, R.KINDS[patron.spot.kind]

    if kind.sit then
        patron.sit = V.sitPed(ped, spot)
    elseif kind.scenario then
        SetEntityCoordsNoOffset(ped, spot.at.x, spot.at.y, spot.at.z + 1.0, false, false, false)
        SetEntityHeading(ped, spot.heading)
        TaskStartScenarioInPlace(ped, pick(kind.scenario), 0, true)
    elseif kind.lean then
        V.leanPed(ped, spot)
    elseif kind.clip then
        SetEntityCoordsNoOffset(ped, spot.at.x, spot.at.y, spot.at.z + 1.0, false, false, false)
        SetEntityHeading(ped, spot.heading)
        patron.next = 0
    end
end

local function tick(patron, now)
    local kind = R.KINDS[patron.spot.kind]

    if not kind.clip or now < (patron.next or 0) then return end

    if V.loadDict(kind.clip[1]) then
        TaskPlayAnim(patron.ped, kind.clip[1], kind.clip[2], 4.0, 4.0, -1, 0, 0.0, false, false, false)
    end

    patron.next = now + math.floor(between(kind.every) * 1000)
end

local function dress(ped)
    SetPedRandomComponentVariation(ped, 0)

    for part = 0, 11 do
        local drawable, texture = GetPedDrawableVariation(ped, part), GetPedTextureVariation(ped, part)

        if not IsPedComponentVariationValid(ped, part, drawable, texture) then SetPedComponentVariation(ped, part, 0, 0, 0) end
    end

    SetPedRandomProps(ped)
end

local function spawn(venue, spot)
    local list = venue.patrons or {}
    local female = list.female and #list.female > 0 and math.random() < 0.35
    local model = pick(female and list.female or list.male or { "a_m_m_hillbilly_01" })
    local hash = loadModel(model)

    if not hash then return nil end

    local at = spot.at
    local ped = CreatePed(female and 5 or 4, hash, at.x, at.y, at.z + 1.0, spot.heading, false, false)

    SetModelAsNoLongerNeeded(hash)

    if not ped or ped == 0 then return nil end

    dress(ped)
    SetEntityInvincible(ped, true)
    SetBlockingOfNonTemporaryEvents(ped, true)
    SetPedFleeAttributes(ped, 0, false)
    SetPedCanBeTargetted(ped, false)
    SetPedCanRagdollFromPlayerImpact(ped, false)
    SetPedKeepTask(ped, true)
    SetPedConfigFlag(ped, 185, true)
    SetPedConfigFlag(ped, 208, true)

    local patron = { ped = ped, spot = spot, venue = venue }

    act(patron)
    patron.leave = GetGameTimer() + math.floor(between(R.KINDS[spot.kind].stay) * 1000)

    return patron
end

local function remove(patron)
    if type(patron.sit) == "table" then V.standPed(patron.sit, true) end
    if patron.ped and DoesEntityExist(patron.ped) then DeletePed(patron.ped) end
end

local function held(venue, spot)
    for _, patron in ipairs(venue.crowd or {}) do
        if patron.spot == spot then return true end
    end

    return false
end

local function count(venue, field, value)
    local n = 0

    for _, patron in ipairs(venue.crowd or {}) do
        if patron.spot[field] == value then n = n + 1 end
    end

    return n
end

local function most(own, key)
    return type(own) == "table" and tonumber(own[key]) or nil
end

local function full(venue, spot)
    local own = venue.patrons or {}
    local kind = most(own.most, spot.kind) or R.MOST[spot.kind]

    if kind and count(venue, "kind", spot.kind) >= kind then return true end

    local area = spot.area and most(own.areas, spot.area)

    return area ~= nil and count(venue, "area", spot.area) >= area
end

local function sits(spot)
    return R.KINDS[spot.kind] ~= nil and R.KINDS[spot.kind].sit == true
end

local function beside(venue, spot)
    if not sits(spot) then return false end

    for _, other in ipairs(venue.all) do
        if other ~= spot and sits(other) and #(other.at - spot.at) < GAP then
            if held(venue, other) or V.mine() == other or V.taken(other) then return true end
        end
    end

    return false
end

local function free(venue)
    local order = {}

    for _, spot in ipairs(venue.all) do
        if not held(venue, spot) and not full(venue, spot) then
            local weight = (R.WEIGHT[spot.kind] or 1) / venue.kinds[spot.kind]

            order[#order + 1] = { spot = spot, key = math.random() ^ (1 / weight) }
        end
    end

    table.sort(order, function(a, b) return a.key > b.key end)
    for n = 1, math.min(#order, 8) do
        local spot = order[n].spot

        if V.mine() ~= spot and not V.taken(spot) and not beside(venue, spot) and not seen(spot.at) then return spot end
    end

    return nil
end

function R.start(venue)
    venue.crowd = {}
    venue.all = spots(venue)
    venue.kinds = {}

    for _, spot in ipairs(venue.all) do venue.kinds[spot.kind] = (venue.kinds[spot.kind] or 0) + 1 end

    local want = venue.patrons and venue.patrons.count or 0

    if want <= 0 or #venue.all == 0 then return end

    local run = {}

    venue.crowdRun = run

    CreateThread(function()
        while venue.crowdRun == run do
            local now = GetGameTimer()

            for i = #venue.crowd, 1, -1 do
                local patron = venue.crowd[i]

                if not DoesEntityExist(patron.ped) then
                    table.remove(venue.crowd, i)
                elseif now > patron.leave and not seen(patron.spot.at) then
                    remove(patron)
                    table.remove(venue.crowd, i)
                else
                    tick(patron, now)
                end
            end

            for _ = 1, (venue.closed and 0 or want) - #venue.crowd do
                local spot = free(venue)
                local patron = spot and spawn(venue, spot)

                if not patron then break end

                if venue.crowdRun ~= run then
                    remove(patron)
                    break
                end

                venue.crowd[#venue.crowd + 1] = patron
            end

            Wait(1000)
        end
    end)
end

function R.stop(venue)
    venue.crowdRun = nil

    for _, patron in ipairs(venue.crowd or {}) do remove(patron) end

    venue.crowd = nil
end

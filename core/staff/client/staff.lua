casino = casino or {}

casino.staff = casino.staff or {}

local ST = casino.staff

ST.UNIFORMS = false
local P = casino.places

local MODELS = { male = "mp_m_freemode_01", female = "mp_f_freemode_01" }

local SLOT = {
    mask = 1, arms = 3, pants = 4, bag = 5, shoes = 6, accessory = 7, undershirt = 8, kevlar = 9, badge = 10, jacket = 11,
}
local PROP = { hat = 0, glasses = 1, ear = 2, watch = 6, bracelet = 7 }

local BARE = { mask = 0, bag = 0, kevlar = 0, badge = 0 }

ST.HOUSE = {
    floor = {
        male = {
            components = {
                jacket     = { "male_freemode_business2", 3, 0 },
                undershirt = { "male_freemode_business2", 2, 0 },
                accessory  = { "male_heist", 0, 0 },
                pants      = { "male_freemode_business2", 1, 0 },
                shoes      = { "male_freemode_business", 0, 7 },
                arms       = { "", 4, 0 },
            },
            props = {},
        },
        female = {
            components = {
                jacket     = { "female_heist", 12, 0 },
                undershirt = { "female_heist", 9, 2 },
                accessory  = { "female_heist", 4, 0 },
                pants      = { "female_heist", 5, 0 },
                shoes      = { "female_heist", 4, 0 },
                arms       = { "", 3, 0 },
            },
            props = {},
        },
    },
    security = {
        male = {
            components = {
                jacket     = { "male_freemode_business2", 3, 0 },
                undershirt = { "male_freemode_business2", 0, 0 },
                accessory  = { "male_freemode_business2", 0, 2 },
                pants      = { "male_freemode_business2", 1, 0 },
                shoes      = { "male_freemode_business", 0, 7 },
                arms       = { "", 4, 0 },
            },
            props = { ear = { "male_heist", 0, 0 } },
        },
        female = {
            components = {
                jacket     = { "female_heist", 12, 0 },
                undershirt = { "female_heist", 6, 0 },
                accessory  = { "female_heist", 2, 2 },
                pants      = { "female_heist", 5, 0 },
                shoes      = { "female_heist", 4, 0 },
                arms       = { "", 3, 0 },
            },
            props = { ear = { "female_heist", 0, 0 } },
        },
    },
}

local HAIR = { male = { 1, 4, 5, 9, 10, 12 }, female = { 2, 4, 7, 9, 10, 14, 15 } }
local HAIR_COLOURS = { 0, 1, 2, 3, 4, 5, 8, 10, 12, 13, 18 }
local BEARDS = { 0, 2, 3, 10, 11 }

local function rows()
    local list = cfg.settings and cfg.settings.casinos and cfg.settings.casinos.list

    return type(list) == "table" and list or {}
end

function ST.casinoOf(place)
    local tag = type(place) == "table" and place.casino ~= nil and tostring(place.casino) or nil
    local best, bestAway = nil, math.huge

    for _, row in ipairs(rows()) do
        if type(row) == "table" then
            if tag and tostring(row.id) == tag then return row end

            local c = type(row.centre) == "table" and row.centre or nil
            local x, y, z = c and tonumber(c.x), c and tonumber(c.y), c and tonumber(c.z)

            if not tag and x and y and z and place and place.x then
                local away = math.sqrt((place.x - x) ^ 2 + (place.y - y) ^ 2)
                local reach = tonumber(row.reach) or casino.builder.REACH.default

                if away <= reach and math.abs((place.z or z) - z) < 80.0 and away < bestAway then best, bestAway = row, away end
            end
        end
    end

    return best
end

local function ownOf(outfit, gender)
    local body = type(outfit) == "table" and type(outfit[gender]) == "table" and outfit[gender] or nil

    if not body then return nil end

    local out, any = { components = {}, props = {} }, false

    for name, slot in pairs(type(body.components) == "table" and body.components or {}) do
        local drawable = type(slot) == "table" and tonumber(slot.drawable)

        if SLOT[name] and drawable then
            out.components[SLOT[name]] = { math.floor(drawable), math.floor(tonumber(slot.texture) or 0) }
            any = true
        end
    end

    for name, slot in pairs(type(body.props) == "table" and body.props or {}) do
        local drawable = type(slot) == "table" and tonumber(slot.drawable)

        if PROP[name] and drawable then
            out.props[PROP[name]] = { math.floor(drawable), math.floor(tonumber(slot.texture) or 0) }
            any = true
        end
    end

    return any and out or nil
end

function ST.ownUniform(place, role, female)
    local row = ST.casinoOf(place)

    if not row then return nil end

    local outfit = row.uniform

    if role == "security" then outfit = row.security end

    return ownOf(outfit, female and "female" or "male")
end

function ST.presetOf(place)
    local row = ST.casinoOf(place)
    local id = row and tostring(row.id)

    if id and casino.builder.SHIPPED_BY_ID and casino.builder.SHIPPED_BY_ID[id] then return id end

    return nil
end

local found = {}
local workers = {}

local function globalOf(ped, prop, id, collection, index)
    if collection == "" then return index end

    local look = prop and GetPedPropGlobalIndexFromCollection or GetPedDrawableGlobalIndexFromCollection

    if type(look) ~= "function" then return -1 end

    local ok, global = pcall(look, ped, id, collection, index)

    return ok and tonumber(global) or -1
end

local function resolve(ped, key, spec, who, instead)
    if found[key] ~= nil then return found[key] or nil end

    local out = { components = {}, props = {} }

    for name, piece in pairs(spec and spec.components or {}) do
        local id = SLOT[name]
        local drawable = globalOf(ped, false, id, piece[1], piece[2])

        if drawable < 0 or not IsPedComponentVariationValid(ped, id, drawable, piece[3]) then
            gg.print.warn(("The %s uniform's %s (%s %d) is not in this game: %s"):format(who, name, piece[1], piece[2], instead))
            found[key] = false

            return nil
        end

        out.components[id] = { drawable, piece[3] }
    end

    for name, piece in pairs(spec and spec.props or {}) do
        local drawable = globalOf(ped, true, PROP[name], piece[1], piece[2])

        if drawable >= 0 then out.props[PROP[name]] = { drawable, piece[3] } end
    end

    found[key] = spec and out or false

    return found[key] or nil
end

local function house(ped, role, gender)
    return resolve(ped, gender .. role, ST.HOUSE[role] and ST.HOUSE[role][gender], gender .. " " .. role,
        "GTA's own casino ped stands in")
end

local function uniformOf(ped, place, role, female)
    local own = ST.ownUniform(place, role, female)

    if own then return own, true end

    return house(ped, role, female and "female" or "male"), false
end

local function face(ped, female, seed, ordinal)
    local state = (math.floor(math.abs(tonumber(seed) or 1)) * 7919 + 104729) % 2147483647
    local n = math.floor(math.abs(tonumber(ordinal) or 0))

    local function pick(count)
        state = (state * 16807) % 2147483647

        return state % count + 1
    end

    local mine = (female and 21 or 0) + (n * 8) % 21
    local other = female and (pick(21) - 1) or (20 + pick(21))
    local skinA, skinB = pick(42) - 1, pick(42) - 1

    SetPedHeadBlendData(ped, mine, other, 0, skinA, skinB, 0, (pick(31) - 1) / 100.0, (pick(101) - 1) / 100.0, 0.0, false)

    local cuts = HAIR[female and "female" or "male"]
    local cut = cuts[n % #cuts + 1]
    local colour = HAIR_COLOURS[(n * 4) % #HAIR_COLOURS + 1]

    if IsPedComponentVariationValid(ped, 2, cut, 0) then SetPedComponentVariation(ped, 2, cut, 0, 0) end

    SetPedHairColor(ped, colour, colour)
    SetPedHeadOverlay(ped, 2, pick(34) - 1, 0.9)
    SetPedHeadOverlayColor(ped, 2, 1, colour, colour)

    if not female and pick(3) == 1 then
        SetPedHeadOverlay(ped, 1, BEARDS[pick(#BEARDS)], 0.5 + (pick(6) - 1) / 10.0)
        SetPedHeadOverlayColor(ped, 1, 1, colour, colour)
    end

    SetPedEyeColor(ped, pick(8) - 1)
end

local function wear(ped, uniform, strict)
    for name, drawable in pairs(BARE) do SetPedComponentVariation(ped, SLOT[name], drawable, 0, 0) end

    for id, piece in pairs(uniform.components) do
        if not strict or IsPedComponentVariationValid(ped, id, piece[1], piece[2]) then
            SetPedComponentVariation(ped, id, piece[1], piece[2], 0)
        end
    end

    ClearAllPedProps(ped)

    for id, piece in pairs(uniform.props) do
        if piece[1] >= 0 then SetPedPropIndex(ped, id, piece[1], piece[2], true) end
    end
end

function ST.calm(ped, frozen)
    SetEntityCanBeDamaged(ped, false)
    SetBlockingOfNonTemporaryEvents(ped, true)
    SetPedCanRagdollFromPlayerImpact(ped, false)
    SetPedCanEvasiveDive(ped, false)
    SetPedConfigFlag(ped, 185, true)
    SetPedConfigFlag(ped, 108, true)
    SetPedConfigFlag(ped, 208, true)

    if frozen then FreezeEntityPosition(ped, true) end
end

function ST.ordinal(place, seed, role)
    return (tonumber(place and place.id) or 0) * 5 + (tonumber(seed) or 0) + (role == "security" and 3 or 0)
end

local function stockPed(stock, at, heading, ordinal, role)
    local model = type(stock) == "table" and stock.model or stock
    local hash = type(model) == "string" and P.load(model)

    if not hash then return nil end

    local ped = CreatePed(4, hash, at.x, at.y, at.z, heading, false, false)

    SetModelAsNoLongerNeeded(hash)

    if not DoesEntityExist(ped) then return nil end

    if role == "security" then SetPedRandomComponentVariation(ped, 0) else SetPedDefaultComponentVariation(ped) end

    for component, look in pairs(type(stock) == "table" and stock.look or {}) do
        SetPedComponentVariation(ped, component, look[1], look[2], 0)
    end

    if type(stock) == "table" and type(stock.props) == "table" then
        ClearAllPedProps(ped)

        for anchor, prop in pairs(stock.props) do SetPedPropIndex(ped, anchor, prop[1], prop[2], true) end
    end

    local cuts = GetNumberOfPedDrawableVariations(ped, 2)

    if ordinal and cuts > 1 then
        local cut = ordinal % cuts
        local colours = GetNumberOfPedTextureVariations(ped, 2, cut)
        local colour = colours > 0 and (ordinal // cuts) % colours or 0

        if IsPedComponentVariationValid(ped, 2, cut, colour) then SetPedComponentVariation(ped, 2, cut, colour, 0) end
    end

    return ped
end

function ST.guardOf(place)
    local BN = casino.bouncer
    local id = BN and type(BN.PRESET) == "table" and ST.presetOf(place)
    local list = id and BN.PRESET[id]

    if type(list) ~= "table" or #list == 0 then return nil end

    local pick = list[math.floor(math.abs(tonumber(place and place.id) or 0)) % #list + 1]

    if type(pick) == "string" then return { model = pick } end

    return type(pick) == "table" and type(pick.model) == "string" and pick or nil
end

function ST.ownPedOf(place, stock, role)
    if role == "security" then return ST.guardOf(place) end

    local model = type(stock) == "table" and stock.model or stock
    local id = type(model) == "string" and ST.presetOf(place)
    local row = id and casino.builder.SHIPPED_BY_ID[id]
    local staff = row and row.staff

    if type(staff) ~= "table" then return nil end

    local want = model:lower()

    for from, to in pairs(staff) do
        if type(from) == "string" and type(to) == "string" and from:lower() == want then
            return { model = to, look = type(stock) == "table" and stock.look or nil }
        end
    end

    return nil
end

function ST.spawn(place, opts)
    local female = opts.female == true
    local gender = female and "female" or "male"
    local role = opts.role == "security" and "security" or "floor"
    local at, heading = opts.at, opts.heading or 0.0
    local preset = not ST.UNIFORMS or (not ST.ownUniform(place, role, female) and ST.presetOf(place) ~= nil)
    local hash = not preset and P.load(MODELS[gender])

    if hash then
        local ped = CreatePed(4, hash, at.x, at.y, at.z, heading, false, false)

        SetModelAsNoLongerNeeded(hash)

        if DoesEntityExist(ped) then
            local dressed, uniform = pcall(function()
                SetPedDefaultComponentVariation(ped)

                local wears, own = uniformOf(ped, place, role, female)

                if wears then
                    face(ped, female, (tonumber(place and place.id) or 0) * 31 + (tonumber(opts.seed) or 0) * 7 + (role == "security" and 3 or 0),
                        ST.ordinal(place, opts.seed, role))
                    wear(ped, wears, own)
                    ST.calm(ped)
                end

                return wears
            end)

            if dressed and uniform then
                workers[ped] = { place = place, role = role, female = female }

                return ped, true
            end

            if not dressed then gg.print.error(("A worker's uniform: %s"):format(tostring(uniform))) end

            DeletePed(ped)
        end
    end

    local ordinal = ST.ordinal(place, opts.seed, role)
    local own = ST.ownPedOf(place, opts.stock, role)
    local ped = own and stockPed(own, at, heading, ordinal, role) or stockPed(opts.stock, at, heading, ordinal, role)

    if ped then ST.calm(ped) end

    return ped, false
end

settings.onChange(function(changed)
    local mine = false

    for _, path in ipairs(type(changed) == "table" and changed or {}) do
        if path == "settings.casinos.list" then mine = true end
    end

    if not mine then return end

    for ped, w in pairs(workers) do
        if DoesEntityExist(ped) then
            local uniform, own = uniformOf(ped, w.place, w.role, w.female)

            if uniform then wear(ped, uniform, own) end
        else
            workers[ped] = nil
        end
    end
end)

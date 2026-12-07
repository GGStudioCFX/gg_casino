casino = casino or {}

casino.seats = casino.seats or {}

local S = casino.seats

local Off = {}

casino.stepOff = Off

local games = {}

local BAG_FLAGS = { "isDead", "dead", "isdead", "down", "laststand", "lastStand", "inLastStand", "isLastStand" }
local DEATH_STATE = "qbx_medical:deathState"

local function bagDown(source)
    local bag = Player(source).state

    for _, key in ipairs(BAG_FLAGS) do
        if bag[key] == true then return true end
    end

    local state = tonumber(bag[DEATH_STATE])

    return state ~= nil and state >= 2
end

function Off.isDown(source)
    local ok, down = pcall(bagDown, source)

    return ok and down == true
end

function Off.add(name, forfeit, leave)
    for _, game in ipairs(games) do
        if game.name == name then
            game.forfeit, game.leave = forfeit, leave

            return
        end
    end

    games[#games + 1] = { name = name, forfeit = forfeit, leave = leave }
end

local function call(what, fn, ...)
    local ok, result = pcall(fn, ...)

    if not ok then
        gg.print.error(("Stepping off (%s): %s"):format(tostring(what), tostring(result)))

        return false
    end

    return result == true
end

function Off.forfeit(source, why)
    local hit = false
    local where = S.of and S.of(source)
    local place = where and casino.places.get(where.id)
    local hook = place and S.hooks and S.hooks[place.kind]

    if hook and hook.forfeit then hit = call(place.kind, hook.forfeit, source, where, why) or hit end

    for _, game in ipairs(games) do hit = call(game.name, game.forfeit, source, why) or hit end

    return hit
end

function Off.down(source)
    local hit = Off.forfeit(source, "down")

    if S.leave then
        local ok, err = pcall(S.leave, source)

        if not ok then gg.print.error(("Standing a downed player up: %s"):format(tostring(err))) end
    end

    for _, game in ipairs(games) do
        if game.leave then call(game.name, game.leave, source) end
    end

    return hit
end

RegisterNetEvent("gg_casino:escape:forfeit", function()
    Off.forfeit(source, "ask")
end)

RegisterNetEvent("gg_casino:escape:down", function()
    Off.down(source)
end)

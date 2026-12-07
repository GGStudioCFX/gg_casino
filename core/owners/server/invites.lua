casino = casino or {}
casino.owners = casino.owners or {}

local IV = {}

casino.owners.invites = IV

IV.REACH = 5.0
IV.MOST = 2
IV.WAIT_MS = 30000

local open = {}
local sent = {}
local shut = {}
local seq = 0

local function no(key, ...)
    return { ok = false, why = key, text = lang:get(key, ...) }
end

local function nameOf(target)
    return (tostring(functions.PlayerName(target) or "?"):gsub("[%c<>]", ""):sub(1, 64))
end

local function still(source, identifier)
    return source ~= nil and functions.Online(source) and functions.Identifier(source) == identifier
end

function IV.near(source, target, reach)
    local from, to = functions.PedCoords(source), functions.PedCoords(target)

    if not from or not to then return false end
    if (GetPlayerRoutingBucket(target) or 0) ~= (GetPlayerRoutingBucket(source) or 0) then return false end

    return #(vector3(from.x, from.y, from.z) - vector3(to.x, to.y, to.z)) <= (reach or IV.REACH)
end

function IV.ask(source, house, target, role, try, view)
    target = tonumber(target)

    if not target or not functions.Online(target) then return no("business_staff_offline") end
    if target == source then return no("business_staff_self") end

    local identifier, fromId = functions.Identifier(target), functions.Identifier(source)

    if not identifier or not fromId then return no("business_staff_offline") end

    local name = nameOf(target)
    local key = ("%s|%s"):format(tostring(house), identifier)

    local info, why = try(true)

    if not info and why == "business_staff_far" then return no("owners_invite_far", name) end
    if not info then return no(why or "phone_err_refused") end
    if not IV.near(source, target) then return no("owners_invite_far", name) end
    if shut[key] then return no("owners_invite_declined", name) end
    if (sent[key] or 0) >= IV.MOST then return no("owners_invite_none_left", name) end
    if open[target] then return no("owners_invite_open", name) end

    seq = seq + 1
    sent[key] = (sent[key] or 0) + 1

    local ask = { token = seq, key = key, house = house, from = source, fromId = fromId, identifier = identifier, name = name, try = try }

    open[target] = ask

    TriggerClientEvent("gg_casino:owners:invite", target, ask.token, nameOf(source), (tostring(info.place or ""):gsub("[%c<>]", ""):sub(1, 64)),
        lang:get("phone_owner_role_" .. tostring(role)), math.floor(IV.WAIT_MS / 1000))

    SetTimeout(IV.WAIT_MS, function()
        if open[target] ~= ask then return end

        open[target] = nil
        shut[key] = true
        TriggerClientEvent("gg_casino:owners:invite_gone", target, ask.token)

        if still(source, fromId) then functions.Notify(source, "owners_invite_timeout", "error", name) end
    end)

    local page, whyView = view()

    if not page then return no(whyView or "phone_err_refused") end

    page.invited = name

    return page
end

RegisterNetEvent("gg_casino:owners:invited", function(token, yes)
    local source = source
    local ask = open[source]

    if not ask or ask.token ~= token then return end

    open[source] = nil

    if functions.Identifier(source) ~= ask.identifier then return end

    local here = still(ask.from, ask.fromId)

    if yes ~= true then
        shut[ask.key] = true

        if here then functions.Notify(ask.from, "owners_invite_said_no", "error", ask.name) end

        return
    end

    if not here then return functions.Notify(source, "owners_invite_lapsed", "error") end

    local done, why = ask.try(false)

    if not done then
        functions.Notify(ask.from, why or "phone_err_refused", "error")
        functions.Notify(source, "owners_invite_lapsed", "error")

        return
    end

    functions.Notify(ask.from, "owners_invite_accepted", "success", ask.name)
    TriggerClientEvent("gg_casino:tablet:push", ask.from, "owner_floor", { house = ask.house })
end)

AddEventHandler("playerDropped", function()
    open[source] = nil
end)

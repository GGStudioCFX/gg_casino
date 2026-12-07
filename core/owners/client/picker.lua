casino = casino or {}

local O = casino.owners
local P = casino.places
local MS = casino.machines

local KEEP = "gg_casino_pick_%s"

local open = nil

local function words()
    local out = {}

    for key, text in pairs(lang.strings) do
        if key:sub(1, 10) == "owners_ui_" or key:sub(1, 21) == "phone_menu_setup_why_" then out[key] = text end
    end

    return out
end

local function remembered(kind)
    local ok, kept = pcall(function() return json.decode(GetResourceKvpString(KEEP:format(kind)) or "null") end)
    return ok and type(kept) == "table" and O.choiceOf(kind, kept, nil) and kept or nil
end

local function remember(kind, want)
    SetResourceKvp(KEEP:format(kind), json.encode(want))
end

local function wantOf(data)
    if type(data) ~= "table" or type(data.kind) ~= "string" then return nil end

    local want = { kind = data.kind }

    if type(data.trim) == "string" then want.trim = MS.trimOf(data.trim) end
    if type(data.colors) == "table" and casino.looks then want.colors = casino.looks.clean(data.colors) end

    local setup = math.tointeger(tonumber(data.setup))

    if setup and setup >= 1 then want.setup = setup end

    return want
end

local function setupsOf(kind, list)
    local out = {}

    if type(list) ~= "table" then return out end

    for _, entry in ipairs(list) do
        local id = type(entry) == "table" and math.tointeger(tonumber(entry.id)) or nil

        if id and type(entry.game) == "string" and O.typeOf(entry.game) == kind and #out < 30 then
            out[#out + 1] = {
                id = id, game = entry.game, name = type(entry.name) == "string" and entry.name or nil, title = entry.title,
                look = type(entry.look) == "string" and entry.look or nil, why = entry.why, who = entry.who, at = tonumber(entry.at),
                trim = MS.trimOf(entry.trim), colors = casino.looks and casino.looks.clean(entry.colors) or nil,
                cap = tonumber(entry.cap), off = entry.off == true,
                casino = type(entry.casino) == "string" and entry.casino or nil,
            }
        end
    end

    return out
end

local function repaintOf(state, choice)
    if state.mode ~= "change" or O.typeOf(choice.kind) ~= "table" then return 0, false end

    local place = P.get(state.placeId)

    if not place then return 0, false end

    local same = choice.kind == place.kind
    local model = same and place.model or choice.model
    local colors = O.paintable(choice.kind, model) and choice.data and choice.data.colors or nil
    local recolour = colors ~= nil and O.recoloured(model, place.colors, colors, place.model)

    return recolour and O.repaintPrice() or 0, same and not recolour
end

local function dollars(value)
    return lang.money(math.max(0, math.floor(tonumber(value) or 0)))
end

local function busy()
    if open or O.placing() then return true end
    if casino.machinePlay and casino.machinePlay.busy() then return true end

    return casino.seats ~= nil and casino.seats.busy ~= nil and casino.seats.busy() == true
end

local function onTablet(state)
    return state.mode == "change"
end

local function show(state)
    open = state

    local choices = O.choices(state.type, state.installed)
    local tablet = onTablet(state)

    SendNUIMessage({ action = "picker:open", data = {
        mode = state.mode, type = state.type, cats = choices.cats, list = choices.list, words = words(),
        start = state.start, now = state.now, bank = state.bank, tablet = tablet,
        palette = choices.palette, repaint = state.mode == "change" and O.repaintPrice() or nil,
        setups = state.setups, costs = state.costs,
        overCap = choices.overCap,
    } })
    SetNuiFocus(true, true)

    if tablet and casino.tablet and casino.tablet.takeOut then casino.tablet.takeOut() end
end

local function hide(tellPage)
    local was = open

    open = nil

    SetNuiFocus(false, false)

    if was and onTablet(was) and casino.tablet and casino.tablet.putAway then casino.tablet.putAway() end

    if tellPage ~= false then SendNUIMessage({ action = "picker:close" }) end
end

RegisterNetEvent("gg_casino:owners:pick", function(item)
    if type(item) ~= "table" or (item.type ~= "machine" and item.type ~= "table") then return end
    if busy() then return end

    local installed = type(item.installed) == "string" and O.typeOf(item.installed) == item.type and item.installed or nil
    local start = wantOf(item.start)

    if start and not O.choiceOf(item.type, start, installed) then start = nil end

    show({
        mode = "place", type = item.type, slot = item.slot, start = start or remembered(item.type), installed = installed,
        bank = tonumber(item.bank), setups = setupsOf(item.type, item.setups),
        costs = type(item.costs) == "table" and { bank = tonumber(item.costs.bank) or 0, upkeep = tonumber(item.costs.upkeep) or 0 } or nil,
    })
end)

local function crateOf(choice)
    local crate = { model = choice.model, label = lang:get(O.gameKey(choice.kind)), game = choice.kind, kind = O.typeOf(choice.kind) }
    local LK = casino.looks
    local def = LK and LK.of(choice.model)

    if crate.kind == "machine" and MS.LOOKS[choice.kind] then
        local look = MS.lookOf(choice.kind, choice.data, choice.model)

        if look.vegas then crate.family, crate.trim, crate.color = look.family, look.trim, look.color end
    end

    if not def then return crate end

    local colors = LK.colours(choice.model, choice.data and choice.data.colors)

    crate.look = { model = choice.model, colors = colors }

    crate.model = def.body
    crate.tint = LK.row("body", colors.body)
    crate.with = { def.felt, def.chairs, def.tray }
    crate.paint = {
        [GetHashKey(def.felt)] = LK.row("felt", colors.felt),
        [GetHashKey(def.chairs)] = LK.row("chairs", colors.chairs),
    }

    for _, prop in ipairs(def.props or {}) do
        local model = LK.propModel(prop, colors)

        crate.with[#crate.with + 1] = model
        crate.paint[GetHashKey(model)] = LK.row(prop.part, colors[prop.part])
    end

    return crate
end

local function place(state, want, choice)
    CreateThread(function()
        local spot = O.pickSpot(crateOf(choice))

        if spot then
            TriggerServerEvent("gg_casino:owners:place", state.slot, spot, want)

            return
        end

        if busy() then return end

        state.start = want
        show(state)
    end)
end

RegisterNUICallback("picker_choose", function(data, cb)
    local state = open
    local want = wantOf(data)
    local choice, why = nil, "owners_pick_none"

    if want and want.setup then
        local saved

        for _, entry in ipairs(state and state.mode == "place" and state.setups or {}) do
            if entry.id == want.setup then saved = entry end
        end

        want = saved and { kind = saved.game, trim = saved.trim, colors = saved.colors, setup = saved.id } or nil
    end

    if state and want then choice, why = O.choiceOf(state.type, want, state.installed) end

    if not state or not choice then
        cb({ ok = false, text = lang:get(why or "owners_pick_none") })

        return
    end

    local cost = O.costOf(choice.kind, state.installed)
    local repaint, same = repaintOf(state, choice)

    if same then
        cb({ ok = false, text = lang:get("owners_change_same_colours") })

        return
    end

    if cost + repaint > 0 and state.bank and cost + repaint > state.bank then
        cb({ ok = false, text = repaint > 0 and lang:get("owners_change_funds", dollars(cost + repaint)) or lang:get("owners_software_funds", dollars(cost)) })

        return
    end

    cb({ ok = true })
    hide()
    remember(state.type, { kind = want.kind, trim = want.trim, colors = want.colors })

    if state.mode == "change" then
        TriggerServerEvent("gg_casino:owners:change", state.placeId, want)
    else
        place(state, want, choice)
    end
end)

RegisterNUICallback("picker_close", function(_, cb)
    cb({ ok = true })

    if open then hide(false) end
end)

AddEventHandler("onResourceStop", function(resource)
    if resource ~= GetCurrentResourceName() or not open then return end

    SetNuiFocus(false, false)

    if onTablet(open) and casino.tablet and casino.tablet.putAway then casino.tablet.putAway() end
end)

local function nowOf(place)
    if O.typeOf(place.kind) == "machine" and MS.LOOKS[place.kind] then
        return { kind = place.kind, trim = MS.lookOf(place.kind, place, place.model).trim }
    end

    if O.paintable(place.kind, place.model) then return { kind = place.kind, colors = casino.looks.colours(place.model, place.colors) } end

    return { kind = place.kind }
end

local function change(id)
    local place = P.get(id)
    local kind = place and O.typeOf(place.kind)

    if not kind or busy() then return end

    local now = nowOf(place)

    CreateThread(function()
        local ok, bank = pcall(gg.rpc.call, "owners:bank")

        if busy() then return end

        show({
            mode = "change", type = kind, placeId = place.id, start = now, now = now, installed = place.kind,
            bank = ok and tonumber(bank) or nil,
        })
    end)
end

local marked = {}

local function idle()
    if O.placing() or open then return false end
    if casino.machinePlay and casino.machinePlay.busy() then return false end

    return not (casino.seats and casino.seats.busy and casino.seats.busy())
end

local function staffHere()
    return casino.me ~= nil and casino.me.staff == true
end

local function takeOption(id, how, icon, allowed)
    return {
        name     = "gg_casino_table_" .. how,
        label    = lang:get("owners_target_" .. how),
        icon     = icon,
        distance = 2.5,
        canInteract = function()
            local place = P.get(id)

            return place ~= nil and idle() and allowed(place)
        end,
        onSelect = function()
            TriggerServerEvent("gg_casino:owners:take", id, how)
        end,
    }
end

local function optionsOf(place)
    local id = place.id
    local options = {
        {
            name     = "gg_casino_owner_change",
            label    = lang:get("owners_target_change"),
            icon     = "fa-solid fa-shuffle",
            distance = 2.5,
            canInteract = function()
                local now = P.get(id)

                return now ~= nil and now.house ~= nil and idle() and O.canMove(O.roleHere(now.house))
            end,
            onSelect = function() change(id) end,
        },
    }

    if O.typeOf(place.kind) == "table" then
        options[#options + 1] = takeOption(id, "pickup", "fa-solid fa-box", function(now)
            if now.house then return O.canMove(O.roleHere(now.house)) end

            return staffHere()
        end)
        options[#options + 1] = takeOption(id, "seize", "fa-solid fa-handcuffs", function(now) return now.house ~= nil and O.seizer() end)
        options[#options + 1] = takeOption(id, "remove", "fa-solid fa-trash-can", function(now) return now.house ~= nil and staffHere() end)
    end

    return options
end

-- Target options on drawn owner and staff pieces, once a second while a casino piece is drawn here; parked (no
-- thread) otherwise. Only drawn places can have an entity to mark.
P.loop("Casino piece options", function()
    if not P.anyDrawn() and not next(marked) then return nil end

    local seen = {}

    for id, place in pairs(P.each()) do
        if P.drawn(id) and (place.house or (staffHere() and O.typeOf(place.kind) == "table")) and O.typeOf(place.kind) then
            local entity = P.root(id)

            seen[id] = true

            if entity and entity ~= marked[id] and DoesEntityExist(entity) then
                local ok, err = pcall(gg.target.addEntity, entity, { distance = 2.5, options = optionsOf(place) })

                if ok then
                    marked[id] = entity
                else
                    gg.print.error(("Casino place %s options: %s"):format(tostring(id), tostring(err)))
                end
            elseif not entity then
                marked[id] = nil
            end
        end
    end

    for id in pairs(marked) do
        if not seen[id] then marked[id] = nil end
    end

    return 1000
end, true)

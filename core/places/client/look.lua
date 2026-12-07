casino = casino or {}

casino.look = casino.look or {}

local L = casino.look
local P = casino.places
local H = casino.hands

L.SCAN_MS = 500
L.RAY_MS = 100
L.NEAR = 8.0
L.REACH = 4.0
L.CONE = 35.0
L.CONE_REACH = 2.5
L.KEEP_MS = 300
L.SWITCH = 0.5
L.SHOW_MS = 250
L.HIDE_MS = 400
L.ALPHA = 60
L.E = 38
L.PRESS_MS = 600

local function rank(c)
    if c.t and (c.hitD or 0) <= (c.reach or L.REACH) then return 1, c.t end
    if c.d and c.off and c.d <= L.CONE_REACH and c.off <= L.CONE then return 2, c.d end

    return nil
end

L.rank = rank

function L.choose(st, cands, now)
    local best, mine = nil, nil

    for _, c in ipairs(cands or {}) do
        local tier, score = rank(c)

        if tier then
            local r = { id = c.id, tier = tier, score = score }

            if c.id == st.id then mine = r end
            if not best or tier < best.tier or (tier == best.tier and score < best.score) then best = r end
        end
    end

    if mine then st.tier, st.score, st.seenAt = mine.tier, mine.score, now end

    local take = false

    if best and best.id ~= st.id then
        if not st.id then
            take = true
        elseif mine then
            take = best.tier < mine.tier or best.score + L.SWITCH <= mine.score
        else
            take = best.tier < (st.tier or 3) or now - (st.seenAt or 0) >= L.KEEP_MS
        end
    end

    if take then
        st.id, st.tier, st.score, st.since, st.seenAt = best.id, best.tier, best.score, now, now
    elseif st.id and not mine and now - (st.seenAt or 0) >= L.KEEP_MS then
        st.id, st.tier, st.score = nil, nil, nil
    end

    return st.id
end

function L.shown(card, st, now)
    if st.id then
        if card.id and card.id ~= st.id then
            card.id = st.id
        elseif not card.id and now - (st.since or now) >= L.SHOW_MS then
            card.id = st.id
        end
    elseif card.id and now - (st.seenAt or 0) >= L.HIDE_MS then
        card.id = nil
    end

    return card.id
end

local SORT = {
    blackjack          = "table",
    baccarat           = "table",
    roulette           = "table",
    holdem             = "poker_room",
    ember_crown        = "slot",
    prism_falls        = "slot",
    vault_row          = "slot",
    drop_zone          = "slot",
    furnace7           = "slot",
    fuego7s            = "slot",
    ice_carat          = "slot",
    titan_isle         = "slot",
    solar_scarab       = "slot",
    neon_overdrive     = "slot",
    leviathan_deep     = "slot",
    hop_city           = "slot",
    penthouse_express  = "slot",
    vespucci_fireworks = "slot",
    la_mesa_murals     = "slot",
    four_corners       = "slot",
    blaine_legends     = "slot",
    mirror_park        = "slot",
    twelve_moons       = "slot",
    hot_plate          = "slot",
    dock_stack         = "slot",
    rockford_flip      = "slot",
    chumash_swell      = "slot",
    sandy_saucers      = "slot",
    aurora_howl        = "slot",
    event_horizon      = "slot",
    chiliad_storm      = "slot",
    pier_pressure      = "slot",
    jade_lantern       = "slot",
    vinewood_sevens    = "slot",
    video_poker        = "video_poker",
    multi_poker        = "video_poker",
    video_keno         = "video_keno",
    dead_draw          = "slot",
    starfall           = "plinko",
    prize_wheel        = "wheel",
}

L.SORT = SORT

local ICON = {
    table = "spade", poker_room = "spade", slot = "cherry", video_poker = "spade", video_keno = "ticket",
    plinko = "star", wheel = "wheel", bonus_wheel = "wheel", cashier = "landmark",
}

local STANDING = {}

local OWN = {
    table_spin  = { name = "game_table_spin", sort = "bonus_wheel" },
    cage        = { name = "look_name_cage", sort = "cashier" },
    kiosk       = { name = "look_name_kiosk", sort = "cashier" },
}

local SIDE_BETS = { gg_cas_table_blackjack_plus = true }

local function commas(n)
    local s = tostring(math.floor(tonumber(n) or 0))
    local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()

    return (out:gsub("^,", ""))
end

L.commas = commas

local function text(key, ...)
    local out = lang:get(key, ...)

    return out ~= key and out or nil
end

local function gameOf(place)
    local own = OWN[place.kind]

    if own and own.game then return own.game end
    if place.kind == "bank_pod" then return place.game end

    local kind = P.KINDS[place.kind]

    return kind and kind.game or nil
end

L.gameOf = gameOf

local function seatsOf(place, game)
    local kind = P.KINDS[place.kind] or {}
    local seats = tonumber(kind.seats)
    local def = casino.games and casino.games.get(game)

    if casino.poker and casino.poker.KINDS and casino.poker.KINDS[place.kind] and casino.poker.seatsOf then
        seats = tonumber(casino.poker.seatsOf(place)) or seats
    end

    if def and def.seats and seats then seats = math.min(seats, def.seats) end

    return seats
end

local function groupOf(place, banks)
    local bank = tonumber(place.bank)

    if not bank then return nil end

    banks = banks or {}

    if banks.pods and banks.pods[bank] then return text("look_pod", 4) end

    local size = tonumber(place.bankSize) or banks.size and banks.size[bank]

    if size and size > 1 then return text("look_bank", size) end

    return nil
end

local FLOOR_HEIGHT = 80.0

local function casinoClosed(place)
    if place.house then return nil end

    local ok, list = pcall(function() return GlobalState.gg_casino_closed end)
    if not ok or type(list) ~= "table" then return nil end

    for _, c in ipairs(list) do
        if place.casino ~= nil then
            if tostring(place.casino) == c.id then return c end
        elseif place.x and place.y and place.z then
            local reach = tonumber(c.reach) or 0.0
            local dx, dy = place.x - (tonumber(c.x) or 0.0), place.y - (tonumber(c.y) or 0.0)

            if dx * dx + dy * dy <= reach * reach and math.abs(place.z - (tonumber(c.z) or 0.0)) <= FLOOR_HEIGHT then return c end
        end
    end

    return nil
end

function L.card(place, banks)
    if not place then return nil end

    local own = OWN[place.kind] or {}
    local game = gameOf(place)
    local sort = own.sort or SORT[game or ""]
    local name

    if own.name then
        name = text(own.name)
    elseif place.kind == "prize_wheel" then
        local label = place.wheel and place.wheel.label

        name = type(label) == "string" and label ~= "" and label or text("game_prize_wheel")
    elseif game == "roulette" and casino.roulette and casino.roulette.plainAt and casino.roulette.plainAt(place) then
        name = text("game_roulette_plain") or text("game_roulette")
    elseif game then
        name = text("game_" .. game)
    end

    if not name then return nil end

    if SIDE_BETS[place.model or ""] then name = text("look_felt_side_bets", name) or name end

    local parts = {}
    local kindText = sort and text("look_kind_" .. sort)

    if kindText and kindText:lower() ~= name:lower() then parts[#parts + 1] = kindText end

    local def = game and casino.games and casino.games.get(game)
    local row = game and cfg and cfg.games and cfg.games[game]
    local limits = nil

    if place.kind == "prize_wheel" then
        local price = math.floor(tonumber(place.wheel and place.wheel.price) or 0)
        local pay = place.wheel and place.wheel.pay
        local LK = casino.lucky

        if price > 0 and LK and (pay == "cash" or pay == "bank") then
            limits = text("look_spin_cost", LK.money(price))
        elseif price > 0 and LK and pay == "item" and LK.prizeName then
            limits = text("look_spin_cost", LK.prizeName({ kind = "item", item = place.wheel.pay_item, amount = price }))
        else
            limits = price <= 0 and text("look_spin_free") or price == 1 and text("look_spin_one") or text("look_spin_price", commas(price))
        end
    elseif def and def.kind == "machine" then
        local seats = seatsOf(place, game)

        if seats and seats > 1 then parts[#parts + 1] = text("look_seats", seats) end

        parts[#parts + 1] = groupOf(place, banks)
    elseif def then
        local seats = seatsOf(place, game)

        if seats and seats > 0 and (def.kind == "table" or STANDING[game]) then
            if STANDING[game] then
                parts[#parts + 1] = text("look_players", seats)
            else
                parts[#parts + 1] = seats == 1 and text("look_seat_one") or text("look_seats", seats)
            end
        end

        local least = row and row.minBet or def.limits and def.limits.min
        local most = row and row.maxBet or def.limits and def.limits.max

        if least and most then limits = text("look_limits", commas(least), commas(most)) end
    end

    local closed = row and row.ready == true and row.enabled == false or false

    if not closed and type(place) == "table" and place.id then
        local ok, list = pcall(function() return GlobalState.gg_casino_off end)
        if ok and type(list) == "table" then closed = list[tostring(place.id)] == true else closed = place.off == true end
    end

    closed = closed and text("look_closed") or nil

    local shut = type(place) == "table" and casinoClosed(place)

    if shut then closed = shut.opens and text("casino_closed_opens", shut.opens) or text("look_closed") end

    return {
        icon   = ICON[sort or ""] or "star",
        name   = name,
        kind   = #parts > 0 and table.concat(parts, " · ") or nil,
        line   = limits,
        closed = closed,
    }
end

local near = {}
local banks = {}
local st = {}
local card = {}
local mine = nil
local sent = nil
local dims = {}
local armed = nil

local function names()
    local s = cfg and cfg.settings and cfg.settings.casino

    return not (s and s.game_names == false)
end

function L.pressE()
    local s = cfg and cfg.settings and cfg.settings.casino

    return s ~= nil and s.press_e == true
end

local function on()
    return names() or L.pressE()
end

local function send(data)
    local body = data and json.encode(data) or "false"

    if body == sent then return end

    sent = body
    SendNUIMessage({ action = "look", data = data or false })
end

local function claim(entity)
    local now, alpha = H.outlined()
    local ours = now ~= nil and now == mine and alpha == L.ALPHA

    if now and not ours then
        mine = nil

        return
    end

    if ours and entity == mine then return end

    H.outline(entity, L.ALPHA)
    mine = entity
end

local function outlineOf(id)
    local place, state = P.get(id), P.drawn(id)
    local wheel = state and state.wheel

    if place and casino.machines and casino.machines.isMachine(place.kind) then return nil end

    if place and place.kind == "prize_wheel" and wheel and DoesEntityExist(wheel) then
        return wheel
    end

    return P.root(id)
end

local function release()
    if not mine then return end

    local now, alpha = H.outlined()

    if now == mine and alpha == L.ALPHA then H.outline(nil) end

    mine = nil
end

function L.clear()
    st, card, armed = {}, {}, nil
    release()
    send(nil)
end

function L.armed()
    return armed
end

local function withKey(id)
    local data = names() and L.card(P.get(id), banks) or {}
    local act = L.pressE() and casino.targets and casino.targets.at(id) or nil

    armed = act and id or nil

    if act and act.label then
        data.key = casino.keys and casino.keys.cap and casino.keys.cap(L.E, "E") or "E"
        data.act = tostring(act.label)
    end

    return (data.name or data.act) and data or nil
end

local function boxOf(entity)
    local model = GetEntityModel(entity)

    if not dims[model] then
        local low, high = GetModelDimensions(model)

        dims[model] = { low, high }
    end

    return dims[model][1], dims[model][2]
end

function L.scan()
    near, banks = {}, { pods = {}, size = {} }

    if not on() or casino.engaged() then return end

    if P.anyDrawn and not P.anyDrawn() then return end

    local me = GetEntityCoords(PlayerPedId())
    local machines = casino.machines

    for id, place in pairs(P.each()) do
        local bank = tonumber(place.bank)

        if bank and place.kind == "bank_pod" then
            banks.pods[bank] = true
        elseif bank and machines and machines.isMachine and machines.isMachine(place.kind) then
            banks.size[bank] = (banks.size[bank] or 0) + 1

            if place.pod then banks.pods[bank] = true end
        end

        local dx, dy, dz = place.x - me.x, place.y - me.y, place.z - me.z

        if dx * dx + dy * dy + dz * dz <= L.NEAR * L.NEAR and P.drawn(id) then
            local kind = P.KINDS[place.kind] or {}

            near[#near + 1] = { id = id, place = place, reach = math.max(L.REACH, (tonumber(kind.front) or 0) + 1.5) }
        end
    end
end

local last = {}

local function measure()
    local me = GetEntityCoords(PlayerPedId())
    local origin, dir = H.rayFrom({ x = 0.5, y = 0.5 })

    if last.list and last.near == near and #(me - last.me) < 0.02 and #(origin - last.origin) < 0.02 and H.dot(dir, last.dir) > 0.99996 then
        return last.list
    end

    local rot = GetFinalRenderedCamRot(2)
    local rz = math.rad(rot.z)
    local fx, fy = -math.sin(rz), math.cos(rz)
    local list = {}

    for _, n in ipairs(near) do
        local roots = P.roots(n.id)

        if roots[1] then
            local c = { id = n.id, reach = n.reach }

            for _, entity in ipairs(roots) do
                local low, high = boxOf(entity)
                local at = H.hitBox(entity, origin, dir, low, high)

                if at then
                    local t = #(at - origin)

                    if not c.t or t < c.t then c.t, c.hitD = t, #(at - me) end
                end
            end

            local px, py = n.place.x - me.x, n.place.y - me.y
            local cx, cy = n.place.x - origin.x, n.place.y - origin.y
            local lc = math.sqrt(cx * cx + cy * cy)

            c.d = math.sqrt(px * px + py * py)
            c.off = lc < 1e-3 and 0.0 or math.deg(math.acos(math.max(-1.0, math.min(1.0, (cx * fx + cy * fy) / lc))))

            if not rank(c) or H.seesEntity(roots[1], "look:" .. n.id) then list[#list + 1] = c end
        end
    end

    last = { list = list, near = near, me = me, origin = origin, dir = dir }

    return list
end

function L.tick(now)
    if not on() or casino.engaged() then return L.clear() end

    local walked = casino.machineNear and casino.machineNear.current()

    if walked and P.get(walked.id) then
        if st.id ~= walked.id then st.since = now end

        st.id, st.tier, st.score, st.seenAt = walked.id, 0, 0, now
        release()
    else
        if st.tier == 0 then st.tier = nil end

        L.choose(st, measure(), now)

        local root = st.id and outlineOf(st.id)

        if root then claim(root) else release() end
    end

    local id = L.shown(card, st, now)

    armed = nil
    send(id and withKey(id) or nil)
end

function L.busy()
    return near[1] ~= nil or st.id ~= nil or card.id ~= nil or mine ~= nil
end

CreateThread(function()
    local scanAt = 0

    while true do
        local now = GetGameTimer()

        if now >= scanAt then
            scanAt = now + L.SCAN_MS

            local ok, err = pcall(L.scan)

            if not ok then gg.print.error(("Look scan: %s"):format(tostring(err))) end
        end

        if L.busy() then
            local ok, err = pcall(L.tick, now)

            if not ok then gg.print.error(("Look: %s"):format(tostring(err))) end

            Wait(L.RAY_MS)
        else
            Wait(L.SCAN_MS)
        end
    end
end)

local pressedAt = nil

function L.press(now)
    local id = armed

    if not id or not L.pressE() or casino.engaged() then return false end
    if pressedAt and now - pressedAt < L.PRESS_MS then return false end

    local walk = casino.machineNear

    if walk and (walk.current() or (walk.pressedAt and now - walk.pressedAt < L.PRESS_MS)) then return false end

    local okOpen, isOpen = pcall(gg.target.isActive)
    if okOpen and isOpen == true then return false end

    local act = casino.targets and casino.targets.at(id)

    if not act then return false end

    pressedAt = now
    casino.targets.run(act)

    return true
end

CreateThread(function()
    while true do
        if armed and L.pressE() then
            if IsControlJustPressed(0, L.E) then L.press(GetGameTimer()) end

            Wait(0)
        else
            Wait(100)
        end
    end
end)

AddEventHandler("onResourceStop", function(resource)
    if resource ~= GetCurrentResourceName() then return end

    release()
end)

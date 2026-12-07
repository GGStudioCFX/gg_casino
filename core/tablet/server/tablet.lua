casino = casino or {}

local TB = casino.tablet
local P = casino.phone
local W = P.wallet

local ID_MOST = 2147483647
local MOST = 100000000
local MOST_CAP = 100000000
local POWER_GAP_MS = 700
local CAP_GAP_MS = 700
local FLOAT_GAP_MS = 1500
local STAFF_GAP_MS = 1500
local PLAYERS_GAP_MS = 700
local BAR_GAP_MS = 500
local BAR_ID_MOST = 32
local LISTED = { "owner", "member" }
local DESK_REACH = 4.0
local DESK_KEEP = 6.0

local holding = {}

local function owners()
    return casino.owners and casino.owners.on() and casino.owners.tablet or nil
end

local function business()
    return casino.business
end

local function answer(out, why)
    if not out then return P.no(why or "phone_err_refused") end

    return out
end

local function houseArg(value)
    if value == nil then return nil end

    local house = P.whole(value, -ID_MOST, ID_MOST)

    return house ~= nil and house ~= 0 and house or false
end

local function personArg(value)
    return type(value) == "string" and #value > 0 and #value <= 100 and value or nil
end

local function winArg(value)
    if type(value) ~= "table" then return nil end

    local at, place = P.whole(value.at, 1, ID_MOST), P.whole(value.place, 1, ID_MOST)

    return at and place and { at = at, place = place } or nil
end

local function adminAt(source, session)
    local B = casino.builder

    return session.desk ~= nil and B ~= nil and B.allowed ~= nil and B.allowed(source) == true
end

local function ownList(source)
    local T = owners()
    local identifier = functions.Identifier(source)

    return T and identifier and T.housesOf(identifier) or {}
end

local function houseFor(session, house)
    if session.desk then return session.house end

    return house
end

local function standingIn(source)
    local BZ = business()
    local at = BZ and BZ.rowAt and functions.PedCoords(source)

    if not at then return nil end

    local c = BZ.rowAt(at.x, at.y, at.z, GetPlayerRoutingBucket(source) or 0)

    if not (c and c.work and BZ.roleIn(source, c)) then return nil end

    local account = BZ.accountOf(c, true)

    return account and -account.id or nil
end

local function view(source, house, session)
    local T, BZ = owners(), business()
    local out, why

    house = houseFor(session, house) or standingIn(source)

    if house and house < 0 then
        if not BZ then return nil, "phone_owner_not_yours" end

        out, why = BZ.view(source, house, session.desk and {} or ownList(source), adminAt(source, session))
    else
        if T then out, why = T.view(source, house) end

        if out and BZ then
            for _, entry in ipairs(BZ.housesOf(source)) do out.houses[#out.houses + 1] = entry end
        elseif not out and house == nil and BZ then
            local work = BZ.view(source, nil, {})

            if work then out, why = work, nil end
        end

        if not out and (why == nil or why == "phone_owner_none") and T and not session.desk then
            local start = T.start and T.start(source)

            if start then out, why = start, nil end
        end

        if not out and (why == nil or why == "phone_owner_none") then why = "phone_tablet_none" end
    end

    if not out then return nil, why end

    out.bank, out.cash = W.moneyOf(source, "bank"), W.moneyOf(source, "cash")
    out.desk = session.desk ~= nil or nil

    local R = casino.giftReceipts

    if R and R.anyAt and out.house then out.gifts = R.anyAt(source, functions.Identifier(source), out.house, adminAt(source, session)) or nil end

    return out
end

local function workPlace(source, id, session)
    local BZ = business()
    local place = BZ and casino.places.get(id)

    if not place or not BZ.runs(place) then
        if session.desk then return false end

        return nil
    end

    local c = BZ.of(place)
    local account = BZ.accountOf(c)

    if session.desk and (not account or -account.id ~= session.house) then return false end

    return place, BZ.roleIn(source, c) or (adminAt(source, session) and "admin" or nil)
end

local ACT = {}

local function on(action, group, run)
    ACT[action] = { group = group, run = run }
end

on("owner_open", "owner_read", function(source, args, session)
    local house = houseArg(args.house) or nil
    local out, why = view(source, house, session)
    local me = functions.PlayerName(source)

    if not out and why == "phone_tablet_none" then return { ok = false, why = why, me = me } end

    out = answer(out, why)

    if type(out) == "table" then out.me = me end

    return out
end)

on("owner_machine", "owner_read", function(source, args, session)
    local T = owners()
    local id = P.whole(args.id, 1, ID_MOST)

    if not id then return P.no("phone_owner_gone") end

    local place, role = workPlace(source, id, session)

    if place == false then return P.no("phone_owner_not_yours") end
    if place then return answer(business().place(source, place, role)) end
    if not T then return P.no("phone_owner_gone") end

    return answer(T.machine(source, id))
end)

on("owner_power", "owner", function(source, args, session)
    local T = owners()
    local id = P.whole(args.id, 1, ID_MOST)

    if not id or type(args.on) ~= "boolean" then return P.no("phone_err_choice") end
    if not P.gap(source, "owner_power", POWER_GAP_MS) then return P.no("phone_err_slow") end

    local place, role = workPlace(source, id, session)

    if place == false then return P.no("phone_owner_not_yours") end
    if place then return answer(business().power(source, place, args.on, role)) end
    if not T then return P.no("phone_owner_gone") end

    return answer(T.power(source, id, args.on))
end)

on("owner_cap", "owner", function(source, args, session)
    local T = owners()
    local id = P.whole(args.id, 1, ID_MOST)
    local cap = P.whole(args.cap, 0, MOST_CAP)

    if not id or not cap then return P.no("phone_err_choice") end
    if not P.gap(source, "owner_cap", CAP_GAP_MS) then return P.no("phone_err_slow") end

    local place, role = workPlace(source, id, session)

    if place == false then return P.no("phone_owner_not_yours") end
    if place then return answer(business().cap(source, place, cap, role)) end
    if not T then return P.no("phone_owner_gone") end

    return answer(T.cap(source, id, cap))
end)

local KEEP = { "bank", "cash", "bought", "washed", "switched" }

local function again(source, out, session)
    if type(out) ~= "table" or not out.ok or not out.house then return out end

    local fresh = view(source, out.house, session)

    if not fresh then return out end

    for _, key in ipairs(KEEP) do
        if out[key] ~= nil then fresh[key] = out[key] end
    end

    return fresh
end

on("owner_float", "owner", function(source, args, session)
    local T = owners()
    local kind = P.oneOf(args.kind, { "deposit", "withdraw", "wash" })
    local dollars = P.whole(args.amount, 1, MOST)
    local house = houseArg(args.house)

    if not kind or house == false then return P.no("phone_err_choice") end
    if args.account ~= nil and args.account ~= "bank" then return P.no("phone_owner_bank_only") end
    if not dollars then return P.no("phone_err_amount") end

    house = houseFor(session, house)

    if not P.gap(source, "owner_float", FLOAT_GAP_MS) then return P.no("phone_err_slow") end

    if house and house < 0 then
        if not business() then return P.no("phone_owner_not_yours") end

        return again(source, answer(business().money(source, house, kind, "bank", dollars, W, {})), session)
    end

    if not T then return P.no("phone_err_refused") end

    return again(source, answer(T.float(source, house, kind, "bank", dollars, W)), session)
end)

on("owner_cashout", "owner", function(source, args, session)
    local T = owners()
    local dollars = P.whole(args.amount, 0, MOST * 10000)
    local house = houseArg(args.house)

    if house == false then return P.no("phone_err_choice") end
    if not dollars then return P.no("phone_err_amount") end

    house = houseFor(session, house)

    if not P.gap(source, "owner_cashout", FLOAT_GAP_MS) then return P.no("phone_err_slow") end

    if house and house < 0 then
        if not business() then return P.no("phone_owner_not_yours") end

        return again(source, answer(business().cashout(source, house, dollars, {})), session)
    end

    if not T or not T.cashout then return P.no("phone_err_refused") end

    return again(source, answer(T.cashout(source, house, dollars)), session)
end)

local BUY_GAP_MS = 1500

on("owner_buy", "owner", function(source, args, session)
    if session.desk then return P.no("phone_err_choice") end

    local T = owners()
    local what = P.oneOf(args.what, { "machine", "table" })
    local account = args.account == nil and "bank" or P.oneOf(args.account, { "bank", "casino" })

    if not what or not account then return P.no("phone_err_choice") end
    if args.house ~= nil and not P.whole(args.house, 1, ID_MOST) then return P.no("phone_err_choice") end
    if not P.gap(source, "owner_buy", BUY_GAP_MS) then return P.no("phone_err_slow") end
    if not T then return P.no("phone_err_refused") end

    return again(source, answer(T.buy(source, houseArg(args.house), what, W, account)), session)
end)

local SETUP_GAP_MS = 500
local SETUP_NAME_MOST = 200

local function setups(session)
    local S = owners() and casino.owners.setups

    if session.desk or not S then return nil end

    return S
end

on("owner_setup_save", "owner", function(source, args, session)
    local S = setups(session)
    local id = P.whole(args.id, 1, ID_MOST)

    if not S then return P.no("phone_err_choice") end
    if not id then return P.no("phone_owner_gone") end
    if not P.gap(source, "owner_setup", SETUP_GAP_MS) then return P.no("phone_err_slow") end

    return answer(S.save(source, id))
end)

on("owner_setup_name", "owner", function(source, args, session)
    local S = setups(session)
    local house = P.whole(args.house, 1, ID_MOST)
    local id = P.whole(args.id, 1, ID_MOST)

    if not S or not house or not id then return P.no("phone_err_choice") end
    if args.name ~= nil and (type(args.name) ~= "string" or #args.name > SETUP_NAME_MOST) then return P.no("phone_err_choice") end
    if not P.gap(source, "owner_setup", SETUP_GAP_MS) then return P.no("phone_err_slow") end

    return answer(S.rename(source, house, id, args.name))
end)

on("owner_setup_delete", "owner", function(source, args, session)
    local S = setups(session)
    local house = P.whole(args.house, 1, ID_MOST)
    local id = P.whole(args.id, 1, ID_MOST)

    if not S or not house or not id then return P.no("phone_err_choice") end
    if not P.gap(source, "owner_setup", SETUP_GAP_MS) then return P.no("phone_err_slow") end

    return answer(S.drop(source, house, id))
end)

local function workHouse(args, session)
    local house = houseFor(session, houseArg(args.house))

    return house and house < 0 and business() and house or nil
end

on("owner_staff", "owner_read", function(source, args, session)
    local house = workHouse(args, session)

    if not house then return P.no("phone_err_choice") end

    return answer(business().staff(source, house, adminAt(source, session)))
end)

on("owner_list_add", "owner", function(source, args, session)
    local house = workHouse(args, session)
    local target = P.whole(args.target, 1, 65535)
    local role = P.oneOf(args.role, LISTED)

    if not house or not role then return P.no("phone_err_choice") end
    if not target then return P.no("business_staff_offline") end
    if not P.gap(source, "owner_staff", STAFF_GAP_MS) then return P.no("phone_err_slow") end

    local B, admin = business(), adminAt(source, session)

    if target == source then return answer(B.listAdd(source, house, target, role, admin)) end
    if not casino.owners.invites then return P.no("phone_err_off") end

    return answer(casino.owners.invites.ask(source, house, target, role,
        function(dry) return B.listAdd(source, house, target, role, admin, dry) end,
        function() return B.staff(source, house, admin) end))
end)

on("owner_list_role", "owner", function(source, args, session)
    local house = workHouse(args, session)
    local person = personArg(args.id)
    local role = P.oneOf(args.role, LISTED)

    if not house or not person or not role then return P.no("phone_err_choice") end
    if not P.gap(source, "owner_staff", STAFF_GAP_MS) then return P.no("phone_err_slow") end

    return answer(business().listRole(source, house, person, role, adminAt(source, session)))
end)

on("owner_list_remove", "owner", function(source, args, session)
    local house = workHouse(args, session)
    local person = personArg(args.id)

    if not house or not person then return P.no("phone_err_choice") end
    if not P.gap(source, "owner_staff", STAFF_GAP_MS) then return P.no("phone_err_slow") end

    return answer(business().listRemove(source, house, person, adminAt(source, session)))
end)

on("owner_bans", "owner_read", function(source, args, session)
    local house = workHouse(args, session)

    if not house or not casino.bans then return P.no("phone_err_choice") end

    return answer(casino.bans.tabletView(source, house, adminAt(source, session)))
end)

on("owner_bans_add", "owner", function(source, args, session)
    local house = workHouse(args, session)
    local target = P.whole(args.target, 1, 65535)
    local win = winArg(args.win)
    local player = P.whole(args.player, 1, ID_MOST)
    local days = P.whole(args.days, 0, 3650)

    if not house or not days or not casino.bans then return P.no("phone_err_choice") end
    if not target and not win and not player then return P.no("business_staff_offline") end
    if not P.gap(source, "owner_staff", STAFF_GAP_MS) then return P.no("phone_err_slow") end

    return answer(casino.bans.tabletAdd(source, house, adminAt(source, session), target, win, days, player))
end)

on("owner_bans_lift", "owner", function(source, args, session)
    local house = workHouse(args, session)
    local id = P.whole(args.id, 1, ID_MOST)

    if not house or not id or not casino.bans then return P.no("phone_err_choice") end
    if not P.gap(source, "owner_staff", STAFF_GAP_MS) then return P.no("phone_err_slow") end

    return answer(casino.bans.tabletLift(source, house, adminAt(source, session), id))
end)

on("owner_players", "owner_read", function(source, args, session)
    local house = houseFor(session, houseArg(args.house))
    local sort = P.oneOf(args.sort, casino.gamblers and casino.gamblers.TABLET_SORTS or {}) or "last"

    if not house or not casino.gamblers then return P.no("phone_err_choice") end
    if house > 0 and session.desk then return P.no("phone_err_choice") end
    if not P.gap(source, "owner_players", PLAYERS_GAP_MS) then return P.no("phone_err_slow") end

    return answer(casino.gamblers.tabletView(source, house, adminAt(source, session), sort))
end)

local PEOPLE_ROLES = { "manager", "attendant" }
local PEOPLE_DOORS = { "open", "list" }
local POWER_ALL_GAP_MS = 2000

local function ownHouse(args, session)
    local house = houseArg(args.house)

    if session.desk or not house or house < 0 or not owners() or not casino.owners.people then return nil end

    return house
end

local function people()
    return casino.owners.people
end

on("owner_people", "owner_read", function(source, args, session)
    local house = ownHouse(args, session)

    if not house then return P.no("phone_err_choice") end

    return answer(people().view(source, house))
end)

on("owner_people_hire", "owner", function(source, args, session)
    local house = ownHouse(args, session)
    local target = P.whole(args.target, 1, 65535)
    local role = P.oneOf(args.role, PEOPLE_ROLES)

    if not house or not role then return P.no("phone_err_choice") end
    if not target then return P.no("business_staff_offline") end
    if not P.gap(source, "owner_staff", STAFF_GAP_MS) then return P.no("phone_err_slow") end
    if not casino.owners.invites then return P.no("phone_err_off") end

    local PE = people()

    return answer(casino.owners.invites.ask(source, house, target, role,
        function(dry) return PE.hire(source, house, target, role, dry) end,
        function() return PE.view(source, house) end))
end)

on("owner_people_role", "owner", function(source, args, session)
    local house = ownHouse(args, session)
    local person = personArg(args.id)
    local role = P.oneOf(args.role, PEOPLE_ROLES)

    if not house or not person or not role then return P.no("phone_err_choice") end
    if not P.gap(source, "owner_staff", STAFF_GAP_MS) then return P.no("phone_err_slow") end

    return answer(people().setRole(source, house, person, role))
end)

on("owner_people_fire", "owner", function(source, args, session)
    local house = ownHouse(args, session)
    local person = personArg(args.id)

    if not house or not person then return P.no("phone_err_choice") end
    if not P.gap(source, "owner_staff", STAFF_GAP_MS) then return P.no("phone_err_slow") end

    return answer(people().fire(source, house, person))
end)

on("owner_people_door", "owner", function(source, args, session)
    local house = ownHouse(args, session)
    local door = P.oneOf(args.door, PEOPLE_DOORS)

    if not house or not door then return P.no("phone_err_choice") end
    if not P.gap(source, "owner_staff", STAFF_GAP_MS) then return P.no("phone_err_slow") end

    return answer(people().setDoor(source, house, door))
end)

on("owner_people_guest", "owner", function(source, args, session)
    local house = ownHouse(args, session)
    local target = P.whole(args.target, 1, 65535)

    if not house then return P.no("phone_err_choice") end
    if not target then return P.no("business_staff_offline") end
    if not P.gap(source, "owner_staff", STAFF_GAP_MS) then return P.no("phone_err_slow") end

    return answer(people().guestAdd(source, house, target))
end)

on("owner_people_unguest", "owner", function(source, args, session)
    local house = ownHouse(args, session)
    local person = personArg(args.id)

    if not house or not person then return P.no("phone_err_choice") end
    if not P.gap(source, "owner_staff", STAFF_GAP_MS) then return P.no("phone_err_slow") end

    return answer(people().guestRemove(source, house, person))
end)

on("owner_people_bar", "owner", function(source, args, session)
    local house = ownHouse(args, session)
    local target = P.whole(args.target, 1, 65535)
    local win = winArg(args.win)
    local player = P.whole(args.player, 1, ID_MOST)
    local days = P.whole(args.days, 0, 3650)

    if not house or not days then return P.no("phone_err_choice") end
    if not target and not win and not player then return P.no("business_staff_offline") end
    if not P.gap(source, "owner_staff", STAFF_GAP_MS) then return P.no("phone_err_slow") end

    if win then return answer(people().barWin(source, house, win.at, win.place, days)) end
    if player then return answer(people().barPlayer(source, house, player, days)) end

    return answer(people().bar(source, house, target, days))
end)

on("owner_people_unbar", "owner", function(source, args, session)
    local house = ownHouse(args, session)
    local person = personArg(args.id)

    if not house or not person then return P.no("phone_err_choice") end
    if not P.gap(source, "owner_staff", STAFF_GAP_MS) then return P.no("phone_err_slow") end

    return answer(people().unbar(source, house, person))
end)

on("owner_power_all", "owner", function(source, args, session)
    local house = ownHouse(args, session)

    if not house or type(args.on) ~= "boolean" then return P.no("phone_err_choice") end
    if not P.gap(source, "owner_power_all", POWER_ALL_GAP_MS) then return P.no("phone_err_slow") end

    return again(source, answer(owners().powerAll(source, house, args.on)), session)
end)

local ALERTS_GAP_MS = 500

on("owner_alerts", "owner_read", function(source, args, session)
    local identifier = functions.Identifier(source)
    local A = casino.owners and casino.owners.alerts

    if not A or not identifier or type(args.on) ~= "boolean" then return P.no("phone_err_choice") end
    if not P.gap(source, "owner_alerts", ALERTS_GAP_MS) then return P.no("phone_err_slow") end

    return { ok = true, alerts = A.set(identifier, args.on) }
end)

on("owner_log", "owner_read", function(source, args, session)
    local house = ownHouse(args, session)

    if not house then return P.no("phone_err_choice") end

    return answer(owners().log(source, house))
end)

local GIFT_GAP_MS = 700

local function giftHouse(args, session)
    local house = houseFor(session, houseArg(args.house))

    return house and casino.giftReceipts and casino.giftReceipts.listAt and house or nil
end

local function giftFind(value)
    return type(value) == "string" and #value <= 12 and value or nil
end

on("owner_gifts", "owner_read", function(source, args, session)
    local house = giftHouse(args, session)
    local list = house and casino.giftReceipts.listAt(source, functions.Identifier(source), house, giftFind(args.find), adminAt(source, session))

    if not list then return P.no("phone_owner_not_yours") end

    return { ok = true, gifts = list }
end)

on("owner_gift_redeem", "owner", function(source, args, session)
    local R = casino.giftReceipts
    local house = giftHouse(args, session)
    local identifier = functions.Identifier(source)

    if not house or not identifier or type(args.serial) ~= "string" then return P.no("phone_err_choice") end
    if not P.gap(source, "owner_gift", GIFT_GAP_MS) then return P.no("phone_err_slow") end

    local done, key, said = R.redeem(source, identifier, functions.PlayerName(source), args.serial)
    local list = R.listAt(source, identifier, house, giftFind(args.find), adminAt(source, session)) or {}

    return { ok = done, why = not done and key or nil, text = lang:get(key, said), gifts = list }
end)

on("owner_bar", "owner_read", function(source, args, session)
    local house = workHouse(args, session)

    if not house then return P.no("phone_err_choice") end

    return answer(business().bar(source, house))
end)

on("owner_bar_set", "owner", function(source, args, session)
    local house = workHouse(args, session)
    local BR = casino.bar

    if not house or not BR then return P.no("phone_err_choice") end

    local id, price, sold = nil, nil, nil

    if args.reset ~= true then
        id = type(args.id) == "string" and #args.id > 0 and #args.id <= BAR_ID_MOST and args.id or nil

        if not id then return P.no("phone_err_choice") end

        if args.price ~= nil then
            price = P.whole(args.price, 0, BR.MOST_PRICE)

            if not price then return P.no("phone_err_amount") end
        end

        if args.on ~= nil then
            if type(args.on) ~= "boolean" then return P.no("phone_err_choice") end

            sold = args.on
        end

        if price == nil and sold == nil then return P.no("phone_err_choice") end
    end

    if not P.gap(source, "owner_bar", BAR_GAP_MS) then return P.no("phone_err_slow") end

    return answer(business().barSet(source, house, id, price, sold))
end)

local function reply(source, seq, out)
    TriggerClientEvent("gg_casino:tablet:reply", source, seq, out)
end

local function atDesk(source, id, reach)
    local place = casino.places.get(id)
    local BZ = business()

    if not place or not BZ or place.kind ~= BZ.DESK then return false end
    if (GetPlayerRoutingBucket(source) or 0) ~= (place.bucket or 0) then return false end

    return functions.Near(source, vector3(place.x, place.y, place.z), reach)
end

RegisterNetEvent("gg_casino:tablet:act", function(seq, action, args)
    local src = source

    if type(seq) ~= "number" then return end

    local entry = type(action) == "string" and ACT[action]
    local session = holding[src]

    if not entry then return reply(src, seq, P.no("phone_err_refused")) end
    if not session then return reply(src, seq, P.no("tablet_put_away")) end
    if session.wheels then return reply(src, seq, { ok = false, why = "phone_tablet_none" }) end
    if (session.desk or session.computer) and not atDesk(src, session.desk or session.computer, DESK_KEEP) then return reply(src, seq, P.no("tablet_desk_left")) end
    if not W.ready() then return reply(src, seq, P.no("phone_err_off")) end
    if not P.allow(src) then return reply(src, seq, P.no("phone_err_slow")) end
    if not P.hold(src, entry.group) then return reply(src, seq, P.no("phone_err_slow")) end

    local ok, out = pcall(entry.run, src, type(args) == "table" and args or {}, session)

    P.release(src, entry.group)

    if not ok then
        gg.print.error(("Casino tablet %s: %s"):format(action, tostring(out)))

        out = P.no("phone_err_refused")
    end

    reply(src, seq, out or P.no("phone_err_refused"))
end)

local function use(source)
    if holding[source] then return end

    holding[source] = { item = true }

    TriggerClientEvent("gg_casino:tablet:open", source)
end

function TB.reopen(source)
    if holding[source] then return false end

    use(source)

    return true
end

RegisterNetEvent("gg_casino:tablet:wheels", function(how)
    local src = source

    if holding[src] then return end

    how = type(how) == "table" and how or {}

    local want = {
        id = P.whole(how.id, 1, ID_MOST) or nil,
        place = P.whole(how.place, 1, ID_MOST) or nil,
        setup = how.setup == true or nil,
    }

    holding[src] = { item = true }

    TriggerClientEvent("gg_casino:tablet:open", src, { wheels = want, me = functions.PlayerName(src) })
end)

CreateThread(function()
    while true do
        local ok, done = pcall(gg.inventory.registerUsable, TB.ITEM, use)

        if ok and done ~= false then return end

        Wait(5000)
    end
end)

RegisterNetEvent("gg_casino:tablet:desk", function(placeId)
    local src = source
    local id = type(placeId) == "number" and P.whole(placeId, 1, ID_MOST) or nil

    if holding[src] or not business() or not id then return end
    if not atDesk(src, id, DESK_REACH) then return functions.Notify(src, "tablet_desk_far", "error") end

    local place = casino.places.get(id)

    holding[src] = { item = true, computer = id }

    TriggerClientEvent("gg_casino:tablet:open", src, { computer = true, at = { x = place.x, y = place.y, z = place.z } })
end)

RegisterNetEvent("gg_casino:tablet:closed", function()
    holding[source] = nil
end)

AddEventHandler("playerDropped", function()
    holding[source] = nil
end)

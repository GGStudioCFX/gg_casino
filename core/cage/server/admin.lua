casino = casino or {}

casino.adminMoney = casino.adminMoney or {}

local AM = casino.adminMoney
local PO = casino.payouts

AM.MOST_CHIPS = 100000000
AM.MOST_DOLLARS = 1000000000

local function whole(value)
    value = tonumber(value)

    if not value or value ~= value or value == math.huge or value == -math.huge then return 0 end

    return math.max(0, math.floor(value))
end

local function commas(value)
    return casino.cage.commas(value)
end

local function amountOf(value, most)
    if type(value) ~= "number" or value ~= math.floor(value) then return nil end
    if value < 1 or value > most then return nil end

    return math.floor(value)
end

function AM.allowed(source)
    source = tonumber(source)

    if not source or source < 1 then return false end
    if IsPlayerAceAllowed(source, "command") then return true end

    local ok, can = pcall(function() return exports.gg_lib:ggCanEdit(source, GetCurrentResourceName()) end)
    return ok and can == true
end

local function no(key, ...)
    return { ok = false, text = lang:get(key, ...) }
end

local function yes(key, ...)
    return { ok = true, text = lang:get(key, ...) }
end

local function record(source, path, action, old, new)
    local admin = tostring(functions.PlayerName(source) or "?"):sub(1, 80)

    pcall(function()
        exports.gg_lib:ggLogChange({ { path = path, action = action, old = old, new = new } }, ("%s (%s)"):format(admin, source))
    end)

    if casino.log then pcall(casino.log.admin, source, path, action, old, new) end
end

local function onlineWith(identifier)
    for _, id in ipairs(GetPlayers()) do
        local source = tonumber(id)

        if source and functions.Identifier(source) == identifier then return source end
    end

    return nil
end

local function targetOf(target)
    if type(target) == "number" then
        local source = math.floor(target)

        if source ~= target or source < 1 or not functions.Online(source) then return nil end

        local identifier = functions.Identifier(source)

        if not identifier then return nil end

        return { source = source, identifier = identifier, name = functions.PlayerName(source) }
    end

    if type(target) ~= "string" then return nil end

    target = target:match("^%s*(.-)%s*$")

    if #target < 1 or #target > 100 then return nil end

    local source = onlineWith(target)

    if source then return { source = source, identifier = target, name = functions.PlayerName(source) } end

    local row = PO.read(target)

    if not row then return nil end

    return { identifier = target, name = type(row.name) == "string" and row.name ~= "" and row.name or target }
end

local function owedChips(identifier)
    return whole(casino.saves.get(identifier, "owed").chips)
end

local function daysLeft(ends)
    ends = whole(ends)

    if ends == 0 then return 0 end

    return math.max(1, math.ceil((ends - os.time()) / 86400))
end

local function viewOf(t)
    local row = PO.read(t.identifier) or {}
    local held, collect = PO.heldOf(row)
    local today = casino.limits.today()
    local dirty = casino.washing and casino.washing.adminOf(row) or { washing = 0, dirty = 0 }
    local lock = casino.lockout and casino.lockout.of(t.identifier)

    return {
        locked = lock ~= nil, lockLeft = lock and daysLeft(lock.ends) or nil, lockReason = lock and lock.reason or nil,
        lockBy = lock and lock.by or nil, lockDays = casino.lockout and casino.lockout.DAYS or nil,
        washing = dirty.washing, dirty = dirty.dirty, dirtyOn = dirty.on == true,
        ok = true, source = t.source, identifier = t.identifier, name = t.name, online = t.source ~= nil,
        chips = t.source and whole(casino.chips.balance(t.source)) or nil, owed = owedChips(t.identifier),
        value = casino.slips.chipValue(), held = held, collect = collect,
        cashed = whole(row.cashed_day) == today and whole(row.cashed) or 0,
        bought = whole(row.bought_day) == today and whole(row.bought) or 0,
        cashLimit = PO.limit(), buyLimit = casino.limits.limit("bought"),
    }
end

local function pathOf(t)
    return ("admin.money.%s"):format(t.identifier)
end

local DO = {}

function DO.players()
    local out = {}

    for _, id in ipairs(GetPlayers()) do
        local source = tonumber(id)

        local identifier = source and functions.Identifier(source)

        if identifier then
            out[#out + 1] = { source = source, name = functions.PlayerName(source), locked = casino.lockout ~= nil and casino.lockout.refuses(source) ~= nil }
        end
    end

    table.sort(out, function(a, b) return a.source < b.source end)
    return { ok = true, players = out }
end

function DO.player(_, target)
    local t = targetOf(target)

    if not t then return no("admin_money_not_found") end

    return viewOf(t)
end

function DO.give_chips(admin, target, amount)
    local t = targetOf(target)

    if not t then return no("admin_money_not_found") end

    local chips = amountOf(amount, AM.MOST_CHIPS)

    if not chips then return no("admin_money_bad_amount", commas(AM.MOST_CHIPS)) end
    if casino.chips.free() then return no("admin_money_free_play") end

    if t.source then
        local before = whole(casino.chips.balance(t.source))

        if not casino.chips.add(t.source, chips) then return no("admin_money_no_room", t.name) end

        record(admin, pathOf(t), "admin_give_chips", { player = t.name, chips = before }, { player = t.name, chips = whole(casino.chips.balance(t.source)), given = chips })

        return yes("admin_money_given", commas(chips), t.name)
    end

    local before = owedChips(t.identifier)
    local owed = {}

    for key, value in pairs(casino.saves.get(t.identifier, "owed")) do owed[key] = value end

    owed.chips = before + chips
    casino.saves.set(t.identifier, "owed", owed)
    record(admin, pathOf(t), "admin_give_chips", { player = t.name, owed = before }, { player = t.name, owed = before + chips, given = chips })

    return yes("admin_money_given_owed", commas(chips), t.name)
end

function DO.take_chips(admin, target, amount)
    local t = targetOf(target)

    if not t then return no("admin_money_not_found") end
    if not t.source then return no("admin_money_online_only") end

    local chips = amountOf(amount, AM.MOST_CHIPS)

    if not chips then return no("admin_money_bad_amount", commas(AM.MOST_CHIPS)) end
    if casino.chips.free() then return no("admin_money_free_play") end

    local before = whole(casino.chips.balance(t.source))

    if before < chips then return no("admin_money_short", t.name, commas(before)) end
    if not casino.chips.take(t.source, chips) then return no("admin_money_failed") end

    record(admin, pathOf(t), "admin_take_chips", { player = t.name, chips = before }, { player = t.name, chips = whole(casino.chips.balance(t.source)), taken = chips })

    return yes("admin_money_taken", commas(chips), t.name)
end

local function payAccount()
    return (cfg.settings.cage or {}).pay_from == "cash" and "cash" or "bank"
end

function DO.pay_held(admin, target)
    local t = targetOf(target)

    if not t then return no("admin_money_not_found") end
    if not t.source then return no("admin_money_online_only") end

    local paid = PO.release(t.source, t.identifier, payAccount(), "casino-admin")

    if paid == nil then return no("admin_money_failed") end
    if paid == 0 then return no("admin_money_nothing_held", t.name) end

    record(admin, pathOf(t), "admin_pay_held", { player = t.name, held = paid }, { player = t.name, held = whole((PO.read(t.identifier) or {}).held), paid = paid })

    return yes("admin_money_paid_held", lang.money(paid), t.name)
end

function DO.clear_held(admin, target)
    local t = targetOf(target)

    if not t then return no("admin_money_not_found") end

    local held = PO.clear(t.identifier)

    if held < 1 then return no("admin_money_nothing_held", t.name) end

    record(admin, pathOf(t), "admin_clear_held", { player = t.name, held = held }, { player = t.name, held = 0 })

    return yes("admin_money_cleared", lang.money(held), t.name)
end

function DO.clear_washing(admin, target)
    local t = targetOf(target)

    if not t then return no("admin_money_not_found") end

    local washing = casino.washing and casino.washing.clear(t.identifier) or 0

    if washing < 1 then return no("admin_money_nothing_washing", t.name) end

    record(admin, pathOf(t), "admin_clear_washing", { player = t.name, washing = washing }, { player = t.name, washing = 0 })

    return yes("admin_money_washing_cleared", lang.money(washing), t.name)
end

function DO.reset_day(admin, target)
    local t = targetOf(target)

    if not t then return no("admin_money_not_found") end

    local was = viewOf(t)

    PO.resetDay(t.identifier)
    record(admin, pathOf(t), "admin_reset_day", { player = t.name, cashed = was.cashed, bought = was.bought }, { player = t.name, cashed = 0, bought = 0 })

    return yes("admin_money_reset", t.name)
end

function DO.lockout_add(admin, target, days, reason)
    local LO = casino.lockout
    local t = targetOf(target)

    if not LO then return no("admin_money_failed") end
    if not t then return no("admin_money_not_found") end

    days = math.floor(tonumber(days) or -1)
    reason = type(reason) == "string" and reason:match("^%s*(.-)%s*$"):sub(1, 200) or ""

    local offered = false

    for _, each in ipairs(LO.DAYS) do
        if each == days then offered = true end
    end

    if not offered then return no("admin_money_failed") end

    local was = LO.of(t.identifier)
    local done, why = LO.add(t.identifier, t.name, days, reason, functions.PlayerName(admin))

    if not done then
        gg.print.error(("Gambling lockout: %s"):format(tostring(why)))

        return no("admin_money_failed")
    end

    record(admin, ("admin.lockout.%s"):format(t.identifier), "admin_lockout",
        { player = t.name, locked = was ~= nil, ends = was and was.ends or nil }, { player = t.name, locked = true, days = days, reason = reason })

    if days == 0 then return yes("admin_lockout_done_forever", t.name) end
    if days == 1 then return yes("admin_lockout_done_one", t.name) end

    return yes("admin_lockout_done", t.name, days)
end

function DO.lockout_lift(admin, target)
    local LO = casino.lockout

    if not LO then return no("admin_money_failed") end

    local t = targetOf(target)

    if not t and type(target) == "string" then
        local entry = LO.of(target)

        if entry then t = { identifier = target, name = entry.name ~= "" and entry.name or target } end
    end

    if not t then return no("admin_money_not_found") end

    local was = LO.of(t.identifier)

    if not was or not LO.lift(t.identifier, functions.PlayerName(admin)) then return no("admin_lockout_not_locked", t.name) end

    record(admin, ("admin.lockout.%s"):format(t.identifier), "admin_lockout_lift",
        { player = t.name, locked = true, ends = was.ends, reason = was.reason }, { player = t.name, locked = false })

    return yes("admin_lockout_lifted", t.name)
end

function DO.lockouts()
    local out = {}

    for _, entry in ipairs(casino.lockout and casino.lockout.list() or {}) do
        out[#out + 1] = {
            identifier = entry.identifier, name = entry.name ~= "" and entry.name or entry.identifier, reason = entry.reason,
            by = entry.self and lang:get("lockout_by_self") or entry.by, self = entry.self or nil, left = daysLeft(entry.ends),
            online = onlineWith(entry.identifier),
        }
    end

    return { ok = true, lockouts = out }
end

function DO.gamblers(_, query, sort, page)
    local GS = casino.gamblers

    if not GS then return no("admin_money_failed") end

    local key, dir = tostring(sort or ""):match("^(%a+)_?(%a*)$")
    local out = GS.list(type(query) == "string" and query or "", key, dir ~= "asc", page)

    out.ok = true

    return out
end

function DO.gambler(_, target)
    local GS = casino.gamblers

    if not GS then return no("admin_money_failed") end
    if type(target) ~= "string" then return no("admin_money_not_found") end

    local out = GS.player((target:match("^%s*(.-)%s*$")))

    if not out then return no("admin_money_not_found") end

    out.ok = true
    out.days = casino.lockout and casino.lockout.DAYS or {}

    local function stamp(at)
        at = tonumber(at) or 0

        return at > 0 and os.date("%Y-%m-%d %H:%M", math.floor(at)) or nil
    end

    out.total.firstText, out.total.lastText = stamp(out.total.first), stamp(out.total.last)

    for _, list in ipairs({ out.rounds or {}, out.moves or {} }) do
        for _, row in ipairs(list) do row.when = stamp(row.at) end
    end

    if out.locked then out.locked.untilText = out.locked.left > 0 and stamp(os.time() + out.locked.left) or nil end

    local LO = casino.lockout
    local ids = LO and LO.idsFor and LO.idsFor(out.identifier) or {}
    local PE = casino.owners and casino.owners.people

    out.bars = casino.bans and casino.bans.barsOf and casino.bans.barsOf(out.identifier, ids) or {}

    for _, bar in ipairs(PE and PE.barsOf and PE.barsOf(out.identifier, ids) or {}) do out.bars[#out.bars + 1] = bar end

    table.sort(out.bars, function(a, b) return (a.at or 0) > (b.at or 0) end)
    for _, bar in ipairs(out.bars) do bar.untilText = bar.ends > 0 and stamp(bar.ends) or nil end

    out.history = casino.webhook and casino.webhook.history and casino.webhook.history(out.identifier) or {}

    for _, entry in ipairs(out.history) do entry.when = stamp(entry.at) end

    return out
end

function DO.casinos()
    local out = {}

    if casino.business and casino.business.adminList then
        for _, c in ipairs(casino.business.adminList()) do out[#out + 1] = { kind = "work", id = c.id, name = c.name, money = c.money } end
    end

    for _, house in ipairs(casino.owners.list()) do out[#out + 1] = { kind = "player", id = house.id, name = house.name, money = house.money } end

    return { ok = true, casinos = out }
end

local function moveCasino(admin, kind, id, amount, sign)
    local dollars = amountOf(amount, AM.MOST_DOLLARS)

    if not dollars then return no("admin_money_bad_amount", commas(AM.MOST_DOLLARS)) end

    id = tonumber(id)

    if not id then return no("admin_money_no_casino") end

    local name, before, after

    if kind == "work" then
        if not casino.business or not casino.business.adminMove then return no("admin_money_no_casino") end

        local why, held

        name, why, held = casino.business.adminMove(admin, id, sign * dollars)

        if not name then
            if why == "admin_money_casino_low" then return no(why, lang.money(held or 0)) end

            return no(why or "admin_money_failed")
        end

        before, after = why, held
    elseif kind == "player" then
        local house = casino.owners.get(id)

        if not house then return no("admin_money_no_casino") end
        if sign < 0 and house.money < dollars then return no("admin_money_casino_low", lang.money(house.money)) end

        name, before = house.name, house.money

        if not casino.owners.deposit(id, sign * dollars) then return no("admin_money_failed") end

        after = house.money

        if casino.log then
            casino.log.add("casino.owner", admin, { kind = sign > 0 and "admin deposit" or "admin withdraw", amount = dollars, casino = name, float = casino.log.change(before, after) })
        end
    else
        return no("admin_money_no_casino")
    end

    record(admin, ("admin.casino.%s.%s"):format(kind, id), sign > 0 and "admin_casino_add" or "admin_casino_take",
        { casino = name, money = before }, { casino = name, money = after, moved = sign * dollars })

    return yes(sign > 0 and "admin_money_casino_added" or "admin_money_casino_taken", lang.money(dollars), name, lang.money(after))
end

function DO.casino_add(admin, kind, id, amount)
    return moveCasino(admin, kind, id, amount, 1)
end

function DO.casino_take(admin, kind, id, amount)
    return moveCasino(admin, kind, id, amount, -1)
end

function AM.ask(source, act, a, b, c)
    if not AM.allowed(source) then return no("admin_money_not_allowed") end
    if type(act) ~= "string" or not DO[act] then return no("admin_money_failed") end

    for _, value in ipairs({ a, b, c }) do
        if value ~= nil and type(value) ~= "number" and type(value) ~= "string" then return no("admin_money_failed") end
    end

    local ok, result = pcall(DO[act], source, a, b, c)

    if not ok then
        gg.print.error(("Admin money (%s): %s"):format(act, tostring(result)))

        return no("admin_money_failed")
    end

    return result
end

gg.rpc.handle("admin:money", function(source, act, a, b, c)
    return AM.ask(source, act, a, b, c)
end)

gg.rpc.handle("admin:gamblers", function(source, query, sort, page)
    return AM.ask(source, "gamblers", query, sort, page)
end)

gg.rpc.handle("admin:gambler", function(source, target)
    return AM.ask(source, "gambler", target)
end)

gg.rpc.handle("admin:freeze", function(source, target, frozen, days, reason)
    if frozen == true then return AM.ask(source, "lockout_add", target, days, reason) end
    if frozen == false then return AM.ask(source, "lockout_lift", target) end

    return AM.allowed(source) and no("admin_money_failed") or no("admin_money_not_allowed")
end)

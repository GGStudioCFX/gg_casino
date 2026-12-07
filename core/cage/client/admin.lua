casino = casino or {}

casino.adminMoney = casino.adminMoney or {}

local AM = casino.adminMoney
local CG = casino.cage
local PN = casino.panel

local MENU = "gg_casino_admin"
local MOST_CHIPS, MOST_DOLLARS = 100000000, 1000000000

local working = false
local playerBack = nil

local function money(value)
    return lang.money(value)
end

local function count(value)
    return CG.commas(value)
end

local function ask(act, a, b, c)
    local ok, answer = pcall(gg.rpc.call, "admin:money", act, a, b, c)

    if not ok or type(answer) ~= "table" then return { ok = false, text = lang:get("admin_money_failed") } end

    return answer
end

local function tell(answer)
    if type(answer) == "table" and type(answer.text) == "string" and answer.text ~= "" then
        gg.display.notify({ msg = answer.text, status = answer.ok and "success" or "error" })
    end
end

local function step(fn)
    local ok, err = pcall(fn)

    if not ok then gg.print.error(("Admin money: %s"):format(tostring(err))) end
end

local function open(id, title, back, options, extra)
    local meta = { id = MENU .. "_" .. id, title = title }

    if type(back) == "string" and not back:find("^gg_casino_") then back = MENU .. "_" .. back end

    meta.back = back

    for key, value in pairs(extra or {}) do meta[key] = value end

    PN.open(meta, options)
end

local function typed(title, label, description, most, quick)
    local value = PN.input({ title = title, type = "number", label = label, description = description, min = 1, max = most, quick = quick })

    value = tonumber(value)

    if not value or value < 1 or value > most or value ~= math.floor(value) then return nil end

    return math.floor(value)
end

local function sure(header, content, danger)
    return PN.confirm({ header = header, content = content, danger = danger == true })
end

local function limitOf(value)
    return (tonumber(value) or 0) > 0 and lang:get("admin_money_limit", money(value)) or lang:get("admin_money_no_daily_limit")
end

local players, player

local function chipsOf(v, target, act)
    local giving = act == "give_chips"
    local title = lang:get(giving and "admin_money_give" or "admin_money_take")
    local most = giving and MOST_CHIPS or math.min(MOST_CHIPS, tonumber(v.chips) or 0)
    local value = tonumber(v.value) or 1

    if most < 1 then
        tell({ ok = false, text = lang:get("admin_money_short", v.name, "0") })

        return player(target)
    end

    local chips = typed(title, lang:get("admin_money_how_many"), lang:get("admin_money_chip_value", money(value), count(most)), most, not giving)
    local key = giving and "admin_money_confirm_give" or "admin_money_confirm_take"

    if chips and sure(title, lang:get(key, count(chips), money(chips * value), v.name), not giving) then tell(ask(act, target, chips)) end

    player(target)
end

local function heldOf(v, target, act)
    local key = act == "pay_held" and "admin_money_confirm_pay" or "admin_money_confirm_clear"
    local title = lang:get(act == "pay_held" and "admin_money_pay_held" or "admin_money_clear_held")

    if sure(title, lang:get(key, money(v.held), v.name), act ~= "pay_held") then tell(ask(act, target)) end

    player(target)
end

local function washingOf(v, target)
    if sure(lang:get("admin_money_clear_washing"), lang:get("admin_money_confirm_clear_washing", money(v.washing), v.name), true) then tell(ask("clear_washing", target)) end

    player(target)
end

local function resetOf(v, target)
    if sure(lang:get("admin_money_reset_day"), lang:get("admin_money_confirm_reset", v.name)) then tell(ask("reset_day", target)) end

    player(target)
end

local function lengthOf(days)
    days = tonumber(days) or 0

    if days == 0 then return lang:get("admin_lockout_for_good") end
    if days == 1 then return lang:get("admin_lockout_one_day") end

    return lang:get("admin_lockout_days", days)
end

local function lockFor(v, target, days)
    local reason = PN.input({
        title = lang:get("admin_lockout_add"), kick = v.name, type = "input", label = lang:get("admin_lockout_reason"), required = false, max = 200,
        description = lengthOf(days),
    })

    if type(reason) ~= "string" then return player(target) end

    if sure(lang:get("admin_lockout_add"), lang:get("admin_lockout_confirm", v.name, lengthOf(days)), true) then tell(ask("lockout_add", target, days, reason)) end

    player(target)
end

local function lockLength(v, target)
    local options = {}

    for _, days in ipairs(type(v.lockDays) == "table" and v.lockDays or { 1, 7, 30, 180, 0 }) do
        options[#options + 1] = {
            title = lengthOf(days), icon = days == 0 and "fa-solid fa-lock" or "fa-solid fa-calendar-day", arrow = true,
            onSelect = function() step(function() lockFor(v, target, days) end) end,
        }
    end

    open("lockout_length", lang:get("admin_lockout_add"), "player", options, { kick = v.name, icon = "lock" })
end

local function liftOf(v, target, back)
    if sure(lang:get("admin_lockout_lift"), lang:get("admin_lockout_confirm_lift", v.name)) then tell(ask("lockout_lift", target)) end

    back()
end

function player(target)
    local v = ask("player", target)

    if not v.ok then
        tell(v)

        return players()
    end

    target = v.online and v.source or v.identifier
    v.name = tostring(v.name or "?")

    local function doing(fn, act)
        return function() step(function() fn(v, target, act) end) end
    end

    local value = tonumber(v.value) or 1
    local held = tonumber(v.held) or 0
    local options = {}

    if v.online then
        options[#options + 1] = {
            title = lang:get("admin_money_chips_label"), value = count(v.chips), icon = "fa-solid fa-coins", readOnly = true,
            description = lang:get("admin_money_chips_worth", money((tonumber(v.chips) or 0) * value)),
        }
    else
        options[#options + 1] = {
            title = lang:get("admin_money_waiting_label"), value = count(v.owed), icon = "fa-solid fa-user-clock", readOnly = true,
            description = lang:get("admin_money_waiting_desc"),
        }
    end

    options[#options + 1] = {
        title = lang:get("admin_money_held_label"), value = money(held), icon = "fa-solid fa-vault", readOnly = true,
        description = held > 0 and lang:get("admin_money_held_desc", money(v.collect)) or nil,
    }
    options[#options + 1] = {
        title = lang:get("admin_money_cashed_label"), value = money(v.cashed), description = limitOf(v.cashLimit), icon = "fa-solid fa-money-bill-wave", readOnly = true,
    }
    options[#options + 1] = {
        title = lang:get("admin_money_bought_label"), value = money(v.bought), description = limitOf(v.buyLimit), icon = "fa-solid fa-cart-shopping", readOnly = true,
    }

    options[#options + 1] = {
        title = lang:get("admin_money_give"), description = lang:get(v.online and "admin_money_give_desc" or "admin_money_give_offline"),
        icon = "fa-solid fa-plus", onSelect = doing(chipsOf, "give_chips"),
    }

    if v.online then
        options[#options + 1] = {
            title = lang:get("admin_money_take"), description = lang:get("admin_money_take_desc"),
            icon = "fa-solid fa-minus", disabled = (tonumber(v.chips) or 0) < 1, onSelect = doing(chipsOf, "take_chips"),
        }
        options[#options + 1] = {
            title = lang:get("admin_money_pay_held"), description = lang:get("admin_money_pay_held_desc"),
            icon = "fa-solid fa-hand-holding-dollar", disabled = held < 1, onSelect = doing(heldOf, "pay_held"),
        }
    end

    options[#options + 1] = {
        title = lang:get("admin_money_clear_held"), description = lang:get("admin_money_clear_held_desc"),
        icon = "fa-solid fa-eraser", disabled = held < 1, onSelect = doing(heldOf, "clear_held"),
    }
    local washing = tonumber(v.washing) or 0

    if v.dirtyOn or washing > 0 then
        options[#options + 1] = {
            title = lang:get("admin_money_washing_label"), value = money(washing), icon = "fa-solid fa-soap", readOnly = true,
            description = lang:get("admin_money_washing_desc", money(v.dirty)),
        }
        options[#options + 1] = {
            title = lang:get("admin_money_clear_washing"), description = lang:get("admin_money_clear_washing_desc"),
            icon = "fa-solid fa-eraser", disabled = washing < 1, onSelect = doing(washingOf),
        }
    end

    options[#options + 1] = {
        title = lang:get("admin_money_reset_day"), description = lang:get("admin_money_reset_day_desc"),
        icon = "fa-solid fa-rotate-left", onSelect = doing(resetOf),
    }

    if v.locked then
        local reason = type(v.lockReason) == "string" and v.lockReason ~= "" and v.lockReason or nil

        options[#options + 1] = {
            title = (tonumber(v.lockLeft) or 0) == 0 and lang:get("admin_lockout_row_forever") or lang:get("admin_lockout_row", lengthOf(v.lockLeft)),
            description = reason, icon = "fa-solid fa-lock", readOnly = true,
        }
        options[#options + 1] = {
            title = lang:get("admin_lockout_lift"), description = lang:get("admin_lockout_lift_desc"), icon = "fa-solid fa-lock-open",
            onSelect = function() step(function() liftOf(v, target, function() player(target) end) end) end,
        }
    else
        options[#options + 1] = {
            title = lang:get("admin_lockout_add"), description = lang:get("admin_lockout_add_desc"), icon = "fa-solid fa-lock", arrow = true,
            onSelect = doing(lockLength),
        }
    end

    open("player", v.name, playerBack or "players", options, { kick = lang:get("admin_money_players_title"), icon = "coins" })
end

function AM.openPlayer(target, back)
    playerBack = back

    return player(target)
end

function players(back)
    playerBack = nil

    local answer = ask("players")

    if not answer.ok then
        tell(answer)

        return false, answer.text
    end

    local options = {}

    for _, p in ipairs(answer.players or {}) do
        local source = p.source

        options[#options + 1] = {
            title = tostring(p.name or "?"), description = lang:get(p.locked and "admin_lockout_player_row" or "admin_money_player_row", source),
            icon = p.locked and "fa-solid fa-user-lock" or "fa-solid fa-user", arrow = true,
            onSelect = function() step(function() player(source) end) end,
        }
    end

    if #options == 0 then options[1] = { title = lang:get("admin_money_no_players"), icon = "fa-solid fa-user-slash", readOnly = true, disabled = true } end

    local search = {
        placeholder = lang:get("admin_money_find"),
        onSubmit = function(id)
            if type(id) ~= "string" or id:match("^%s*$") then return end

            step(function() player(id) end)
        end,
    }

    open("players", lang:get("admin_money_players_title"), back, options, { icon = "users", search = search, foot = lang:get("admin_money_find_hint") })

    return true
end

local lockouts

local function oneLockout(entry)
    local reason = type(entry.reason) == "string" and entry.reason ~= "" and entry.reason or lang:get("admin_lockout_no_reason")
    local left = (tonumber(entry.left) or 0) == 0 and lang:get("admin_lockout_row_forever") or lang:get("admin_lockout_row", lengthOf(entry.left))
    local options = {
        { title = left, description = reason, icon = "fa-solid fa-lock", readOnly = true },
    }

    if type(entry.by) == "string" and entry.by ~= "" then
        options[#options + 1] = { title = lang:get("admin_lockout_by", entry.by), icon = "fa-solid fa-user-shield", readOnly = true }
    end

    options[#options + 1] = {
        title = lang:get("admin_lockout_lift"), description = lang:get("admin_lockout_lift_desc"), icon = "fa-solid fa-lock-open",
        onSelect = function() step(function() liftOf({ name = tostring(entry.name or "?") }, entry.identifier, lockouts) end) end,
    }

    open("lockout", tostring(entry.name or "?"), "lockouts", options, { kick = lang:get("admin_lockout_title"), icon = "userLock" })
end

function lockouts()
    local answer = ask("lockouts")

    if not answer.ok then
        tell(answer)

        return false, answer.text
    end

    local options = {}

    for _, entry in ipairs(answer.lockouts or {}) do
        local left = (tonumber(entry.left) or 0) == 0 and lang:get("admin_lockout_list_forever") or lang:get("admin_lockout_list_row", lengthOf(entry.left))

        options[#options + 1] = {
            title = tostring(entry.name or "?"), description = left, icon = "fa-solid fa-user-lock", arrow = true,
            onSelect = function() step(function() oneLockout(entry) end) end,
        }
    end

    if #options == 0 then options[1] = { title = lang:get("admin_lockout_none"), icon = "fa-solid fa-lock-open", readOnly = true, disabled = true } end

    options[#options + 1] = {
        title = lang:get("admin_lockout_pick"), description = lang:get("admin_lockout_pick_desc"), icon = "fa-solid fa-user-plus", arrow = true,
        onSelect = function() step(function() players("lockouts") end) end,
    }

    open("lockouts", lang:get("admin_lockout_title"), nil, options, { icon = "lock" })

    return true
end

local casinos

local function kindOf(c)
    return lang:get(c.kind == "work" and "admin_money_work_account" or "admin_money_player_float")
end

local function iconOf(c)
    return c.kind == "work" and "fa-solid fa-building" or "fa-solid fa-house-chimney"
end

local function moveOf(c, act)
    local adding = act == "casino_add"
    local most = adding and MOST_DOLLARS or math.min(MOST_DOLLARS, tonumber(c.money) or 0)
    local title = lang:get(adding and "admin_money_add" or "admin_money_take_money")
    local dollars = typed(title, lang:get("admin_money_dollars"), lang:get("admin_money_up_to", money(most)), most, not adding)
    local key = adding and "admin_money_confirm_add" or "admin_money_confirm_take_money"

    if dollars and sure(title, lang:get(key, money(dollars), tostring(c.name)), not adding) then tell(ask(act, c.kind, c.id, dollars)) end

    casinos(c)
end

local function oneCasino(c)
    local function doing(act)
        return function() step(function() moveOf(c, act) end) end
    end

    open("casino", tostring(c.name or "?"), "casinos", {
        { title = kindOf(c), value = money(c.money), icon = iconOf(c), readOnly = true },
        { title = lang:get("admin_money_add"), icon = "fa-solid fa-plus", onSelect = doing("casino_add") },
        { title = lang:get("admin_money_take_money"), icon = "fa-solid fa-minus", disabled = (tonumber(c.money) or 0) < 1, onSelect = doing("casino_take") },
    }, { kick = lang:get("admin_money_casinos_title"), icon = c.kind == "work" and "building" or "home" })
end

function casinos(again)
    local answer = ask("casinos")

    if not answer.ok then
        tell(answer)

        return false, answer.text
    end

    local options, found = {}, nil

    for _, c in ipairs(answer.casinos or {}) do
        if again and c.kind == again.kind and c.id == again.id then found = c end

        options[#options + 1] = {
            title = tostring(c.name or "?"), description = kindOf(c), value = money(c.money), icon = iconOf(c), arrow = true,
            onSelect = function() step(function() oneCasino(c) end) end,
        }
    end

    if #options == 0 then options[1] = { title = lang:get("admin_money_no_casinos"), icon = "fa-solid fa-store-slash", readOnly = true, disabled = true } end

    open("casinos", lang:get("admin_money_casinos_title"), nil, options, { icon = "bank" })

    if found then oneCasino(found) end

    return true
end

function AM.active()
    if working then return true end

    return PN.active(MENU)
end

function AM.run(kind, done)
    working = true

    CreateThread(function()
        local ran, opened, why = pcall(kind == "casinos" and casinos or kind == "lockouts" and lockouts or players)

        working = false

        if not ran then
            gg.print.error(("Admin money: %s"):format(tostring(opened)))

            return done(false, lang:get("admin_money_failed"))
        end

        if not opened then return done(false, why) end

        local idle = 0

        repeat
            Wait(500)
            idle = AM.active() and 0 or idle + 1
        until idle >= 2

        done(true)
    end)
end

casino = casino or {}

casino.adminGamblers = casino.adminGamblers or {}

local AG = casino.adminGamblers
local CG = casino.cage
local PN = casino.panel

local MENU = "gg_casino_gamblers"

local SORTS = {
    { id = "last",      key = "admin_gamblers_sort_last" },
    { id = "net",       key = "admin_gamblers_sort_up" },
    { id = "net_asc",   key = "admin_gamblers_sort_down" },
    { id = "deposited", key = "admin_gamblers_sort_in" },
    { id = "withdrawn", key = "admin_gamblers_sort_out" },
    { id = "wagered",   key = "admin_gamblers_sort_wagered" },
    { id = "best",      key = "admin_gamblers_sort_best" },
    { id = "rounds",    key = "admin_gamblers_sort_rounds" },
    { id = "seconds",   key = "admin_gamblers_sort_time" },
}

local working = false
local view = { query = "", sort = "last", page = 1 }

local function money(value)
    return lang.money(math.abs(tonumber(value) or 0))
end

local function count(value)
    return CG.commas(tonumber(value) or 0)
end

local function ask(name, ...)
    local ok, answer = pcall(gg.rpc.call, "admin:" .. name, ...)

    if not ok or type(answer) ~= "table" then return { ok = false, text = lang:get("admin_money_failed") } end

    return answer
end

local function tell(answer)
    if type(answer) == "table" and type(answer.text) == "string" and answer.text ~= "" then
        gg.display.notify({ msg = answer.text, status = answer.ok and "success" or "error" })
    end
end

local function step(fn, ...)
    local ok, err = pcall(fn, ...)

    if not ok then gg.print.error(("Gamblers: %s"):format(tostring(err))) end
end

local function open(id, title, back, options, extra)
    local meta = { id = MENU .. "_" .. id, title = title, back = back and (MENU .. "_" .. back) or nil }

    for key, value in pairs(extra or {}) do meta[key] = value end

    PN.open(meta, options)
end

local function sure(header, content, danger)
    return PN.confirm({ header = header, content = content, danger = danger == true })
end

function AG.returnOf(won, wagered)
    wagered = tonumber(wagered) or 0

    if wagered <= 0 then return "-" end

    return ("%.1f%%"):format((tonumber(won) or 0) / wagered * 100)
end

local function daysWords(days)
    days = tonumber(days) or 0

    if days == 0 then return lang:get("admin_lockout_for_good") end
    if days == 1 then return lang:get("admin_lockout_one_day") end

    return lang:get("admin_lockout_days", days)
end

local function minutesWords(minutes)
    minutes = tonumber(minutes)

    if not minutes then return nil end

    minutes = math.floor(minutes)

    if minutes <= 0 then return lang:get("admin_lockout_for_good") end
    if minutes % 1440 == 0 then return daysWords(math.floor(minutes / 1440)) end
    if minutes == 60 then return lang:get("admin_gambler_hour") end
    if minutes % 60 == 0 then return lang:get("admin_gambler_hours", math.floor(minutes / 60)) end

    return lang:get("admin_gambler_minutes", minutes)
end

local function timeWords(seconds)
    seconds = math.max(0, math.floor(tonumber(seconds) or 0))

    return lang:get("admin_gambler_time", math.floor(seconds / 3600), ("%02d"):format(math.floor(seconds % 3600 / 60)))
end

local function gameName(id, strike)
    local key = id == "roulette" and not strike and "game_roulette_plain" or "game_" .. tostring(id or "")
    local name = lang:get(key)

    return name ~= key and name or tostring(id or "?")
end

local function joined(...)
    local out = {}

    for index = 1, select("#", ...) do
        local part = select(index, ...)

        if type(part) == "string" and part ~= "" then out[#out + 1] = part end
    end

    return table.concat(out, "  ·  ")
end

local list, player

local function casinosOf(v)
    local options = {}

    for _, c in ipairs(v.casinos or {}) do
        options[#options + 1] = {
            title = tostring(c.label or c.key or "?"), icon = "fa-solid fa-building", readOnly = true,
            description = joined(lang:get("admin_gamblers_row", money(c.deposited), money(c.withdrawn), AG.returnOf(c.won, c.wagered)),
                lang:get("admin_gambler_rounds", count(c.rounds), money(c.best))),
        }
    end

    if #options == 0 then options[1] = { title = lang:get("admin_gambler_history_none"), icon = "fa-solid fa-circle-minus", readOnly = true, disabled = true } end

    open("casinos", lang:get("admin_gambler_casinos"), "player", options, { kick = v.name, icon = "building" })
end

local function roundsOf(v)
    local options = {}

    for _, r in ipairs(v.rounds or {}) do
        options[#options + 1] = {
            title = joined(gameName(r.game, r.strike), r.casino), icon = (tonumber(r.payout) or 0) > 0 and "fa-solid fa-trophy" or "fa-solid fa-dice", readOnly = true,
            description = joined(lang:get("admin_gambler_round", money(r.stake), money(r.payout)), r.when),
        }
    end

    if #options == 0 then options[1] = { title = lang:get("admin_gambler_history_none"), icon = "fa-solid fa-circle-minus", readOnly = true, disabled = true } end

    open("rounds", lang:get("admin_gambler_rounds_list"), "player", options, { kick = v.name, icon = "history" })
end

local HISTORY = {
    bar     = { key = "admin_gambler_barred",   icon = "fa-solid fa-ban" },
    unbar   = { key = "admin_history_unbar",    icon = "fa-solid fa-door-open" },
    lockout = { key = "admin_history_lockout",  icon = "fa-solid fa-lock" },
    self    = { key = "admin_history_self",     icon = "fa-solid fa-pause" },
    lift    = { key = "admin_history_lift",     icon = "fa-solid fa-lock-open" },
}

local function historyOf(v)
    local options = {}

    for _, h in ipairs(v.history or {}) do
        local kind = HISTORY[h.kind] or { key = "admin_history_lockout", icon = "fa-solid fa-circle-info" }

        options[#options + 1] = {
            title = lang:get(kind.key, h.where ~= "" and h.where or "?"), icon = kind.icon, readOnly = true,
            description = joined(h.when, h.by ~= "" and h.kind ~= "self" and lang:get("admin_gambler_by", h.by) or nil, minutesWords(h.minutes), h.reason),
        }
    end

    if #options == 0 then options[1] = { title = lang:get("admin_gambler_history_none"), icon = "fa-solid fa-circle-minus", readOnly = true, disabled = true } end

    open("history", lang:get("admin_gambler_history"), "player", options, { kick = v.name, icon = "scroll" })
end

local function lockFor(v, days)
    local reason = PN.input({
        title = lang:get("admin_lockout_add"), kick = v.name, type = "input", label = lang:get("admin_lockout_reason"), required = false, max = 200,
        description = daysWords(days),
    })

    if type(reason) ~= "string" then return player(v.identifier) end

    if sure(lang:get("admin_lockout_add"), lang:get("admin_lockout_confirm", v.name, daysWords(days)), true) then tell(ask("freeze", v.identifier, true, days, reason)) end

    player(v.identifier)
end

local function lockLength(v)
    local options = {}

    for _, days in ipairs(type(v.days) == "table" and #v.days > 0 and v.days or { 1, 7, 30, 180, 0 }) do
        options[#options + 1] = {
            title = daysWords(days), icon = days == 0 and "fa-solid fa-lock" or "fa-solid fa-calendar-day", arrow = true,
            onSelect = function() step(lockFor, v, days) end,
        }
    end

    open("length", lang:get("admin_lockout_add"), "player", options, { kick = v.name, icon = "lock" })
end

function player(identifier)
    local v = ask("gambler", identifier)

    if not v.ok then
        tell(v)

        return list()
    end

    v.name = tostring(v.name ~= "" and v.name or v.identifier or "?")

    local t = v.total or {}
    local net = tonumber(t.net) or 0
    local options = {}

    options[#options + 1] = {
        title = v.server and lang:get("admin_gambler_online", v.server) or (t.lastText and lang:get("admin_gambler_last", t.lastText) or v.identifier),
        description = joined(v.server and t.lastText and lang:get("admin_gambler_last", t.lastText) or nil, t.firstText and lang:get("admin_gambler_since", t.firstText) or nil),
        icon = v.server and "fa-solid fa-user" or "fa-solid fa-user-clock", readOnly = true,
    }
    options[#options + 1] = {
        title = lang:get("admin_gambler_money", money(t.deposited), money(t.withdrawn)), icon = "fa-solid fa-right-left", readOnly = true,
    }
    options[#options + 1] = {
        title = lang:get("admin_gambler_bets", money(t.wagered), money(t.won)), description = lang:get("admin_gambler_return", AG.returnOf(t.won, t.wagered)),
        icon = "fa-solid fa-percent", readOnly = true,
    }
    options[#options + 1] = {
        title = lang:get(net >= 0 and "admin_gambler_up" or "admin_gambler_down", money(net)), icon = "fa-solid fa-scale-balanced", readOnly = true,
    }
    options[#options + 1] = {
        title = lang:get("admin_gambler_rounds", count(t.rounds), money(t.best)), description = lang:get("admin_gambler_played", timeWords(t.seconds)),
        icon = "fa-solid fa-dice", readOnly = true,
    }

    if (tonumber(v.held) or 0) > 0 then
        options[#options + 1] = { title = lang:get("admin_money_held_row", money(v.held)), icon = "fa-solid fa-vault", readOnly = true }
    end

    options[#options + 1] = {
        title = lang:get("admin_gambler_casinos"), description = lang:get("admin_gambler_casinos_desc"), icon = "fa-solid fa-building", arrow = true,
        onSelect = function() casinosOf(v) end,
    }
    options[#options + 1] = {
        title = lang:get("admin_gambler_rounds_list"), icon = "fa-solid fa-clock-rotate-left", arrow = true,
        onSelect = function() roundsOf(v) end,
    }

    local AM = casino.adminMoney

    if AM and AM.openPlayer then
        options[#options + 1] = {
            title = lang:get("admin_gambler_money_tools"), description = lang:get("admin_gambler_money_tools_desc"), icon = "fa-solid fa-coins", arrow = true,
            onSelect = function() step(AM.openPlayer, v.server or v.identifier, MENU .. "_player") end,
        }
    end

    local locked = v.locked

    if locked then
        options[#options + 1] = {
            title = locked.untilText and lang:get("admin_gambler_locked_until", locked.untilText) or lang:get("admin_lockout_row_forever"),
            description = joined(locked.via and lang:get("admin_gambler_via", tostring(locked.viaName or locked.via)) or nil,
                locked.by ~= nil and locked.by ~= "" and lang:get("admin_gambler_by", locked.by) or nil,
                locked.reason ~= nil and locked.reason ~= "" and locked.reason or nil),
            icon = "fa-solid fa-user-lock", readOnly = true,
        }
        options[#options + 1] = {
            title = lang:get("admin_lockout_lift"), description = lang:get("admin_lockout_lift_desc"), icon = "fa-solid fa-lock-open",
            onSelect = function()
                step(function()
                    local name = locked.via and tostring(locked.viaName or locked.via) or v.name

                    if sure(lang:get("admin_lockout_lift"), lang:get("admin_lockout_confirm_lift", name)) then tell(ask("freeze", locked.via or v.identifier, false)) end

                    player(v.identifier)
                end)
            end,
        }
    else
        options[#options + 1] = {
            title = lang:get("admin_lockout_add"), description = lang:get("admin_lockout_add_desc"), icon = "fa-solid fa-lock", arrow = true,
            onSelect = function() lockLength(v) end,
        }
    end

    for _, bar in ipairs(v.bars or {}) do
        options[#options + 1] = {
            title = lang:get("admin_gambler_barred", tostring(bar.casino or "?")), icon = "fa-solid fa-ban", readOnly = true,
            description = joined(bar.untilText and lang:get("admin_gambler_until", bar.untilText) or lang:get("admin_lockout_for_good"),
                bar.via and lang:get("admin_gambler_via", tostring(bar.via)) or nil, bar.by ~= nil and bar.by ~= "" and lang:get("admin_gambler_by", bar.by) or nil,
                bar.reason ~= nil and bar.reason ~= "" and bar.reason or nil),
        }
    end

    options[#options + 1] = {
        title = lang:get("admin_gambler_history"), description = lang:get("admin_gambler_history_desc"), icon = "fa-solid fa-scroll", arrow = true,
        onSelect = function() historyOf(v) end,
    }

    open("player", v.name, "list", options, { kick = lang:get("admin_gamblers_title"), icon = v.server and "user" or "user-clock" })
end

local function sortName(id)
    for _, s in ipairs(SORTS) do
        if s.id == id then return lang:get(s.key) end
    end

    return lang:get("admin_gamblers_sort_last")
end

local function sortPicker()
    local options = {}

    for _, s in ipairs(SORTS) do
        options[#options + 1] = {
            title = lang:get(s.key), checked = s.id == view.sort,
            onSelect = function()
                view.sort, view.page = s.id, 1

                step(list)
            end,
        }
    end

    open("sort", lang:get("admin_gamblers_sort", sortName(view.sort)), "list", options, { kick = lang:get("admin_gamblers_title"), icon = "sort" })
end

function list()
    local answer = ask("gamblers", view.query, view.sort, view.page)

    if not answer.ok then
        tell(answer)

        return false, answer.text
    end

    view.page = tonumber(answer.page) or 1

    local pages = tonumber(answer.pages) or 1
    local options = {}

    options[#options + 1] = {
        title = lang:get("admin_gamblers_sort", sortName(view.sort)),
        description = lang:get(view.query ~= "" and "admin_gamblers_found" or "admin_gamblers_count", count(answer.total), view.page, pages),
        icon = "fa-solid fa-arrow-down-wide-short", arrow = true, onSelect = sortPicker,
    }

    for _, row in ipairs(answer.rows or {}) do
        local identifier = row.identifier

        options[#options + 1] = {
            title = tostring(row.name ~= "" and row.name or identifier or "?"),
            description = lang:get("admin_gamblers_row", money(row.deposited), money(row.withdrawn), AG.returnOf(row.won, row.wagered)),
            icon = row.locked and "fa-solid fa-user-lock" or row.server and "fa-solid fa-user" or "fa-solid fa-user-clock", arrow = true,
            onSelect = function() step(player, identifier) end,
        }
    end

    if #(answer.rows or {}) == 0 then
        options[#options + 1] = {
            title = lang:get(view.query ~= "" and "admin_gamblers_no_match" or "admin_gamblers_none"), icon = "fa-solid fa-user-slash", readOnly = true, disabled = true,
        }
    end

    local search = {
        value = view.query, placeholder = lang:get("admin_gamblers_search"),
        onSubmit = function(text)
            view.query, view.page = type(text) == "string" and text:match("^%s*(.-)%s*$") or "", 1

            step(list)
        end,
    }
    local pager = pages > 1 and {
        page = view.page, pages = pages,
        onPage = function(to)
            view.page = to

            step(list)
        end,
    } or nil

    open("list", lang:get("admin_gamblers_title"), nil, options, { icon = "users", search = search, pager = pager, foot = lang:get("admin_gamblers_find_desc") })

    return true
end

function AG.active()
    if working then return true end

    local AM = casino.adminMoney

    if AM and AM.active and AM.active() then return true end

    return PN.active(MENU)
end

function AG.run(done)
    working = true

    CreateThread(function()
        local ran, opened, why = pcall(list)

        working = false

        if not ran then
            gg.print.error(("Gamblers: %s"):format(tostring(opened)))

            return done(false, lang:get("admin_money_failed"))
        end

        if not opened then return done(false, why) end

        local idle = 0

        repeat
            Wait(500)
            idle = AG.active() and 0 or idle + 1
        until idle >= 2

        done(true)
    end)
end

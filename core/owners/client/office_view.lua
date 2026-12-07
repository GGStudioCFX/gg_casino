casino = casino or {}

casino.officeView = casino.officeView or {}

local OV = casino.officeView
local OF = casino.office

local PAD = 32
local TOP = 84
local BODY = 100
local LOW = 696
local ROWS = 8
local WINS = 3
local MOVES = 8

local ROLE = {
    owner = "phone_owner_role_owner", member = "phone_owner_role_member", admin = "office_role_admin",
}

local STATE = {
    playing = { "phone_owner_state_playing", "good" },
    open    = { "phone_owner_state_open", "mute" },
    short   = { "phone_owner_state_short_account", "warn" },
    off     = { "phone_owner_state_off", "bad" },
}

local function commas(n)
    local s = tostring(math.floor(math.abs(tonumber(n) or 0) + 0.5))
    local out = (s:reverse():gsub("(%d%d%d)", "%1,")):reverse()

    return out:sub(1, 1) == "," and out:sub(2) or out
end

local function money(n) return lang.money(math.floor(math.max(0, tonumber(n) or 0) + 0.5)) end

local function signed(n)
    n = tonumber(n) or 0

    return (n < 0 and "-" or n > 0 and "+" or "") .. lang.money(math.floor(math.abs(n) + 0.5))
end

local function toneOf(n)
    return (n or 0) < 0 and "bad" or (n or 0) > 0 and "good" or "plain"
end

local function ago(at, now)
    local s = math.max(0, math.floor((now or 0) - (tonumber(at) or 0)))

    if s < 60 then return lang:get("phone_just_now") end
    if s < 3600 then return lang:get("phone_minutes_ago", s // 60) end
    if s < 86400 then return lang:get("phone_hours_ago", s // 3600) end

    return lang:get("phone_days_ago", s // 86400)
end

OV.money, OV.signed, OV.commas = money, signed, commas

function OV.fresh()
    return { tab = nil, page = 1, place = nil, chart = "hours", col = nil, hover = nil, hoverCol = nil, busy = {} }
end

local function canMoney(data) return data and data.can and data.can.money == true end
local function canPower(data) return data and data.can and data.can.power == true end
local function hasLog(data) return canMoney(data) and data.work == true end

local function tabOf(sel, data)
    local tab = sel.tab or (canMoney(data) and "overview" or "floor")

    if tab == "overview" and not canMoney(data) then tab = "floor" end
    if tab == "log" and not hasLog(data) then tab = "floor" end

    return tab
end

local function text(list, x, y, words, opts)
    opts = opts or {}

    list[#list + 1] = {
        k = "text", x = x, y = y, text = words, size = opts.size or 18, tone = opts.tone, bold = opts.bold, align = opts.align,
        w = opts.w,
    }
end

local function button(list, x, y, w, h, words, id, tone, off)
    list[#list + 1] = { k = "button", x = x, y = y, w = w, h = h, text = words, id = not off and id or nil, tone = tone or "plain", off = off == true }
end

local function panel(list, x, y, w, h, title, side)
    list[#list + 1] = { k = "panel", x = x, y = y, w = w, h = h, title = title, side = side }
end

local function tile(list, x, y, w, h, label, value, sub, tone)
    list[#list + 1] = { k = "tile", x = x, y = y, w = w, h = h, label = label, value = value, sub = sub, tone = tone }
end

local function chip(state)
    local s = STATE[state] or STATE.open

    return { text = lang:get(s[1]), tone = s[2] }
end

local function header(list, data, tab)
    list[#list + 1] = { k = "bar", x = 0, y = 0, w = OF.W, h = TOP }

    local role = data and ROLE[data.role] and lang:get(ROLE[data.role]) or nil
    local games = data and data.machines and lang:get("phone_owner_places_count", commas(#data.machines)) or nil

    text(list, PAD, 32, data and data.name or "", { size = 28, bold = true, w = 560 })

    if role or games then
        text(list, PAD, 62, table.concat({ role or "", games or "" }, role and games and "  \u{00B7}  " or ""), { size = 15, tone = "mute" })
    end

    local tabs = {}

    if canMoney(data) then tabs[#tabs + 1] = { "overview", "phone_owner_overview" } end

    tabs[#tabs + 1] = { "floor", "phone_owner_places" }

    if hasLog(data) then tabs[#tabs + 1] = { "log", "phone_owner_moves" } end

    if #tabs < 2 then return end

    local w, gap = 168, 8
    local x = OF.W - PAD - #tabs * w - (#tabs - 1) * gap

    for _, t in ipairs(tabs) do
        list[#list + 1] = { k = "tab", x = x, y = 20, w = w, h = 44, text = lang:get(t[2]), id = "tab:" .. t[1], on = t[1] == tab }
        x = x + w + gap
    end
end

local function chart(list, x, y, w, h, series, kind, sel)
    panel(list, x, y, w, h, lang:get("phone_owner_money"))

    local bw = 110

    button(list, x + w - 20 - bw * 2 - 8, y + 12, bw, 36, lang:get("phone_owner_24h"), "chart:hours", kind == "hours" and "on" or "plain")
    button(list, x + w - 20 - bw, y + 12, bw, 36, lang:get("phone_owner_30d"), "chart:days", kind == "days" and "on" or "plain")

    series = series or {}

    local ins, outs = series.i or {}, series.o or {}
    local size = math.max(#ins, #outs)
    local peak, totalIn, totalOut = 1, 0, 0

    for index = 1, size do
        local a, b = tonumber(ins[index]) or 0, tonumber(outs[index]) or 0

        peak, totalIn, totalOut = math.max(peak, a, b), totalIn + a, totalOut + b
    end

    local labels = {}

    if kind == "hours" then
        local hour = select(4, GetLocalTime())

        for index = 1, size do labels[index] = ("%02d:00"):format((hour - (size - index)) % 24) end
    else
        for index = 1, size do
            local day = series.days and series.days[index]
            local m, d = type(day) == "string" and day:match("^%d+%-(%d+)%-(%d+)$")

            labels[index] = m and ("%s/%s"):format(tonumber(d), tonumber(m)) or ""
        end
    end

    local at = sel.hoverCol or sel.col
    local a, b, title

    if at and at >= 1 and at <= size then
        a, b, title = tonumber(ins[at]) or 0, tonumber(outs[at]) or 0, labels[at]
    else
        at, a, b, title = nil, totalIn, totalOut, lang:get(kind == "hours" and "phone_owner_last_24h" or "phone_owner_last_30d")
    end

    local plot = { x = x + 96, y = y + 104, w = w - 120, h = h - 150 }
    local marks = {}
    local step = kind == "hours" and 6 or 7

    for index = 1, size, step do marks[#marks + 1] = { i = index, text = labels[index] } end

    list[#list + 1] = {
        k = "chart", id = "chart", x = plot.x, y = plot.y, w = plot.w, h = plot.h, i = ins, o = outs, peak = peak, at = at,
        pinned = sel.col, marks = marks, top = money(peak), zero = "0",
        readout = {
            { text = title, bold = true },
            { text = ("%s %s"):format(lang:get("phone_owner_in"), money(a)), tone = "in" },
            { text = ("%s %s"):format(lang:get("phone_owner_out"), money(b)), tone = "out" },
            { text = ("%s %s"):format(lang:get("phone_owner_net"), signed(a - b)), tone = toneOf(a - b) },
        },
        readX = x + 24, readY = y + 76,
    }
end

local function wins(list, x, y, w, h, rows, now, most)
    panel(list, x, y, w, h, lang:get("phone_owner_big_wins"))

    rows = rows or {}

    if #rows == 0 then
        text(list, x + 24, y + 86, lang:get("phone_owner_no_wins"), { size = 17, tone = "mute" })

        return
    end

    local rowH = math.min(56, math.floor((h - 70) / most))

    for index = 1, math.min(most, #rows) do
        local win = rows[index]
        local ry = y + 60 + (index - 1) * rowH

        list[#list + 1] = {
            k = "line", x = x + 16, y = ry, w = w - 32, h = rowH - 6,
            cells = {
                { x = x + 30, text = win.name or "", sub = ("%s  \u{00B7}  %s"):format(win.title or "", ago(win.at, now)), bold = true },
                {
                    x = x + w - 30, align = "right", text = money(win.pay), tone = "good", bold = true,
                    sub = lang:get("phone_owner_bet_was", money(win.bet)),
                },
            },
        }
    end
end

local function counts(data)
    local out = { playing = 0, open = 0, short = 0, off = 0 }

    for _, m in ipairs(data.machines or {}) do out[m.state] = (out[m.state] or 0) + 1 end

    return out
end

local function overview(list, data, sel, now)
    local today, life = data.today or {}, data.life or {}
    local net, lifeNet = (today.i or 0) - (today.o or 0), (life.i or 0) - (life.o or 0)
    local states = counts(data)
    local tiles = {}

    if data.work then
        local sub = states.short > 0 and (states.short == 1 and lang:get("phone_owner_short_one") or lang:get("phone_owner_short_count", states.short))
            or lang:get("phone_owner_fees_line", money(data.fees))

        tiles[#tiles + 1] = { lang:get("phone_owner_account"), money(data.float), sub, states.short > 0 and "warn" or nil }
    end

    tiles[#tiles + 1] = { lang:get("phone_owner_in_today"), money(today.i), lang:get("phone_owner_all_time", money(life.i)) }
    tiles[#tiles + 1] = { lang:get("phone_owner_out_today"), money(today.o), lang:get("phone_owner_all_time", money(life.o)) }
    tiles[#tiles + 1] = { lang:get("phone_owner_net_today"), signed(net), lang:get("phone_owner_all_time", signed(lifeNet)), toneOf(net) }
    tiles[#tiles + 1] = { lang:get("phone_owner_rounds_today"), commas(today.n), lang:get("phone_owner_all_time", commas(life.n)) }

    local gap = 16
    local w = math.floor((OF.W - PAD * 2 - gap * (#tiles - 1)) / #tiles)

    for index, t in ipairs(tiles) do tile(list, PAD + (index - 1) * (w + gap), BODY, w, 118, t[1], t[2], t[3], t[4]) end

    local top = BODY + 118 + 16
    local left = 816

    chart(list, PAD, top, left, LOW - top, sel.chart == "days" and data.days or data.hours, sel.chart == "days" and "days" or "hours", sel)

    local rx, rw = PAD + left + 16, OF.W - PAD * 2 - left - 16

    panel(list, rx, top, rw, 196, lang:get("phone_owner_places"), lang:get("phone_owner_places_count", commas(#(data.machines or {}))))

    local ry = top + 64

    for _, state in ipairs({ "playing", "open", "off", "short" }) do
        if state ~= "short" or data.work then
            local c = chip(state)

            list[#list + 1] = {
                k = "line", x = rx + 16, y = ry, w = rw - 32, h = 26,
                cells = { { x = rx + 30, text = c.text, chip = true, tone = c.tone }, { x = rx + rw - 30, align = "right", text = commas(states[state]), bold = true } },
            }
            ry = ry + 31
        end
    end

    wins(list, rx, top + 196 + 16, rw, LOW - top - 196 - 16, data.wins, now, WINS)
end

local function pages(data)
    return math.max(1, math.ceil(#(data.machines or {}) / ROWS))
end

local function powerButton(list, x, y, w, h, m, sel, data)
    if not canPower(data) then return end

    local off = m.state == "off"

    button(list, x, y, w, h, lang:get(off and "phone_owner_turn_on" or "phone_owner_turn_off"), "power:" .. m.id, off and "good" or "bad", sel.busy[m.id] == true)
end

local function floor(list, data, sel)
    local all = data.machines or {}
    local count = pages(data)

    sel.page = math.max(1, math.min(sel.page or 1, count))

    text(list, PAD, BODY + 22, ("%s  \u{00B7}  %s"):format(lang:get("phone_owner_places"), lang:get("phone_owner_places_count", commas(#all))), { size = 24, bold = true, w = 800 })

    if count > 1 then
        local bx = OF.W - PAD - 52

        button(list, bx, BODY, 52, 44, ">", "page:next", "plain", sel.page >= count)
        text(list, bx - 70, BODY + 22, ("%d / %d"):format(sel.page, count), { size = 17, align = "center", w = 80 })
        button(list, bx - 162, BODY, 52, 44, "<", "page:prev", "plain", sel.page <= 1)
    end

    if #all == 0 then
        text(list, PAD, BODY + 100, lang:get("phone_owner_no_machines"), { size = 18, tone = "mute" })

        return
    end

    local y = BODY + 56
    local w = OF.W - PAD * 2

    for index = (sel.page - 1) * ROWS + 1, math.min(#all, sel.page * ROWS) do
        local m = all[index]
        local c = chip(m.state)
        local sub = lang:get("phone_owner_seated", commas(m.seated), commas(m.seats))
        local cells = {
            { x = PAD + 24, text = m.name or "", sub = sub, bold = true },
            { x = PAD + 420, text = c.text, chip = true, tone = c.tone },
        }

        if m.today then
            local net = (m.today.i or 0) - (m.today.o or 0)

            cells[#cells + 1] = { x = PAD + w - 210, align = "right", text = signed(net), sub = lang:get("phone_owner_net_today"), tone = toneOf(net), bold = true }
        end

        list[#list + 1] = { k = "row", x = PAD, y = y, w = w, h = 62, id = "place:" .. m.id, cells = cells }
        powerButton(list, PAD + w - 174, y + 11, 160, 40, m, sel, data)

        y = y + 68
    end
end

local function placeOf(data, id)
    for _, m in ipairs(data.machines or {}) do
        if m.id == id then return m end
    end
end

local function placePage(list, data, sel, page, now)
    local m = page and page.machine or placeOf(data, sel.place)

    button(list, PAD, BODY, 190, 40, "<  " .. lang:get(data.work and "phone_owner_back_account" or "phone_owner_back"), "back", "plain")

    if not m then
        text(list, PAD, BODY + 100, lang:get("phone_owner_loading"), { size = 18, tone = "mute" })

        return
    end

    local c = chip(m.state)

    list[#list + 1] = {
        k = "line", x = PAD, y = BODY + 52, w = 760, h = 48,
        cells = { { x = PAD, text = m.name or "", size = 30, bold = true, w = 560 }, { after = true, text = c.text, chip = true, tone = c.tone } },
    }

    local line = lang:get("phone_owner_seated", commas(m.seated), commas(m.seats))

    if m.state == "off" and m.off then
        line = ("%s  \u{00B7}  %s  \u{00B7}  %s"):format(line, lang:get("phone_owner_off_by", m.off.name or "?"), ago(m.off.at, now))
    end

    text(list, PAD, BODY + 116, line, { size = 17, tone = "mute" })

    local note = m.state == "off" and lang:get("phone_owner_off_note")
        or m.state == "short" and (m.needs and lang:get("phone_owner_short_note_account", money(m.needs)) or lang:get("phone_owner_short_table"))
        or nil

    if note then text(list, PAD, BODY + 144, note, { size = 16, tone = m.state == "short" and "warn" or "mute" }) end

    powerButton(list, OF.W - PAD - 220, BODY + 56, 220, 50, m, sel, data)

    if not canMoney(data) then
        text(list, PAD, BODY + 200, lang:get(data.work and "phone_owner_money_hidden_account" or "phone_owner_money_hidden"), { size = 17, tone = "mute" })

        return
    end

    local today, life = m.today or {}, m.life or {}
    local net = (today.i or 0) - (today.o or 0)
    local tiles = {
        { lang:get("phone_owner_in_today"), money(today.i), lang:get("phone_owner_all_time", money(life.i)) },
        { lang:get("phone_owner_out_today"), money(today.o), lang:get("phone_owner_all_time", money(life.o)) },
        { lang:get("phone_owner_net_today"), signed(net), lang:get("phone_owner_all_time", signed((life.i or 0) - (life.o or 0))), toneOf(net) },
        { lang:get(m.machine and "phone_owner_spins_today" or "phone_owner_rounds_today"), commas(today.n), lang:get("phone_owner_all_time", commas(life.n)) },
    }
    local top, gap = BODY + 170, 16
    local w = math.floor((OF.W - PAD * 2 - gap * 3) / 4)

    for index, t in ipairs(tiles) do tile(list, PAD + (index - 1) * (w + gap), top, w, 104, t[1], t[2], t[3], t[4]) end

    top = top + 104 + 16

    local left = 816

    if page then
        chart(list, PAD, top, left, LOW - top, sel.chart == "days" and page.days or page.hours, sel.chart == "days" and "days" or "hours", sel)
        wins(list, PAD + left + 16, top, OF.W - PAD * 2 - left - 16, LOW - top, page.wins, now, WINS)
    else
        text(list, PAD, top + 40, lang:get("phone_owner_loading"), { size = 18, tone = "mute" })
    end
end

local function log(list, data, now)
    text(list, PAD, BODY + 22, lang:get("phone_owner_moves"), { size = 24, bold = true })
    text(list, OF.W - PAD, BODY + 22, lang:get("phone_owner_fees_line", money(data.fees)), { size = 17, tone = "mute", align = "right" })

    local moves = data.moves or {}

    if #moves == 0 then
        text(list, PAD, BODY + 100, lang:get("phone_owner_no_moves"), { size = 18, tone = "mute" })

        return
    end

    local y = BODY + 56
    local w = OF.W - PAD * 2

    for index = 1, math.min(MOVES, #moves) do
        local move = moves[index]
        local cash = move.kind == "deposit" or move.kind == "withdraw"
        local what = cash and lang:get("phone_owner_move_" .. tostring(move.kind)) or lang:get("phone_owner_move_" .. tostring(move.kind), move.detail or "", move.amount or 0)
        local cells = { { x = PAD + 24, text = what, sub = ("%s  \u{00B7}  %s"):format(move.name or "", ago(move.at, now)), bold = true } }

        if cash then
            local out = move.kind == "withdraw"

            cells[2] = { x = PAD + w - 24, align = "right", text = (out and "-" or "+") .. money(move.amount), tone = out and "bad" or "good", bold = true }
        end

        list[#list + 1] = { k = "line", x = PAD, y = y, w = w, h = 62, cells = cells, box = true }
        y = y + 68
    end
end

function OV.build(data, sel, page, now, flash)
    local list = {}
    local tab = tabOf(sel, data)

    header(list, data, data and tab or nil)

    if not data then
        text(list, OF.W / 2, OF.H / 2, lang:get("phone_owner_loading"), { size = 22, tone = "mute", align = "center" })
    elseif sel.place then
        placePage(list, data, sel, page, now)
    elseif tab == "overview" then
        overview(list, data, sel, now)
    elseif tab == "log" then
        log(list, data, now)
    else
        floor(list, data, sel)
    end

    return { items = list, hover = sel.hover, flash = flash }
end

function OV.lock(name, line, tone)
    return { lock = { name = name or "", line = line or "", tone = tone } }
end

function OV.hit(model, x, y)
    for index = #model.items, 1, -1 do
        local item = model.items[index]

        if item.id and x >= item.x and x <= item.x + item.w and y >= item.y and y <= item.y + item.h then
            if item.k == "chart" then
                local size = math.max(#item.i, #item.o)

                if size == 0 then return nil end

                return item, math.max(1, math.min(size, math.floor((x - item.x) / item.w * size) + 1))
            end

            return item, nil
        end
    end

    return nil
end

function OV.press(sel, item, col, data, page)
    local id = item.id
    local kind, rest = id:match("^(%a+):?(.*)$")

    if kind == "tab" then
        sel.tab, sel.place, sel.col, sel.page = rest, nil, nil, 1

        return { action = "open" }
    elseif kind == "chart" and rest ~= "" then
        sel.chart, sel.col = rest, nil
    elseif kind == "chart" then
        sel.col = sel.col ~= col and col or nil
    elseif kind == "page" then
        sel.page = (sel.page or 1) + (rest == "next" and 1 or -1)
    elseif kind == "place" then
        sel.place, sel.col = tonumber(rest), nil

        return { action = "place", place = sel.place }
    elseif kind == "back" then
        sel.place, sel.col = nil, nil

        return { action = "open" }
    elseif kind == "power" then
        local placeId = tonumber(rest)
        local m = page and page.machine and page.machine.id == placeId and page.machine or data and placeOf(data, placeId)

        if not m or sel.busy[placeId] then return nil end

        sel.busy[placeId] = true

        return { action = "power", place = placeId, on = m.state == "off" }
    end

    return nil
end

OV.placeOf = placeOf

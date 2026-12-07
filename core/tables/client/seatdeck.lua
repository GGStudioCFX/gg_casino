casino = casino or {}

casino.seatDeck = casino.seatDeck or {}

local D = casino.seatDeck

local W, H = 1024, 768
local HALF_W, HALF_D = 0.095, 0.07125
local LIFT = 0.003
local FADE_MS = 200
local RUNTIME = "gg_casino_seatdeck"

D.PAGE = { W, H }
D.SIZE = { HALF_W * 2, HALF_D * 2 }

D.WIDE = {
    blackjack = {
        { -0.779, 0.487 }, { -0.556, -0.043 }, { 0.003, -0.289 }, { 0.529, -0.070 },
    },
}

D.SPOTS = {
    blackjack = {
        { -0.669, 0.360 }, { -0.409, -0.086 }, { 0.094, -0.202 }, { 0.551, 0.065 },
    },
}

local function as(kind, wide, spots)
    D.WIDE[kind] = wide or D.WIDE.blackjack
    D.SPOTS[kind] = spots or D.SPOTS.blackjack
end

as("baccarat", {
    { -0.779, 0.487 }, { -0.441, -0.073 }, { 0.003, -0.289 }, { 0.529, -0.070 },
}, {
    { -0.669, 0.360 }, { -0.409, -0.086 }, { 0.099, -0.202 }, { 0.551, 0.065 },
})

local PAD = 36
local GAP = 14
local BOTTOM = H - 66
local TILES = 164
local TRAY = 220
local RESET = 236
local SMALL = 132
local TOP = 30
local HELP_BTN = 96
local HELP_ROW = 116
local WORD = 46
local WORD_H = 56

local function helpRoom(view)
    return view.helpBtn and HELP_BTN + GAP or 0
end

local function text(out, text, x, y, w, h, px, align, tone)
    if text and text ~= "" then
        out[#out + 1] = { kind = "text", text = text, x = x, y = y, w = w, h = h, px = px, align = align, tone = tone }
    end
end

local function row(n, x0, x1, most, gap)
    local room = x1 - x0
    local w = math.min(most, (room - gap * (n - 1)) / n)
    local start = x0 + (room - (w * n + gap * (n - 1))) / 2
    local out = {}

    for i = 1, n do out[i] = { x = math.floor(start + (i - 1) * (w + gap)), w = math.floor(w) } end

    return out
end

local function totals(out, view)
    local lit = view.tone == "win" and (view.lit or "you") or nil

    if view.you then
        text(out, view.youLabel, PAD + 14, TOP, 400, WORD_H, WORD, "left", "dim")
        text(out, view.you, PAD + 14, TOP + 54, 430, 132, 124, "left", lit == "you" and "win" or "main")
    end

    if view.dealer then
        local room = helpRoom(view)

        text(out, view.dealerLabel, W - PAD - 414 - room, TOP, 400, WORD_H, WORD, "right", "dim")
        text(out, view.dealer, W - PAD - 444 - room, TOP + 54, 430, 132, 124, "right", lit == "dealer" and "win" or "main")
    end

    text(out, view.kick, PAD, TOP + 184, W - PAD * 2, 54, 44, "center", "dim")
end

local function tabs(out, spots, room)
    if #spots < 2 then return TOP end

    local cells = row(#spots, PAD, W - PAD - (room or 0), 300, 10)

    for i, sp in ipairs(spots) do
        out[#out + 1] = {
            id = "spot:" .. sp.id, kind = "tab", label = sp.label, amount = sp.amount, on = sp.on, off = sp.off, help = sp.help,
            x = cells[i].x, y = TOP, w = cells[i].w, h = 96,
        }
    end

    return TOP + 106
end

local function band(out, view, top, bottom)
    local h = bottom - top
    local mid = top + h // 2
    local f = view.focus

    local tabbed = #(view.spots or {}) > 1

    local lines = tabbed and 1 or 2
    local line = math.min(WORD_H, (h - 124) // lines)
    local content = 124 + line * lines
    local room = top <= TOP and helpRoom(view) or 0
    local below = TOP + HELP_BTN - 2
    local wordY = top + (h - content) // 2

    if room > 0 then wordY = math.min(top + h - content, math.max(wordY, below - line)) end

    local amountY = wordY + line
    local clear = (room > 0 and amountY < below) and room or 0
    local px = math.min(WORD, line - 8)

    if f then
        out[#out + 1] = { kind = "face", slot = f.slot, color = f.color, off = f.off, x = PAD, y = top, w = h, h = h }
        text(out, f.worth, PAD + h + 18, mid - 92, 260, 116, 108, "left", "main")
        text(out, f.count, PAD + h + 18, mid + 26, 260, WORD_H, WORD, "left", "dim")
    else
        text(out, view.haveLabel, PAD + 14, wordY, 440, line, px, "left", "dim")
        text(out, view.have, PAD + 14, amountY, 440, 124, 116, "left", "main")
    end

    local limit, tone = view.why or view.limit, view.why and "bad" or "dim"

    if tabbed then
        local from = f and (PAD + h + 18 + 260 + GAP) or (W - PAD - 654)

        text(out, limit, from, wordY, W - PAD - 14 - from, line, px, "right", tone)
    else
        local from = f and (PAD + h + 18 + 260 + GAP) or (PAD + 14)

        text(out, view.label, W - PAD - 414 - room, wordY, 400, line, px, "right", "dim")
        text(out, limit, from, amountY + 124, W - PAD - 14 - from, line, px, "right", tone)
    end

    text(out, view.amount, W - PAD - 414 - clear, amountY, 400, 124, 116, "right", "main")
end

local function tray(out, chips, y, live)
    local cells = row(#chips, 18, W - 18, 140, 0)

    for i, c in ipairs(chips) do
        out[#out + 1] = {
            id = live and ("chip:" .. i) or nil, kind = "chip", slot = c.slot, color = c.color, value = c.value, count = c.count,
            on = c.on, picked = c.picked, off = c.off, help = c.help, x = cells[i].x, y = y, w = cells[i].w, h = TRAY,
        }
    end
end

local function betLayout(out, view)
    local top = tabs(out, view.spots or {}, helpRoom(view))
    local buttons = BOTTOM - TILES
    local chipsY = buttons - GAP - TRAY

    band(out, view, top, chipsY - GAP)

    if view.chips then tray(out, view.chips, chipsY, true) end

    local x = PAD

    if view.wipe then
        local b = view.wipe

        out[#out + 1] = { id = "act:" .. b.id, kind = "act", icon = b.id, label = b.label, off = b.off, help = b.help, x = x, y = buttons, w = RESET, h = TILES }
        x = x + RESET + GAP
    end

    for _, b in ipairs({ view.min and { id = "min", label = view.min.label, help = view.min.help }, view.max and { id = "max", label = view.max.label, help = view.max.help } }) do
        out[#out + 1] = { id = "act:" .. b.id, kind = "act", label = b.label, help = b.help, x = x, y = buttons, w = SMALL, h = TILES }
        x = x + SMALL + GAP
    end

    if view.bet then
        out[#out + 1] = {
            id = "act:bet", kind = "act", label = view.bet.label, off = view.bet.off, help = view.bet.help, ring = true,
            x = x, y = buttons, w = W - PAD - x, h = TILES,
        }
    end
end

local function placedLayout(out, view)
    local top = tabs(out, view.spots or {}, helpRoom(view))
    local buttons = BOTTOM - TILES
    local chipsY = view.parts and buttons - GAP - TRAY or buttons

    band(out, view, top, chipsY - GAP)

    if view.parts then tray(out, view.parts, chipsY, false) end

    local x = PAD

    for _, a in ipairs(view.acts or {}) do
        out[#out + 1] = { id = "act:" .. a.id, kind = "act", icon = a.id, label = a.label, off = a.off, help = a.help, x = x, y = buttons, w = 320, h = TILES }
        x = x + 320 + GAP
    end

    text(out, view.foot, x + 14, buttons, W - PAD - x - 14, TILES, WORD, "left", "dim")
end

local function feltLayout(out, view)
    local buttons = BOTTOM - TILES
    local chipsY = buttons - GAP - TRAY

    band(out, view, TOP, chipsY - GAP)

    if view.chips then tray(out, view.chips, chipsY, true) end

    local acts = view.acts or {}
    local cells = row(#acts, PAD, W - PAD, 400, GAP)

    for i, a in ipairs(acts) do
        out[#out + 1] = {
            id = "act:" .. a.id, kind = "act", icon = a.id, label = a.label, off = a.off, help = a.help,
            x = cells[i].x, y = buttons, w = cells[i].w, h = TILES,
        }
    end
end

local function playLayout(out, view)
    totals(out, view)

    local choices = view.choices or {}

    if #choices == 0 then return end

    local across = #choices <= 2 and #choices or #choices <= 4 and 2 or 3
    local rows = math.ceil(#choices / across)
    local top = TOP + 240
    local h = math.floor((BOTTOM - top - GAP * (rows - 1)) / rows)
    local cells = row(across, PAD, W - PAD, 470, GAP)

    for i, c in ipairs(choices) do
        local at = (i - 1) % across + 1
        local down = math.floor((i - 1) / across)

        out[#out + 1] = {
            id = "do:" .. c.id, kind = "act", label = c.label, sub = c.sub, off = c.off, help = c.help,
            x = cells[at].x, y = top + down * (h + GAP), w = cells[at].w, h = h,
        }
    end
end

local function pokerLayout(out, view)
    totals(out, view)

    local top = TOP + 240
    local a = view.amount

    if a then
        local side, h = 150, 120
        local mid = W - 2 * (PAD + side + GAP)

        out[#out + 1] = { id = "amt:minus", kind = "act", label = "-", off = a.minusOff, help = a.minusHelp, x = PAD, y = top, w = side, h = h }
        out[#out + 1] = { id = "amt:plus", kind = "act", label = "+", off = a.plusOff, help = a.plusHelp, x = W - PAD - side, y = top, w = side, h = h }
        text(out, a.label, PAD + side + GAP, top + 2, mid, 40, 34, "center", "dim")

        if a.typing then
            out[#out + 1] = { kind = "text", text = a.text or "", caret = true, x = PAD + side + GAP, y = top + 38, w = mid, h = 84, px = 76, align = "center", tone = "main" }
        else
            text(out, a.text, PAD + side + GAP, top + 38, mid, 84, 76, "center", "main")
        end

        out[#out + 1] = { id = "amt:type", kind = "hit", off = a.typeOff == true, help = a.typeHelp, x = PAD + side + GAP, y = top, w = mid, h = h }
        top = top + h + GAP

        local presets = view.presets or {}

        if #presets > 0 then
            local cells = row(#presets, PAD, W - PAD, 300, GAP)

            for i, b in ipairs(presets) do
                out[#out + 1] = { id = "amt:" .. b.id, kind = "act", label = b.label, off = b.off, help = b.help, x = cells[i].x, y = top, w = cells[i].w, h = 96 }
            end

            top = top + 96 + GAP
        end
    end

    local choices = view.choices or {}

    if #choices == 0 then return end

    local cells = row(#choices, PAD, W - PAD, 470, GAP)

    for i, c in ipairs(choices) do
        out[#out + 1] = {
            id = "do:" .. c.id, kind = "act", label = c.label, sub = c.sub, off = c.off, help = c.help, ring = c.ring,
            x = cells[i].x, y = top, w = cells[i].w, h = BOTTOM - top,
        }
    end
end

local function waitLayout(out, view)
    totals(out, view)

    local acts = view.acts or {}
    local tone = view.tone == "win" and "win" or "main"

    if #acts == 0 and not view.foot2 then
        text(out, view.title, PAD, 300, W - PAD * 2, 150, 112, "center", tone)
        text(out, view.foot, PAD, 470, W - PAD * 2, 64, 42, "center", "dim")

        return
    end

    text(out, view.title, PAD, 282, W - PAD * 2, 130, 104, "center", tone)
    text(out, view.foot, PAD, 420, W - PAD * 2, 56, 42, "center", "dim")
    text(out, view.foot2, PAD, 476, W - PAD * 2, 56, 42, "center", "dim")

    if #acts == 0 then return end

    local buttons = BOTTOM - TILES
    local cells = row(#acts, PAD, W - PAD, 470, GAP)

    for i, a in ipairs(acts) do
        out[#out + 1] = {
            id = "act:" .. a.id, kind = "act", label = a.label, sub = a.sub, off = a.off, help = a.help, ring = a.ring,
            x = cells[i].x, y = buttons, w = cells[i].w, h = TILES,
        }
    end
end

local CS = { btn = 6.0, max = 6.6, place = 11.0, amt = 20.0, gap = 0.6 }
local CS_FULL = (3 * CS.btn + 2 * CS.gap) + CS.gap + CS.amt + CS.gap + (3 * CS.btn + CS.max + 3 * CS.gap)
local CS_FONT = (W - PAD * 2) / CS_FULL
local ROW_H = 160
local PLACE_H = 120
local PLACE_FONT = 30

local function stepRow(out, view, y, h)
    local less, more = view.less or {}, view.more or {}
    local font = CS_FONT
    local moreN = #more + (view.max and 1 or 0)
    local lessW = #less * CS.btn + math.max(0, #less - 1) * CS.gap
    local moreW = #more * CS.btn + (view.max and CS.max or 0) + math.max(0, moreN - 1) * CS.gap
    local total = lessW + CS.gap + CS.amt + CS.gap + moreW
    local x0 = PAD + (W - PAD * 2 - total * font) / 2
    local spec = {
        label = view.label, value = view.amount, limit = view.limit, off = view.off == true, why = view.why,
        typing = view.typing == true, less = {}, more = {},
    }

    local function hit(b, x, w)
        out[#out + 1] = { id = "act:" .. b.id, kind = "hit", off = b.off, help = b.help, x = x, y = y, w = w, h = h }
    end

    local x = x0

    for i, b in ipairs(less) do
        spec.less[i] = { id = b.id, label = b.label, off = b.off == true }
        hit(b, x, CS.btn * font)
        x = x + (CS.btn + CS.gap) * font
    end

    x = x0 + (lessW + CS.gap + CS.amt + CS.gap) * font

    for i, b in ipairs(more) do
        spec.more[i] = { id = b.id, label = b.label, off = b.off == true }
        hit(b, x, CS.btn * font)
        x = x + (CS.btn + CS.gap) * font
    end

    if view.max then
        local b = { id = "max", label = view.max.label, off = view.max.off == true, help = view.max.help }

        spec.max = { id = b.id, label = b.label, off = b.off }
        hit(b, x, CS.max * font)
    end

    hit({ id = "amount", off = view.amountOff == true, help = view.amountHelp }, x0 + (lessW + CS.gap) * font, CS.amt * font)

    table.insert(out, #out - #less - moreN, { kind = "cashstep", spec = spec, font = font, x = x0, y = y, w = total * font, h = h })
end

D.stepRow = stepRow
D.CASH_STEP = { CS = CS, FONT = CS_FONT, ROW_H = ROW_H, PLACE_H = PLACE_H, PLACE_FONT = PLACE_FONT }

local function stepperLayout(out, view)
    totals(out, view)

    local placeY = BOTTOM - PLACE_H
    local rowY = placeY - GAP * 2 - ROW_H

    text(out, view.whyText, PAD, rowY - 58, W - PAD * 2, 48, 40, "center", "bad")
    stepRow(out, view, rowY, ROW_H)

    if view.place then
        out[#out + 1] = {
            id = "act:place", kind = "csplace", label = view.place.label, off = view.place.off, help = view.place.help,
            font = PLACE_FONT, x = PAD, y = placeY, w = W - PAD * 2, h = PLACE_H,
        }
    end
end

local CASH_ROWS_FONT = 29
local CASH_MAX_W = 216

local function cashRows(out, view, rowY, rowH, stepsY, stepsH)
    local less, more = view.less or {}, view.more or {}
    local x0, wide = PAD, W - PAD * 2
    local spec = {
        label = view.label, value = view.amount, limit = view.limit, off = view.off == true, why = view.why,
        typing = view.typing == true, less = {}, more = {},
    }
    local free = { amount = { x = 0, y = 0, w = wide - GAP - CASH_MAX_W, h = rowH, font = math.min(28, rowH / 3.1) } }
    local item = { kind = "cashstep", spec = spec, font = CASH_ROWS_FONT, x = x0, y = rowY, w = wide, h = stepsY + stepsH - rowY, free = free }
    local hits = {}

    local function put(b, box)
        local id = "act:" .. b.id

        free[id] = box
        hits[#hits + 1] = { id = id, kind = "hit", off = b.off == true, help = b.help, x = x0 + box.x, y = rowY + box.y, w = box.w, h = box.h }
    end

    local steps = {}

    for _, b in ipairs(less) do steps[#steps + 1] = { b = b, side = spec.less } end
    for _, b in ipairs(more) do steps[#steps + 1] = { b = b, side = spec.more } end

    local cells = row(math.max(1, #steps), x0, x0 + wide, wide, GAP)

    for i, s in ipairs(steps) do
        s.side[#s.side + 1] = { id = s.b.id, label = s.b.label, off = s.b.off == true }
        put(s.b, { x = cells[i].x - x0, y = stepsY - rowY, w = cells[i].w, h = stepsH })
    end

    if view.max then
        local b = { id = "max", label = view.max.label, off = view.max.off == true, help = view.max.help }

        spec.max = { id = b.id, label = b.label, off = b.off }
        put(b, { x = wide - CASH_MAX_W, y = 0, w = CASH_MAX_W, h = rowH })
    end

    out[#out + 1] = item
    for _, h in ipairs(hits) do out[#out + 1] = h end
    out[#out + 1] = { id = "act:amount", kind = "hit", off = view.amountOff == true, help = view.amountHelp, x = x0, y = rowY, w = free.amount.w, h = rowH }
end

local function cashBetLayout(out, view)
    local room = helpRoom(view)
    local top = tabs(out, view.spots or {}, room)
    local step = view.step
    local tabbed = top > TOP
    local lineY = tabbed and top + 138 or TOP + 184

    if tabbed then
        text(out, view.haveLabel, PAD + 14, top + 4, 440, 48, 40, "left", "dim")
        text(out, view.have, PAD + 14, top + 48, 440, 84, 76, "left", "main")
        text(out, view.label, W - PAD - 454, top + 4, 440, 48, 40, "right", "dim")
        text(out, view.amount, W - PAD - 454, top + 48, 440, 84, 76, "right", "main")
    else
        text(out, view.haveLabel, PAD + 14, TOP, 440, WORD_H, WORD, "left", "dim")
        text(out, view.have, PAD + 14, TOP + 54, 440, 124, 116, "left", "main")
        text(out, view.label, W - PAD - 414 - room, TOP, 400, WORD_H, WORD, "right", "dim")
        text(out, view.amount, W - PAD - 414 - room, TOP + 54, 400, 124, 116, "right", "main")
    end

    local actsH = tabbed and 100 or 112
    local stepsH = tabbed and 92 or 100
    local buttons = BOTTOM - actsH
    local stepsY = buttons - GAP - stepsH
    local rowY = lineY + 54
    local rowH = math.min(120, stepsY - GAP - rowY)
    local spare = math.max(0, stepsY - GAP - rowY - rowH)

    rowH = rowH + math.floor(spare / 2)
    stepsH = stepsH + spare - math.floor(spare / 2)
    stepsY = buttons - GAP - stepsH

    text(out, step.line, PAD, lineY, W - PAD * 2, 48, 40, "center", step.tone or "dim")
    cashRows(out, step, rowY, rowH, stepsY, stepsH)

    local x = PAD

    if view.wipe then
        local b = view.wipe

        out[#out + 1] = { id = "act:" .. b.id, kind = "act", icon = b.id, label = b.label, off = b.off, help = b.help, x = x, y = buttons, w = RESET, h = BOTTOM - buttons }
        x = x + RESET + GAP
    end

    if step.place then
        out[#out + 1] = {
            id = "act:place", kind = "csplace", label = step.place.label, off = step.place.off, help = step.place.help,
            font = PLACE_FONT, x = x, y = buttons, w = W - PAD - x, h = BOTTOM - buttons,
        }
    end
end

local function helpLayout(out, view)
    local h = view.help or {}
    local buttons = BOTTOM - HELP_ROW
    local body = TOP + 94

    text(out, h.title, PAD, TOP, W - 2 * PAD - HELP_BTN - 200, 76, 64, "left", "main")
    text(out, h.count, W - PAD - HELP_BTN - GAP - 170, TOP + 14, 160, 50, 40, "right", "dim")
    out[#out + 1] = { id = "help:close", kind = "act", icon = "close", label = "", help = h.closeHelp, x = W - PAD - HELP_BTN, y = TOP - 6, w = HELP_BTN, h = HELP_BTN }
    out[#out + 1] = { kind = "card", blocks = h.blocks or {}, x = PAD, y = body, w = W - 2 * PAD, h = buttons - GAP - body }
    out[#out + 1] = { id = "help:back", kind = "act", icon = "back", label = "", off = h.first, help = h.backHelp, x = PAD, y = buttons, w = HELP_ROW, h = HELP_ROW }
    out[#out + 1] = {
        id = "help:coach", kind = "act", icon = "coach", label = h.coach, help = h.coachHelp,
        x = PAD + HELP_ROW + GAP, y = buttons, w = W - 2 * (PAD + HELP_ROW + GAP), h = HELP_ROW,
    }
    out[#out + 1] = {
        id = "help:next", kind = "act", icon = "next", label = "", off = h.last, help = h.nextHelp, ring = not h.last,
        x = W - PAD - HELP_ROW, y = buttons, w = HELP_ROW, h = HELP_ROW,
    }
end

function D.layout(view)
    local out = {}

    if view.mode == "help" then
        helpLayout(out, view)

        return out
    end

    if view.mode == "bet" and view.step then
        cashBetLayout(out, view)
    elseif view.mode == "bet" then
        betLayout(out, view)
    elseif view.mode == "placed" then
        placedLayout(out, view)
    elseif view.mode == "felt" then
        feltLayout(out, view)
    elseif view.mode == "play" then
        playLayout(out, view)
    elseif view.mode == "poker" then
        pokerLayout(out, view)
    elseif view.mode == "stepper" then
        stepperLayout(out, view)
    else
        waitLayout(out, view)
    end

    if view.helpBtn then
        out[#out + 1] = {
            id = "help:open", kind = "act", icon = "help", label = "", help = view.helpBtn.help,
            x = W - PAD - HELP_BTN, y = TOP - 6, w = HELP_BTN, h = HELP_BTN,
        }
    end

    return out
end

function D.at(items, px, py)
    for i = #items, 1, -1 do
        local it = items[i]

        if it.id and px >= it.x and px <= it.x + it.w and py >= it.y and py <= it.y + it.h then return it end
    end

    return nil
end

local deck = {
    dui = nil, ready = false, queue = {}, made = 0, runtime = nil, txn = nil, faces = nil,
    at = nil, want = nil, items = {}, key = nil, clockEnds = nil, hover = "", alpha = 0.0, drawing = false, drop = false,
}

local function send(message)
    if not deck.dui then return end

    if not deck.ready then
        deck.queue[#deck.queue + 1] = message

        return
    end

    SendDuiMessage(deck.dui, json.encode(message))
end

local function open()
    if deck.dui then return end

    local dui = CreateDui(("nui://%s/web/stage/seatdeck.html"):format(GetCurrentResourceName()), W, H)

    if not dui then return end

    deck.dui, deck.ready, deck.queue, deck.txn = dui, false, {}, nil

    CreateThread(function()
        local waited = 0

        while deck.dui == dui and not IsDuiAvailable(dui) and waited < 5000 do
            Wait(50)
            waited = waited + 50
        end

        if deck.dui ~= dui then return end
        if not deck.runtime then deck.runtime = CreateRuntimeTxd(RUNTIME) end

        deck.made = deck.made + 1

        local name = ("deck_%d"):format(deck.made)

        CreateRuntimeTextureFromDuiHandle(deck.runtime, name, GetDuiHandle(dui))
        deck.txn = name

        SetTimeout(400, function()
            if deck.dui ~= dui then return end

            deck.ready = true

            for _, message in ipairs(deck.queue) do SendDuiMessage(dui, json.encode(message)) end

            deck.queue = {}
        end)
    end)
end

local function close()
    if deck.dui then DestroyDui(deck.dui) end

    deck.dui, deck.ready, deck.queue, deck.txn, deck.faces = nil, false, {}, nil, nil
    deck.at, deck.want, deck.items, deck.key, deck.clockEnds, deck.hover, deck.alpha, deck.drop = nil, nil, {}, nil, nil, "", 0.0, false
end

local function cornersOf(at)
    local spots = (at.wide and D.WIDE[at.kind]) or D.SPOTS[at.kind]
    local spot = spots and spots[at.seat]
    local chair = casino.cardSpots.CHAIRS[at.seat]

    if spot and spot.h then chair = spot end

    if not spot or not chair or not DoesEntityExist(at.table) then return nil end

    local layout = casino.layout[at.kind]
    local z = (spot.z or (layout and layout.felt or 0.948)) + LIFT
    local h = math.rad(chair.h)
    local fx, fy = -math.sin(h), math.cos(h)
    local rx, ry = math.cos(h), math.sin(h)
    local x, y = spot[1], spot[2]
    local hw, hd = HALF_W * (spot.s or 1.0), HALF_D * (spot.s or 1.0)

    local function point(across, deep)
        return GetOffsetFromEntityInWorldCoords(at.table, x + rx * across + fx * deep, y + ry * across + fy * deep, z)
    end

    return point(-hw, hd), point(hw, hd), point(hw, -hd), point(-hw, -hd)
end

local function corners(at)
    local was = at.corners

    if was and was.table == at.table and was.kind == at.kind and was.seat == at.seat and was.wide == at.wide then
        if not DoesEntityExist(at.table) then return nil end

        return was[1], was[2], was[3], was[4]
    end

    local tl, tr, br, bl = cornersOf(at)

    if tl then at.corners = { table = at.table, kind = at.kind, seat = at.seat, wide = at.wide, tl, tr, br, bl } end

    return tl, tr, br, bl
end

D.corners = corners

local function quad(tl, tr, br, bl, alpha)
    local txd, txn = RUNTIME, deck.txn

    DrawSpritePoly(tr.x, tr.y, tr.z, tl.x, tl.y, tl.z, br.x, br.y, br.z, 255, 255, 255, alpha, txd, txn, 1.0, 0.0, 1.0, 0.0, 0.0, 1.0, 1.0, 1.0, 1.0)
    DrawSpritePoly(tl.x, tl.y, tl.z, bl.x, bl.y, bl.z, br.x, br.y, br.z, 255, 255, 255, alpha, txd, txn, 0.0, 0.0, 1.0, 0.0, 1.0, 1.0, 1.0, 1.0, 1.0)
    DrawSpritePoly(tl.x, tl.y, tl.z, tr.x, tr.y, tr.z, br.x, br.y, br.z, 255, 255, 255, alpha, txd, txn, 0.0, 0.0, 1.0, 1.0, 0.0, 1.0, 1.0, 1.0, 1.0)
    DrawSpritePoly(tl.x, tl.y, tl.z, br.x, br.y, br.z, bl.x, bl.y, bl.z, 255, 255, 255, alpha, txd, txn, 0.0, 0.0, 1.0, 1.0, 1.0, 1.0, 0.0, 1.0, 1.0)
end

local function drawLoop()
    if deck.drawing then return end

    deck.drawing = true

    CreateThread(function()
        while deck.dui and (deck.want or deck.alpha > 0.0) do
            local step = GetFrameTime() * 1000.0 / FADE_MS

            deck.alpha = math.max(0.0, math.min(1.0, deck.alpha + (deck.want and step or -step)))

            if deck.txn and deck.at and deck.alpha > 0.0 then
                local tl, tr, br, bl = corners(deck.at)

                if tl then quad(tl, tr, br, bl, math.floor(255 * deck.alpha)) end
            end

            Wait(0)
        end

        deck.drawing = false

        if deck.dui and not deck.want and deck.drop then
            close()
        elseif deck.dui and not deck.want then
            deck.key, deck.clockEnds, deck.items, deck.hover = nil, nil, {}, ""
            send({ t = "clear" })
        end
    end)
end

local function bare(it)
    local out = {}

    for k, value in pairs(it) do
        if k ~= "help" then out[k] = value end
    end

    return out
end

local function same(a, b)
    if a == b or (a ~= a and b ~= b) then return true end
    if type(a) ~= "table" or type(b) ~= "table" then return false end

    for k, v in pairs(a) do
        if not same(v, b[k]) then return false end
    end

    for k in pairs(b) do
        if a[k] == nil then return false end
    end

    return true
end

local function copy(t)
    if type(t) ~= "table" then return t end

    local out = {}

    for k, v in pairs(t) do out[k] = copy(v) end

    return out
end

local function cashWords(view)
    local out = {}

    for k, value in pairs(view) do out[k] = value end

    out.cash = true

    if not lang then return out end

    local function was(key, ...) return lang:get(key, ...) end

    if out.haveLabel == was("deck_your_chips") then out.haveLabel = was("deck_your_cash") end

    local function swap(line, short)
        if line == nil then return nil end
        if short and line == was("deck_help_add", short) then return was("deck_help_add_cash", short) end
        if short and line == was("deck_chip_none", short) then return was("deck_cash_none", short) end
        if line == was("rack_no_chips") then return was("deck_cash_short") end

        return line
    end

    if out.chips then
        local chips = {}

        for i, c in ipairs(out.chips) do
            local copy = {}

            for k, value in pairs(c) do copy[k] = value end

            copy.help = swap(c.help, c.value)
            chips[i] = copy
        end

        out.chips = chips
    end

    if out.why then
        for _, c in ipairs(out.chips or {}) do
            local line = swap(out.why, c.value)

            if line ~= out.why then out.why = line break end
        end

        out.why = swap(out.why)
    end

    return out
end

D.cashWords = cashWords

local function feltOf(state)
    local LK = casino.looks
    local own = type(state.from) == "table" and state.from or state

    if not LK or type(LK.hex) ~= "function" or type(own) ~= "table" then return nil end

    local look = own.tableLook
    local hex = look and type(look.colors) == "table" and LK.hex("felt", look.colors.felt) or nil

    if hex then return hex end

    local place = own.place

    if type(place) ~= "table" or type(LK.of) ~= "function" or not LK.of(place.model) then return nil end

    return LK.hex("felt", (LK.colours(place.model, place.colors) or {}).felt)
end

D.feltOf = feltOf

function D.show(state, seat, view)
    if not view then
        deck.want = nil

        return
    end

    deck.drop = false

    if not state or not state.table then return end

    open()

    if not deck.dui then return end

    local at = deck.at

    if not (at and at.table == state.table and at.kind == state.place.kind and at.seat == seat and at.wide == view.wide) then
        deck.at = { table = state.table, kind = state.place.kind, seat = seat, wide = view.wide }
    end

    deck.want = view

    local sign = casino.chipFaces and casino.chipKinds.sign() or nil

    if sign and sign ~= deck.faces then
        local faces = casino.chipFaces()

        faces.t, deck.faces = "faces", sign
        send(faces)
    end

    local cash = casino.cashTables ~= nil and casino.cashTables.at(state.place) == true

    if cash then view = cashWords(view) end

    local items = D.layout(view)
    local sent = {}

    for i, it in ipairs(items) do sent[i] = bare(it) end

    local felt = feltOf(state)
    local key = { sent, view.tone or "", cash, felt or "" }
    local ends = view.clock and view.clock.endsAt or nil

    deck.items = items

    if not same(key, deck.key) or ends ~= deck.clockEnds then
        deck.key, deck.clockEnds = copy(key), ends

        local clock = false

        if view.clock then
            clock = {
                left = math.max(0, math.floor(view.clock.endsAt - GetGameTimer())),
                total = math.max(1, math.floor(view.clock.total)),
            }
        end

        send({ t = "deck", mode = view.mode, items = sent, clock = clock, tone = view.tone or "", cash = cash, felt = felt })
    end

    drawLoop()
end

local function sub(a, b) return { x = a.x - b.x, y = a.y - b.y, z = a.z - b.z } end
local function dotOf(a, b) return a.x * b.x + a.y * b.y + a.z * b.z end

function D.pixel(origin, dir)
    if not deck.at or not deck.want then return nil end

    local tl, tr, _, bl = corners(deck.at)

    if not tl then return nil end

    local across, down = sub(tr, tl), sub(bl, tl)
    local normal = {
        x = across.y * down.z - across.z * down.y,
        y = across.z * down.x - across.x * down.z,
        z = across.x * down.y - across.y * down.x,
    }
    local d = dotOf(dir, normal)

    if math.abs(d) < 1e-6 then return nil end

    local t = dotOf(sub(tl, origin), normal) / d

    if t < 0 then return nil end

    local hit = { x = origin.x + dir.x * t, y = origin.y + dir.y * t, z = origin.z + dir.z * t }
    local rel = sub(hit, tl)
    local u = dotOf(rel, across) / dotOf(across, across)
    local w = dotOf(rel, down) / dotOf(down, down)

    if u < 0 or u > 1 or w < 0 or w > 1 then return nil end

    return u * W, w * H
end

function D.under(origin, dir)
    local px, py = D.pixel(origin, dir)
    local it = px and D.at(deck.items, px, py) or nil
    local id = it and it.id or ""

    if id ~= deck.hover then
        deck.hover = id
        send({ t = "hover", id = id })
    end

    return it
end

function D.press(id)
    send({ t = "press", id = id })
end

function D.live()
    if not deck.want or (deck.want.mode == "wait" and #(deck.want.acts or {}) == 0) then return false end

    for _, it in ipairs(deck.items or {}) do
        if it.id then return true end
    end

    return false
end

function D.shown()
    return deck.want, deck.items, deck.at
end

function D.hide()
    deck.want, deck.drop = nil, true

    if not deck.drawing then close() end
end

function D.close()
    close()
end

local MARKS = "gg_casino_marks"
local MARK_W = 0.019
local MARK_GAP = 0.009
local MARK_IN = 110
local MARK_RISE = 0.010
local MARK_BOB = 0.003
local STACK_EDGE = 0.021

local mark = { tower = nil, at = 0, seen = 0, made = false }

function D.mark(tower, can)
    local now = GetGameTimer()

    if mark.tower ~= tower or now - mark.seen > 80 then mark.tower, mark.at = tower, now end

    mark.seen = now

    local rot = GetFinalRenderedCamRot(2)
    local h = math.rad(rot.z)
    local far = tower.base + vector3(-math.sin(h) * STACK_EDGE, math.cos(h) * STACK_EDGE, tower.height)
    local on, x, y = GetScreenCoordFromWorldCoord(far.x, far.y, far.z)

    if not on then return end

    if not mark.made then
        local txd = CreateRuntimeTxd(MARKS)

        CreateRuntimeTextureFromImage(txd, "can", "web/stage/mark_can.png")
        CreateRuntimeTextureFromImage(txd, "cannot", "web/stage/mark_cannot.png")
        mark.made = true
    end

    local u = math.min(1.0, (now - mark.at) / MARK_IN)
    local tall = MARK_W * GetAspectRatio(false)
    local bob = can and math.sin(now * 0.0065) * MARK_BOB or 0.0

    DrawSprite(MARKS, can and "can" or "cannot", x, y - MARK_GAP - tall / 2 + bob + (1.0 - u) * MARK_RISE, MARK_W, tall, 0.0, 255, 255, 255, math.floor(255 * u))
end

AddEventHandler("onResourceStop", function(resource)
    if resource == GetCurrentResourceName() then close() end
end)

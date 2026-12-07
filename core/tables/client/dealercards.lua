casino = casino or {}

casino.dealerCards = casino.dealerCards or {}

local DC = casino.dealerCards
local sent = nil

function DC.show(rows)
    local on = type(rows) == "table" and #rows > 0
    local text = on and json.encode(rows) or ""

    if text == sent then return end

    sent = text
    SendNUIMessage({ action = "dealer:cards", data = on and rows or nil })
end

local function handOf(cards, busy, keyOf, most)
    local out, up = {}, {}

    for slot = 1, most do
        local key = keyOf(slot)
        local entry = cards[key]

        if not entry or busy[key] then break end

        if entry.up ~= false and entry.card and entry.card ~= "XX" then
            out[#out + 1], up[#up + 1] = entry.card, entry.card
        else
            out[#out + 1] = "XX"
        end
    end

    return out, up
end

function DC.cardTable(cs)
    local board = cs and cs.board

    if not board or not board.cards then return DC.show(nil) end

    local C = casino.cards
    local family = C.variants and C.variants.family(cs.kind) or cs.kind
    local busy = cs.busy or {}
    local rows = {}

    local function add(label, list, total)
        if #list > 0 then rows[#rows + 1] = { label = label, cards = list, total = total } end
    end

    if family == "baccarat" then
        for _, side in ipairs({ "player", "banker" }) do
            local list, up = handOf(board.cards, busy, function(slot) return side .. ":" .. slot end, 3)
            add(lang:get("felt_spot_" .. side), list, #up > 0 and tostring(C.baccarat.total(up)) or nil)
        end
    else
        local list, up = handOf(board.cards, busy, function(slot) return "d:" .. slot end, 11)
        local total = nil

        if family == "blackjack" and #up > 0 then
            local sum, soft = C.blackjack.total(up)

            total = (soft and sum < 21) and ("%d/%d"):format(sum - 10, sum) or tostring(sum)
        end

        add(lang:get("table_stat_dealer"), list, total)
    end

    DC.show(rows)
end

function DC.board(ps)
    local B = casino.poker and casino.poker.board
    local board = ps and ps.board

    if not board or not B then return DC.show(nil) end

    local rows = {}
    local busy = ps.busy or {}

    for row = 1, 2 do
        local list = board.boards and board.boards[row] or (row == 1 and board.board) or nil
        local cards = {}

        for i, card in ipairs(list or {}) do
            if busy[B.boardKey(i, row)] then break end

            cards[#cards + 1] = card
        end

        if #cards > 0 then rows[#rows + 1] = { label = lang:get("seat_cards_board"), cards = cards } end
    end

    DC.show(rows)
end

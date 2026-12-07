casino = casino or {}

casino.seatDeck = casino.seatDeck or {}

local Deck = casino.seatDeck
local C = casino.cards

Deck.games = Deck.games or {}

local function upOn(cs, side)
    local out = {}

    for slot = 1, 3 do
        local entry = cs.board.cards[side .. ":" .. slot]

        if entry and entry.up and entry.card ~= "XX" and not cs.busy[side .. ":" .. slot] then out[#out + 1] = entry.card end
    end

    return out
end

local function litOf(mine, theirs)
    if not mine or not theirs or mine == theirs then return "none" end

    return mine > theirs and "you" or "dealer"
end

function Deck.games.baccarat(cs, s, view)
    local player, banker = upOn(cs, "player"), upOn(cs, "banker")
    local p = #player > 0 and C.baccarat.total(player) or nil
    local b = #banker > 0 and C.baccarat.total(banker) or nil

    view.youLabel, view.dealerLabel = lang:get("felt_spot_player"), lang:get("felt_spot_banker")
    view.you, view.dealer = p and tostring(p) or nil, b and tostring(b) or nil
    view.lit = litOf(p, b)
end

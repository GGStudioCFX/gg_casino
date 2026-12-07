cfg = cfg or {}

local UNLISTED = {}

local NEWLY_READY = {}

local function listed()
    local out = {}

    for _, def in ipairs(casino.games.list()) do
        if not UNLISTED[def.id] then out[#out + 1] = def end
    end

    return out
end

local function nameOf(id)
    return lang:get(id == "roulette" and "game_roulette_plain" or ("game_%s"):format(id))
end

local function gameOptions()
    local out = {}

    for _, def in ipairs(listed()) do out[#out + 1] = { value = def.id, label = nameOf(def.id) } end

    return out
end

local POKER_ROOMS = { holdem = true }

function casino.games.genericOf(def)
    if type(def) ~= "table" then return nil end
    if def.kind == "machine" then return "machine" end
    if def.kind == "table" and not POKER_ROOMS[def.id] then return "table" end

    return nil
end

local GENERIC_MOST = { machine = 100, table = 5000 }

local function mostOf(def)
    local generic = casino.games.genericOf(def)

    return generic and GENERIC_MOST[generic] or (def and def.limits and def.limits.max) or 1
end

local function row(def)
    return {
        id      = def.id,
        label   = nameOf(def.id),
        enabled = def.ready,
        min_bet = def.limits.min,
        most    = mostOf(def),
        opened  = (NEWLY_READY[def.id] and def.ready) and true or nil,
    }
end

local function defaults()
    local out = {}

    for _, def in ipairs(listed()) do out[#out + 1] = row(def) end

    return out
end

local function never() return true end

settings.define("settings.machines.max_bet", {
    group   = "games",
    hidden  = never,
    label   = "Slot Max Bet",
    help    = "The most one spin can be on every slot machine, in chips. A machine's row in Games can set its own Biggest Bet. A machine keeps its own bet steps up to this, and never goes under its smallest one.",
    type    = "integer",
    min     = 1,
    max     = 1000000,
    suffix  = " chips",
    default = 100,
})

settings.define("settings.tables.max_bet", {
    group   = "games",
    hidden  = never,
    label   = "Table Max Bet",
    help    = "The most one bet can be at every table game, in chips. A table's row in Games can set its own Biggest Bet. The poker rooms keep their own buy-ins.",
    type    = "integer",
    min     = 1,
    max     = 100000000,
    suffix  = " chips",
    default = 5000,
})

settings.define("settings.games.list", settings.shape.rows({
    group = "games",
    label = "Games",
    help  = "Every game, one row each: whether it is open, and its smallest and biggest bet in chips. Turn a game off to close every table and machine of it.",
    type  = "list",
    item  = {
        { key = "id",      label = "Game",        type = "enum",    options = gameOptions },
        { key = "label",   label = "Name",        type = "string",  hidden = true },
        { key = "enabled", label = "Open",        type = "boolean" },
        { key = "min_bet", label = "Smallest Bet", type = "integer", suffix = " chips", min = 1, max = 1000000, help = "Fewest chips one bet can be." },
        { key = "most",    label = "Biggest Bet",  type = "integer", suffix = " chips", min = 1, max = 100000000, help = "Most chips one bet can be." },
        { key = "max_bet", label = "Old Biggest Bet", type = "integer", min = 0, max = 100000000, hidden = true },
        { key = "opened",  label = "Opened By The Update", type = "boolean", hidden = true },
    },
    item_default = { id = "blackjack", label = "", enabled = true, min_bet = 10, most = 5000 },
    row_fields   = { "enabled", "min_bet", "most" },
    default      = defaults(),
    merge_key    = "id",
    migrate      = function(value)
        if type(value) ~= "table" then return value end

        local out = {}

        for _, entry in ipairs(value) do
            if type(entry) == "table" and not UNLISTED[entry.id] then
                entry.label = type(entry.id) == "string" and nameOf(entry.id) or entry.label

                if entry.most == nil then
                    local def = type(entry.id) == "string" and casino.games.get(entry.id) or nil
                    local old = tonumber(entry.max_bet)

                    if casino.games.genericOf(def) then
                        entry.most = (old and def and old ~= def.limits.max) and math.floor(old) or 0
                    else
                        entry.most = old and math.floor(old) or (def and def.limits.max) or 0
                    end
                end

                if (tonumber(entry.most) or 0) < 1 then
                    entry.most = mostOf(type(entry.id) == "string" and casino.games.get(entry.id) or nil)
                end

                if NEWLY_READY[entry.id] and entry.opened ~= true then
                    local def = casino.games.get(entry.id)

                    if def and def.ready then
                        entry.enabled = true
                        entry.opened = true
                    end
                end

                out[#out + 1] = entry
            end
        end

        return out
    end,
}))

settings.define("settings.games.side_bets", {
    group   = "advanced",
    label   = "Side Bets",
    help    = "The optional side bets: Perfect Pairs, 21+3 and Buster at blackjack, Pairs at baccarat. Off: the tables take their main bets only (baccarat's Tie stays).",
    type    = "boolean",
    default = true,
})

settings.define("settings.machines.auto", {
    group   = "advanced",
    label   = "Auto Play",
    help    = "Slot machines offer AUTO: 10 to 100 spins in a row. A feature, a big win, the credits running out or a press stops it.",
    type    = "boolean",
    default = true,
})

settings.define("settings.machines.realistic", {
    group   = "advanced",
    label   = "Realistic Machines",
    help    = "Players put money into a slot machine to spin and get a slip back to cash at the cage. The money is a bill, a casino slip or the bank card, and CASH OUT or standing up prints the slip. Off: a spin with too few credits takes the bet from their cash.",
    type    = "boolean",
    default = false,
})

settings.define("settings.machines.sound", {
    group   = "advanced",
    label   = "Machine Sound",
    help    = "Which sounds the slot machines play, and how far they carry. Casino 3D: the casino's own reels, wins, coins and jackpot bells, heard further the bigger the win, muffled by walls and echoing in the room. Casino GTA: the same sounds played by the game's own audio. Classic: GTA's own slot sounds, short and close.",
    type    = "enum",
    options = {
        { value = "3d", label = "Casino 3D" },
        { value = "native", label = "Casino GTA" },
        { value = "classic", label = "Classic" },
    },
    default = "3d",
})

cfg = cfg or {}

settings.define("settings.owners.enabled", {
    group   = "owners",
    label   = "Player Casinos",
    help    = "Players can run casinos of their own, in their house or business. Players can set machines and tables down from a Casino Machine, Casino Table or Casino Crate, in their house or business, and run them. Off: those items do nothing, and players' machines and tables take no bets; they stay where they are.",
    type    = "boolean",
    default = true,
})

settings.define("settings.owners.listed_only", {
    group   = "owners",
    label   = "Only Listed Players Can Own Games",
    help    = "Only players in Listed Players can buy, use or set down casino machines, tables and wheels. Anyone else is told why. Machines, tables and wheels already set down stay and keep working, whoever owns them. Off: anyone can.",
    type    = "boolean",
    default = false,
})

settings.define("settings.owners.listed", settings.shape.rows({
    group        = "owners",
    label        = "Listed Players",
    help         = "Who can own games while Only Listed Players Can Own Games is on. Type a server ID of someone on now, a citizen ID, or a license: or license2: id in Player and press Find Player (or just save): the server finds them and keeps their FiveM license and license2, so every character on that account is listed.",
    private      = true,
    depends      = { path = "settings.owners.listed_only", equals = true },
    item         = {
        { key = "who",      label = "Player",    type = "string", max_length = 100, placeholder = "12, ABC12345 or license:...",
          help = "A server ID (someone on now), a citizen ID, or a license: or license2: id. Find Player looks it up." },
        { key = "name",     label = "Name",      type = "string", max_length = 100,
          help = "Who they are, filled in by Find Player: their character's name and their FiveM name." },
        { key = "license",  label = "License",   type = "string", max_length = 60,
          help = "Their FiveM license (license:...), filled in by Find Player." },
        { key = "license2", label = "License 2", type = "string", max_length = 60,
          help = "Their license2, filled in by Find Player. Either license lists them." },
    },
    item_default = { who = "", name = "", license = "", license2 = "" },
    row_fields   = { "name", "who" },
    row_actions  = { { id = "owners_listed_find", label = "Find Player", icon = "fa-magnifying-glass" } },
    default      = {},
    migrate      = function(rows)
        if type(rows) ~= "table" then return rows end

        for index, row in ipairs(rows) do
            if type(row) == "string" then
                rows[index] = { who = row, name = "", license = "", license2 = "" }
            end
        end

        return rows
    end,
}))

settings.define("settings.owners.machines", {
    group   = "owners",
    label   = "Machines Per Casino",
    help    = "The most machines and tables one player's casino can have set down; a table counts as one. Orders not yet collected from the Machine Pickup count too; nothing more can be ordered once a casino is at it.",
    type    = "integer",
    min     = 1,
    max     = 200,
    default = 20,
})

settings.define("settings.owners.machine_price", {
    group   = "owners",
    label   = "Machine Price",
    help    = "What a Casino Machine (the cabinet) costs in My Casino's shop, from the buyer's bank. The game it runs is paid for when it is set down (Games For Players). 0: free.",
    type    = "currency",
    min     = 0,
    max     = 100000000,
    default = 25000,
})

settings.define("settings.owners.table_price", {
    group   = "owners",
    label   = "Table Price",
    help    = "What a Casino Table costs in My Casino's shop, from the buyer's bank. The game it runs is paid for when it is set down (Games For Players). 0: free.",
    type    = "currency",
    min     = 0,
    max     = 100000000,
    default = 50000,
})

settings.define("settings.owners.tablet_shop", {
    group   = "owners",
    label   = "Tablet Shop",
    help    = "Players buy Casino Machines, Casino Tables and Prize Wheels on the Casino Tablet. Off: the tablet sells none of them (orders already placed can still be collected), so a shop or business on your server can sell them instead. Have it give the item gg_casino_machine (a Casino Machine), gg_casino_table (a Casino Table) or gg_casino_wheel (a Prize Wheel); the player picks the game when they set it down.",
    type    = "boolean",
    default = true,
})

settings.define("settings.owners.tablet_seller", {
    group   = "owners",
    label   = "Tablet Seller",
    help    = "Someone stands at Tablet Seller Spot and sells the Casino Tablet: players walk up to them and pay with cash or bank. A player who already carries a tablet is told so and cannot buy a second. Off: nobody sells it, and players get it from you or another script (the item is gg_casino_tablet).",
    type    = "boolean",
    default = true,
})

settings.define("settings.owners.tablet_price", {
    group   = "owners",
    label   = "Tablet Price",
    help    = "What the Tablet Seller asks for a Casino Tablet, from the player's cash or bank. 0: free.",
    type    = "currency",
    min     = 0,
    max     = 1000000,
    default = 2500,
    depends = { path = "settings.owners.tablet_seller", equals = true },
})

settings.define("settings.owners.tablet_seller_at", {
    group         = "owners",
    label         = "Tablet Seller Spot",
    help          = "Where the Tablet Seller stands and the way they face. Outside the Diamond Casino's front doors by default.",
    type          = "coords",
    preview_model = "s_m_y_casino_01",
    default       = { x = 926.09, y = 50.94, z = 81.1, heading = 58.0 },
    depends       = { path = "settings.owners.tablet_seller", equals = true },
})

settings.define("settings.owners.tablet_seller_blip", {
    group   = "owners",
    label   = "Tablet Seller On The Map",
    help    = "A blip on the map where the Tablet Seller stands.",
    type    = "boolean",
    default = false,
    depends = { path = "settings.owners.tablet_seller", equals = true },
})

settings.define("settings.owners.delivery_minutes", {
    group   = "advanced",
    label   = "Machine Delivery Time",
    help    = "How many minutes an ordered machine or table takes to reach the Machine Pickup Spot. 0: there at once.",
    type    = "integer",
    min     = 0,
    max     = 1440,
    default = 3,
})

settings.define("settings.owners.pickup", {
    group   = "advanced",
    label   = "Machine Pickup Spot",
    help    = "Where owners and managers collect the machines and tables their casino ordered. While something waits, a crate of boxes stands here in their game, one box for each order, taken one at a time. The heading is the way the crate faces.",
    type    = "coords",
    default = { x = 1187.05, y = -2997.95, z = 4.9, heading = 265.37 },
})

settings.define("settings.owners.machine_upkeep", {
    group   = "owners",
    label   = "Machine Upkeep",
    help    = "What each player machine costs its casino a day in electric while it is on. It comes out of the casino's float as it runs (on for 6 hours: a quarter of it). Turned off, it costs nothing. A float that cannot pay turns every machine and table of that casino off until money goes in. 0: free.",
    type    = "currency",
    min     = 0,
    max     = 1000000,
    default = 25,
})

settings.define("settings.owners.table_upkeep", {
    group   = "owners",
    label   = "Table Dealer Fee",
    help    = "What each player table's dealer costs its casino a day while it is on. It comes out of the casino's float as it runs. Turned off, it costs nothing. A float that cannot pay turns every machine and table of that casino off until money goes in. 0: free.",
    type    = "currency",
    min     = 0,
    max     = 1000000,
    default = 75,
})

settings.define("settings.owners.machine_bank", {
    group   = "advanced",
    label   = "Money Held Per Machine",
    help    = "Money a player casino must hold for each machine it has on before it can turn on another. A float under it closes nothing: its Max Bets go down instead (Bet Buffer). 0: none.",
    type    = "currency",
    min     = 0,
    max     = 100000000,
    default = 5000,
})

settings.define("settings.owners.table_bank", {
    group   = "advanced",
    label   = "Money Held Per Table",
    help    = "Money a player casino must hold for each table it has on before it can turn on another. A float under it closes nothing: its Max Bets go down instead (Bet Buffer). 0: none.",
    type    = "currency",
    min     = 0,
    max     = 100000000,
    default = 10000,
})

settings.define("settings.owners.table_repaint", {
    group   = "advanced",
    label   = "Table Repaint Price",
    help    = "What a player pays from their bank to recolor a table they set down: felt, table and chairs. Picking the colors when setting a table down is free. 0: free.",
    type    = "currency",
    min     = 0,
    max     = 100000000,
    default = 2500,
})

local MAX_BET_LEAD = "The most one spin can be on a player's machine, in dollars. Owners can set each machine lower on their Casino Tablet. A game whose smallest bet is over this cannot be set down by players"
local HANDS = { "two", "three", "four", "five", "six" }

local function namesOf(list)
    if #list == 1 then return list[1] end

    return table.concat(list, ", ", 1, #list - 1) .. " and " .. list[#list]
end

local function englishNames()
    local ok, rows = pcall(function()
        return json.decode(LoadResourceFile(GetCurrentResourceName(), "locales/en.json") or "")
    end)

    return ok and type(rows) == "table" and rows or {}
end

local function maxBetHelpNow()
    local O, G = casino.owners, casino.games
    local bands, later, rest = { [2] = {}, [3] = {}, [10] = {}, [20] = {} }, {}, nil
    local all = 0
    local english = englishNames()

    for _, def in ipairs(G.list()) do
        if O.typeOf(def.id) == "machine" and O.forPlayers(def.id) then
            local least, units = O.leastDollars(def.id), math.floor(tonumber(def.units) or 1)
            local name = english[O.gameKey(def.id)] or (O.gameName and O.gameName(def.id)) or def.id
            local band = nil

            all = all + 1

            for _, cap in ipairs({ 2, 3, 10, 20 }) do
                if least <= cap then band = cap break end
            end

            if band then
                if units > 1 then name = ("%s (%s $%d hands)"):format(name, HANDS[units - 1] or tostring(units), least // units) end

                bands[band][#bands[band] + 1] = name

                if band == 2 and O.placeableAtFirst and not O.placeableAtFirst(def.id) then later[#later + 1] = name end
            else
                rest = rest and math.min(rest, least) or least
            end
        end
    end

    local low = bands[2]

    if all == 0 or #low == 0 then return MAX_BET_LEAD .. "." end

    local text = ("%s: at $1 or $2, %d of the %d machine games fit (%s"):format(MAX_BET_LEAD, #low, all, namesOf(low))

    if #later > 0 then text = text .. ("; %s once Players Can Set Down is on for %s"):format(namesOf(later), #later == 1 and "it" or "them") end

    text = text .. ")."

    local adds, fitted = {}, #low

    for _, cap in ipairs({ 3, 10, 20 }) do
        if #bands[cap] > 0 then
            adds[#adds + 1] = ("$%d adds %s"):format(cap, namesOf(bands[cap]))
            fitted = fitted + #bands[cap]
        end
    end

    if rest then adds[#adds + 1] = ("the other %d need $%d"):format(all - fitted, rest) end
    if #adds > 0 then
        local steps = #adds == 1 and adds[1] or table.concat(adds, ", ", 1, #adds - 1) .. ", and " .. adds[#adds]

        text = text .. " " .. steps:gsub("^%l", string.upper) .. "."
    end

    return text
end

local function machineMaxBetHelp()
    local ok, text = pcall(maxBetHelpNow)

    return ok and type(text) == "string" and text or MAX_BET_LEAD .. "."
end

settings.define("settings.owners.machine_max_bet", {
    group   = "owners",
    label   = "Player Machine Max Bet",
    help    = machineMaxBetHelp(),
    type    = "currency",
    min     = 1,
    max     = 1000000,
    default = 50,
})

settings.define("settings.owners.table_max_bet", {
    group   = "owners",
    label   = "Player Table Max Bet",
    help    = "The most one bet can be at a player's table, in dollars. Owners can set each table lower on their Casino Tablet.",
    type    = "currency",
    min     = 1,
    max     = 100000000,
    default = 100,
})

settings.define("settings.owners.bet_buffer", {
    group   = "advanced",
    label   = "Bet Buffer",
    help    = "When a casino's money runs low, its Max Bets are worked out as if it had at least this much. No player or work casino's machine or table closes for money. Each Max Bet is held to the casino's float or account over the game's top win, counting the money as at least this much: at $10,000, a machine that pays up to 5,000x takes $2 at most. Every game's least bet always plays. A win the money can't cover is a player casino's IOU, or takes a work casino's account below zero, and the next money in pays it. 0: only the money itself counts.",
    type    = "currency",
    min     = 0,
    max     = 100000000,
    default = 10000,
})

settings.define("settings.owners.withdraw_daily", {
    group   = "advanced",
    label   = "Daily Withdrawal Per Person",
    help    = "The most one manager or staff member can take out of a casino in a day. A player casino's owner is never limited: it is their money. Every withdrawal is logged either way. 0 is no limit.",
    type    = "currency",
    min     = 0,
    max     = 100000000,
    default = 0,
})

local function gameName(id)
    local O = casino.owners

    return lang:get(O and O.gameKey and O.gameKey(id) or ("game_%s"):format(id))
end

local function gameOptions()
    local out = {}

    for _, game in ipairs(casino.owners.allGames()) do out[#out + 1] = { value = game.id, label = gameName(game.id) } end

    return out
end

local function gameRows()
    local out = {}

    for _, game in ipairs(casino.owners.allGames()) do
        out[#out + 1] = {
            id        = game.id,
            label     = gameName(game.id),
            placeable = casino.owners.placeableAtFirst(game.id),
            price     = casino.owners.priceAtFirst(game.id),
        }
    end

    return out
end

settings.define("settings.owners.games", settings.shape.rows({
    group = "owners",
    label = "Games For Players",
    help  = "Which games players can set down, and what each one's software costs them each time. The cabinet and the table are bought in My Casino's shop; the software is paid on top. A machine or table already running a game can always be picked up and set down again as it is, for nothing.",
    type  = "list",
    item  = {
        { key = "id",        label = "Game",                type = "enum",    options = gameOptions },
        { key = "label",     label = "Name",                type = "string",  hidden = true },
        { key = "placeable", label = "Players Can Set Down", type = "boolean" },
        { key = "price",     label = "Software Price",      type = "currency", min = 0, max = 100000000, help = "Taken from the player's bank each time they set this game down or change to it. 0: free." },
    },
    item_default = { id = "blackjack", label = "", placeable = true, price = 15000 },
    row_fields   = { "placeable", "price" },
    default      = gameRows(),
    merge_key    = "id",
    migrate      = function(value)
        if type(value) ~= "table" then return value end

        local known = {}

        for _, game in ipairs(casino.owners.allGames()) do known[game.id] = true end

        local out = {}

        for _, entry in ipairs(value) do
            if type(entry) == "table" and known[entry.id] then
                entry.label = gameName(entry.id)
                out[#out + 1] = entry
            end
        end

        return out
    end,
}))

settings.define("settings.owners.seize_jobs", {
    group     = "advanced",
    label     = "Jobs That Can Seize",
    help      = "Players with one of these jobs can seize a player's machine or table. It comes away as a Casino Machine or Casino Table in their pockets, and its owner is told.",
    type      = "list",
    item_type = "string",
    min_items = 1,
    default   = { "police" },
})

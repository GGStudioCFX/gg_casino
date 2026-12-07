cfg = cfg or {}

local function oneChipUnused()
    return settings.read("settings.cage.chip_mode") ~= "single"
end

local CHIP_TABS = {
    { id = "chip", label = "Chip", icon = "fa-coins" },
}

local CHIP_SECTIONS = {
    { id = "chip", tab = "chip", label = "Chip", help = "The color and value are printed on GTA's chip in game." },
}

settings.define("settings.cage.chips", settings.shape.rows({
    group = "cage",
    label = "Chips",
    help  = "The chips players buy and bet with: each one's value, color and item. The casino's chips: five to start, up to seven (GTA has seven chip models, and the tables show seven at most). What each is worth in dollars, its color and its inventory item, so they fit any economy. Open one to design it; Add Chip adds a sixth or seventh. Games pay in the fewest chips and give change from the cage's stock; change smaller than the smallest chip is paid in cash. Keep each value a whole number of the smallest chip ($50, $100, $500 and up beside a $10 chip) so the change comes out exact.",
    type  = "list",
    item  = {
        { key = "value", label = "Value", type = "currency", min = 1, max = 1000000000000, section = "chip", span = 2 },
        { key = "color", label = "Color", type = "color", section = "chip", span = 2 },
        { key = "item",  label = "Item",  type = "item", section = "chip", span = 4, help = "The inventory item this chip is, one per chip. It must be in your inventory's items (see the README)." },
    },
    item_default = { item = "gg_casino_chip_green", color = "#1E8C3A", value = 10000 },
    row_fields   = { "color", "value", "item" },
    min_items    = 1,
    max_items    = 7,
    tabs         = CHIP_TABS,
    sections     = CHIP_SECTIONS,
    depends      = { path = "settings.cage.chip_mode", equals = "colors" },
    designer     = {
        preview = "web/stage/chip_designer.html",
        build   = "chip_face",
        states  = {
            { id = "face",  label = "Face",  icon = "fa-circle" },
            { id = "stack", label = "Stack", icon = "fa-layer-group" },
        },
    },
    default      = {
        { item = "gg_casino_chip_white",  color = "#F2F2EE", value = 10 },
        { item = "gg_casino_chip_black",  color = "#1A1A1A", value = 100 },
        { item = "gg_casino_chip_purple", color = "#6A2C91", value = 500 },
        { item = "gg_casino_chip_yellow", color = "#E8B90E", value = 1000 },
        { item = "gg_casino_chip_orange", color = "#E86A12", value = 5000 },
    },
}))

settings.define("settings.cage.chip_mode", {
    group   = "cage",
    label   = "Chip Kinds",
    help    = "Colored chips like a real casino, or one chip that players bet by the handful. Colored Chips: the chips above (five to start, up to seven), each its own value, color and inventory item, like a real casino. One Chip: a single chip in one color, worth the Chip Value, and one item to add to the inventory; players bet it by the handful (1, 5, 10, 25 and more at a click). Set the Chip Value to what the one chip should be worth, so table limits stay a sensible count of chips.",
    type    = "enum",
    options = {
        { value = "colors", label = "Colored Chips" },
        { value = "single", label = "One Chip" },
    },
    default = "colors",
    hidden  = oneChipUnused,
})

settings.define("settings.cage.chip_item", {
    group   = "cage",
    label   = "Chip Item",
    help    = "The one chip's inventory item, with Chip Kinds set to One Chip. One of it is worth the Chip Value.",
    type    = "item",
    default = "gg_casino_chip",
    depends = { path = "settings.cage.chip_mode", equals = "single" },
    hidden  = oneChipUnused,
})

settings.define("settings.cage.chip_color", {
    group   = "cage",
    label   = "Chip Color",
    help    = "The one chip's color, with Chip Kinds set to One Chip. Its worth (the Chip Value) is printed on it.",
    type    = "color",
    default = "#1A1A1A",
    depends = { path = "settings.cage.chip_mode", equals = "single" },
    hidden  = oneChipUnused,
})

settings.define("settings.cage.chip_value", {
    group   = "advanced",
    label   = "Chip Value",
    help    = "The dollar step that every bet, table limit and machine credit counts in. $1 for a realistic economy, $1,000 or more where players carry millions, so counts stay readable. Set the chips' values in whole steps of it; change smaller than it is paid in cash. With One Chip it is what the one chip is worth.",
    type    = "currency",
    min     = 1,
    max     = 1000000,
    default = 1,
})

settings.define("settings.cage.pay_from", {
    group   = "cage",
    label   = "Pay For Chips With",
    help    = "Where the money for chips comes from, and where cashed-out chips go back to. With Bank or Player Picks, a slot machine's card slot also loads credits from the bank.",
    type    = "enum",
    options = {
        { value = "cash", label = "Cash" },
        { value = "bank", label = "Bank" },
        { value = "both", label = "Player Picks" },
    },
    default = "both",
})

settings.define("settings.cage.cashout_fee", {
    group   = "advanced",
    label   = "Cash Out Fee",
    help    = "The share the cage keeps when chips are turned back into money.",
    type    = "integer",
    min     = 0,
    max     = 50,
    suffix  = "%",
    default = 0,
})

settings.define("settings.cage.daily_buyin", {
    group   = "advanced",
    label   = "Daily Buy-in Limit",
    help    = "The most one character can buy in a day, 0 for no limit. It counts chips, slips, machine credits and casino app deposits, in dollars.",
    type    = "currency",
    min     = 0,
    max     = 100000000,
    default = 0,
})

settings.define("settings.cage.daily_cashout", {
    group   = "cage",
    label   = "Daily Cash-out Limit",
    help    = "The most one character can take out as money in a day. It counts chips and slips cashed, machine payouts, cash-table winnings (never the stake), wheel prizes and phone cash-outs, in dollars. A bigger payout is never refused: what fits today is paid now, the rest is kept as Held Winnings and collected at the cage, up to this much a day. Players' and work casinos may set a lower limit of their own on the Casino Tablet. There, each Max Bet is lowered so its top win fits the limit; no game closes for it, as its least bet always plays. 0 is no limit.",
    type    = "currency",
    min     = 0,
    max     = 100000000,
    default = 0,
})

settings.define("settings.cage.big_win", {
    group   = "advanced",
    label   = "Big Win Amount",
    help    = "Wins of at least this much are logged as big wins, and the room hears them.",
    type    = "currency",
    min     = 0,
    max     = 100000000,
    default = 50000,
})

local function never() return true end

settings.define("settings.cage.barred_cash_out", {
    group   = "advanced",
    label   = "Barred Players Cash Out",
    hidden  = never,
    help    = "Barred players can still cash chips, slips and Held Winnings at the casino that barred them. They can never buy chips there. Turned off, its windows refuse them and they cash out at another casino. A player an admin locked out of gambling always cashes out.",
    type    = "boolean",
    default = true,
})

settings.define("settings.cage.dirty", {
    group   = "cage",
    label   = "Dirty Money",
    help    = "Players wash dirty money at a Dirty Money Counter: put one in a back room (Builder, under Cage). They hand dirty money over there, and as they bet at the house's games it comes out clean, a dollar for every dollar bet, as Held Winnings they collect at the cage. A casino's managers can wash a share of what their floor takes into its account. Your own casino never washes your money.",
    type    = "boolean",
    default = false,
})

settings.define("settings.cage.dirty_item", {
    group   = "cage",
    label   = "Dirty Money Item",
    help    = "The inventory item that is dirty money. One counts as $1, or a bag with a worth on it (like marked bills) counts its worth and is taken whole. Left at black_money on a server that has marked bills instead (QBCore, Qbox), marked bills are used; with neither, the framework's black money account.",
    type    = "item",
    default = "black_money",
    depends = { path = "settings.cage.dirty", equals = true },
})

settings.define("settings.cage.dirty_cut", {
    group   = "cage",
    label   = "Washing Cut",
    help    = "The share taken off the top of dirty money as it is handed over. It is gone: no casino is paid it.",
    type    = "integer",
    min     = 0,
    max     = 90,
    suffix  = "%",
    default = 20,
    depends = { path = "settings.cage.dirty", equals = true },
})

settings.define("settings.cage.dirty_daily", {
    group   = "cage",
    label   = "Daily Dirty Limit",
    help    = "Most dirty money one character can hand to a Dirty Money Counter in a day, counted before the cut. 0 is no limit.",
    type    = "currency",
    min     = 0,
    max     = 100000000,
    default = 25000,
    depends = { path = "settings.cage.dirty", equals = true },
})

settings.action("settings.cage.admin_players", {
    group = "cage",
    label = "Player Money",
    help  = "A player's chips, Held Winnings and today's cash-out and buy-in. Give or take chips, pay what is held now past the day's limit, clear it, or reset their day. Players on now are listed; anyone else is found by their character ID. Every change goes in the change log.",
    away  = true,
    run   = function(done)
        local tools = casino and casino.adminMoney

        if not (tools and tools.run) then return done(false) end

        tools.run("players", done)
    end,
})

settings.action("settings.cage.admin_casinos", {
    group = "cage",
    label = "Casino Money",
    help  = "Every work casino's account and every player casino's float: add money or take it out. Every change goes in the change log.",
    away  = true,
    run   = function(done)
        local tools = casino and casino.adminMoney

        if not (tools and tools.run) then return done(false) end

        tools.run("casinos", done)
    end,
})

settings.action("settings.cage.admin_lockouts", {
    group = "cage",
    label = "Gambling Lockouts",
    help  = "Lock a player out of gambling in every casino, or let them back in. A lockout lasts a day, a week, a month, six months or for good, with a reason. A locked-out player cannot sit at a table or machine, bet, spin a wheel, play on the phone, buy chips or put money in. They can still cash out everything they hold. Every change goes in the change log.",
    away  = true,
    run   = function(done)
        local tools = casino and casino.adminMoney

        if not (tools and tools.run) then return done(false) end

        tools.run("lockouts", done)
    end,
})

settings.action("settings.cage.admin_gamblers", {
    group = "cage",
    label = "Gamblers",
    help  = "Look up anyone who gambled, by name or ID, and sort by money in, out, bet or won. A player's money in and out, real return, rounds, each casino's numbers, the casinos that bar them and who barred, locked out or let them back. Lock them out or let them back from there.",
    away  = true,
    run   = function(done)
        local tools = casino and casino.adminGamblers

        if not (tools and tools.run) then return done(false) end

        tools.run(done)
    end,
})

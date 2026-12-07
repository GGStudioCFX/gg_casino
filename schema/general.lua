cfg = cfg or {}

settings.define("settings.casino.game_names", {
    group   = "advanced",
    label   = "Show Game Names",
    help    = "Shows a game's name, seats and limits when a player looks at a table, machine or wheel. It is a small card in the corner of the screen.",
    type    = "boolean",
    default = true,
})

settings.define("settings.casino.press_e", {
    group   = "advanced",
    label   = "Press E to Play",
    help    = "Players can also press E to play the table, machine or wheel they are looking at. The target still works as well. The name card shows the key and what it does.",
    type    = "boolean",
    default = false,
})

settings.define("settings.casino.time_zone", {
    group   = "advanced",
    label   = "Time Zone",
    help    = "The clock that casino Open Hours and the cage's daily limits go by. Server's Clock: the time on the machine the server runs on, daylight saving and all. Or a fixed offset from UTC, which never moves for daylight saving: change it when the clocks change.",
    type    = "enum",
    options = casino.hours.zoneOptions(),
    default = casino.hours.SERVER,
})

settings.define("settings.casino.safe_zone", {
    group   = "casinos",
    label   = "No Fighting Inside",
    help    = "Nobody can shoot, throw anything or throw a punch inside a casino's bounds. The server's admins still can.",
    type    = "boolean",
    default = false,
})

settings.define("settings.casino.block_own_play", {
    group   = "advanced",
    label   = "Block Own Casino Play",
    help    = "Owners and staff can't play the machines and tables of a casino they own or work for. What they lose would only go back into their own casino. Poker stays open. Off: everyone plays anywhere.",
    type    = "boolean",
    default = false,
})

settings.define("settings.casino.keep_days", {
    group   = "advanced",
    label   = "Keep Records For",
    help    = "How many days the casino keeps its logs. They are the round log, the cage's record, cashier and cash-out moves, spent slips and the casinos' own activity logs. Older rows are removed at start and once a day. A busy server writes tens of thousands of rows a day, so fewer days keep the database small. At least 7: a prize wheel's wait between spins is read from the log.",
    type    = "integer",
    min     = 7,
    max     = 365,
    suffix  = " days",
    default = 30,
})

local SEAT_KEYS = {
    { "main", "Spin, Bet Or Play", "SPACE", "Spins a machine, puts a bet down and plays the table's main move." },
    { "confirm", "Confirm", "ENTER", "Says yes to an ask, such as getting up mid-round or paying from the bank." },
    { "leave", "Stand Up", "BACKSPACE", "Gets up from a seat (Esc does too)." },
    { "up", "Bet Up", "ARROWUP", "A bigger bet at a machine, more chips at a table." },
    { "down", "Bet Down", "ARROWDOWN", "A smaller bet at a machine, fewer chips at a table." },
    { "left", "Left", "ARROWLEFT", "The bet spot or page before, and turns the view left." },
    { "right", "Right", "ARROWRIGHT", "The bet spot or page after, and turns the view right." },
    { "look_up", "Look Up", "W", "Looks up from a seat." },
    { "look_down", "Look Down, Stand", "S", "Looks down from a seat; Stand at blackjack." },
    { "turn_left", "Look Left", "A", "Turns the view left." },
    { "turn_right", "Look Right, Double", "D", "Turns the view right; Double at blackjack." },
    { "use", "Cash In, Insurance", "E", "Puts cash in a machine; Insurance at blackjack." },
    { "help", "Help, Hit", "H", "A machine's pay table and rules; Hit at blackjack." },
    { "split", "Split", "G", "Splits a pair at blackjack." },
    { "again", "Bets Again, Surrender", "R", "Last round's bets again; Surrender where a table has it." },
    { "clear", "Take Bets Back", "C", "Takes every bet back before the round starts." },
    { "fold", "Fold", "F", "Folds a hand." },
    { "keys", "Hide Keys", "Q", "Hides or shows the line of keys at the bottom of the screen." },
    { "view", "Change View", "V", "Changes the view where a seat has more than one." },
    { "ticket", "Ticket In", "SHIFT", "Held while the bill slot is clicked: a ticket goes in, not cash." },
}

for n = 1, 7 do
    SEAT_KEYS[#SEAT_KEYS + 1] = { "chip" .. n, ("Chip %d"):format(n), tostring(n), ("Picks chip %d off the rack; holds reel %d where a machine holds reels."):format(n, n) }
end

for _, it in ipairs(SEAT_KEYS) do
    settings.define("settings.keybinds." .. it[1], {
        group   = "keybinds",
        label   = it[2],
        type    = "keybind",
        default = it[3],
        help    = it[4] .. " A change here gives every player the new key; each can still move their own after.",
    })
end

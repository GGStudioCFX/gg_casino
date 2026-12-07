cfg = cfg or {}

local STRADDLE = {
    { value = "off",        label = "Off" },
    { value = "utg",        label = "Under the Gun" },
    { value = "restraddle", label = "Under the Gun, Re-straddles" },
    { value = "button",     label = "Button" },
}

settings.define("settings.poker", {
    group    = "advanced",
    label    = "Poker Room",
    help     = "Player vs player poker: buy-ins, the house's rake, straddles, bomb pots and run it twice. The big blind is the poker game's Smallest Bet above.",
    type     = "object",
    fields   = {
        { key = "buyin_min",     label = "Least Buy-in",  type = "integer", min = 1, max = 500, suffix = " BB",
          help = "The least first buy-in, in big blinds." },
        { key = "buyin_max",     label = "Most Buy-in",   type = "integer", min = 1, max = 1000, suffix = " BB",
          help = "The most a stack may be bought up to, in big blinds. Never more than the game's biggest bet." },
        { key = "rake",          label = "Rake",          type = "number", min = 0, max = 10, step = 0.5, suffix = "%",
          help = "The house's share of each pot. No flop, no rake." },
        { key = "rake_cap",      label = "Rake Cap",      type = "integer", suffix = " chips", min = 0, max = 100000,
          help = "The most rake taken from one hand, in chips." },
        { key = "straddle",      label = "Straddle",      type = "enum", options = STRADDLE,
          help = "A player may post two big blinds before the cards. Under the Gun: the seat after the big blind (with re-straddles, the seats after it may double it again). Button: the button, who then acts last. Never heads-up." },
        { key = "bomb_every",    label = "Bomb Pot Every", type = "integer", min = 0, max = 100, suffix = " hands",
          help = "Every this many hands, everyone antes two big blinds and the hand starts on the flop. 0: never." },
        { key = "run_twice",     label = "Run It Twice",  type = "boolean",
          help = "All-in players can have the rest of the board dealt twice, for half the pot each. When everyone left is all in before the river, each is asked, and all must say yes." },
    },
    default  = {
        buyin_min = 20, buyin_max = 100, rake = 5, rake_cap = 60, straddle = "off", bomb_every = 0, run_twice = false,
    },
})

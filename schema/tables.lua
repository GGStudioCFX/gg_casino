settings.define("settings.tables.money", {
    group   = "games",
    label   = "Card Tables Play With",
    help    = "Whether tables take chips from the cage or cash straight from the player's pocket. It is for blackjack, roulette and Texas Hold'em tables the builder has not set. With cash, wins are paid back as cash and the cash lies on the felt. A table a player sets down in their own casino always plays cash.",
    type    = "enum",
    options = {
        { value = "chips", label = "Chips" },
        { value = "cash", label = "Cash" },
    },
    default = "chips",
})

settings.define("settings.tables.cash_from", {
    group   = "advanced",
    label   = "Cash Tables Take",
    help    = "Whether cash tables play from the player's pocket or their bank account. Bets come from it and wins go back to it.",
    type    = "enum",
    options = {
        { value = "cash", label = "Cash" },
        { value = "bank", label = "Bank" },
    },
    default = "cash",
})

settings.define("settings.tables.roulette_surrender", {
    group   = "advanced",
    label   = "Roulette Surrender",
    help    = "Even-money roulette bets lose only half when the ball lands on 0 or 00. They are Red, Black, Odd, Even, 1 to 18 and 19 to 36, which then give back 97.37% instead of 94.74%. Off: they lose all of it, like every other bet.",
    type    = "boolean",
    default = true,
})

casino.games.define({
    id     = "blackjack",
    kind   = "table",
    seats  = 4,
    limits = { min = 10, max = 5000 },
    rules  = { decks = 6, penetration = 0.75, soft17 = "stand", blackjack = 1.5, double = "any", split = 3, surrender = false },
})

casino.games.define({
    id     = "roulette",
    kind   = "table",
    seats  = 4,
    limits = { min = 10, max = 5000 },
    rules  = { zeros = 2 },
})

casino.games.define({
    id     = "baccarat",
    kind   = "table",
    ready  = true,
    seats  = 4,
    limits = { min = 100, max = 25000 },
    rules  = { decks = 8, banker_commission = 0.05, tie = 8 },
})

casino.games.define({
    id     = "holdem",
    kind   = "table",
    seats  = 8,
    limits = { min = 20, max = 10000 },
    rules  = { rake = 0.05, rake_cap = 60 },
})

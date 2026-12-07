settings.define("settings.phone.location", {
    group = "games",
    label = "Show The App On",
    help = "Where players find the casino app: on their phone, their tablet, both, or nowhere. Tablets work with LB Tablet and SD Tablet.",
    type = "enum",
    options = {
        { value = "off",    label = "Off" },
        { value = "phone",  label = "Phone" },
        { value = "tablet", label = "Tablet" },
        { value = "both",   label = "Phone and tablet" },
    },
    default = "phone",
    renamed_from = "settings.phone.enabled",
    migrate = function(value)
        if value == false then return "off" end
        if value == true then return "phone" end

        return value
    end,
})

settings.derive(function()
    local phone = cfg.settings.phone

    if type(phone) == "table" then phone.enabled = phone.location ~= "off" end
end)

settings.define("settings.phone.deposit_cap", {
    group = "games",
    label = "Most A Player Can Deposit",
    help = "The most a player's casino app account can hold from deposits, 0 for no limit. A deposit that would go over is cut to fit. Winnings can take the account past it, and taking money out is never held to it.",
    type = "currency",
    min = 0,
    max = 100000000,
    default = 50000,
})

settings.define("settings.phone.max_bet", {
    group = "games",
    label = "Biggest App Bet",
    help = "The most a player can bet on one round in the app. Keep it under your casino floor's limits, so the casino stays the bigger night out.",
    type = "currency",
    min = 10,
    max = 100000,
    default = 250,
})

settings.define("settings.phone.house_edge", {
    group = "advanced",
    label = "Casino App Keeps",
    help = "What the app keeps over time, from its games and from every duel pot between players. At 3%, every $100 bet pays back $97 on average, and two $100 duel stakes pay the winner $194.",
    type = "number",
    min = 1,
    max = 10,
    suffix = "%",
    default = 3,
})

settings.derive(function()
    local phone = cfg.settings.phone

    if type(phone) ~= "table" then return end

    phone.duel_cut = math.max(0, math.min(10, math.floor((tonumber(phone.house_edge) or 3) + 0.5)))
    phone.high_roller = math.max(10, math.floor((tonumber(phone.max_bet) or 250) * 0.4))
end)

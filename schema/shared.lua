cfg = cfg or {}

schema = schema or {}

cfg.settings = cfg.settings or {}

schema.KINDS = {
    { id = "table",   label = "Table" },
    { id = "machine", label = "Machine" },
    { id = "wheel",   label = "Wheel" },
    { id = "event",   label = "Event" },
}

function schema.options(list)
    local out = {}

    for _, value in ipairs(list) do out[#out + 1] = { value = value, label = value } end

    return out
end

function schema.copy(value)
    if type(value) ~= "table" then return value end

    local out = {}
    for key, entry in pairs(value) do out[key] = schema.copy(entry) end

    return out
end

function schema.toCoords(point)
    local kind = type(point)

    if kind ~= "table" and kind ~= "userdata" and kind ~= "vector3" and kind ~= "vector4" then
        return nil
    end

    local x, y, z = tonumber(point.x), tonumber(point.y), tonumber(point.z)
    if not x or not y or not z then return nil end

    return { x = x, y = y, z = z, heading = tonumber(point.w) or tonumber(point.heading) or 0.0 }
end

settings.script({
    label = "Casino Creator",
    short = "Casino Creator",
    icon  = "fa-dice",
    order = 35,

    updates = {
        {
            version   = "1.0.9",
            at        = 1797161900,
            kind      = "fix",
            important = false,
            title     = "Find Player in Listed Players",
            changes   = {
                "Listed Players has its columns again, so Find Player finds players by server ID, citizen ID or license.",
            },
        },
        {
            version   = "1.0.8",
            at        = 1797082175,
            kind      = "feature",
            important = false,
            title     = "Polish language",
            changes   = {
                "Polski is a language you can pick in /ggsettings. Needs gg_lib 1.1.5.",
                "The Casino Creator settings page is translated in every language.",
            },
        },
        {
            version   = "1.0.7",
            at        = 1797026216,
            kind      = "fix",
            important = true,
            title     = "Casino Creator in /ggsettings",
            changes   = {
                "Casino Creator shows in /ggsettings again, so you can set it up in game",
            },
        },
        {
            version   = "1.0.6",
            at        = 1795262526,
            kind      = "major",
            important = false,
            title     = "Casino Creator",
            changes   = {
                "Slot machines, prize wheels and a cage that sells and cashes chips",
                "Blackjack, roulette, baccarat and 8-seat hold'em",
                "Casinos built in game, run by a job or owned by players",
                "A casino app on your players' phones",
            },
        },
    },
})

settings.group("casinos",    { label = "Casinos",     icon = "fa-building", help = "Your casinos, one per row. Open Builder on a row to place its machines, tables and wheels." })
settings.group("games",      { label = "Games",       icon = "fa-dice",    help = "Every game's smallest and biggest bet, whether card tables play with chips or cash, and the casino app on your players' phones." })
settings.group("cage",       { label = "Chips",       icon = "fa-coins",   help = "The chips players buy and how they pay for them, the daily cash-out limit and dirty money. Look up and change players' money here too." })
settings.group("owners",     { label = "Player Casinos", icon = "fa-house", help = "Casinos players run in their houses and businesses. Who can own one, what machines and tables cost, their upkeep and the most players can bet." })
settings.group("wheels", {})
settings.group("keybinds", { label = "Keybinds", icon = "fa-keyboard", help = "The keys players use at every machine and table. Each player can still change their own in GTA's Settings > Key Bindings > FiveM." })
settings.group("advanced", { label = "Advanced", icon = "fa-flask", help = "Settings most servers leave as they are." })
settings.group("developer", { help = "For testing, not a live server. Debug Mode prints what the script is doing." })

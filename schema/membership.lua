cfg = cfg or {}

settings.define("settings.membership.points_per", {
    group   = "casinos",
    label   = "Chips Per Point",
    help    = "Chips a player has to play for one membership point.",
    type    = "integer",
    min     = 1,
    max     = 100000,
    default = 100,
})

settings.define("settings.membership.tiers", settings.shape.rows({
    group = "casinos",
    label = "Tiers",
    help  = "The membership tiers, lowest first. A player reaches a tier at its points. A player's tier colors their club card at a machine's card reader.",
    type  = "list",
    item  = {
        { key = "id",      label = "ID",         type = "string" },
        { key = "label",   label = "Name",       type = "string" },
        { key = "points",  label = "Points",     type = "integer", min = 0, max = 100000000 },
    },
    item_default = { id = "tier", label = "Tier", points = 0 },
    row_fields   = { "label", "points" },
    default      = {
        { id = "guest",    label = "Guest",    points = 0 },
        { id = "member",   label = "Member",   points = 100 },
        { id = "gold",     label = "Gold",     points = 2500 },
        { id = "platinum", label = "Platinum", points = 25000 },
        { id = "diamond",  label = "Diamond",  points = 250000 },
    },
    unique_key = "id",
}))

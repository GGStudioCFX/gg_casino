cfg = cfg or {}

local B = casino.builder

local function paintOptions()
    local out = {}

    for _, paint in ipairs(casino.podium.PAINTS) do out[#out + 1] = { value = paint.id, label = paint.label } end

    return out
end

local function drawn(key, label, help)
    local zone = type(settings.column) == "table" and settings.column.zone
    local column = zone and zone(key, label)
        or { key = key, label = label, type = "list", item_type = "coords", nullable = true, edit_mode = "polygon" }

    column.help = help

    return column
end

local function prizeOptions()
    local out = {}

    for _, prize in ipairs(casino.podium.PRIZES) do out[#out + 1] = { value = prize.id, label = prize.label } end

    return out
end

local function inSection(column, section, span)
    column.section, column.span = section, span

    return column
end

local function timeOptions(always)
    local out = {}

    if always then out[1] = { value = B.ALWAYS, label = "Always Open" } end

    for _, text in ipairs(B.TIMES) do out[#out + 1] = { value = text, label = text } end

    return out
end

settings.define("settings.casinos.list", settings.shape.rows({
    group      = "casinos",
    label      = "Casinos",
    help       = "One row per casino. Add it standing on its floor, name it, then press Open Builder.",
    type       = "list",
    unique_key = "id",
    auto_key   = "id",
    merge_key  = "id",
    add_here   = "centre",
    sections   = {
        { id = "advanced", label = "Advanced", icon = "fa-sliders", collapsed = true },
        { id = "bounds", label = "Bounds", icon = "fa-draw-polygon", within = "advanced",
          help = "Where the casino starts and ends. A player barred from it who walks in is thrown out by two of its door men." },
    },
    item       = {
        { key = "id",     label = "ID", type = "string", hidden = true },
        { key = "name",   label = "Name", type = "string", max_length = 64, span = 3, help = "What the builder, the lists and its map blip call it." },
        { key = "world", label = "Enabled", type = "boolean", span = 1, sets = { present = "hand" },
          help = "Disabled: the casino is not in the world. No machine, table, dealer or prop of it reaches any player, and its building stands empty. Everything put down in it is kept and comes back when it is enabled again. Until you flip this, a casino follows its building (its MLO): there while the building runs, gone while it does not." },
        { key = "present", label = "In The World", type = "enum", hidden = true, options = {
              { value = "auto", label = "Follows its building" },
              { value = "hand", label = "Enabled says" },
              { value = "on",   label = "On" },
              { value = "off",  label = "Off" },
          } },
        { key = "blip", label = "Map Blip", type = "object", span = 4, page = true, page_label = "Edit Blip",
          help = "The casino's blip on the map, at its floor, while it is in the world.",
          fields = {
              { key = "show",   label = "Show On Map", type = "boolean" },
              { key = "at",     label = "Position", type = "coords", heading = false, nullable = true, here_label = "Set to My Position",
                when = { show = { true } },
                help = "Where the blip sits: the casino's Position. Changing it here moves the casino's Position too." },
              { key = "sprite", label = "Icon", type = "blipsprite", when = { show = { true } } },
              { key = "colour", label = "Color", type = "blipcolor", when = { show = { true } } },
              { key = "size",   label = "Size", type = "enum", when = { show = { true } }, options = {
                    { value = "small",  label = "Small" },
                    { value = "medium", label = "Medium" },
                    { value = "large",  label = "Large" },
                } },
              { key = "label",  label = "Name On The Map", type = "string", max_length = 64, placeholder = "The casino's name",
                when = { show = { true } } },
          } },
        { key = "job",    label = "Run By Job", type = "string", max_length = 32, placeholder = "No job: the house runs it", span = 2,
          help = "A job's name (as belladonna): the casino is a business with an account of its own, worked by everyone with the job and nobody else. The job's boss grade has the Boss Menu at the casino's Boss Desk and hires and fires there; every other grade works it from the Casino Tablet. A job the server does not have yet is made, with grades 0 up to Owner Grade. Its account starts empty and its games still play. Empty: the house runs it with the server's money." },
        { key = "boss",   label = "Owner Grade", type = "integer", min = 0, max = 100, span = 2,
          help = "With Run By Job: this grade of the job and up is the boss, on a framework that marks no boss grades. Also the top grade of a job the script makes." },
        { key = "centre", label = "Position", type = "coords", heading = false, span = 4, here_label = "Set to My Position",
          help = "Where the casino is: its blip on the map, where Go There takes you and where its builder opens. Set where you stand when you add it." },

        { key = "enabled",  label = "Open", type = "boolean", hidden = true },
        { key = "hours",    label = "Open Hours", type = "string", max_length = 16, hidden = true },
        { key = "prize",    label = "Grand Prize", type = "enum", options = prizeOptions(), hidden = true },
        { key = "car",      label = "Prize Car", type = "string", max_length = 32, hidden = true },
        { key = "paint",    label = "Car Paint", type = "enum", options = paintOptions(), hidden = true },
        { key = "staffed",  label = "Run By Staff", type = "boolean", hidden = true },
        { key = "hire_job", label = "Hiring Gives The Job", type = "boolean", hidden = true },
        { key = "manager",  label = "Manager Grade", type = "integer", min = 0, max = 100, hidden = true },
        { key = "uniform",  label = "Staff Uniform", type = "outfit", hidden = true },
        { key = "security", label = "Security Uniform", type = "outfit", hidden = true },
        { key = "slip_on_sit", label = "Slips In On Sitting", type = "boolean", hidden = true },

        { key = "hours_from", label = "Opens At", type = "enum", time = true, section = "advanced", span = 2, options = timeOptions(true),
          help = "Always Open, or the time it opens every day. Outside its hours the casino is closed: everything stays standing, but nobody can sit down or bet, and players read when it opens." },
        { key = "hours_to", label = "Closes At", type = "enum", time = true, section = "advanced", span = 2, options = timeOptions(false),
          when = { hours_from = B.TIMES },
          help = "The time it closes every day. Before the opening time, it runs past midnight: 22:00 to 04:00 is open all night." },
        { key = "hours_clock", label = "Open Hours Clock", type = "enum", section = "advanced", span = 2, options = {
              { value = "real", label = "Real Time" },
              { value = "game", label = "In-Game Time" },
          },
          help = "Real Time: Opens At and Closes At are on the real clock, in the Time Zone under General. In-Game Time: on the clock in the world, as the time of day players see." },
        { key = "lights", label = "Casino Color", type = "color", allow_empty = true, empty_label = "Each game's own",
          section = "advanced", span = 2,
          help = "The casino's own color: its slot banks' lights (a pod's middle strips and the bank signs) breathe in it. Empty: each bank lights in its game's color. Each casino the script comes with has its own." },
        { key = "bucket", label = "Instance", type = "integer", min = 0, max = 65535, section = "advanced", span = 2,
          help = "0 is the open world. A house's or business's instance number puts the casino inside it: the builder takes you in while you build, and its floor shows only in there." },
        { key = "hide", label = "Hide Building Props", type = "list", section = "advanced", span = 4,
          help = "Props of the building that are in no entity set, like its own lucky wheel or a till where yours stands. Each is hidden while this casino is in the world. Model: the prop's model name. Where and Within: only the one standing there. Where empty: every one of that model on this casino's floor.",
          item = {
              { key = "model", label = "Model", type = "string", max_length = 64 },
              { key = "at", label = "Where", type = "coords", nullable = true },
              { key = "r", label = "Within", type = "number", min = 0.1, max = 10, suffix = "m" },
          },
          item_default = { model = "", r = 1.0 },
          row_fields = { "model" } },
        { key = "sets_off", label = "Turn Off Building Sets", type = "list", section = "advanced", span = 4,
          help = "For a casino inside another creator's MLO with slot machines, tables or wheels of its own: the MLO's entity sets that hold them, as its documentation names them. They are turned off while this casino is in the world, so its games make way for yours, and come back when it is gone. The MLO's own files are never changed.",
          item = { { key = "name", label = "Entity Set", type = "string", max_length = 64 } },
          item_default = { name = "" },
          row_fields = { "name" } },
        { key = "building", label = "MLO Resource", type = "string", max_length = 64, hidden = true },
        { key = "fitted", label = "Fitted To Its Building", type = "boolean", hidden = true },

        inSection(drawn("bounds", "Bounds",
            "The casino's outline, drawn corner by corner on its floor. Draw it again to replace the corners. The casinos the script comes with have their buildings' measured outlines. Empty: the outline round everything put down in it, two metres round."), "bounds", 4),
        { key = "porch", label = "Thrown Out To", type = "coords", nullable = true, section = "bounds", span = 4,
          help = "Where a barred player lands when they are thrown out, just outside the front door, facing away. Empty: just outside where they came in." },
        { key = "bounds_height", label = "Bounds Height", type = "integer", min = 2, max = 60, suffix = "m", section = "bounds", span = 2,
          help = "How high the Bounds reach over their highest corner. Raise it for a casino on more than one floor." },
        { key = "reach",  label = "Floor Reach", type = "integer", min = B.REACH.least, max = B.REACH.most, suffix = "m",
          section = "bounds", span = 2,
          help = "How far from its Position machines and tables can be put down, and how far the builder looks. Drawn Bounds stretch it to cover them." },
    },
    item_default = {
        name = B.NEW_NAME, present = "auto", world = true, building = "", enabled = true, hours_from = B.ALWAYS, hours_to = "00:00",
        hours_clock = "real", reach = B.REACH.default, bucket = 0, prize = casino.podium.PRIZE, car = "", paint = casino.podium.PAINT,
        staffed = false, job = "", hire_job = false, boss = casino.business.BOSS_GRADE, manager = casino.business.MANAGER_GRADE,
        uniform = {}, security = {}, blip = { show = B.BLIP.show, sprite = B.BLIP.sprite, colour = B.BLIP.colour, size = B.BLIP.size, label = "" },
        bounds_height = casino.bounds and casino.bounds.HEIGHT or 6, fitted = false,
    },
    row_fields   = { "name", "world" },
    row_status   = function(row)
        if type(B.rowStatus) ~= "function" then return nil end

        local ok, status = pcall(B.rowStatus, row)

        return ok and status or nil
    end,
    row_actions  = {
        { id = "casino_build", label = "Open Builder", icon = "fa-hammer", button = true, primary = true },
        { id = "casino_goto",  label = "Go There", icon = "fa-location-arrow" },
    },
    default      = B.shippedRows(),
    migrate      = function(rows)
        for _, row in ipairs(type(rows) == "table" and rows or {}) do B.fillRow(row) end

        if type(rows) == "table" and B.numberNew then B.numberNew(rows) end

        return rows
    end,
    validate     = function(rows)
        local seen = {}

        for index, row in ipairs(type(rows) == "table" and rows or {}) do
            local name = type(row.name) == "string" and row.name:match("^%s*(.-)%s*$") or ""

            if name == "" then return false, ("Casino %d needs a name"):format(index) end

            if (type(row.centre) ~= "table" or not tonumber(row.centre.x)) and type(B.keptWhere) == "function" then
                local ok, kept = pcall(B.keptWhere, row.id)

                if ok and type(kept) == "table" then row.centre = kept end
            end

            if B.fitBuilding then B.fitBuilding(row) end

            local corners = type(row.bounds) == "table" and #row.bounds or 0

            if corners > 0 and corners < 3 then
                return false, ("%s: Bounds need three corners or more, or none"):format(name)
            end

            local key = name:lower()

            if seen[key] then return false, ("Two casinos are called %s"):format(name) end

            seen[key] = true
        end

        return true
    end,
}))

settings.define("settings.casinos.slip_on_sit", {
    group    = "advanced",
    label    = "Slips In On Sitting",
    help     = "On: a player who sits down at a slot machine has every slip from that casino they carry put in on its own, so the meter shows all of it and standing up prints one slip for what is left. Off: slips go in by hand, Shift and a click on the bill slot.",
    type     = "boolean",
    default  = true,
})

settings.define("settings.casinos.suites", settings.shape.rows({
    group      = "casinos",
    label      = "Suites",
    help       = "Private rooms in your casinos, made in each casino's builder (its Suites tool).",
    type       = "list",
    unique_key = "id",
    auto_key   = "id",
    item       = {
        { key = "id",      label = "ID", type = "string", hidden = true },
        { key = "casino",  label = "Casino", type = "string", max_length = 64, nullable = true, hidden = true },
        { key = "name",    label = "Name", type = "string", max_length = 64 },
        drawn("bounds", "Bounds", "The suite's outline, drawn corner by corner on its floor. Anyone inside it who is not on its list is thrown out."),
        { key = "height",  label = "Bounds Height", type = "integer", min = 2, max = 60, suffix = "m" },
        { key = "door",    label = "Thrown Out To", type = "coords" },
        { key = "guard",   label = "Guard", type = "coords", nullable = true },
        { key = "desk",    label = "Receptionist", type = "coords", nullable = true },
        { key = "private", label = "Private", type = "boolean" },
    },
    item_default = { name = "New Suite", height = 4, private = false },
    row_fields   = { "name", "private" },
    hidden       = function() return true end,
}))

settings.define("settings.casinos.suite_rent", {
    group   = "casinos",
    label   = "Suite Rent",
    help    = "What a day in a suite costs at its receptionist. The renter holds it and puts their own guests on its list; when the day runs out, they and their list come off. 0: suites are not rented.",
    type    = "currency",
    min     = 0,
    max     = 100000000,
    default = 25000,
})

settings.define("settings.casinos.suite_price", {
    group   = "casinos",
    label   = "Suite Price",
    help    = "What buying a suite costs at its receptionist. The buyer holds it for good, until the casino's staff take them off. 0: suites are not sold.",
    type    = "currency",
    min     = 0,
    max     = 1000000000,
    default = 500000,
})

settings.define("settings.casinos.vip_price", {
    group   = "casinos",
    label   = "VIP Pass",
    help    = "What a week of VIP costs at a suite's receptionist. A VIP bets higher at that casino's card tables (VIP Table Bets). 0: no VIP Pass is sold.",
    type    = "currency",
    min     = 0,
    max     = 100000000,
    default = 50000,
})

settings.define("settings.casinos.vip_times", {
    group   = "casinos",
    label   = "VIP Table Bets",
    help    = "How many times a card table's Max Bet a VIP may bet at that casino. The casino's own Max Bet and its money still hold it. 1: VIP changes nothing.",
    type    = "integer",
    min     = 1,
    max     = 100,
    default = 5,
    suffix  = "x",
})

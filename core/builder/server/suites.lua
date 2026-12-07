casino = casino or {}

local B = casino.builder
local BD = casino.bounds

B.SUITES = "settings.casinos.suites"
B.SUITE_MOST = 16
B.SUITE_CORNERS = 32
B.SUITE_HEIGHT = { least = 2, most = 60, default = 4 }

local ACTOR = "Casino builder"

local function trim(value)
    return type(value) == "string" and value:match("^%s*(.-)%s*$") or ""
end

local function rowsNow()
    local out = {}

    for _, row in ipairs(settings.read(B.SUITES) or {}) do
        if type(row) == "table" then out[#out + 1] = row end
    end

    return out
end

local function copy(t)
    local out = {}

    for k, v in pairs(type(t) == "table" and t or {}) do out[k] = v end

    return out
end

local function ownedBy(row, c, list, byId)
    local named = row.casino ~= nil and tostring(row.casino) or ""

    if named ~= "" then return named == c.id end

    local other = casino.eject.casinoOfRow(row, list, byId, true)

    return other ~= nil and other.id == c.id
end

local function cornersOf(row)
    local out = {}

    for _, q in ipairs(type(row.bounds) == "table" and row.bounds or {}) do
        local x, y, z = tonumber(type(q) == "table" and q.x), tonumber(type(q) == "table" and q.y), tonumber(type(q) == "table" and q.z)

        if x and y and z then out[#out + 1] = { x = x, y = y, z = z } end
    end

    return out
end

local function spotView(value)
    if type(value) ~= "table" then return nil end

    local x, y, z = tonumber(value.x), tonumber(value.y), tonumber(value.z)

    if not (x and y and z) then return nil end

    return { x = x, y = y, z = z, heading = tonumber(value.heading or value.w or value.h) or 0.0 }
end

local function inBounds(row, spot)
    local part = BD.drawn(row.bounds, row.height)

    return part ~= nil and spot.z >= part.z0 and spot.z <= part.z1 and BD.inPoly(part.pts, spot.x, spot.y)
end

local function viewOf(row)
    local bounds = cornersOf(row)
    local door = spotView(row.door)
    local needs = {}

    if #bounds < 3 then needs[#needs + 1] = "bounds" end
    if not door then needs[#needs + 1] = "door" end

    return {
        id      = tostring(row.id),
        name    = trim(row.name) ~= "" and trim(row.name) or lang:get("suite_name", "?"),
        private = row.private == true,
        height  = math.floor(tonumber(row.height) or B.SUITE_HEIGHT.default),
        bounds  = bounds,
        door    = door,
        guard   = spotView(row.guard),
        desk    = spotView(row.desk),
        reception = spotView(row.reception),
        needs   = needs,
        warn    = door and #bounds >= 3 and inBounds(row, door) and "door_inside" or nil,
    }
end

function B.suitesOf(c, rows)
    local list, byId = B.casinos()
    local out = {}

    for _, row in ipairs(rows or rowsNow()) do
        if row.id ~= nil and ownedBy(row, c, list, byId) then out[#out + 1] = viewOf(row) end
    end

    return out
end

local function freeId(rows, c)
    local taken = {}

    for _, row in ipairs(rows) do taken[tostring(row.id)] = true end

    for n = 1, 9999 do
        local id = ("%s_suite_%d"):format(c.id, n)

        if not taken[id] then return id end
    end

    return nil
end

local function freeName(mine)
    local taken = {}

    for _, view in ipairs(mine) do taken[view.name:lower()] = true end

    for n = #mine + 1, #mine + 99 do
        local name = lang:get("suite_name", n)

        if not taken[name:lower()] then return name end
    end

    return lang:get("suite_name", #mine + 1)
end

local function save(source, rows)
    local who = GetPlayerName(source)
    local ok, result = settings.store.save({ [B.SUITES] = rows }, who and ("%s (%s)"):format(ACTOR, who) or ACTOR)

    if not ok then
        gg.print.error(("Casino builder: the suites were not stored: %s"):format(json.encode(result)))

        return false
    end

    settings.write(B.SUITES, rows)

    return true
end

local function no(why)
    return { ok = false, why = tostring(why) }
end

local CHANGE = {}

function CHANGE.name(row, args)
    local name = trim((trim(args.name):gsub("[%c<>]", ""))):sub(1, 64)

    if name == "" then return lang:get("builder_suite_need_name") end

    row.name = name
end

function CHANGE.private(row, args)
    row.private = args.on == true
end

function CHANGE.height(row, args)
    local h = math.floor(tonumber(args.height) or B.SUITE_HEIGHT.default)

    row.height = math.max(B.SUITE_HEIGHT.least, math.min(B.SUITE_HEIGHT.most, h))
end

function CHANGE.corner(row, args, c)
    local corners = cornersOf(row)

    if args.at == false then
        corners[#corners] = nil
    else
        local at = B.spotOf(args.at)

        if not at then return lang:get("builder_point_floor") end
        if not B.onFloor(c, at) then return lang:get("builder_outside", c.name) end
        if #corners >= B.SUITE_CORNERS then return lang:get("builder_suite_corners", B.SUITE_CORNERS) end

        corners[#corners + 1] = { x = at.x, y = at.y, z = at.z }
    end

    row.bounds = #corners > 0 and corners or nil
end

function CHANGE.clear(row)
    row.bounds = nil
end

local SPOT = { door = true, guard = true, desk = true, reception = true }

function CHANGE.spot(row, args, c)
    local field = SPOT[args.field] and args.field or nil

    if not field then return lang:get("builder_suite_gone") end

    if args.at == false then
        if field == "door" then return lang:get("builder_suite_door_needed") end

        row[field] = nil

        return nil
    end

    local at = B.spotOf(args.at)

    if not at then return lang:get("builder_point_floor") end
    if not B.onFloor(c, at) then return lang:get("builder_outside", c.name) end
    if field == "door" and inBounds(row, at) then return lang:get("builder_suite_door_inside") end

    row[field] = { x = at.x, y = at.y, z = at.z, heading = at.heading }
end

gg.rpc.handle("builder:suite", { size = 262144 }, function(source, args)
    local s, why = B.session(source)

    if not s then return no(why) end

    args = type(args) == "table" and args or {}

    local c = s.casino
    local rows = rowsNow()
    local list, byId = B.casinos()
    local mine = {}

    for _, row in ipairs(rows) do
        if row.id ~= nil and ownedBy(row, c, list, byId) then mine[#mine + 1] = viewOf(row) end
    end

    local op = tostring(args.op or "")

    if op == "new" then
        if #mine >= B.SUITE_MOST then return no(lang:get("builder_suite_full", B.SUITE_MOST)) end

        local id = freeId(rows, c)

        if not id then return no(lang:get("builder_suite_full", B.SUITE_MOST)) end

        rows[#rows + 1] = { id = id, casino = c.id, name = freeName(mine), height = B.SUITE_HEIGHT.default, private = false }

        if not save(source, rows) then return no(lang:get("builder_suite_failed")) end

        return { ok = true, id = id, suites = B.suitesOf(c, rows) }
    end

    local id = tostring(args.id or "")
    local index = nil

    for i, row in ipairs(rows) do
        if tostring(row.id) == id and ownedBy(row, c, list, byId) then index = i break end
    end

    if not index then return no(lang:get("builder_suite_gone")) end

    if op == "remove" then
        table.remove(rows, index)

        if not save(source, rows) then return no(lang:get("builder_suite_failed")) end

        casino.eject.forget(id)

        return { ok = true, suites = B.suitesOf(c, rows) }
    end

    local change = CHANGE[op]

    if not change then return no(lang:get("builder_suite_gone")) end

    local row = copy(rows[index])
    local refused = change(row, args, c)

    if refused then return no(refused) end

    row.casino = c.id
    rows[index] = row

    if not save(source, rows) then return no(lang:get("builder_suite_failed")) end

    return { ok = true, id = id, suites = B.suitesOf(c, rows) }
end)

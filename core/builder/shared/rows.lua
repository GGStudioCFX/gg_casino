casino = casino or {}
casino.builder = casino.builder or {}

local B = casino.builder
local H = casino.hours

B.ALWAYS = "always"

B.NEW_NAME = "My Casino"

B.TIMES = {}
B.TIME_OF = {}

for m = 0, H.DAY - 30, 30 do
    local text = H.text(m)

    B.TIMES[#B.TIMES + 1] = text
    B.TIME_OF[text] = m
end

B.BLIP = { show = true, sprite = 679, colour = 27, size = "medium", label = "" }
B.BLIP_SIZES = { small = 0.7, medium = 0.9, large = 1.1 }

local function copy(t)
    if type(t) ~= "table" then return t end

    local out = {}

    for k, v in pairs(t) do out[k] = copy(v) end

    return out
end

local function round2(value)
    return math.floor(value * 100 + 0.5) / 100
end

function B.hoursOf(row)
    if type(row) ~= "table" then return nil end

    local from, to = B.TIME_OF[row.hours_from], B.TIME_OF[row.hours_to]

    if row.hours_from == B.ALWAYS then return nil end
    if from and to then return from ~= to and { from = from, to = to } or nil end
    if from then return nil end

    return H.parse(row.hours) or nil
end

function B.clockOf(row)
    return type(row) == "table" and row.hours_clock == "game" and "game" or "real"
end

function B.blipOf(row)
    local blip = type(row) == "table" and type(row.blip) == "table" and row.blip or B.BLIP

    if blip.show == false then return nil end

    local label = type(blip.label) == "string" and blip.label:match("^%s*(.-)%s*$") or ""

    return {
        sprite = math.floor(tonumber(blip.sprite) or B.BLIP.sprite),
        colour = math.floor(tonumber(blip.colour) or B.BLIP.colour),
        scale  = B.BLIP_SIZES[blip.size] or B.BLIP_SIZES.medium,
        label  = label ~= "" and label:sub(1, 64) or nil,
    }
end

local outlines = {}

function B.outlineOf(id)
    id = tostring(id or "")

    if outlines[id] ~= nil then return outlines[id] or nil end

    local BD = casino.bounds
    local s = BD and BD.SHIPPED and BD.SHIPPED[id]

    if not s then
        outlines[id] = false

        return nil
    end

    local out = {}
    local points, low, high = {}, math.huge, -math.huge

    for _, part in ipairs(s.parts or {}) do
        for _, q in ipairs(part) do points[#points + 1] = { x = q[1], y = q[2] } end

        low, high = math.min(low, part.z0), math.max(high, part.z1)
    end

    if #points >= 3 then
        local z = round2(low + BD.BELOW)

        out.corners = {}

        for _, p in ipairs(BD.hull(points)) do out.corners[#out.corners + 1] = { x = round2(p.x), y = round2(p.y), z = z } end

        out.height = math.max(2, math.min(60, math.ceil(high - z)))
    end

    if s.porch then
        out.porch = { x = s.porch.x, y = s.porch.y, z = s.porch.z, heading = s.porch.h or 0.0 }
    end

    outlines[id] = out

    return out
end

local function near(a, b, by)
    return math.abs((tonumber(a) or 0) - (tonumber(b) or 0)) <= (by or 0.05)
end

function B.isOutline(id, corners, height)
    local o = B.outlineOf(id)

    if not o or not o.corners or type(corners) ~= "table" or #corners ~= #o.corners then return false end
    if tonumber(height) ~= o.height then return false end

    for i, q in ipairs(o.corners) do
        local r = corners[i]

        if type(r) ~= "table" or not near(r.x, q.x) or not near(r.y, q.y) or not near(r.z, q.z) then return false end
    end

    return true
end

function B.isPorch(id, porch)
    local o = B.outlineOf(id)

    return o ~= nil and o.porch ~= nil and type(porch) == "table" and near(porch.x, o.porch.x) and near(porch.y, o.porch.y)
        and near(porch.z, o.porch.z)
end

local function atHome(row)
    local BD = casino.bounds
    local s = BD and BD.SHIPPED and BD.SHIPPED[tostring(row.id or "")]

    if not s then return false end

    local c = row.centre

    if type(c) ~= "table" or not tonumber(c.x) or not tonumber(c.y) then return true end

    local dx, dy = tonumber(c.x) - s.centre.x, tonumber(c.y) - s.centre.y

    return dx * dx + dy * dy <= BD.MOVED * BD.MOVED
end

function B.takeoverLists(s)
    local t = type(s) == "table" and s.takeover or nil

    if not t then return nil end

    local sets, hide = {}, {}

    for _, name in ipairs(t.sets_off or {}) do sets[#sets + 1] = { name = name } end

    for _, m in ipairs(t.hide or {}) do
        local at = m.x and { x = m.x, y = m.y, z = m.z, heading = 0.0 } or nil

        hide[#hide + 1] = { model = m.model, at = at, r = m.r or 1.0 }
    end

    return sets, hide
end

function B.shippedAt(p)
    local BD = casino.bounds

    if not (BD and BD.drawn and BD.contains) or not B.isSpot(p) then return nil end

    local at = { x = tonumber(p.x), y = tonumber(p.y), z = tonumber(p.z) + 0.5 }

    for _, s in ipairs(B.SHIPPED or {}) do
        local o = B.outlineOf(s.id)
        local part = o and o.corners and BD.drawn(o.corners, o.height)

        if part and BD.contains({ parts = { part } }, at) then return s end
    end

    return nil
end

function B.fitBuilding(row)
    if type(row) ~= "table" or row.fitted ~= false or not B.isSpot(row.centre) then return end

    row.fitted = true

    if B.SHIPPED_BY_ID and B.SHIPPED_BY_ID[tostring(row.id)] then return end

    local sets, hide = B.takeoverLists(B.shippedAt(row.centre))

    if not sets then return end

    local function empty(list) return type(list) ~= "table" or #list == 0 end

    if empty(row.sets_off) and empty(row.hide) then row.sets_off, row.hide = sets, hide end
end

function B.fillRow(row)
    if type(row) ~= "table" then return row end

    if row.present == "on" or row.present == "off" then
        row.world = row.present == "on"
        row.present = "hand"
    elseif row.present ~= "hand" then
        row.present = "auto"
    end

    if type(row.world) ~= "boolean" then row.world = true end

    local shipped = B.SHIPPED_BY_ID and B.SHIPPED_BY_ID[tostring(row.id)]
    if shipped and shipped.was and row.name == shipped.was then row.name = shipped.name end

    local bz = casino and casino.business
    if tonumber(row.boss) == nil and bz and tonumber(bz.BOSS_GRADE) then row.boss = bz.BOSS_GRADE end

    if row.hours_from ~= B.ALWAYS and not B.TIME_OF[row.hours_from] then
        local range = H.parse(row.hours)

        if range then
            local from = (math.floor(range.from / 30 + 0.5) * 30) % H.DAY
            local to = (math.floor(range.to / 30 + 0.5) * 30) % H.DAY

            row.hours_from, row.hours_to = from ~= to and H.text(from) or B.ALWAYS, H.text(to)
        else
            row.hours_from = B.ALWAYS
        end
    end

    if not B.TIME_OF[row.hours_to] then row.hours_to = "00:00" end

    row.hours = nil

    if row.hours_clock ~= "game" then row.hours_clock = "real" end

    if type(row.blip) ~= "table" then row.blip = copy(B.BLIP) end

    local at, centre = row.blip.at, row.centre

    if B.isSpot(at) and not B.sameSpot(at, centre) then
        local okKept, kept = false, nil

        if type(B.keptWhere) == "function" then okKept, kept = pcall(B.keptWhere, row.id) end

        if not B.isSpot(centre) or (okKept and B.isSpot(kept) and B.sameSpot(centre, kept)) then
            local heading = B.isSpot(centre) and tonumber(centre.heading) or (okKept and B.isSpot(kept) and tonumber(kept.heading)) or 0.0

            row.centre = { x = tonumber(at.x), y = tonumber(at.y), z = tonumber(at.z), heading = heading }
        end
    end

    row.blip.at = B.isSpot(row.centre) and { x = tonumber(row.centre.x), y = tonumber(row.centre.y), z = tonumber(row.centre.z) } or nil

    local o = atHome(row) and B.outlineOf(row.id)

    if o then
        if o.corners and (type(row.bounds) ~= "table" or #row.bounds == 0) then
            row.bounds, row.bounds_height = copy(o.corners), o.height
        end

        if o.porch and type(row.porch) ~= "table" then row.porch = copy(o.porch) end
    end

    B.fitBuilding(row)

    return row
end

function B.isSpot(at)
    return type(at) == "table" and tonumber(at.x) ~= nil and tonumber(at.y) ~= nil and tonumber(at.z) ~= nil
end

function B.sameSpot(a, b)
    if not (B.isSpot(a) and B.isSpot(b)) then return false end

    return math.abs(tonumber(a.x) - tonumber(b.x)) < 0.01 and math.abs(tonumber(a.y) - tonumber(b.y)) < 0.01
        and math.abs(tonumber(a.z) - tonumber(b.z)) < 0.01
end

function B.numberNew(rows)
    local taken, seen = {}, false

    for _, row in ipairs(rows) do
        if type(row) == "table" and type(row.name) == "string" then taken[row.name:lower()] = true end
    end

    for _, row in ipairs(rows) do
        if type(row) == "table" and type(row.name) == "string" and row.name:match("^%s*(.-)%s*$") == B.NEW_NAME then
            if seen then
                local n = 2

                while taken[("%s %d"):format(B.NEW_NAME, n):lower()] do n = n + 1 end

                row.name = ("%s %d"):format(B.NEW_NAME, n)
                taken[row.name:lower()] = true
            end

            seen = true
        end
    end

    return rows
end

function B.ownBounds(row)
    if type(row) ~= "table" or type(row.bounds) ~= "table" or #row.bounds < 3 then return nil end
    if B.isOutline(row.id, row.bounds, row.bounds_height) then return nil end

    return row.bounds
end

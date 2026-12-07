casino = casino or {}
casino.machines = casino.machines or {}

local MS = casino.machines

local function rgbOf(value)
    if type(value) ~= "string" then return nil end

    local r, g, b = value:match("^#(%x%x)(%x%x)(%x%x)$")

    if r then return { tonumber(r, 16), tonumber(g, 16), tonumber(b, 16) } end

    r, g, b = value:match("^#(%x)(%x)(%x)$")

    if r then return { tonumber(r .. r, 16), tonumber(g .. g, 16), tonumber(b .. b, 16) } end

    r, g, b = value:match("^rgba?%(%s*(%d+)%s*,%s*(%d+)%s*,%s*(%d+)")

    if r then return { math.min(255, tonumber(r)), math.min(255, tonumber(g)), math.min(255, tonumber(b)) } end

    return nil
end

MS.lightRgb = rgbOf

function MS.houseLight(place)
    local row = casino.staff and casino.staff.casinoOf and casino.staff.casinoOf(place)

    if type(row) ~= "table" then return nil end

    local value = row.lights

    if value == nil then
        local shipped = casino.builder and casino.builder.SHIPPED_BY_ID and casino.builder.SHIPPED_BY_ID[tostring(row.id)]

        value = shipped and shipped.lights
    end

    return rgbOf(value)
end

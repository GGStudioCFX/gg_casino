casino = casino or {}

local B = casino.builder

local sent = nil

local function round(value)
    return math.floor(value * 100 + 0.5) / 100
end

function B.sendBlips()
    local rows = settings.read(B.PATH)
    local out = {}

    for _, row in ipairs(type(rows) == "table" and rows or {}) do
        local c = type(row) == "table" and B.clean(row) or nil
        local blip = c and c.bucket == 0 and not (B.isAway and B.isAway(c.id)) and B.blipOf(row) or nil

        if blip then
            out[#out + 1] = {
                id = c.id, x = round(c.x), y = round(c.y), z = round(c.z),
                sprite = blip.sprite, colour = blip.colour, scale = blip.scale, label = blip.label or c.name,
            }
        end
    end

    local key = json.encode(out)

    if key == sent then return end

    sent = key
    GlobalState.gg_casino_blips = out
end

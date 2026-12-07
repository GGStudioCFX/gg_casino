casino = casino or {}

casino.looks = casino.looks or {}

local LK = casino.looks

LK.PARTS = { "felt", "body", "chairs" }

LK.EXTRA = { "reds", "blacks", "zeros", "wheel" }
LK.EVERY = { "felt", "body", "chairs", "reds", "blacks", "zeros", "wheel" }

local GG = { felt = "royal_purple", body = "onyx", chairs = "onyx" }
local MIDNIGHT = { felt = "black", body = "onyx", chairs = "royal_purple" }

local CLASSIC = { reds = "red", blacks = "black", zeros = "casino_green", wheel = "walnut" }

local ROULETTE_PARTS = { "felt", "body", "chairs", "reds", "blacks", "zeros", "wheel" }
local ROULETTE_PROPS = {
    { part = "reds",   model = "gg_cas_tl_rl_wheel_reds",   spins = true },
    { part = "blacks", model = "gg_cas_tl_rl_wheel_blacks", spins = true },
    { part = "zeros",  model = "gg_cas_tl_rl_wheel_zeros",  spins = true },
    { part = "wheel",  model = "gg_cas_tl_rl_wheel",        spins = true, lacquer = "gg_cas_tl_rl_wheel_lq" },
    { part = "wheel",  model = "gg_cas_tl_rl_bowl",         lacquer = "gg_cas_tl_rl_bowl_lq" },
    { part = "reds",   model = "gg_cas_tl_rl_felt_reds" },
    { part = "blacks", model = "gg_cas_tl_rl_felt_blacks" },
    { part = "zeros",  model = "gg_cas_tl_rl_felt_zeros" },
}

LK.SPIN = { bone = "Roulette_Wheel", offset = { 0.17209, -0.737312, -1.074019 }, rot = { 0.0, 0.0, -90.0 } }

LK.MODELS = {
    vw_prop_casino_blckjack_01  = { body = "gg_cas_tl_bj", felt = "gg_cas_tl_bj_felt", chairs = "gg_cas_tl_bj_chairs", tray = "gg_cas_tl_bj_tray", trayCash = "gg_cas_tl_bj_tray_cash", default = GG },
    vw_prop_casino_blckjack_01b = { body = "gg_cas_tl_bj", felt = "gg_cas_tl_bj_felt", chairs = "gg_cas_tl_bj_chairs", tray = "gg_cas_tl_bj_tray", trayCash = "gg_cas_tl_bj_tray_cash", default = MIDNIGHT },
    gg_cas_table_blackjack_plus = { body = "gg_cas_tl_bj", felt = "gg_cas_tl_bjp_felt", chairs = "gg_cas_tl_bj_chairs", tray = "gg_cas_tl_bj_tray", trayCash = "gg_cas_tl_bj_tray_cash", default = GG },
    gg_cas_table_baccarat       = { body = "gg_cas_tl_bj", felt = "gg_cas_tl_bac_felt", chairs = "gg_cas_tl_bj_chairs", tray = "gg_cas_tl_bj_tray", trayCash = "gg_cas_tl_bj_tray_cash", default = GG },
    vw_prop_casino_roulette_01  = { body = "gg_cas_tl_rl", felt = "gg_cas_tl_rl_felt", chairs = "gg_cas_tl_rl_chairs", parts = ROULETTE_PARTS, props = ROULETTE_PROPS, default = GG },
    vw_prop_casino_roulette_01b = { body = "gg_cas_tl_rl", felt = "gg_cas_tl_rl_felt", chairs = "gg_cas_tl_rl_chairs", parts = ROULETTE_PARTS, props = ROULETTE_PROPS, default = MIDNIGHT },
    gg_cas_table_poker8         = { body = "gg_cas_tl_pk", felt = "gg_cas_tl_pk_felt", chairs = "gg_cas_tl_pk_chairs", default = GG },
}

local POCKETS = {
    { id = "red",           hex = "#b3151e" },
    { id = "black",         hex = "#17171a" },
    { id = "casino_green",  hex = "#0f6a3c" },
    { id = "white",         hex = "#eceae4" },
    { id = "gold",          hex = "#c8a040" },
    { id = "pearl_grey",    hex = "#b2b4ba" },
    { id = "royal_blue",    hex = "#2450be" },
    { id = "midnight_navy", hex = "#18245c" },
    { id = "royal_purple",  hex = "#6828a0" },
    { id = "magenta",       hex = "#b0207c" },
    { id = "burgundy",      hex = "#6e1628" },
    { id = "copper",        hex = "#aa5830" },
    { id = "emerald",       hex = "#0c805c" },
    { id = "teal",          hex = "#087480" },
    { id = "turquoise",     hex = "#1eaab0" },
    { id = "charcoal",      hex = "#46484e" },
}

LK.COLOURS = {
    felt = {
        { id = "royal_purple",  hex = "#7632b2" },
        { id = "casino_green",  hex = "#246e4e" },
        { id = "emerald",       hex = "#108c68" },
        { id = "royal_blue",    hex = "#2d5fcd" },
        { id = "midnight_navy", hex = "#1e2d69" },
        { id = "crimson",       hex = "#be202d" },
        { id = "burgundy",      hex = "#781c30" },
        { id = "black",         hex = "#222226" },
        { id = "charcoal",      hex = "#4e5056" },
        { id = "ivory",         hex = "#ebe1c8" },
        { id = "champagne",     hex = "#d2af73" },
        { id = "teal",          hex = "#0a808c" },
        { id = "copper",        hex = "#b45f37" },
        { id = "magenta",       hex = "#b92887" },
        { id = "lavender",      hex = "#a587d7" },
        { id = "turquoise",     hex = "#23b9be" },
    },
    body = {
        { id = "onyx",          hex = "#302e32", base = "#28282c" },
        { id = "espresso",      hex = "#644232", base = "#503628" },
        { id = "walnut",        hex = "#3c2c24", base = "#be7846" },
        { id = "ivory",         hex = "#faf0d7", base = "#faf2e1" },
        { id = "pearl_grey",    hex = "#c8c8cd", base = "#afafb6" },
        { id = "charcoal",      hex = "#5f5f64", base = "#505056" },
        { id = "royal_purple",  hex = "#6e32a0", base = "#3c1c5a" },
        { id = "burgundy",      hex = "#962337", base = "#5f1626" },
        { id = "crimson",       hex = "#d72330", base = "#28282c" },
        { id = "navy",          hex = "#283a7d", base = "#1e2855" },
        { id = "emerald",       hex = "#14825a", base = "#144130" },
        { id = "champagne",     hex = "#ebc88c", base = "#d7b478" },
        { id = "cognac",        hex = "#d77837", base = "#8c5028" },
        { id = "mahogany",      hex = "#3c2824", base = "#af462d" },
        { id = "teal",          hex = "#0a8796", base = "#124148" },
        { id = "rose",          hex = "#e696a0", base = "#be737d" },
    },
    chairs = {
        { id = "onyx",          hex = "#28262a" },
        { id = "ivory",         hex = "#fff8e8" },
        { id = "cream",         hex = "#fae8c3" },
        { id = "pearl_grey",    hex = "#cdcdd2" },
        { id = "charcoal",      hex = "#505056" },
        { id = "royal_purple",  hex = "#7834af" },
        { id = "lavender",      hex = "#bea5e6" },
        { id = "burgundy",      hex = "#7d1c30" },
        { id = "crimson",       hex = "#c8202c" },
        { id = "navy",          hex = "#24326e" },
        { id = "royal_blue",    hex = "#2d5ac8" },
        { id = "emerald",       hex = "#0e7d58" },
        { id = "teal",          hex = "#087a87" },
        { id = "cognac",        hex = "#b96932" },
        { id = "espresso",      hex = "#503628" },
        { id = "champagne",     hex = "#f0cd8c" },
    },
    reds = POCKETS,
    blacks = POCKETS,
    zeros = POCKETS,
    wheel = {
        { id = "walnut",        hex = "#6b4529" },
        { id = "espresso",      hex = "#3f2313" },
        { id = "mahogany",      hex = "#6b2b16" },
        { id = "cognac",        hex = "#a85c2c", lacquer = true },
        { id = "onyx",          hex = "#161619", lacquer = true },
        { id = "charcoal",      hex = "#424248", lacquer = true },
        { id = "pearl_grey",    hex = "#b8b8be", lacquer = true },
        { id = "ivory",         hex = "#e8e0c8", lacquer = true },
        { id = "champagne",     hex = "#ceb078", lacquer = true },
        { id = "royal_purple",  hex = "#602892", lacquer = true },
        { id = "navy",          hex = "#1e2c64", lacquer = true },
        { id = "burgundy",      hex = "#6c162a", lacquer = true },
        { id = "crimson",       hex = "#b01824", lacquer = true },
        { id = "emerald",       hex = "#0e7452", lacquer = true },
        { id = "teal",          hex = "#087280", lacquer = true },
        { id = "rose",          hex = "#d08892", lacquer = true },
    },
}

local ROW, HEXROW = {}, {}

for _, part in ipairs(LK.EVERY) do
    ROW[part], HEXROW[part] = {}, {}

    for index, colour in ipairs(LK.COLOURS[part]) do
        ROW[part][colour.id] = index - 1
        HEXROW[part][colour.hex] = HEXROW[part][colour.hex] or index - 1
    end
end

function LK.hex(part, value)
    if type(value) ~= "string" then return nil end

    local digits = value:match("^#?(%x%x%x%x%x%x)$")

    if digits then return "#" .. digits:lower() end

    local row = ROW[part] and ROW[part][value]

    return row and LK.COLOURS[part][row + 1].hex or nil
end

function LK.rgb(hex)
    local r, g, b = tostring(hex):match("^#?(%x%x)(%x%x)(%x%x)$")

    if not r then return 0, 0, 0 end

    return tonumber(r, 16), tonumber(g, 16), tonumber(b, 16)
end

function LK.toHex(r, g, b)
    local function byte(v) return math.max(0, math.min(255, math.floor((tonumber(v) or 0) + 0.5))) end

    return ("#%02x%02x%02x"):format(byte(r), byte(g), byte(b))
end

function LK.preset(part, value)
    local hex = LK.hex(part, value)
    local row = hex and HEXROW[part] and HEXROW[part][hex]

    if not row then return nil end

    return LK.COLOURS[part][row + 1], row
end

function LK.nearest(part, value)
    local list = LK.COLOURS[part]

    if not list then return 0 end

    local r, g, b = LK.rgb(LK.hex(part, value))
    local best, bestRow = math.huge, 0

    for index, colour in ipairs(list) do
        local cr, cg, cb = LK.rgb(colour.hex)
        local d = 2 * (r - cr) ^ 2 + 4 * (g - cg) ^ 2 + 3 * (b - cb) ^ 2

        if d < best then best, bestRow = d, index - 1 end
    end

    return bestRow
end

function LK.lightness(hex)
    local r, g, b = LK.rgb(hex)

    return (0.299 * r + 0.587 * g + 0.114 * b) / 255
end

function LK.baseOf(value)
    local hex = LK.hex("body", value)

    if not hex then return LK.COLOURS.body[1].base end

    local preset = LK.preset("body", hex)

    if preset then return preset.base end

    local near = LK.COLOURS.body[LK.nearest("body", hex) + 1]
    local rail, base = LK.lightness(near.hex), LK.lightness(near.base)
    local k = rail > 0 and math.min(4, base / rail) or 1
    local r, g, b = LK.rgb(hex)

    return LK.toHex(r * k, g * k, b * k)
end

function LK.lacquer(value)
    local hex = LK.hex("wheel", value)

    if not hex then return false end

    local preset = LK.preset("wheel", hex)

    return not preset or preset.lacquer == true
end

function LK.of(model)
    return type(model) == "string" and LK.MODELS[model] or nil
end

function LK.partsOf(model)
    local def = LK.of(model)

    return def and def.parts or LK.PARTS
end

function LK.propModel(prop, colors)
    if prop.lacquer and type(colors) == "table" and LK.lacquer(colors[prop.part]) then return prop.lacquer end

    return prop.model
end

function LK.kindHas(kind)
    local def = casino.places and casino.places.KINDS and casino.places.KINDS[kind]

    if not def then return false end
    if LK.of(def.model) then return true end

    for _, model in ipairs(def.models or {}) do
        if LK.of(model) then return true end
    end

    return false
end

function LK.clean(colors)
    if type(colors) ~= "table" then return nil end

    local out, any = {}, false

    for _, part in ipairs(LK.EVERY) do
        local hex = LK.hex(part, colors[part])

        if hex then out[part], any = hex, true end
    end

    return any and out or nil
end

function LK.colours(model, colors)
    local def = LK.of(model)
    local base = def and def.default or GG
    local own = LK.clean(colors) or {}
    local out = {}

    for _, part in ipairs(def and def.parts or LK.PARTS) do out[part] = own[part] or LK.hex(part, base[part] or CLASSIC[part]) end

    return out
end

function LK.merge(colors, change)
    local out = {}

    for _, part in ipairs(LK.EVERY) do
        out[part] = type(change) == "table" and change[part] or type(colors) == "table" and colors[part] or nil
    end

    return LK.clean(out)
end

function LK.row(part, value)
    if not ROW[part] then return 0 end

    if ROW[part][value] then return ROW[part][value] end

    local hex = LK.hex(part, value)

    if not hex then return 0 end

    return HEXROW[part][hex] or LK.nearest(part, hex)
end

function LK.name(part, value)
    local preset = LK.preset(part, value)

    return preset and preset.id or LK.hex(part, value)
end

function LK.key(colors)
    if type(colors) ~= "table" then return "" end

    local key = ("%s/%s/%s"):format(tostring(colors.felt), tostring(colors.body), tostring(colors.chairs))

    for _, part in ipairs(LK.EXTRA) do
        if colors[part] ~= nil then key = ("%s/%s=%s"):format(key, part, tostring(colors[part])) end
    end

    return key
end

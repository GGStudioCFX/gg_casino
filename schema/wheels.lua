casino = casino or {}
cfg = cfg or {}

local LK = casino.lucky

settings.group("wheels", {
    label = "Prize Wheels",
    icon  = "fa-dharmachakra",
    help  = "Every prize wheel, in a casino or anywhere on the map. Its prizes and their chances, how a spin is paid, and a lucky wheel's face. Add Wheel puts a new one down.",
})

local PAID_FROM = {
    { value = 'chips', label = 'Chips' },
    { value = 'cash', label = 'Cash' },
    { value = 'bank', label = 'Bank' },
    { value = 'item', label = 'Ticket' },
}

local MONEY_TO = {
    { value = 'shared', label = 'Same as Shared Settings' },
    { value = 'cash', label = 'Cash' },
    { value = 'bank', label = 'Bank' },
}

local KINDS = {
    { value = 'cash', label = 'Cash' },
    { value = 'chips', label = 'Chips' },
    { value = 'item', label = 'Item' },
    { value = 'vehicle', label = 'Vehicle' },
    { value = 'mystery', label = 'Mystery' },
    { value = 'respin', label = 'Spin Again' },
    { value = 'service', label = 'Service' },
    { value = 'export', label = 'Export' },
    { value = 'event', label = 'Event' },
    { value = 'nothing', label = 'Nothing' },
}

local WHEEL_TYPES = {
    { value = 'lucky', label = 'Lucky Wheel' },
}

local function noFill()
    local fill = {}

    for key, value in pairs(LK.NO_FILL) do fill[key] = value end

    return fill
end

LK.noFill = noFill

local function filled(value)
    local fill = noFill()

    for key, field in pairs(value or {}) do fill[key] = field end

    return fill
end

local function slot(kind, amount, weight, more)
    more = more or {}

    return {
        kind = kind,
        amount = amount,
        weight = weight,
        item = more.item,
        model = more.model,
        value = more.value or 0,
        sound = more.sound or 'auto',
        text = more.text or '',
        show_text = more.show_text ~= false,
        icon = more.icon or 'auto',
        icon_size = more.icon_size or 100,
        outline = more.outline or 'wheel',
        outline_color = more.outline_color or '',
        color = more.color or '',
        fill = filled(more.fill),
        ink = more.ink or '',
        stock = more.stock,
        day_most = more.day_most or 0,
        service = more.service,
        about = more.about,
        redeem = more.redeem,
        image = more.image,
        worth = more.worth,
    }
end

local SLOTS = {}

for index, entry in ipairs(LK.BALANCED) do
    local amount, weight = entry[1], entry[2]

    SLOTS[index] = slot('cash', amount, weight, { sound = index == 1 and 'Win_Huge' or amount == 2500 and 'Win_Big' or nil })
end

LK.DEFAULT_SLOTS = SLOTS
LK.NEW_SLOT = slot('cash', 1000, 10)

local function labelled(list, names)
    local out = {}

    for index, value in ipairs(list) do out[index] = { value = value, label = names and names[value] or value } end

    return out
end

local function color(key, label, more)
    local column = { key = key, label = label, type = 'color', allow_empty = true, empty_label = "Design's own" }

    for field, value in pairs(more or {}) do column[field] = value end

    return column
end

local function legacyColor(key)
    return { key = key, label = key, type = 'string', max_length = 7, pattern = '^#?%x*$', pattern_help = 'is not a color', hidden = true }
end

local FILL_TYPES = labelled(LK.FILL_TYPES, { none = 'None', color = 'Color', material = 'Material', gradient = 'Gradient', picture = 'Picture' })
local GRADIENTS = labelled(LK.GRADIENTS, { radial = 'Hub to Rim', across = 'Across Each Slot', linear = 'Across the Wheel' })
local PICTURE_FITS = labelled(LK.PICTURE_FITS, { wheel = 'Whole Wheel', slot = 'Each Slot', tile = 'Tiled' })

local MATERIALS = {}

for index, map in ipairs(LK.MATERIALS) do
    MATERIALS[index] = {
        value = map,
        label = map:sub(1, 1):upper() .. map:sub(2),
        image = map ~= 'lacquer' and ('web/wheel/face/tex/%s.jpg'):format(map) or nil,
        swatch = LK.MATERIAL_TINTS[map] ~= '' and LK.MATERIAL_TINTS[map] or '#2b2f36',
    }
end

local PAINTED = { 'color', 'material', 'gradient', 'picture' }

local FILL_FIELDS = {
    { key = 'type', label = 'Type', type = 'enum', view = 'buttons', options = FILL_TYPES, span = 2 },
    { key = 'map', label = 'Material', type = 'enum', view = 'gallery', options = MATERIALS, span = 2, when = { type = 'material' } },
    color('color', 'Color', { when = { type = { 'color', 'material', 'gradient' } } }),
    color('color2', 'Second Color', { when = { type = 'gradient' } }),
    { key = 'style', label = 'Runs', type = 'enum', view = 'buttons', options = GRADIENTS, span = 2, when = { type = 'gradient' } },
    { key = 'angle', label = 'Angle', type = 'integer', min = 0, max = 359, suffix = '°', when = { type = 'gradient', style = 'linear' } },
    { key = 'picture', label = 'Picture or GIF', type = 'string', max_length = 512, span = 4, placeholder = 'Or your own: https://...', examples = LK.PICTURES, when = { type = 'picture' }, help = 'Pick one of the moving backgrounds, or paste the https:// link of your own picture or GIF (up to 4096 px a side, 8 links a wheel). One that does not load shows the Color.' },
    { key = 'fit', label = 'Fit', type = 'enum', view = 'buttons', options = PICTURE_FITS, span = 2, when = { type = 'picture' } },
    { key = 'opacity', label = 'Strength', type = 'integer', min = 10, max = 100, suffix = '%', when = { type = PAINTED } },
    { key = 'dim', label = 'Dim', type = 'integer', min = 0, max = LK.DIM_MAX, suffix = '%', edit_mode = 'slider', when = { type = PAINTED }, help = 'Darker, so the words over it read.' },
}

local FILL_MODES = {
    { value = 'design', label = "Design's Own" },
    { value = 'all', label = 'Same on Every Slot' },
    { value = 'alternate', label = 'Every Other Slot' },
}

local FILL_MODE = {}

for _, mode in ipairs(FILL_MODES) do FILL_MODE[mode.value] = true end

local function namedMode(source)
    if FILL_MODE[source.fill_mode] then return source.fill_mode end
    if source.fill_a or source.fill_b then return 'alternate' end
    if source.fill_all then return 'all' end

    return 'design'
end

local DESIGN_SETS = { fill_mode = 'design', band = 'design', hub_rim = 'design', ink = '', hub_ink = '', hub_fill = noFill(), frame = 'match', lights = 'match' }

local function fillColumn(key, label, more)
    local column = { key = key, label = label, type = 'object', fields = FILL_FIELDS, default = LK.NO_FILL, span = 2 }

    for field, value in pairs(more or {}) do column[field] = value end

    return column
end

local function iconColumn(key, label, more)
    local column = { key = key, label = label, type = 'icon', packs = LK.PACK, pack_root = 'web/wheel/face/', span = 2 }

    for field, value in pairs(more or {}) do column[field] = value end

    return column
end

local function sizeColumn(key, label, range, more)
    local column = { key = key, label = label, type = 'integer', min = range[1], max = range[2], step = 5, suffix = '%', edit_mode = 'slider', span = 2 }

    for field, value in pairs(more or {}) do column[field] = value end

    return column
end

local OUTLINE_NAMES = { wheel = "The Wheel's", none = 'None', thin = 'Thin', medium = 'Medium', thick = 'Thick' }
local OUTLINES = labelled(LK.OUTLINES, OUTLINE_NAMES)
local SLOT_OUTLINES = labelled({ 'wheel', table.unpack(LK.OUTLINES) }, OUTLINE_NAMES)
local OUTLINED = { 'thin', 'medium', 'thick' }

local CASH_INSTEAD = { 'item', 'vehicle' }
local SCRIPTED = { 'export', 'event' }
local WORTH_SET = { 'export', 'event', 'service' }
local LIMITED = { 'cash', 'chips', 'item', 'vehicle', 'mystery', 'export', 'event', 'service' }

local SLOT_SECTIONS = {
    { id = 'prize', label = 'Prize' },
    { id = 'face', label = 'On the Wheel' },
}

local SLOT_COLUMNS = {
    { key = 'kind', label = 'Prize', type = 'enum', view = 'buttons', options = KINDS, section = 'prize', span = 4 },
    { key = 'item', label = 'Item', type = 'item', section = 'prize', when = { kind = 'item' } },
    { key = 'amount', label = 'Amount', type = 'integer', min = 0, max = 1000000000, section = 'prize', when = { kind = { 'cash', 'chips', 'item' } }, help = 'Cash: how much. Chips: how many. Item: how many.' },
    { key = 'account', label = 'Paid To', type = 'enum', view = 'buttons', options = MONEY_TO, allow_unlisted = true, section = 'prize', span = 2, when = { kind = 'cash' } },
    { key = 'model', label = 'Vehicle', type = 'vehicle', section = 'prize', when = { kind = 'vehicle' } },
    { key = 'value', label = 'Cash Instead', type = 'currency', min = 0, max = 1000000000, section = 'prize', when = { kind = CASH_INSTEAD }, help = 'Paid when the prize cannot be given: a full pocket, no garage. Per item for items. It also counts as the prize\'s worth in the wheel\'s payback.' },
    { key = 'resource', label = 'Resource', type = 'string', max_length = 64, section = 'prize', when = { kind = 'export' } },
    { key = 'export', label = 'Export', type = 'string', max_length = 64, section = 'prize', when = { kind = 'export' }, help = "Called with the player's server id first." },
    { key = 'event', label = 'Event', type = 'string', max_length = 96, section = 'prize', when = { kind = 'event' }, help = "A server event, triggered with the player's server id first." },
    { key = 'args', label = 'Arguments', type = 'string', max_length = 256, section = 'prize', when = { kind = SCRIPTED }, help = 'After the player: a JSON list is spread, anything else goes as one.' },
    { key = 'service', label = 'Service', type = 'string', max_length = 40, section = 'prize', span = 2, placeholder = 'Free Drink at the Bar', when = { kind = 'service' }, help = 'What the winner gets. They are given a Gift Receipt to show staff, who redeem it on the Casino Tablet (Gift Receipts).' },
    { key = 'about', label = 'Description', type = 'string', max_length = 200, section = 'prize', span = 4, when = { kind = 'service' }, help = 'A line about it on the receipt.' },
    { key = 'redeem', label = 'How to Redeem', type = 'string', max_length = 200, section = 'prize', span = 4, when = { kind = 'service' }, help = 'Where and how to use it, on the receipt.' },
    iconColumn('image', 'Picture', { section = 'prize', auto = false, when = { kind = 'service' }, help = "On the receipt, and on the slot while its Icon is the prize's own. A library icon, a pack picture or a link." }),
    { key = 'ref', label = 'Ref', type = 'string', max_length = 16, hidden = true, nullable = true },
    { key = 'worth', label = 'Worth', type = 'integer', min = 0, max = 1000000000, section = 'prize', when = { kind = WORTH_SET }, help = "What it counts as in chips when the wheel's payback is worked out." },
    { key = 'weight', label = 'Chance', type = 'integer', min = 0, max = 10000, section = 'prize', help = 'How often it lands against the other slots. 0 never lands.' },
    { key = 'stock', label = 'In Stock', type = 'integer', min = 0, max = 1000000, nullable = true, placeholder = 'No end', section = 'prize', when = { kind = LIMITED }, help = 'How many there are to win. Each win takes one; at 0 the slot is skipped (its chance goes to the others) until you add more. Empty: no end.' },
    { key = 'day_most', label = 'Most a Day', type = 'integer', min = 0, max = 100000, section = 'prize', when = { kind = LIMITED }, help = "Wins a day across the server; then it is skipped until midnight in the casino's Time Zone (General). 0: no most." },
    { key = 'sound', label = 'Sound', type = 'enum', options = LK.WIN_SOUNDS, section = 'prize' },
    iconColumn('icon', 'Icon', { section = 'face', auto_label = "The prize's own" }),
    sizeColumn('icon_size', 'Icon Size', LK.SIZES.slot, { section = 'face', help = "On top of the wheel's Icon Size (Look tab): up for a picture with empty space round it, down for one that fills its square." }),
    { key = 'outline', label = 'Outline', type = 'enum', view = 'buttons', options = SLOT_OUTLINES, section = 'face', span = 4 },
    color('outline_color', 'Outline Color', { section = 'face', empty_label = "The wheel's", when = { outline = { 'wheel', 'thin', 'medium', 'thick' } } }),
    { key = 'text', label = 'Text', type = 'string', max_length = 48, section = 'face', placeholder = 'The prize', help = 'Words on the slot. Empty prints the prize.' },
    { key = 'show_text', label = 'Show Text', type = 'boolean', section = 'face' },
    color('ink', 'Text Color', { section = 'face', empty_label = "The wheel's" }),
    fillColumn('fill', 'Background', { section = 'face', span = 4 }),
    legacyColor('color'),
    { key = 'box', label = 'Box', type = 'string', max_length = 20000, hidden = true, nullable = true },
}

local function chipValue()
    local cage = cfg and cfg.settings and cfg.settings.cage

    return math.max(1, tonumber(cage and cage.chip_value) or 1)
end

LK.chipValue = chipValue

function LK.inChips(dollars, least)
    return math.max(least or 1, math.floor((tonumber(dollars) or 0) / chipValue() + 0.5))
end

LK.CHIP_PRICE_SLACK = 0.05

function LK.chipPrice(dollars)
    dollars = tonumber(dollars) or 0

    if dollars <= 0 then return nil end

    local chips = LK.inChips(dollars, 1)

    if math.abs(chips * chipValue() - dollars) <= dollars * LK.CHIP_PRICE_SLACK + 1e-9 then return chips end

    return nil
end

function LK.pricedIn(row, dollars)
    local chips = LK.chipPrice(dollars)

    if chips then
        row.price = chips
    else
        row.account, row.price = 'cash', math.max(1, math.floor((tonumber(dollars) or 0) + 0.5))
    end

    return row
end

local function keptDollars(prize)
    if type(prize) ~= 'table' then return 0 end

    local kind = prize.kind
    local worth = math.max(0, tonumber(prize.worth) or 0) * chipValue()
    local value = math.max(0, tonumber(prize.value) or 0)

    if kind == 'money' then return math.max(0, tonumber(prize.amount) or 0) end
    if kind == 'chips' then return math.max(0, tonumber(prize.amount) or 0) * chipValue() end
    if kind == 'item' then return value > 0 and value * math.max(1, math.floor(tonumber(prize.count) or 1)) or worth end
    if kind == 'vehicle' then return value > 0 and value or worth end
    if kind == 'export' or kind == 'event' or kind == 'service' then return worth end

    if kind == 'mystery' and type(prize.box) == 'table' then
        local total, sum = 0, 0

        for _, entry in ipairs(prize.box) do
            local weight = math.max(0, math.floor(tonumber(type(entry) == 'table' and entry.weight) or 0))

            total = total + weight
            sum = sum + weight * keptDollars(type(entry) == 'table' and entry.prize or nil)
        end

        return total > 0 and sum / total or 0
    end

    return 0
end

function LK.slotsReturn(slots, boost)
    local segments = {}
    local cv = chipValue()

    for index, entry in ipairs(type(slots) == 'table' and slots or {}) do
        entry = type(entry) == 'table' and entry or {}

        local kind = entry.kind
        local amount = math.max(0, math.floor(tonumber(entry.amount) or 0))
        local value = math.max(0, math.floor(tonumber(entry.value) or 0))
        local prize = { kind = 'nothing', worth = 0 }

        if kind == 'cash' then
            prize = { kind = 'money', amount = amount, worth = amount }
        elseif kind == 'chips' then
            prize = { kind = 'chips', amount = amount, worth = amount * cv }
        elseif kind == 'item' then
            prize = { kind = 'item', worth = math.max(1, amount) * value }
        elseif kind == 'vehicle' then
            prize = { kind = 'vehicle', worth = value }
        elseif kind == 'export' or kind == 'event' or kind == 'service' then
            prize = { kind = kind, worth = math.max(0, tonumber(entry.worth) or 0) * cv }
        elseif kind == 'mystery' then
            local box = entry.box

            if type(box) == 'string' then
                local ok, decoded = pcall(json.decode, box)

                box = ok and decoded or nil
            end

            box = type(box) == 'table' and next(box) ~= nil and box or nil
            prize = { kind = 'mystery', box = box, worth = box and keptDollars({ kind = 'mystery', box = box }) or nil }
        elseif kind == 'respin' then
            prize = { kind = 'respin' }
        end

        segments[index] = { weight = entry.weight, prize = prize }
    end

    for index, segment in ipairs(segments) do
        if segment.prize.kind == 'mystery' and not segment.prize.box then
            local total, sum = 0, 0

            for _, other in ipairs(casino.wheel.mysteryPool(segments, index)) do
                total = total + math.max(0, math.floor(tonumber(other.weight) or 0))
                sum = sum + math.max(0, math.floor(tonumber(other.weight) or 0)) * (other.prize.worth or 0)
            end

            segment.prize.worth = total > 0 and sum / total or 0
        end
    end

    return casino.odds.wheel(segments, 1, boost == true).expected
end

local PRICE_STEPS = { 10000, 5000, 2500, 1000, 500, 250, 100, 50, 25, 10, 5, 1 }

function LK.fairPrice(slots, boost)
    local back = LK.slotsReturn(slots, boost)

    if not back or back <= 0 then return nil end

    for _, step in ipairs(PRICE_STEPS) do
        local price = math.floor(back / 0.95 / step + 0.5) * step

        if price > 0 and back / price >= 0.94 and back / price <= 0.96 then return price end
    end

    return math.max(1, math.floor(back / 0.95 + 0.5))
end

local WHEEL = {
    id = '1',
    label = 'Lucky Wheel',
    enabled = true,
    type = 'lucky',
    boost = false,
    every = 0,
    blip = false,
    blip_sprite = 679,
    blip_color = 27,
    daily = true,
    paid = false,
    price = LK.fairPrice(SLOTS),
    account = 'cash',
    slots = SLOTS,
    slot_width = 'even',
    hub_logo = LK.HUB_LOGO,
    logo_size = 100,
    hub_text = LK.HUB_TEXT,
    design = 'classic',
    picture = '',
    color_a = '',
    color_b = '',
    ink = '',
    upper = LK.LOOK.upper,
    fill_mode = 'design',
    fill_all = noFill(),
    fill_a = noFill(),
    fill_b = noFill(),
    back = noFill(),
    back_panels = LK.BACK_PANELS[3],
    brightness = LK.BRIGHTNESS[3],
    band = 'design',
    band_color = '',
    frame = 'match',
    frame_paint = 'red',
    frame_color = '',
    frame_color2 = '',
    frame_runs = 'round',
    frame_angle = 90,
    frame_pattern = 'none',
    lights = 'match',
    lights_color = '',
    lights_color2 = '',
    lights_runs = 'round',
    lights_angle = 90,
    hub_fill = noFill(),
    hub_rim = 'design',
    rim_color = '',
    hub_ink = '',
    font = 'poppins',
    font_url = '',
    amount_font = 'same',
    icon_size = 100,
    outline = 'none',
    outline_color = '#000000',
    outline_words = false,
    motion = 'none',
    motion_speed = LK.MOTION_SPEED[3],
    motion_opacity = LK.MOTION_OPACITY[3],
    motion_color = '',
    chase = true,
    chase_speed = LK.CHASE_SPEED[3],
    chase_color = '',
    logo = { fit = 'fit', zoom = LK.LOGO_ZOOM[3], x = 0, y = 0, crop = '' },
    more = false,
    limit = 0,
    pay_count = 1,
    garage = '',
}

LK.NEW_WHEEL = WHEEL

local ADDED = {}

for key, value in pairs(WHEEL) do ADDED[key] = value end

ADDED.motion, ADDED.motion_speed, ADDED.motion_opacity = 'sunburst', 18, 16

LK.ADDED_WHEEL = ADDED

local SHOWCASE_FILLS = { 'fill_all', 'fill_a', 'fill_b', 'back', 'hub_fill' }

local function showcaseRow(show)
    local row = {}

    for key, value in pairs(WHEEL) do row[key] = value end
    for key, value in pairs(show) do row[key] = value end
    for _, key in ipairs(SHOWCASE_FILLS) do row[key] = filled(show[key]) end

    row.fill_mode = namedMode(show)
    row.coords = show.coords and { x = show.coords.x, y = show.coords.y, z = show.coords.z, heading = show.coords.heading } or nil
    row.slots = {}

    for index, prize in ipairs(show.slots) do row.slots[index] = slot(prize.kind, prize.amount, prize.weight, prize) end

    return row
end

LK.SHOWCASE_ROWS = {}

for index, show in ipairs(LK.SHOWCASE) do LK.SHOWCASE_ROWS[index] = showcaseRow(show) end

local FONT_VALUES = {}

for index, font in ipairs(LK.FONTS) do
    FONT_VALUES[index] = {
        value = font.value,
        label = font.label,
        font = font.family ~= '' and { family = font.family, weight = font.weight, file = font.file } or nil,
    }
end

local AMOUNT_FONTS = { { value = 'same', label = 'Same as the Text' } }

for _, font in ipairs(FONT_VALUES) do AMOUNT_FONTS[#AMOUNT_FONTS + 1] = font end

local DESIGNS = {}

for index, design in ipairs(LK.DESIGNS) do
    DESIGNS[index] = {
        value = design.value,
        label = design.label,
        image = design.value ~= 'picture' and ('web/wheel/designs/%s.jpg'):format(design.value) or 'web/wheel/face/show/thumbs/clouds.webp',
        swatch = design.a,
    }
end

local METALS = { design = "Design's", chrome = 'Chrome', gold = 'Gold', brass = 'Brass', walnut = 'Walnut', shade = 'Slot Colors', neon = 'Neon', color = 'One Color', back = 'Background' }
local SLOT_WIDTHS = labelled(LK.SLOT_WIDTHS, { even = 'Even', chance = 'By Chance' })

local MOTION_NAMES = { none = 'None', sunburst = 'Sunburst', rings = 'Rings', swirl = 'Swirl', sparkle = 'Sparkle Sweep', rays = 'Light Rays' }
local MOTIONS = {}
local MOVING = {}

for index, id in ipairs(LK.MOTIONS) do
    MOTIONS[index] = {
        value = id,
        label = MOTION_NAMES[id],
        image = id ~= 'none' and ('web/wheel/motion/%s.webp'):format(id) or nil,
        icon = id == 'none' and 'fa-ban' or nil,
    }

    if id ~= 'none' then MOVING[#MOVING + 1] = id end
end

local LOGO_FITS = labelled(LK.LOGO_FITS, { fit = 'Fit', fill = 'Fill' })

local MATCH = { value = 'match', label = 'Match Ring', icon = 'fa-link', help = 'Follows the Ring round the face.' }
local FINISH_NAMES = { steel = 'Steel', silver = 'Mirror Silver', gold = '24K Gold', brass = 'Brass', blackchrome = 'Black Chrome', holo = 'Holographic', galaxy = 'Galaxy', marble = 'Marble', walnut = 'Walnut' }
local PATTERN_NAMES = { none = 'None', carbon = 'Carbon Fibre', titanium = 'Titanium', flake = 'Diamond Flake', python = 'Python Skin' }

local FRAMES = { MATCH }

for _, finish in ipairs(LK.FRAME_FINISHES) do
    FRAMES[#FRAMES + 1] = { value = finish, label = FINISH_NAMES[finish], image = ('web/wheel/frame/%s.webp'):format(finish) }
end

FRAMES[#FRAMES + 1] = { value = 'paint', label = 'Paint', image = 'web/wheel/frame/paint.webp', help = 'A color or a fade under a clear coat.' }

local function withFades(list)
    for _, fade in ipairs(LK.FADES) do
        list[#list + 1] = { value = fade.value, label = fade.label, image = ('web/wheel/frame/fade_%s.webp'):format(fade.value) }
    end

    list[#list + 1] = { value = 'rainbow', label = 'Rainbow', image = 'web/wheel/frame/rainbow.webp' }
    list[#list + 1] = { value = 'color', label = 'Your Color', icon = 'fa-eye-dropper' }
    list[#list + 1] = { value = 'fade', label = 'Your Fade', icon = 'fa-droplet' }

    return list
end

local FRAME_PAINTS = {}

for _, paint in ipairs(LK.PAINTS) do FRAME_PAINTS[#FRAME_PAINTS + 1] = { value = paint.value, label = paint.label, swatch = paint.color } end

withFades(FRAME_PAINTS)

local LIGHTS = { MATCH }

for _, glow in ipairs(LK.GLOWS) do LIGHTS[#LIGHTS + 1] = { value = glow.value, label = glow.label, swatch = glow.color } end

withFades(LIGHTS)
LIGHTS[#LIGHTS + 1] = { value = 'off', label = 'Off', icon = 'fa-power-off' }

local PATTERNS = {}

for index, pattern in ipairs(LK.FRAME_PATTERNS) do
    PATTERNS[index] = {
        value = pattern,
        label = PATTERN_NAMES[pattern],
        image = pattern ~= 'none' and ('web/wheel/frame/%s.webp'):format(pattern) or nil,
        icon = pattern == 'none' and 'fa-ban' or nil,
    }
end

local FADE_RUNS = labelled(LK.FADE_RUNS, { round = 'Round the Ring', across = 'Across' })

local OWN_PICKS = { 'color', 'fade' }
local FADING = { 'fade' }

for _, fade in ipairs(LK.FADES) do FADING[#FADING + 1] = fade.value end

local TABS = {
    { id = 'wheel', label = 'Wheel', icon = 'fa-location-dot' },
    { id = 'prizes', label = 'Prizes', icon = 'fa-gift' },
    { id = 'look', label = 'Look', icon = 'fa-palette' },
    { id = 'hub', label = 'Hub and Ring', icon = 'fa-circle-dot' },
}

local SECTIONS = {
    { id = 'wheel', tab = 'wheel', label = 'Wheel' },
    { id = 'blip', tab = 'wheel', label = 'Map Blip' },
    { id = 'spins', tab = 'wheel', label = 'Spins' },
    { id = 'slots', tab = 'prizes', label = 'Slots', help = 'Slot 1 sits at the top; the rest go round clockwise. Open one to set its prize and how it looks.' },
    { id = 'design', tab = 'look', label = 'Design' },
    { id = 'backgrounds', tab = 'look', label = 'Slot Backgrounds', help = "Keep the design's own, give every slot the same background, or two that take turns round the wheel. A slot can still have its own (Prizes, open the slot)." },
    { id = 'back', tab = 'look', label = 'Wheel Background', help = 'A color, material or picture behind the slots and out to the edge. Slots Over It sets how much of the slots covers it; Ring: Background shows it in the ring too.' },
    { id = 'text', tab = 'look', label = 'Text' },
    { id = 'icons', tab = 'look', label = 'Icons', help = 'Every slot icon. A slot can have its own size and outline on top (Prizes, open the slot).' },
    { id = 'motion', tab = 'look', label = 'Moving Layer', help = 'A soft pattern over the slots that turns about the axle: slow while the wheel stands, faster while it spins. The words and icons stay on top.' },
    { id = 'chase', tab = 'look', label = 'Chase Light', help = 'One slot at a time lights up softly, clockwise from slot 1, with a short trail fading behind it. It goes dark while the wheel spins and starts again from slot 1 once the prize has shown.' },
    { id = 'hub', tab = 'hub', label = 'Hub' },
    { id = 'ring', tab = 'hub', label = 'Ring' },
    { id = 'frame', tab = 'hub', label = 'Frame', help = "The wheel's outer rim and the stand round it. Match Ring takes the Ring's metal; or pick a finish, a paint or a fade of your own, and a pattern over it." },
    { id = 'lights', tab = 'hub', label = 'Lights', help = 'The light ring on the stand. Match Ring lights it white, warm under gold, brass and walnut, and in the design\'s colors under neon.' },
}

local OWN_KEYS = {
    id = true, label = true, enabled = true, coords = true, blip = true, blip_sprite = true, blip_color = true, daily = true, paid = true,
    price = true, account = true, type = true, boost = true, every = true, wheel = true,
    more = true, limit = true, pay_item = true, pay_count = true, garage = true,
}

local HUB_KEYS = { 'hub_logo', 'logo_size', 'hub_text', 'logo' }
local SLOT_LOOK = { 'icon', 'icon_size', 'outline', 'outline_color', 'text', 'show_text', 'fill', 'ink', 'color' }

local function joined(...)
    local out = {}

    for _, list in ipairs({ ... }) do
        for _, key in ipairs(list) do out[#out + 1] = key end
    end

    return out
end

local TEMPLATE_MODES = {
    { id = 'look', label = 'Look', keys = LK.LOOK_KEYS },
    { id = 'icons', label = 'Look and Icons', keys = joined(LK.LOOK_KEYS, HUB_KEYS), lists = { slots = SLOT_LOOK }, needs = 'slots' },
    { id = 'all', label = 'Everything', keys = joined(LK.LOOK_KEYS, HUB_KEYS, { 'slots', 'price' }), needs = 'slots' },
}

local WHEEL_COLUMNS = {
    { key = 'id', label = 'ID', type = 'string', hidden = true },
    { key = 'wheel', label = 'Wheel ID', type = 'integer', hidden = true, nullable = true },
    { key = 'label', label = 'Name', type = 'string', max_length = 96, section = 'wheel', span = 3 },
    { key = 'enabled', label = 'On', type = 'boolean', section = 'wheel', help = 'Off: the wheel stands, and nobody can spin it.' },
    { key = 'type', label = 'Wheel', type = 'enum', options = WHEEL_TYPES, allow_unlisted = true, hidden = true },
    { key = 'coords', label = 'Position', type = 'coords', nullable = true, section = 'wheel', preview_object = LK.PREVIEW },
    { key = 'blip', label = 'Show On Map', type = 'boolean', section = 'blip', span = 2, help = 'Under the wheel\'s name.' },
    { key = 'blip_sprite', label = 'Icon', type = 'blipsprite', section = 'blip', when = { blip = true } },
    { key = 'blip_color', label = 'Color', type = 'blipcolor', section = 'blip', when = { blip = true } },
    { key = 'daily', label = 'Free Spin a Day', type = 'boolean', section = 'spins', span = 2, help = "One a day for each character, at any wheel that gives it. The day turns over at midnight in the casino's Time Zone (General)." },
    { key = 'paid', label = 'Paid Spins', type = 'boolean', section = 'spins', span = 2, help = 'More spins for a price once the free one is used.' },
    { key = 'price', label = 'Price', type = 'integer', min = 0, max = 1000000000, section = 'spins', span = 2, when = { paid = true, account = { 'chips', 'cash', 'bank' } }, help = 'In chips, or in money when it is paid from Cash or Bank. 0 makes every spin free.' },
    { key = 'account', label = 'Paid With', type = 'enum', view = 'buttons', options = PAID_FROM, allow_unlisted = true, section = 'spins', span = 2, when = { paid = true } },
    { key = 'pay_item', label = 'Ticket', type = 'item', nullable = true, section = 'spins', span = 2, when = { paid = true, account = 'item' }, help = 'The item a spin takes, a casino ticket or a token of your own.' },
    { key = 'pay_count', label = 'Tickets a Spin', type = 'integer', min = 1, max = 1000, section = 'spins', span = 2, when = { paid = true, account = 'item' } },
    { key = 'every', label = 'Wait Between Spins', type = 'integer', min = 0, max = 604800, suffix = 's', section = 'spins', span = 2, help = "Seconds a player waits before spinning this wheel again. 0: no wait. The free spin a day does not wait." },
    { key = 'more', label = 'More Rules', type = 'boolean', section = 'spins', span = 4, help = 'Boost, a most spins a day, and where a car prize goes. Opens by itself when one of them is in use.' },
    { key = 'boost', label = 'Boost', type = 'boolean', section = 'spins', span = 2, when = { more = true }, help = 'Before each spin one chips or cash prize is picked and multiplied (docs/MACHINES.md, Boost).' },
    { key = 'limit', label = 'Most Spins a Day', type = 'integer', min = 0, max = 1000, section = 'spins', span = 2, when = { more = true }, help = "For each character at this wheel, free or paid; the day turns over at midnight in the casino's Time Zone (General). 0: no most." },
    { key = 'garage', label = 'Cars Go To', type = 'string', max_length = 64, section = 'spins', span = 4, placeholder = 'Empty: Prize Wheels > Cars Go To', when = { more = true }, help = "The garage a car won here goes to, by the name your garage script knows it by (for example motelgarage). Empty: the one under Prize Wheels > Cars Go To." },
    { key = 'slot_width', label = 'Slot Width', type = 'enum', view = 'buttons', options = SLOT_WIDTHS, section = 'slots', span = 2, help = 'By Chance draws each slot as wide as its chance.' },
    {
        key = 'slots',
        label = 'Slots',
        type = 'list',
        section = 'slots',
        min_items = LK.MIN_SLOTS,
        max_items = LK.MAX_SLOTS,
        item = SLOT_COLUMNS,
        item_default = LK.NEW_SLOT,
        sections = SLOT_SECTIONS,
        weight_key = 'weight',
        add_label = 'Add Slot',
        duplicate = true,
    },
    { key = 'design', label = 'Design', type = 'enum', view = 'gallery', options = DESIGNS, section = 'design', span = 4, sets = DESIGN_SETS },
    { key = 'picture', label = 'Picture or GIF', type = 'string', max_length = 512, section = 'design', span = 4, placeholder = 'Or your own: https://...', examples = LK.PICTURES, when = { design = 'picture' }, help = 'Under the slots. Pick one of the moving backgrounds, or paste the address of your own picture or GIF (https:// or nui://).' },
    { key = 'fill_mode', label = 'Slots', type = 'enum', view = 'buttons', options = FILL_MODES, section = 'backgrounds', span = 4 },
    fillColumn('fill_all', 'Every Slot', { section = 'backgrounds', span = 4, when = { fill_mode = 'all' } }),
    fillColumn('fill_a', 'Slots 1, 3, 5...', { section = 'backgrounds', span = 4, when = { fill_mode = 'alternate' } }),
    fillColumn('fill_b', 'Slots 2, 4, 6...', { section = 'backgrounds', span = 4, when = { fill_mode = 'alternate' } }),
    { key = 'brightness', label = 'Brightness', type = 'integer', min = LK.BRIGHTNESS[1], max = LK.BRIGHTNESS[2], step = 5, suffix = '%', edit_mode = 'slider', section = 'backgrounds', span = 4, help = 'How brightly the face glows. It lights itself, and light slots are already toned down so they read; turn it down for a bright room.' },
    fillColumn('back', 'Background', { section = 'back', span = 4 }),
    { key = 'back_panels', label = 'Slots Over It', type = 'integer', min = LK.BACK_PANELS[1], max = LK.BACK_PANELS[2], step = 5, suffix = '%', edit_mode = 'slider', section = 'back', span = 4, help = "How much of the slots' own paint covers the background: 0 shows it whole, 100 hides it under the slots." },
    { key = 'font', label = 'Font', type = 'enum', options = FONT_VALUES, section = 'text', span = 2 },
    { key = 'font_url', label = 'Font Link', type = 'string', max_length = 512, section = 'text', span = 2, placeholder = 'https://... .woff2', when = { font = 'custom' } },
    color('ink', 'Text Color', { section = 'text', help = "Every slot's words and icon. A slot can have its own (Prizes, open the slot)." }),
    { key = 'upper', label = 'Capitals', type = 'boolean', section = 'text' },
    { key = 'amount_font', label = 'Money Font', type = 'enum', options = AMOUNT_FONTS, section = 'text', span = 2, help = 'Cash amounts ($25,000) in a font of their own. The currency and number format come from Shared Settings.' },
    sizeColumn('icon_size', 'Icon Size', LK.SIZES.icon, { section = 'icons', span = 4, help = 'At 100 each icon fits its slot. Go up for pictures with empty space round them, down when they crowd the slot.' }),
    { key = 'outline', label = 'Outline', type = 'enum', view = 'buttons', options = OUTLINES, section = 'icons', span = 4 },
    color('outline_color', 'Outline Color', { section = 'icons', allow_empty = false, when = { outline = OUTLINED } }),
    { key = 'outline_words', label = 'Outline Words Too', type = 'boolean', section = 'icons', when = { outline = OUTLINED } },
    { key = 'motion', label = 'Pattern', type = 'enum', view = 'gallery', options = MOTIONS, section = 'motion', span = 4 },
    { key = 'motion_speed', label = 'Speed', type = 'integer', min = LK.MOTION_SPEED[1], max = LK.MOTION_SPEED[2], step = 1, edit_mode = 'slider', section = 'motion', span = 2, when = { motion = MOVING }, help = 'At rest. A spin speeds it up, and it eases back after.' },
    { key = 'motion_opacity', label = 'Strength', type = 'integer', min = LK.MOTION_OPACITY[1], max = LK.MOTION_OPACITY[2], step = 1, suffix = '%', edit_mode = 'slider', section = 'motion', span = 2, when = { motion = MOVING } },
    color('motion_color', 'Color', { section = 'motion', empty_label = 'White', when = { motion = MOVING }, help = 'A light color brightens the slots, a dark one shades them.' }),
    { key = 'chase', label = 'Chase Light', type = 'boolean', section = 'chase', span = 4 },
    { key = 'chase_speed', label = 'Speed', type = 'integer', min = LK.CHASE_SPEED[1], max = LK.CHASE_SPEED[2], step = 1, edit_mode = 'slider', section = 'chase', span = 2, when = { chase = true }, help = 'Slots it lights a second. 3 is a calm walk round the wheel.' },
    color('chase_color', 'Color', { section = 'chase', empty_label = 'The lights', when = { chase = true }, help = "Empty: the color of the stand's lights (white under the stock lights)." }),
    iconColumn('hub_logo', 'Logo', { section = 'hub', auto = false }),
    sizeColumn('logo_size', 'Logo Size', LK.SIZES.logo, { section = 'hub' }),
    {
        key = 'logo',
        label = 'Logo Fit',
        type = 'object',
        section = 'hub',
        span = 4,
        help = 'For a picture logo: Fit keeps all of it inside the hub, Fill covers the hub to its rim. Trim cuts away empty space round the picture (the preview says when it has some).',
        fields = {
            { key = 'fit', label = 'Fit', type = 'enum', view = 'buttons', options = LOGO_FITS },
            { key = 'zoom', label = 'Zoom', type = 'integer', min = LK.LOGO_ZOOM[1], max = LK.LOGO_ZOOM[2], step = 5, suffix = '%', edit_mode = 'slider' },
            { key = 'x', label = 'Left / Right', type = 'integer', min = LK.LOGO_SHIFT[1], max = LK.LOGO_SHIFT[2], step = 1, edit_mode = 'slider' },
            { key = 'y', label = 'Up / Down', type = 'integer', min = LK.LOGO_SHIFT[1], max = LK.LOGO_SHIFT[2], step = 1, edit_mode = 'slider' },
            { key = 'crop', label = 'Trimmed To', type = 'string', max_length = 64, hidden = true },
        },
        row_actions = {
            { id = 'lucky_logo_trim', label = 'Trim', icon = 'fa-crop-simple' },
            { id = 'lucky_logo_untrim', label = 'Whole Picture', icon = 'fa-expand' },
        },
    },
    { key = 'hub_text', label = 'Words', type = 'string', max_length = 40, section = 'hub', help = 'Under the logo.' },
    color('hub_ink', 'Words Color', { section = 'hub' }),
    { key = 'hub_rim', label = 'Rim', type = 'enum', view = 'buttons', options = labelled(LK.RIMS, METALS), section = 'hub', span = 3 },
    color('rim_color', 'Rim Color', { section = 'hub', when = { hub_rim = 'color' } }),
    fillColumn('hub_fill', 'Background', { section = 'hub', span = 4 }),
    { key = 'band', label = 'Ring', type = 'enum', view = 'buttons', options = labelled(LK.BANDS, METALS), section = 'ring', span = 4 },
    color('band_color', 'Ring Color', { section = 'ring', when = { band = 'color' } }),
    { key = 'frame', label = 'Frame', type = 'enum', view = 'gallery', options = FRAMES, section = 'frame', span = 4 },
    { key = 'frame_paint', label = 'Paint', type = 'enum', view = 'gallery', options = FRAME_PAINTS, section = 'frame', span = 4, when = { frame = 'paint' } },
    color('frame_color', 'Color', { section = 'frame', empty_label = 'None', when = { frame = 'paint', frame_paint = OWN_PICKS } }),
    color('frame_color2', 'Second Color', { section = 'frame', empty_label = 'None', when = { frame = 'paint', frame_paint = 'fade' } }),
    { key = 'frame_runs', label = 'Runs', type = 'enum', view = 'buttons', options = FADE_RUNS, section = 'frame', span = 2, when = { frame = 'paint', frame_paint = FADING } },
    { key = 'frame_angle', label = 'Angle', type = 'integer', min = 0, max = 359, suffix = '°', section = 'frame', when = { frame = 'paint', frame_paint = FADING, frame_runs = 'across' } },
    { key = 'frame_pattern', label = 'Pattern', type = 'enum', view = 'gallery', options = PATTERNS, section = 'frame', span = 4 },
    { key = 'lights', label = 'Lights', type = 'enum', view = 'gallery', options = LIGHTS, section = 'lights', span = 4 },
    color('lights_color', 'Color', { section = 'lights', empty_label = 'None', when = { lights = OWN_PICKS } }),
    color('lights_color2', 'Second Color', { section = 'lights', empty_label = 'None', when = { lights = 'fade' } }),
    { key = 'lights_runs', label = 'Runs', type = 'enum', view = 'buttons', options = FADE_RUNS, section = 'lights', span = 2, when = { lights = FADING } },
    { key = 'lights_angle', label = 'Angle', type = 'integer', min = 0, max = 359, suffix = '°', section = 'lights', when = { lights = FADING, lights_runs = 'across' } },
    legacyColor('color_a'),
    legacyColor('color_b'),
}

settings.define('settings.wheels.interact', {
    group = 'advanced', label = 'Use A Wheel With', type = 'enum', default = 'key',
    options = {
        { value = 'key', label = 'Press A Key' },
        { value = 'target', label = 'Target' },
    },
    help = "How players spin a prize wheel: one key press, or your target script. Press A Key: the wheel's hub shows the Spin Key to a player standing in front of it, and one press spins it. Target: players spin from your target script (ox_target, qb-target, sleepless_interact or lation_interact, as gg_lib finds it) on the wheel; with none running, the keys work as before. Either way the player keeps moving and looking about while it turns.",
})

settings.define('settings.wheels.spin_key', {
    group = 'advanced', label = 'Wheel Spin Key', type = 'keybind', default = 'E',
    help = 'The key that spins a wheel the player stands in front of.',
    depends = { path = 'settings.wheels.interact', equals = 'key' },
})

settings.define('settings.wheels.odds_key', {
    group = 'advanced', label = 'Wheel Odds Key', type = 'keybind', default = 'G',
    help = "The key that shows every prize on a wheel and its chance.",
})

LK.TEMPLATE_IDS = {}

settings.define('settings.wheels.list', settings.shape.rows({
    group = 'wheels',
    label = 'Wheels',
    help = 'Every wheel, in a casino or on the map. Open a lucky wheel to design it: everything you change shows on the wheel beside it. Add Wheel flies the camera out to put a new one down anywhere; the casino builder puts them in a casino. Removing a wheel here takes it away.',
    min_items = 0,
    unique_key = 'id',
    auto_key = 'id',
    add_place = 'coords',
    add_label = 'Add Wheel',
    duplicate = true,
    item = WHEEL_COLUMNS,
    item_default = ADDED,
    row_fields = { 'enabled', 'slots' },
    tabs = TABS,
    sections = SECTIONS,
    designer = {
        preview = 'web/wheel/face/designer.html',
        build = 'designer_face',
        states = {
            { id = 'idle', label = 'Wheel', icon = 'fa-dharmachakra' },
            { id = 'prompt', label = 'Walk Up', icon = 'fa-person-walking' },
            { id = 'spin', label = 'Spin', icon = 'fa-rotate-right' },
            { id = 'won', label = 'Win', icon = 'fa-trophy' },
        },
    },
    migrate = function(rows) return LK.keptRows(rows) end,
    templates = {
        from = 'settings.wheels.templates',
        image = {
            { path = 'web/wheel/templates/{id}.webp', when = { id = LK.TEMPLATE_IDS } },
            { path = '{picture}', when = { design = 'picture' } },
            'web/wheel/designs/{design}.jpg',
        },
        modes = TEMPLATE_MODES,
        swatches = { 'fill_all', 'fill_a', 'fill_b', 'back', 'hub_fill' },
    },
    default = {},
}))

local DESIGNER_COLUMNS = {}

for index, column in ipairs(WHEEL_COLUMNS) do
    local copy = column

    if column.key == 'label' then
        copy = {}

        for key, value in pairs(column) do copy[key] = value end

        copy.max_length = 40
    end

    DESIGNER_COLUMNS[index] = copy
end

LK.DESIGNER = { path = 'settings.wheels.list', columns = DESIGNER_COLUMNS, tabs = TABS, sections = SECTIONS, modes = TEMPLATE_MODES }

local TEMPLATE_COLUMNS = {
    { key = 'id', label = 'ID', type = 'string', hidden = true },
    { key = 'label', label = 'Name', type = 'string', max_length = 48 },
    { key = 'help', label = 'About', type = 'string', max_length = 200, nullable = true },
}

for _, column in ipairs(WHEEL_COLUMNS) do
    if not OWN_KEYS[column.key] then
        local copy = {}

        for field, value in pairs(column) do copy[field] = value end

        if copy.key == 'slots' then copy.nullable = true end

        if type(copy.when) == 'table' and copy.when.type then
            local when = {}

            for key, value in pairs(copy.when) do
                if key ~= 'type' then when[key] = value end
            end

            copy.when = next(when) and when or nil
        end

        TEMPLATE_COLUMNS[#TEMPLATE_COLUMNS + 1] = copy
    end
end

TEMPLATE_COLUMNS[#TEMPLATE_COLUMNS + 1] = { key = 'price', label = 'Price', type = 'integer', min = 0, max = 1000000000, nullable = true, hidden = true }

LK.TEMPLATE_COLUMNS = TEMPLATE_COLUMNS

LK.STARTER_PRICE = 1000
LK.STARTER_CASH = 100

local SLOT_PAINT = { 'fill', 'ink', 'color', 'outline', 'outline_color' }

function LK.starterSlots(slots)
    local count = type(slots) == 'table' and #slots or 0

    if count < 1 then return nil end

    local again = count >= 2 and math.floor(count / 2) + 1 or nil
    local out = {}

    for index = 1, count do
        local made = index == 1 and slot('cash', LK.STARTER_CASH, 1) or index == again and slot('respin', 0, 1) or slot('nothing', 0, 1)
        local was = type(slots[index]) == 'table' and slots[index] or {}

        for _, key in ipairs(SLOT_PAINT) do
            if was[key] ~= nil then made[key] = schema.copy(was[key]) end
        end

        out[index] = made
    end

    return out
end

local function writesAmount(text, amount)
    return type(text) == 'string' and text:match('%d') ~= nil and text:gsub('%D', '') == tostring(amount)
end

function LK.slotsInChips(slots)
    if type(slots) ~= 'table' then return slots end

    local out = {}

    for index, entry in ipairs(slots) do
        local made = schema.copy(entry)

        if type(made) == 'table' and made.kind == 'chips' then
            local was = math.max(0, math.floor(tonumber(made.amount) or 0))

            made.amount = LK.inChips(was, 1)

            if made.amount ~= was and writesAmount(made.text, was) then made.text = '' end
        elseif type(made) == 'table' and tonumber(made.worth) and tonumber(made.worth) > 0 then
            made.worth = LK.inChips(made.worth, 0)
        end

        out[index] = made
    end

    return out
end

function LK.templateRow(template, full)
    local row = { id = template.id, label = LK.templateName(template.id), help = LK.templateName(template.id, true) }
    local source = template.wheel or template.look

    for key, value in pairs(WHEEL) do
        if not OWN_KEYS[key] and key ~= 'slots' then row[key] = value end
    end

    for key, value in pairs(source) do
        if not OWN_KEYS[key] then row[key] = value end
    end

    for _, key in ipairs(SHOWCASE_FILLS) do row[key] = filled(source[key]) end

    row.fill_mode = namedMode(source)
    local slots = template.prizes and template.wheel and template.wheel.slots or nil

    if full then
        row.slots = LK.slotsInChips(slots)
        if LK.templateWords then LK.templateWords(row.slots) end
        row.price = row.slots and LK.fairPrice(row.slots) or nil
    else
        row.slots = LK.starterSlots(slots)
        row.price = row.slots and LK.STARTER_PRICE or nil
    end

    return row
end

LK.TEMPLATE_MODES = TEMPLATE_MODES

local function shippedTemplate(id)
    for _, own in ipairs(LK.TEMPLATE_IDS) do
        if own == id then return true end
    end

    return false
end

local function paysChips(row)
    return row.account ~= 'cash' and row.account ~= 'bank' and row.account ~= 'item'
end

LK.paysChips = paysChips

function LK.applyTemplate(row, template, mode)
    local how = nil

    for _, entry in ipairs(TEMPLATE_MODES) do
        if entry.id == mode then how = entry end
    end

    if not how or type(row) ~= 'table' or type(template) ~= 'table' then return nil end

    local needs = how.needs and template[how.needs]

    if how.needs and (needs == nil or (type(needs) == 'table' and next(needs) == nil)) then return nil end

    local out = schema.copy(row)

    for _, key in ipairs(how.keys) do
        if template[key] ~= nil then out[key] = schema.copy(template[key]) end
    end

    if template.hub_text ~= nil and out.hub_text == template.hub_text then out.hub_text = LK.templateHub(template.id, out.hub_text) end

    if mode == 'all' and tonumber(template.price) and shippedTemplate(template.id) and paysChips(out) then
        LK.pricedIn(out, template.price)
    end

    for list, columns in pairs(how.lists or {}) do
        local from, into = template[list], out[list]

        if type(from) == 'table' and #from > 0 and type(into) == 'table' then
            for index, entry in ipairs(into) do
                local source = from[(index - 1) % #from + 1]
                local made = type(entry) == 'table' and entry or {}

                for _, column in ipairs(columns) do
                    local held = nil

                    if type(source) == 'table' then held = source[column] end
                    if held == nil then held = LK.NEW_SLOT[column] end

                    made[column] = schema.copy(held)
                end

                into[index] = made
            end
        end
    end

    return out
end

function LK.overRow(row, over)
    if type(row) ~= 'table' then return row end

    local out = schema.copy(row)

    for key, value in pairs(type(over) == 'table' and over or {}) do
        if WHEEL[key] ~= nil and key ~= 'id' and key ~= 'slots' then out[key] = schema.copy(value) end
    end

    return out
end

settings.define('settings.wheels.account', {
    group = 'advanced', label = 'Wheel Money Prizes Go To', type = 'enum', options = MONEY_TO, default = 'shared',
    help = "Where a prize wheel's money prizes are paid: cash or bank. That is a Cash prize set to Same as Shared Settings, and the money paid instead of an item or a car that cannot be given. Shared Settings sets it for every GG script; pick Cash or Bank for the wheels only. For dirty money, give the item as an Item prize.",
})

settings.define('settings.wheels.garage', {
    group = 'advanced', label = 'Wheel Cars Go To', type = 'string', max_length = 64, default = '',
    help = "The garage a car won on a wheel is parked in, by its garage ID. Empty: the motel lot (motelgarage) on qb-core and Qbox, and the framework's own garage on ESX.",
})

settings.define('settings.wheels.picture_hosts', {
    group = 'advanced', label = 'Wheel Picture Hosts', type = 'list', item_type = 'string',
    default = { table.unpack(LK.PICTURE_HOSTS) },
    help = "The sites a player-owned wheel's logo and pictures may load from. One per line, like imgur.com (a site's subdomains count too). Every player near a wheel loads its pictures, so the site a link points to sees their IP address; only image hosts you trust go here. An owner's link from any other site is refused and shows its icon or color instead. Wheels you make here take any https link. The script's own pictures always work.",
})

settings.define('settings.wheels.business', {
    group = 'wheels', label = 'Business Wheels', type = 'boolean', default = true,
    help = "Players can buy a Prize Wheel and run it for their own business. They buy it on the Casino Tablet (My Wheels) and set it down: money, item, service, Nothing and Spin Again prizes only; money and items are paid out of what the owner put in first, and a service is a gift receipt the business redeems. Off: the item does nothing, the tablet sells none and players' wheels take no spins; they stay where they are, and their owners can still redeem gift receipts.",
})

settings.define('settings.wheels.business_price', {
    group = 'wheels', label = 'Wheel Price', type = 'currency', min = 0, max = 100000000, default = 25000,
    help = "What a Prize Wheel costs on the Casino Tablet (My Wheels), from the buyer's bank. 0: free.",
})

settings.define('settings.wheels.business_most', {
    group = 'wheels', label = 'Wheels Per Player', type = 'integer', min = 1, max = 50, default = 1,
    help = "The most business wheels one player can have set down at once. One picked up does not count.",
})

settings.define('settings.wheels.not_allowed', {
    group = 'advanced', label = 'Items Not Allowed On Wheels', type = 'list', item_type = 'item',
    default = {
        'gg_casino_chip_white', 'gg_casino_chip_red', 'gg_casino_chip_black', 'gg_casino_chip_purple',
        'gg_casino_chip_yellow', 'gg_casino_chip_orange', 'gg_casino_chip_green', 'gg_casino_chip',
    },
    help = "Items players can't put on their business wheels. Not as a prize, a ticket or stock, and not in a saved setup they load. The casino's chips are on it from the start, so no wheel offers another casino's chips. A wheel that already has one keeps it: that slot leaves the draw as if it were out of stock, and a wheel that takes it as its ticket takes no spins, until its owner changes them. Stock already on a wheel stays there for its owner to take back.",
    depends = { path = 'settings.wheels.business', equals = true },
})

local function alwaysHidden() return true end

settings.define('settings.wheels.block_weapons', {
    group = 'advanced', label = 'Block Weapons', type = 'boolean', default = true, hidden = alwaysHidden,
    help = "No weapon goes on a business wheel: any item your inventory marks as a weapon, and any item named weapon_ something. Off: weapons are treated like any other item, and Plain Items Only still keeps one with a serial or ammo off.",
    depends = { path = 'settings.wheels.business', equals = true },
})

settings.define('settings.wheels.plain_only', {
    group = 'advanced', label = 'Plain Items Only', type = 'boolean', default = true, hidden = alwaysHidden,
    help = "Only plain items go on a business wheel: none with details of their own, like a serial, a registration, ammo, attachments, a bag's contents, an ID card's name or wear, and none of a kind that rots. A wheel never takes details off an item, so a stack with them stays in the owner's pockets. Off: a worn or rotting item goes on too and comes out new; one with a serial or other details still can't.",
    depends = { path = 'settings.wheels.business', equals = true },
})

local KIND = { cash = true, chips = true, item = true, vehicle = true, mystery = true, respin = true, service = true, export = true, event = true, nothing = true }

local function text(value)
    return type(value) == 'string' and value ~= '' and value or nil
end

local function whole(value, fallback)
    return math.max(0, math.floor(tonumber(value) or fallback or 0))
end

local function percent(value, range)
    return math.max(range[1], math.min(range[2], math.floor(tonumber(value) or 100)))
end

local OUTLINE = { none = true, thin = true, medium = true, thick = true }

function LK.hex(value, fallback)
    if type(value) ~= 'string' then return fallback end

    local digits = value:match('^#?(%x%x%x%x%x%x)$')

    return digits and ('#' .. digits:lower()) or fallback
end

function LK.segments(rows)
    local list, total = {}, 0

    rows = type(rows) == 'table' and #rows > 0 and rows or SLOTS

    for index = 1, math.min(#rows, LK.MAX_SLOTS) do
        local row = type(rows[index]) == 'table' and rows[index] or {}
        local weight = whole(row.weight)

        local entry = {
            index = index,
            kind = KIND[row.kind] and row.kind or 'nothing',
            amount = whole(row.amount),
            weight = weight,
            item = text(row.item),
            model = text(row.model),
            value = whole(row.value),
            service = row.kind == 'service' and text(row.service) or nil,
            image = row.kind == 'service' and text(row.image) or nil,
            sound = type(row.sound) == 'string' and row.sound or 'auto',
            text = type(row.text) == 'string' and row.text or '',
            show_text = row.show_text ~= false,
            icon = LK.icon(row.icon, 'auto'),
            icon_size = percent(row.icon_size, LK.SIZES.slot),
            outline = OUTLINE[row.outline] and row.outline or 'wheel',
            outline_color = LK.hex(row.outline_color, ''),
            color = LK.hex(row.color, ''),
            fill = LK.activeFill(row.fill, row.color),
            ink = LK.hex(row.ink, ''),
        }

        entry.label = LK.prizeName(entry)
        list[index] = entry
        total = total + weight
    end

    return list, total
end

function LK.colors(row)
    local a, b, ink = LK.hex(row.color_a, ''), LK.hex(row.color_b, ''), LK.hex(row.ink, '')

    if a == LK.LOOK.a and b == LK.LOOK.b and ink == LK.LOOK.ink then return '', '', '' end

    return a, b, ink
end

function LK.pictureHosts()
    local wheels = cfg and cfg.settings and cfg.settings.wheels
    local list = type(wheels) == 'table' and type(wheels.picture_hosts) == 'table' and wheels.picture_hosts or LK.PICTURE_HOSTS
    local out = {}

    for _, entry in ipairs(list) do
        if type(entry) == 'string' then
            local host = entry:lower():gsub('^%s+', ''):gsub('%s+$', ''):gsub('^%a+://', ''):gsub('[/:?#].*$', ''):gsub('^%*%.', '')

            if host:match('^[%w%.%-]+$') then out[#out + 1] = host end
        end
    end

    return out
end

function LK.pictureHost(url)
    if type(url) ~= 'string' then return false end

    local host = url:match('^https://([^/:?#]+)')

    if not host or not host:match('^[%w%.%-]+$') then return false end

    host = host:lower()

    for _, allowed in ipairs(LK.pictureHosts()) do
        if host == allowed or host:sub(-(#allowed + 1)) == '.' .. allowed then return true end
    end

    return false
end

function LK.hostsOnly(segments, lucky)
    local function keep(value)
        if type(value) ~= 'string' then return value end

        local url = value:match('^url:(https://.*)$') or value:match('^(https://.*)$')

        if url and not LK.pictureHost(url) then return nil end

        return value
    end

    local function copy(value)
        local out = {}

        for key, item in pairs(value) do out[key] = item end

        return out
    end

    local function paint(fill)
        if type(fill) ~= 'table' or type(fill.picture) ~= 'string' or keep(fill.picture) then return fill end

        local out = copy(fill)

        out.picture = ''

        if out.type == 'picture' then out.type = type(out.color) == 'string' and out.color ~= '' and 'color' or 'none' end

        return out
    end

    local look = copy(type(lucky) == 'table' and lucky or {})

    look.hub_logo, look.font_url = keep(look.hub_logo), keep(look.font_url) or ''

    if type(look.picture) == 'string' and not keep(look.picture) then look.picture = '' end

    for _, key in ipairs({ 'fill_all', 'fill_a', 'fill_b', 'back', 'hub_fill' }) do look[key] = paint(look[key]) end

    local list = {}

    for index, segment in ipairs(type(segments) == 'table' and segments or {}) do
        if type(segment) == 'table' and type(segment.face) == 'table' then
            local face = copy(segment.face)

            face.icon = keep(face.icon)
            face.fill = paint(face.fill)
            segment = copy(segment)
            segment.face = face
        end

        local prize = type(segment) == 'table' and type(segment.prize) == 'table' and segment.prize or nil

        if prize and prize.kind == 'service' and prize.image and not keep(prize.image) then
            segment = copy(segment)
            segment.prize = copy(prize)
            segment.prize.image = nil
        elseif type(segment) == 'table' and segment.kind == 'service' and segment.image and not keep(segment.image) then
            segment = copy(segment)
            segment.image = nil
        end

        list[index] = segment
    end

    return list, look
end

function LK.picture(value)
    if type(value) ~= 'string' or #value > 512 then return '' end

    value = value:gsub('^(nui://[%w_%-]+/)web/face/', '%1web/wheel/face/')

    if value:find('[%s"\'()\\<>]') then return '' end

    return value:match('^https://%S+$') or value:match('^nui://%S+$') or ''
end

function LK.icon(value, fallback)
    if type(value) ~= 'string' then return fallback end

    return (value:gsub('^(url:nui://[%w_%-]+/)web/face/', '%1web/wheel/face/'))
end

local function oneOf(list, value, fallback)
    for _, entry in ipairs(list) do
        if entry == value then return value end
    end

    return fallback
end

LK.oneOf = oneOf

local function between(value, low, high, fallback)
    value = math.floor(tonumber(value) or fallback)

    return math.max(low, math.min(high, value))
end

function LK.fill(value, final)
    value = type(value) == 'table' and value or {}

    local picture = type(value.picture) == 'string' and value.picture or ''

    if final then picture = LK.picture(picture) elseif #picture > 512 then picture = picture:sub(1, 512) end

    return {
        type = oneOf(LK.FILL_TYPES, value.type, 'none'),
        color = LK.hex(value.color, ''),
        color2 = LK.hex(value.color2, ''),
        map = oneOf(LK.MATERIALS, value.map, 'marble'),
        style = oneOf(LK.GRADIENTS, value.style, 'radial'),
        angle = between(value.angle, 0, 359, 90),
        picture = picture,
        fit = oneOf(LK.PICTURE_FITS, value.fit, 'wheel'),
        opacity = between(value.opacity, 10, 100, 100),
        dim = between(value.dim, 0, LK.DIM_MAX, 0),
    }
end

function LK.activeFill(value, legacy)
    local fill = LK.fill(value, true)

    if fill.type == 'none' then
        legacy = LK.hex(legacy, '')

        if legacy == '' then return nil end

        fill.type, fill.color, fill.opacity = 'color', legacy, 100
    end

    if fill.type == 'picture' and fill.picture == '' then fill.type = 'color' end
    if fill.type == 'color' and fill.color == '' then return nil end
    if fill.type == 'gradient' and fill.color == '' and fill.color2 == '' then return nil end

    return fill
end

function LK.fillMode(row)
    if FILL_MODE[row.fill_mode] then return row.fill_mode end

    local a, b = LK.colors(row)

    if LK.activeFill(row.fill_a, a) or LK.activeFill(row.fill_b, b) then return 'alternate' end
    if LK.activeFill(row.fill_all) then return 'all' end

    return 'design'
end

function LK.withFillMode(rows)
    if type(rows) ~= 'table' then return rows end

    for _, row in ipairs(rows) do
        if type(row) == 'table' and not FILL_MODE[row.fill_mode] then
            local mode = LK.fillMode(row)
            local a, b = LK.colors(row)

            if mode == 'alternate' and LK.activeFill(row.fill_all) then
                if not LK.activeFill(row.fill_a, a) then row.fill_a = row.fill_all end
                if not LK.activeFill(row.fill_b, b) then row.fill_b = row.fill_all end
            end

            row.fill_mode = mode
        end
    end

    return rows
end

local function copied(value)
    if type(value) ~= 'table' then return value end

    local out = {}

    for key, inner in pairs(value) do out[key] = copied(inner) end

    return out
end

local OWN = { id = true, slots = true }

function LK.keptRows(rows)
    if type(rows) ~= 'table' then return rows end

    LK.withFillMode(rows)

    for _, row in ipairs(rows) do
        if type(row) == 'table' then
            if row.more == nil then
                row.more = row.boost == true or (tonumber(row.limit) or 0) > 0 or (type(row.garage) == 'string' and row.garage:find('%S') ~= nil)
            end

            for key, value in pairs(WHEEL) do
                if row[key] == nil and not OWN[key] then row[key] = copied(value) end
            end

            if type(row.pay_item) ~= 'string' or not row.pay_item:find('%S') then row.pay_item = nil end
        end
    end

    return rows
end

function LK.font(value, url)
    local font = LK.FONT[value] or LK.FONT.poppins

    if font.value == 'custom' then
        url = LK.picture(url)

        if url == '' then font = LK.FONT.poppins else return { url = url, weight = 400 } end
    end

    return { family = font.family, weight = font.weight }
end

local FINISH = {}

for _, finish in ipairs(LK.FRAME_FINISHES) do FINISH[finish] = true end

local function fillOf(pick, colors, own, own2, runs, angle)
    if pick == 'off' or pick == 'rainbow' then return { kind = pick } end
    if colors[pick] then return { kind = 'solid', a = colors[pick].color } end

    local fade = LK.FADE[pick]
    local a = fade and fade.a or LK.hex(own, '')
    local b = fade and fade.b or LK.hex(own2, '')

    if pick == 'color' then return a ~= '' and { kind = 'solid', a = a } or nil end
    if not fade and pick ~= 'fade' then return nil end
    if a == '' and b == '' then return nil end

    return { kind = runs == 'across' and 'across' or 'round', a = a ~= '' and a or b, b = b ~= '' and b or a, angle = between(angle, 0, 359, 90) }
end

function LK.frame(row, design, band, bandColor)
    if band == 'design' then band = design.band end

    local frame

    if row.frame == 'paint' then
        local fill = fillOf(row.frame_paint, LK.PAINT, row.frame_color, row.frame_color2, row.frame_runs, row.frame_angle)

        frame = fill and fill.kind ~= 'off' and { finish = 'paint', fill = fill } or { finish = 'steel' }
    elseif FINISH[row.frame] then
        frame = { finish = row.frame }
    elseif band == 'color' and bandColor ~= '' then
        frame = { finish = 'paint', fill = { kind = 'solid', a = bandColor } }
    else
        frame = { finish = LK.BAND_FRAME[band] or 'steel' }
    end

    local pattern = oneOf(LK.FRAME_PATTERNS, row.frame_pattern, 'none')

    frame.pattern = pattern ~= 'none' and pattern or nil

    local lights = type(row.lights) == 'string' and row.lights ~= 'match' and
        fillOf(row.lights, LK.GLOW, row.lights_color, row.lights_color2, row.lights_runs, row.lights_angle) or nil

    if not lights then
        if band == 'neon' then
            lights = { kind = 'round', a = design.a, b = design.b, angle = 90 }
        elseif band == 'gold' or band == 'brass' or band == 'walnut' then
            lights = { kind = 'solid', a = LK.LIGHT_WARM }
        else
            lights = { kind = 'solid', a = LK.LIGHT_STOCK }
        end
    end

    return frame, lights
end

function LK.look(row)
    local design = LK.DESIGN[row.design] or LK.DESIGN.classic
    local a, b, ink = LK.colors(row)

    local amountFont = row.amount_font ~= 'same' and LK.FONT[row.amount_font] and LK.font(row.amount_font, row.font_url) or nil
    local mode = LK.fillMode(row)
    local band, bandColor = oneOf(LK.BANDS, row.band, 'design'), LK.hex(row.band_color, '')
    local frame, lights = LK.frame(row, design, band, bandColor)

    return {
        logo = LK.icon(row.hub_logo, WHEEL.hub_logo),
        logo_size = percent(row.logo_size, LK.SIZES.logo),
        text = type(row.hub_text) == 'string' and row.hub_text or WHEEL.hub_text,
        icon_size = percent(row.icon_size, LK.SIZES.icon),
        outline = OUTLINE[row.outline] and row.outline or 'none',
        outline_color = LK.hex(row.outline_color, WHEEL.outline_color),
        outline_words = row.outline_words == true,
        design = design.value,
        picture = LK.picture(row.picture),
        a = design.a,
        b = design.b,
        ink = ink ~= '' and ink or design.ink,
        ink_own = ink ~= '',
        light = design.light,
        dark = design.dark,
        upper = row.upper ~= false,
        fills = {
            all = mode == 'all' and LK.activeFill(row.fill_all) or nil,
            a = mode == 'alternate' and LK.activeFill(row.fill_a, a) or nil,
            b = mode == 'alternate' and LK.activeFill(row.fill_b, b) or nil,
        },
        back = LK.activeFill(row.back),
        back_panels = between(row.back_panels, LK.BACK_PANELS[1], LK.BACK_PANELS[2], LK.BACK_PANELS[3]),
        brightness = between(row.brightness, LK.BRIGHTNESS[1], LK.BRIGHTNESS[2], LK.BRIGHTNESS[3]),
        band = band,
        band_color = bandColor,
        frame = frame,
        lights = lights,
        hub = {
            fill = LK.activeFill(row.hub_fill),
            rim = oneOf(LK.RIMS, row.hub_rim, 'design'),
            rim_color = LK.hex(row.rim_color, ''),
            ink = LK.hex(row.hub_ink, ''),
        },
        font = LK.font(row.font, row.font_url),
        amount_font = amountFont,
        motion = LK.motionOf(row),
        chase = LK.chaseOf(row, lights),
        logo_fit = LK.logoOf(row.logo),
    }
end

local function fill(kind, fields)
    local out = { type = kind }

    for key, value in pairs(fields or {}) do out[key] = value end

    return out
end

local SHOW = ('nui://%s/web/wheel/face/show/'):format(GetCurrentResourceName())

local function moving(name)
    return SHOW .. name .. '.webp'
end

local function plain(design, more)
    local look = { design = design }

    for key, value in pairs(more or {}) do look[key] = value end

    return look
end

LK.TEMPLATES = {
    { id = 'classic', look = plain('classic') },
    { id = 'diamond', look = plain('diamond', { font = 'bahnschrift' }) },
    { id = 'saloon', look = plain('oak', { band = 'walnut', hub_rim = 'brass', font = 'georgia' }) },
    { id = 'carnival', look = plain('carnival', { font = 'barlow', amount_font = 'impact' }) },
    { id = 'neon_nights', look = plain('neon', { font = 'bahnschrift' }) },

    {
        id = 'liquid_gold',
        look = {
            design = 'picture', picture = moving('gold'),
            fill_a = fill('color', { color = '#1a1206' }),
            fill_b = fill('color', { color = '#6b4a0c' }),
            ink = '#fff6dc', band = 'gold', hub_fill = fill('material', { map = 'onyx' }), hub_rim = 'gold', hub_ink = '#f3d27a',
            font = 'barlow', amount_font = 'impact',
        },
    },
    {
        id = 'neon_grid',
        look = {
            design = 'picture', picture = moving('neon'),
            fill_a = fill('color', { color = '#ff2bd6' }),
            fill_b = fill('color', { color = '#22e1ff' }),
            ink = '#ffffff', band = 'neon', hub_fill = fill('color', { color = '#07070c' }), hub_rim = 'neon',
            font = 'bahnschrift',
        },
    },
    {
        id = 'inferno',
        look = {
            design = 'picture', picture = moving('fire'),
            fill_a = fill('color', { color = '#2a0500' }),
            fill_b = fill('color', { color = '#6b1300' }),
            ink = '#ffd27a', band = 'color', band_color = '#ff5a1f', hub_fill = fill('picture', { picture = moving('fire') }), hub_rim = 'color', rim_color = '#ff5a1f',
            font = 'impact',
        },
    },
    {
        id = 'aurora',
        look = {
            design = 'picture', picture = moving('aurora'),
            ink = '#e6fff6', band = 'chrome', hub_fill = fill('color', { color = '#04121a' }), hub_rim = 'chrome', hub_ink = '#7dffcf',
            font = 'manrope',
        },
    },
    {
        id = 'pool_party',
        look = {
            design = 'picture', picture = moving('pool'),
            fill_a = fill('color', { color = '#0b5f99' }),
            fill_b = fill('color', { color = '#063559' }),
            ink = '#ffffff', band = 'chrome', hub_fill = fill('picture', { picture = moving('pool') }), hub_rim = 'chrome',
            font = 'dmsans',
        },
    },
    {
        id = 'starlight',
        look = {
            design = 'picture', picture = moving('galaxy'),
            fill_a = fill('color', { color = '#000000' }),
            fill_b = fill('color', { color = '#1b1240' }),
            ink = '#ffe7a3', band = 'gold', hub_fill = fill('picture', { picture = moving('galaxy') }), hub_rim = 'gold',
            font = 'palatino',
        },
    },
    {
        id = 'midnight_satin',
        look = {
            design = 'picture', picture = moving('waves'),
            ink = '#e3c27c', band = 'gold', hub_fill = fill('material', { map = 'onyx' }), hub_rim = 'gold',
            font = 'georgia',
        },
    },
    {
        id = 'purple_haze',
        look = {
            design = 'picture', picture = moving('clouds'),
            ink = '#ffffff', band = 'color', band_color = '#b06cff', hub_fill = fill('picture', { picture = moving('clouds') }), hub_rim = 'color', rim_color = '#b06cff',
            font = 'manrope',
        },
    },

    {
        id = 'vegas',
        look = {
            design = 'carnival',
            fill_a = fill('gradient', { color = '#ff4a3d', color2 = '#7a0b0b', style = 'radial' }),
            fill_b = fill('gradient', { color = '#fff1c4', color2 = '#d4a849', style = 'radial' }),
            band = 'gold', hub_fill = fill('material', { map = 'onyx' }), hub_rim = 'gold',
            font = 'barlow', amount_font = 'impact',
        },
    },
    {
        id = 'onyx',
        look = {
            design = 'gold',
            fill_a = fill('material', { map = 'onyx', color = '#121114' }),
            fill_b = fill('material', { map = 'brushed', color = '#c8a04a' }),
            band = 'gold', hub_fill = fill('material', { map = 'onyx' }), hub_rim = 'gold',
            font = 'bahnschrift',
        },
    },
    {
        id = 'emerald',
        look = {
            design = 'highroller',
            fill_a = fill('material', { map = 'felt', color = '#1d6b45' }),
            fill_b = fill('material', { map = 'leather', color = '#3b2416' }),
            ink = '#ead08c', band = 'brass', hub_fill = fill('material', { map = 'felt', color = '#17462e' }), hub_rim = 'brass',
            font = 'georgia',
        },
    },
    {
        id = 'velvet',
        look = {
            design = 'royal',
            fill_a = fill('gradient', { color = '#8a4bc4', color2 = '#3b1b5e', style = 'across' }),
            fill_b = fill('material', { map = 'carpet', color = '#2a0f45' }),
            ink = '#f1d58f', band = 'gold', hub_rim = 'gold',
            font = 'palatino',
        },
    },
    {
        id = 'ruby',
        look = {
            design = 'gold',
            fill_a = fill('gradient', { color = '#e0115f', color2 = '#5c0420', style = 'radial' }),
            fill_b = fill('material', { map = 'onyx', color = '#1a191c' }),
            ink = '#fff1f4', band = 'gold', hub_fill = fill('material', { map = 'onyx' }), hub_rim = 'gold',
            font = 'segoeblack',
        },
    },
    {
        id = 'marble',
        look = {
            design = 'diamond',
            fill_all = fill('material', { map = 'marble', color = '#ece8e1' }),
            ink = '#2b2620', band = 'gold', hub_fill = fill('material', { map = 'onyx' }), hub_rim = 'gold', hub_ink = '#efd38e',
            font = 'georgia',
        },
    },
    {
        id = 'copper',
        look = {
            design = 'gold',
            fill_a = fill('material', { map = 'brushed', color = '#b87333' }),
            fill_b = fill('material', { map = 'onyx', color = '#17120f' }),
            band = 'brass', hub_fill = fill('material', { map = 'onyx' }), hub_rim = 'brass',
            font = 'franklin',
        },
    },
    {
        id = 'carbon',
        look = {
            design = 'classic',
            fill_a = fill('material', { map = 'granite', color = '#2b2b2e' }),
            fill_b = fill('color', { color = '#111113' }),
            ink = '#e9eef5', band = 'chrome', hub_fill = fill('color', { color = '#0c0c0e' }), hub_rim = 'chrome',
            font = 'bahnschrift',
        },
    },
    {
        id = 'steel',
        look = {
            design = 'classic',
            fill_a = fill('material', { map = 'brushed', color = '#9aa3ad' }),
            fill_b = fill('color', { color = '#1b2430' }),
            band = 'chrome', hub_rim = 'chrome',
            font = 'inter',
        },
    },
    {
        id = 'midnight',
        look = {
            design = 'classic',
            fill_all = fill('gradient', { color = '#2a3d6b', color2 = '#0b1020', style = 'radial' }),
            ink = '#d7e3ff', band = 'chrome', hub_fill = fill('color', { color = '#0b1020' }), hub_rim = 'chrome',
            font = 'inter',
        },
    },
    {
        id = 'ocean',
        look = {
            design = 'classic',
            fill_a = fill('gradient', { color = '#00b4d8', color2 = '#03045e', style = 'radial' }),
            fill_b = fill('gradient', { color = '#48cae4', color2 = '#023e8a', style = 'radial' }),
            ink = '#ffffff', band = 'chrome', hub_fill = fill('color', { color = '#03045e' }), hub_rim = 'chrome',
            font = 'dmsans',
        },
    },
    {
        id = 'sunset',
        look = {
            design = 'classic',
            fill_a = fill('gradient', { color = '#ff7a18', color2 = '#af002d', style = 'linear', angle = 135 }),
            fill_b = fill('gradient', { color = '#ffc15e', color2 = '#d81b60', style = 'linear', angle = 135 }),
            ink = '#ffffff', band = 'shade', hub_fill = fill('color', { color = '#3a0a1a' }), hub_rim = 'chrome',
            font = 'dmsans',
        },
    },
    {
        id = 'spectrum',
        look = {
            design = 'classic',
            fill_all = fill('gradient', { color = '#ff2d95', color2 = '#00c2ff', style = 'linear', angle = 90 }),
            ink = '#ffffff', band = 'shade', hub_fill = fill('color', { color = '#140a24' }), hub_rim = 'chrome',
            font = 'segoeblack',
        },
    },
    {
        id = 'frost',
        look = {
            design = 'ice',
            fill_a = fill('gradient', { color = '#ffffff', color2 = '#9ec5e8', style = 'radial' }),
            fill_b = fill('material', { map = 'marble', color = '#dbe8f4' }),
            band = 'chrome', hub_rim = 'chrome',
            font = 'manrope',
        },
    },
    {
        id = 'mint',
        look = {
            design = 'ice',
            fill_a = fill('color', { color = '#5fd9b0' }),
            fill_b = fill('color', { color = '#e9fff7' }),
            band = 'chrome', hub_fill = fill('color', { color = '#0d3b2e' }), hub_rim = 'chrome',
            font = 'manrope',
        },
    },
    {
        id = 'candy',
        look = {
            design = 'carnival',
            fill_a = fill('color', { color = '#ff6fb5' }),
            fill_b = fill('color', { color = '#fff0f7' }),
            band = 'color', band_color = '#ff4fa3', hub_fill = fill('color', { color = '#4a0f2e' }), hub_rim = 'color', rim_color = '#ff4fa3',
            font = 'trebuchet',
        },
    },
    {
        id = 'shamrock',
        look = {
            design = 'carnival',
            fill_a = fill('color', { color = '#12874a' }),
            fill_b = fill('color', { color = '#f5f1e0' }),
            band = 'gold', hub_fill = fill('color', { color = '#0f5c33' }), hub_rim = 'gold',
            font = 'barlow', amount_font = 'impact',
        },
    },
    {
        id = 'pumpkin',
        look = {
            design = 'carnival',
            fill_a = fill('color', { color = '#ff7518' }),
            fill_b = fill('color', { color = '#16141a' }),
            band = 'color', band_color = '#ff7518', hub_fill = fill('color', { color = '#16141a' }), hub_rim = 'color', rim_color = '#ff7518',
            font = 'impact',
        },
    },
    {
        id = 'toxic',
        look = {
            design = 'neon',
            fill_a = fill('color', { color = '#39ff14' }),
            fill_b = fill('color', { color = '#ffe600' }),
            band = 'neon', hub_rim = 'neon',
            font = 'mono',
        },
    },
}

for _, row in ipairs(LK.SHOWCASE_ROWS) do
    LK.TEMPLATES[#LK.TEMPLATES + 1] = { id = row.id, wheel = row, prizes = true }
end

local PRESET_META = { business = true, name = true, help = true }

for _, preset in ipairs(LK.PRESETS or {}) do
    local look = {}

    for key, value in pairs(preset) do
        if not PRESET_META[key] then look[key] = value end
    end

    LK.TEMPLATES[#LK.TEMPLATES + 1] = { id = preset.id, wheel = showcaseRow(look), prizes = true }
end

local rows = {}

for index, template in ipairs(LK.TEMPLATES) do
    rows[index] = LK.templateRow(template)
    LK.TEMPLATE_IDS[index] = template.id
end

local SHIPPED_TEMPLATE = {}

for _, id in ipairs(LK.TEMPLATE_IDS) do SHIPPED_TEMPLATE[id] = true end

function LK.pricedTemplates(saved)
    if type(saved) ~= 'table' then return saved end

    for _, row in ipairs(saved) do
        if type(row) == 'table' and SHIPPED_TEMPLATE[row.id] and type(row.slots) == 'table' and #row.slots > 0 then
            row.slots = LK.starterSlots(row.slots)
            row.price = LK.STARTER_PRICE
        end
    end

    return saved
end

function LK.templateFor(id, full)
    if type(id) ~= 'string' or id == '' then return nil end

    local saved = cfg and cfg.settings and cfg.settings.wheels and cfg.settings.wheels.templates
    local found, own = nil, nil

    for _, row in ipairs(type(saved) == 'table' and saved or {}) do
        if type(row) == 'table' and row.id == id then found = row break end
    end

    for _, template in ipairs(LK.TEMPLATES) do
        if template.id == id then own = template break end
    end

    if not found then return own and LK.templateRow(own, full) or nil end

    if full and own and own.prizes then
        local whole = LK.templateRow(own, true)

        found = schema.copy(found)
        found.slots, found.price = whole.slots, whole.price
    end

    return found
end

settings.define('settings.wheels.templates', settings.shape.rows({
    group = 'advanced',
    label = 'Wheel Templates',
    help = "Looks and whole wheels to put on a wheel, in the designer's Templates tab.",
    min_items = 0,
    unique_key = 'id',
    auto_key = 'id',
    merge_key = 'id',
    item = LK.TEMPLATE_COLUMNS,
    migrate = function(saved) return LK.pricedTemplates(LK.withFillMode(saved)) end,
    default = rows,
}))

local function decoded(value)
    if type(value) ~= 'string' or value == '' then return nil end

    local ok, out = pcall(json.decode, value)

    return ok and type(out) == 'table' and next(out) ~= nil and out or nil
end

function LK.slotOf(segment)
    segment = type(segment) == 'table' and segment or {}

    local kept = type(segment.prize) == 'table'
    local prize = kept and segment.prize or segment
    local face = type(segment.face) == 'table' and segment.face or {}
    local kind = prize.kind == 'money' and 'cash' or prize.kind

    kind = KIND[kind] and kind or 'nothing'

    local slot = {
        kind = kind,
        amount = (kind == 'item' and tonumber(prize.count)) or (kind == 'vehicle' and 1) or tonumber(prize.amount) or 0,
        weight = tonumber(segment.weight) or 1,
        item = prize.item,
        model = prize.model,
        value = tonumber(prize.value) or 0,
        account = kind == 'cash' and (prize.account or 'shared') or nil,
        resource = prize.resource,
        export = prize.export,
        event = prize.event,
        args = prize.args,
        worth = (kind == 'export' or kind == 'event' or kind == 'service') and tonumber(prize.worth) or nil,
        box = kept and kind == 'mystery' and type(prize.box) == 'table' and json.encode(prize.box) or nil,
        service = kind == 'service' and (kept and prize.name or prize.service) or nil,
        about = kind == 'service' and kept and prize.desc or nil,
        redeem = kind == 'service' and kept and prize.redeem or nil,
        image = kind == 'service' and prize.image or nil,
        ref = kind == 'service' and kept and prize.ref or nil,
        sound = face.sound or 'auto',
        text = face.text ~= nil and face.text or segment.label or '',
        show_text = face.show_text ~= false,
        icon = face.icon or 'auto',
        icon_size = tonumber(face.icon_size) or 100,
        outline = face.outline or 'wheel',
        outline_color = face.outline_color or '',
        ink = face.ink or '',
        color = segment.color or '',
        stock = tonumber(segment.stock),
        day_most = tonumber(segment.day_most) or 0,
    }

    local fill = noFill()

    for key, value in pairs(type(face.fill) == 'table' and face.fill or {}) do fill[key] = value end

    slot.fill = fill

    return slot
end

local function blank(value)
    return type(value) ~= 'string' or not value:match('%S')
end

function LK.segmentOf(slot, vehicleName)
    slot = type(slot) == 'table' and slot or {}

    local kind = KIND[slot.kind] and slot.kind or 'nothing'
    local amount = math.max(0, math.floor(tonumber(slot.amount) or 0))
    local value = math.max(0, math.floor(tonumber(slot.value) or 0))
    local prize

    if kind == 'cash' then
        prize = { kind = 'money', amount = amount, account = blank(slot.account) and 'shared' or slot.account }
    elseif kind == 'chips' then
        prize = { kind = 'chips', amount = amount }
    elseif kind == 'item' then
        prize = { kind = 'item', item = slot.item, count = math.max(1, amount), value = value }
    elseif kind == 'vehicle' then
        prize = { kind = 'vehicle', model = slot.model, value = value }
    elseif kind == 'mystery' then
        prize = { kind = 'mystery', box = decoded(slot.box) }
    elseif kind == 'export' then
        prize = { kind = 'export', resource = slot.resource, export = slot.export, args = not blank(slot.args) and slot.args or nil, worth = tonumber(slot.worth) }
    elseif kind == 'event' then
        prize = { kind = 'event', event = slot.event, args = not blank(slot.args) and slot.args or nil, worth = tonumber(slot.worth) }
    elseif kind == 'service' then
        prize = {
            kind = 'service', name = slot.service, desc = not blank(slot.about) and slot.about or nil,
            redeem = not blank(slot.redeem) and slot.redeem or nil, image = not blank(slot.image) and slot.image or nil,
            ref = not blank(slot.ref) and slot.ref or nil, worth = tonumber(slot.worth),
        }
    else
        prize = { kind = kind }
    end

    local named = { kind = kind, amount = amount, item = slot.item, model = slot.model, service = slot.service }
    local label = not blank(slot.text) and slot.text or LK.prizeName(named, vehicleName)
    local fill = LK.activeFill(slot.fill, slot.color)

    local stock, dayMost = tonumber(slot.stock), tonumber(slot.day_most) or 0
    local runsOut = kind ~= 'nothing' and kind ~= 'respin'

    return {
        label = tostring(label):sub(1, 24),
        weight = math.max(0, math.floor(tonumber(slot.weight) or 0)),
        stock = runsOut and stock and math.max(0, math.floor(stock)) or nil,
        day_most = runsOut and dayMost >= 1 and math.floor(dayMost) or nil,
        prize = prize,
        face = {
            text = type(slot.text) == 'string' and slot.text or '',
            show_text = slot.show_text ~= false,
            icon = type(slot.icon) == 'string' and slot.icon or 'auto',
            icon_size = tonumber(slot.icon_size) or 100,
            outline = type(slot.outline) == 'string' and slot.outline or 'wheel',
            outline_color = type(slot.outline_color) == 'string' and slot.outline_color or '',
            fill = fill and fill.type ~= 'none' and fill or nil,
            ink = type(slot.ink) == 'string' and slot.ink or '',
            sound = type(slot.sound) == 'string' and slot.sound or 'auto',
        },
    }
end

local FACE_KEYS = { 'hub_logo', 'logo_size', 'hub_text', 'logo' }

for _, key in ipairs(LK.LOOK_KEYS) do FACE_KEYS[#FACE_KEYS + 1] = key end

LK.FACE_KEYS = FACE_KEYS

function LK.rowOf(wheel)
    local row = {}

    for key, value in pairs(WHEEL) do row[key] = value end

    local look = type(wheel.lucky) == 'table' and wheel.lucky or {}

    for _, key in ipairs(FACE_KEYS) do
        if look[key] ~= nil then row[key] = look[key] end
    end

    for _, key in ipairs(SHOWCASE_FILLS) do row[key] = filled(look[key]) end

    row.fill_mode = look.fill_mode or namedMode(look)
    row.label = wheel.label or row.label
    row.enabled = wheel.off ~= true
    row.type = 'lucky'
    row.boost = wheel.boost == true
    row.every = tonumber(wheel.every) or 0
    row.daily = wheel.daily == true
    row.paid = (tonumber(wheel.price) or 0) > 0
    row.price = (tonumber(wheel.price) or 0) > 0 and wheel.price or WHEEL.price
    row.account = wheel.pay or 'chips'

    if wheel.pay == 'item' then
        row.price = WHEEL.price
        row.pay_item = type(wheel.pay_item) == 'string' and wheel.pay_item ~= '' and wheel.pay_item or nil
        row.pay_count = math.max(1, math.floor(tonumber(wheel.price) or 1))
    end

    row.limit = math.max(0, math.floor(tonumber(wheel.limit) or 0))
    row.garage = type(wheel.garage) == 'string' and wheel.garage or ''
    row.more = row.limit > 0 or row.garage ~= '' or row.boost
    row.blip = type(wheel.blip) == 'table'
    row.blip_sprite = wheel.blip and wheel.blip.sprite or WHEEL.blip_sprite
    row.blip_color = wheel.blip and wheel.blip.color or WHEEL.blip_color
    row.slots = {}

    for index, segment in ipairs(wheel.segments or {}) do row.slots[index] = LK.slotOf(segment) end

    if not row.paid or wheel.pay == 'item' then
        local fair = LK.fairPrice(row.slots, row.boost) or WHEEL.price

        if paysChips(row) then LK.pricedIn(row, fair) else row.price = fair end
    end

    return row
end

function LK.defOf(row, was, vehicleName)
    was = type(was) == 'table' and was or {}

    local def = {}

    for _, field in ipairs(casino.wheel.LOOK_FIELDS) do def[field] = was[field] end

    def.type = 'lucky'
    def.label = blank(row.label) and (was.label or casino.wheel.DEFAULT_NAME or 'Lucky Wheel') or row.label
    def.price = row.paid == true and math.max(0, math.floor(tonumber(row.price) or 0)) or 0
    def.pay = row.account == 'cash' and 'cash' or row.account == 'bank' and 'bank' or row.account == 'item' and 'item' or 'chips'

    if def.pay == 'item' then
        def.price = row.paid == true and math.max(1, math.floor(tonumber(row.pay_count) or 1)) or 0
        def.pay_item = row.pay_item
    end

    def.limit = math.max(0, math.floor(tonumber(row.limit) or 0))
    def.garage = type(row.garage) == 'string' and row.garage or ''
    def.daily = row.daily == true
    def.every = math.max(0, math.floor(tonumber(row.every) or 0))
    def.boost = row.boost == true
    def.off = row.enabled == false
    def.blip = row.blip == true and { sprite = tonumber(row.blip_sprite) or WHEEL.blip_sprite, color = tonumber(row.blip_color) or WHEEL.blip_color } or nil

    local lucky = {}

    for _, key in ipairs(FACE_KEYS) do lucky[key] = row[key] end

    def.lucky = lucky
    def.segments = {}

    for index, slot in ipairs(type(row.slots) == 'table' and row.slots or {}) do def.segments[index] = LK.segmentOf(slot, vehicleName) end

    return def
end

function LK.faceOf(wheel)
    local rows = {}
    local segments, lucky = wheel and wheel.segments or {}, type(wheel and wheel.lucky) == 'table' and wheel.lucky or {}

    if wheel and wheel.biz then segments, lucky = LK.hostsOnly(segments, lucky) end

    for index, segment in ipairs(segments) do rows[index] = LK.slotOf(segment) end

    local list, total = LK.segments(rows)
    local look = LK.look(lucky)

    for index, segment in ipairs(wheel and wheel.segments or {}) do
        if list[index] and type(segment) == 'table' and segment.gone then list[index].gone = true end
    end

    look.shares = wheel and wheel.lucky and wheel.lucky.slot_width == 'chance' and LK.shares(list) or nil

    return list, total, look
end

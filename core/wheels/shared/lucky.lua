casino = casino or {}

casino.lucky = casino.lucky or {}

local LK = casino.lucky

function LK.L(key, vars)
    local text = lang and lang.strings and lang.strings['lucky_' .. key] or key

    if vars then
        text = text:gsub('{(%w+)}', function(name)
            local value = vars[name]

            return value ~= nil and tostring(value) or nil
        end)
    end

    return text
end

function LK.templateName(id, help)
    local key = 'lucky_template_' .. tostring(id) .. (help and '_help' or '')
    local text = lang and lang.strings and lang.strings[key]

    if text and help and text:find('%s', 1, true) and lang.money then return lang:get(key, lang.money(100), lang.money(10000)) end
    if text then return text end

    for _, preset in ipairs(LK.PRESETS or {}) do
        if preset.id == id then
            local own = help and preset.help or preset.name

            if type(own) == 'string' and own ~= '' then return own end
        end
    end

    if help then return '' end

    return (tostring(id):gsub('_', ' '):gsub('^%l', string.upper))
end

function LK.hubText(words)
    if words == nil or words == LK.HUB_TEXT then return lang and lang.strings and lang.strings.lucky_title or LK.HUB_TEXT end

    return words
end

function LK.templateHub(id, words)
    local said = lang and lang.strings and lang.strings['lucky_template_' .. tostring(id) .. '_hub']

    if not said or type(words) ~= 'string' then return words end

    for _, list in ipairs({ LK.PRESETS or {}, LK.SHOWCASE or {} }) do
        for _, preset in ipairs(list) do
            if preset.id == id then
                local own = preset.hub_text or (preset.look and preset.look.hub_text) or (preset.wheel and preset.wheel.hub_text)

                return own == words and said or words
            end
        end
    end

    return words
end

local TEMPLATE_WORDS = {
    text = { Beer = 'wheel_ready_beer', Water = 'wheel_ready_water' },
    service = { ['Bottle Service'] = 'wheel_service_bottle' },
    about = { ['A bottle of champagne brought to your table at the Belladonna.'] = 'wheel_service_bottle_about' },
    redeem = { ['Show this receipt to the Belladonna staff at the bar or the cage.'] = 'wheel_service_bottle_redeem' },
}

function LK.templateWords(slots)
    local strings = lang and lang.strings

    if type(slots) ~= 'table' or type(strings) ~= 'table' then return slots end

    for _, entry in ipairs(slots) do
        if type(entry) == 'table' then
            for column, words in pairs(TEMPLATE_WORDS) do
                local key = type(entry[column]) == 'string' and words[entry[column]] or nil

                if key and type(strings[key]) == 'string' then entry[column] = strings[key] end
            end
        end
    end

    return slots
end

LK.TXD = 'gg_luckywheel'
LK.STAND = 'gg_lw_stand_%02d'
LK.WHEEL = 'gg_lw_wheel_%02d'
LK.RING = 'gg_lw_ring_%02d'
LK.POINTER = 'gg_lw_pointer_%02d'
LK.FACE_TEXTURE = 'gg_lw_face_%02d'
LK.POOL = 8

LK.FACE_SIZE = { 2048, 1536 }

LK.HUB = vec3(0.0, 0.0087, 1.5079)

LK.PIVOT = vec3(0.0, -0.231, 2.944)
LK.SWING = { PEGS = 1.174, LENGTH = 0.296, CLEAR = 0.0264, SPRING = 900.0, DAMP = 21.0, FLING = 300.0, MAX = 60.0 }

LK.MIN_SLOTS = 1
LK.MAX_SLOTS = 50

LK.PREVIEW = {
    model = LK.STAND:format(0),
    title = 'Place Prize Wheel',
    freecam = true,
    with = {
        { model = LK.WHEEL:format(0), offset = { LK.HUB.x, LK.HUB.y, LK.HUB.z } },
        { model = LK.RING:format(20), offset = { LK.HUB.x, LK.HUB.y, LK.HUB.z } },
        { model = LK.POINTER:format(0), offset = { LK.PIVOT.x, LK.PIVOT.y, LK.PIVOT.z } },
    },
}

LK.LOOK = { a = '#4a7699', b = '#658096', ink = '#eef1f5', upper = true }

LK.DESIGNS = {
    { value = 'classic', label = 'Classic', a = '#4a7699', b = '#658096', ink = '#eef1f5', light = '#eef1f5', dark = '#1b2430', band = 'shade' },
    { value = 'diamond', label = 'Diamond', a = '#e9e5df', b = '#1a191c', ink = 'auto', light = '#e8c777', dark = '#231c12', band = 'gold' },
    { value = 'highroller', label = 'High Roller', a = '#1d6b45', b = '#221a15', ink = '#ead08c', light = '#ead08c', dark = '#1a1411', band = 'brass' },
    { value = 'gold', label = 'Gold', a = '#c8a04a', b = '#19181a', ink = 'auto', light = '#efd38e', dark = '#2a200f', band = 'gold' },
    { value = 'royal', label = 'Royal', a = '#5d2b8a', b = '#3b1b5e', ink = '#f1d58f', light = '#f1d58f', dark = '#241036', band = 'gold' },
    { value = 'oak', label = 'Oak', a = '#9a6634', b = '#6a4421', ink = '#f6e7c8', light = '#f6e7c8', dark = '#2a1a0b', band = 'walnut' },
    { value = 'neon', label = 'Neon', a = '#ff2bd6', b = '#22e1ff', ink = 'slot', light = '#ffffff', dark = '#07070c', band = 'neon' },
    { value = 'carnival', label = 'Carnival', a = '#d42c2c', b = '#f2e4c2', ink = 'auto', light = '#fff6e0', dark = '#7a1414', band = 'gold' },
    { value = 'ice', label = 'Ice', a = '#eef3f8', b = '#cfdeeb', ink = 'auto', light = '#eef3f8', dark = '#1f3b5c', band = 'chrome' },
    { value = 'picture', label = 'Picture', a = '#0d1117', b = '#283039', ink = '#ffffff', light = '#ffffff', dark = '#0d1117', band = 'chrome' },
}

LK.DESIGN = {}

for _, design in ipairs(LK.DESIGNS) do LK.DESIGN[design.value] = design end

LK.FILL_TYPES = { 'none', 'color', 'material', 'gradient', 'picture' }
LK.MATERIALS = { 'lacquer', 'marble', 'onyx', 'felt', 'leather', 'brushed', 'granite', 'wood', 'carpet' }
LK.GRADIENTS = { 'radial', 'across', 'linear' }
LK.PICTURE_FITS = { 'wheel', 'slot', 'tile' }

LK.MATERIAL_TINTS = {
    lacquer = '', marble = '#e9e5df', onyx = '#1a191c', felt = '#1d6b45', leather = '#6b4128',
    brushed = '#c8a04a', granite = '#3b3838', wood = '#9a6634', carpet = '#5d2b8a',
}

LK.NO_FILL = {
    type = 'none', color = '', color2 = '', map = 'marble', style = 'radial', angle = 90,
    picture = '', fit = 'wheel', opacity = 100, dim = 0,
}

LK.DIM_MAX = 80
LK.PICTURE_MAX = 4096
LK.PICTURE_LINKS = 8

LK.BACK_PANELS = { 0, 100, 40 }

LK.BRIGHTNESS = { 30, 100, 100 }

LK.BANDS = { 'design', 'chrome', 'gold', 'brass', 'walnut', 'shade', 'neon', 'color', 'back' }
LK.RIMS = { 'design', 'chrome', 'gold', 'brass', 'walnut', 'neon', 'color' }

LK.SIZES = { icon = { 30, 250 }, slot = { 30, 300 }, logo = { 40, 180 } }
LK.OUTLINES = { 'none', 'thin', 'medium', 'thick' }

LK.FRAME_FINISHES = { 'steel', 'silver', 'gold', 'brass', 'blackchrome', 'holo', 'galaxy', 'marble', 'walnut' }
LK.FRAME_PATTERNS = { 'none', 'carbon', 'titanium', 'flake', 'python' }
LK.BAND_FRAME = { shade = 'steel', chrome = 'silver', gold = 'gold', brass = 'brass', walnut = 'walnut', neon = 'blackchrome' }

LK.PAINTS = {
    { value = 'black', label = 'Black', color = '#16171a' },
    { value = 'white', label = 'White', color = '#e2e6ea' },
    { value = 'graphite', label = 'Graphite', color = '#52565e' },
    { value = 'red', label = 'Red', color = '#9e1218' },
    { value = 'orange', label = 'Orange', color = '#de6212' },
    { value = 'yellow', label = 'Yellow', color = '#e8ba1a' },
    { value = 'green', label = 'Green', color = '#146036' },
    { value = 'teal', label = 'Teal', color = '#107a7a' },
    { value = 'blue', label = 'Blue', color = '#163c9c' },
    { value = 'purple', label = 'Purple', color = '#5c249a' },
    { value = 'pink', label = 'Pink', color = '#e862a2' },
}

LK.GLOWS = {
    { value = 'white', label = 'White', color = '#ffffff' },
    { value = 'warm', label = 'Warm', color = '#ffd68a' },
    { value = 'red', label = 'Red', color = '#ff202c' },
    { value = 'orange', label = 'Orange', color = '#ff7a18' },
    { value = 'green', label = 'Green', color = '#2cff60' },
    { value = 'cyan', label = 'Cyan', color = '#00e2ff' },
    { value = 'blue', label = 'Blue', color = '#2254ff' },
    { value = 'purple', label = 'Purple', color = '#a240ff' },
    { value = 'pink', label = 'Pink', color = '#ff40ac' },
}

LK.FADES = {
    { value = 'ls', label = 'LS Glow', a = '#00d6ff', b = '#ac40ff' },
    { value = 'sunset', label = 'Sunset', a = '#ff7618', b = '#ff288c' },
    { value = 'ocean', label = 'Ocean', a = '#00e8ff', b = '#1438ff' },
    { value = 'neon', label = 'Neon', a = '#ff28c8', b = '#00e8ff' },
    { value = 'aurora', label = 'Aurora', a = '#28ff8c', b = '#963cff' },
    { value = 'fire', label = 'Fire', a = '#ff1c14', b = '#ffc81e' },
    { value = 'vapor', label = 'Vapor', a = '#ff6ec8', b = '#6e5aff' },
}

LK.FADE_RUNS = { 'round', 'across' }

LK.LIGHT_STOCK = '#d6d6d6'
LK.LIGHT_WARM = '#ffd68a'

LK.PAINT, LK.GLOW, LK.FADE = {}, {}, {}

for _, paint in ipairs(LK.PAINTS) do LK.PAINT[paint.value] = paint end
for _, glow in ipairs(LK.GLOWS) do LK.GLOW[glow.value] = glow end
for _, fade in ipairs(LK.FADES) do LK.FADE[fade.value] = fade end

LK.FONTS = {
    { value = 'poppins', label = 'Poppins', family = 'Poppins', weight = 600, file = 'web/wheel/fonts/poppins-600.woff2' },
    { value = 'barlow', label = 'Barlow Condensed', family = 'Barlow Condensed', weight = 700, file = 'web/wheel/fonts/barlow-condensed-700.woff2' },
    { value = 'inter', label = 'Inter', family = 'Inter', weight = 800, file = 'web/wheel/fonts/inter-800.woff2' },
    { value = 'dmsans', label = 'DM Sans', family = 'DM Sans', weight = 700, file = 'web/wheel/fonts/dm-sans.woff2' },
    { value = 'manrope', label = 'Manrope', family = 'Manrope', weight = 800, file = 'web/wheel/fonts/manrope.woff2' },
    { value = 'mono', label = 'Roboto Mono', family = 'Roboto Mono', weight = 700, file = 'web/wheel/fonts/roboto-mono.woff2' },
    { value = 'impact', label = 'Impact', family = 'Impact', weight = 400 },
    { value = 'arialblack', label = 'Arial Black', family = 'Arial Black', weight = 900 },
    { value = 'bahnschrift', label = 'Bahnschrift', family = 'Bahnschrift', weight = 700 },
    { value = 'segoeblack', label = 'Segoe Black', family = 'Segoe UI', weight = 900 },
    { value = 'franklin', label = 'Franklin Gothic', family = 'Franklin Gothic Medium', weight = 400 },
    { value = 'trebuchet', label = 'Trebuchet', family = 'Trebuchet MS', weight = 700 },
    { value = 'georgia', label = 'Georgia', family = 'Georgia', weight = 700 },
    { value = 'palatino', label = 'Palatino', family = 'Palatino Linotype', weight = 700 },
    { value = 'courier', label = 'Courier', family = 'Courier New', weight = 700 },
    { value = 'script', label = 'Segoe Script', family = 'Segoe Script', weight = 700 },
    { value = 'inkfree', label = 'Ink Free', family = 'Ink Free', weight = 400 },
    { value = 'custom', label = 'Your own font', family = '', weight = 400 },
}

LK.FONT = {}

for _, font in ipairs(LK.FONTS) do LK.FONT[font.value] = font end

LK.HUB_LOGO = 'lib:clover'
LK.HUB_TEXT = 'Lucky Wheel'

LK.KIND_ICONS = {
    item = 'item',
    vehicle = 'vehicle',
    chips = 'pack:pack/chips_100.webp',
    mystery = 'lib:gift',
    respin = 'lib:rotate-right',
    export = 'lib:star',
    event = 'lib:star',
    nothing = 'lib:xmark',
    service = 'lib:bell-concierge',
}

LK.CASH_ICONS = {
    { 10000, 'pack:pack/money_jackpot.webp' },
    { 2500, 'pack:pack/money_pile.webp' },
    { 1000, 'pack:pack/money_bundles.webp' },
    { 250, 'pack:pack/money_bundle.webp' },
    { 0, 'pack:pack/money_bills.webp' },
}

LK.CHIP_ICONS = {
    { 10000, 'pack:pack/chips_10k.webp' },
    { 5000, 'pack:pack/chips_5k.webp' },
    { 1000, 'pack:pack/chips_1k.webp' },
    { 500, 'pack:pack/chips_500.webp' },
    { 100, 'pack:pack/chips_100.webp' },
    { 50, 'pack:pack/chips_50.webp' },
    { 0, 'pack:pack/chips_10.webp' },
}

LK.SPIN_MS = 8500

LK.PULL_MS = 0

LK.GRAB_MS = 505
LK.GRAB_DEG = 65.0
LK.GRAB_EASE = 2.0

LK.HAND_WAIT_MS = 1500

LK.AUTO_PULL_MS = 300

LK.MIN_SHARE = 0.02
LK.SLOT_WIDTHS = { 'even', 'chance' }

LK.HOLD_MS = 30000

LK.USE_RANGE = 1.6

LK.SERVER_RANGE = 4.0

LK.SPAWN_RANGE = 120.0
LK.DESPAWN_RANGE = 140.0

LK.ANIM = {
    male = 'anim_casino_a@amb@casino@games@lucky7wheel@male',
    female = 'anim_casino_a@amb@casino@games@lucky7wheel@female',
}

LK.CLIP = {
    enter = 'enter_to_armraisedidle',
    ready = 'armraisedidle',
    pull = 'armraisedidle_to_spinningidle_high',
    leave = 'exit_to_standing',
}

LK.REACT = {
    win = { { dict = LK.ANIM.male, female = LK.ANIM.female, clip = 'win', ms = -1 } },
    again = { { dict = 'anim@mp_player_intcelebrationmale@thumbs_up', female = 'anim@mp_player_intcelebrationfemale@thumbs_up', clip = 'thumbs_up', ms = 2600 } },
    lose = {
        { dict = 'gestures@m@standing@casual', female = 'gestures@f@standing@casual', clip = 'gesture_shrug_soft', ms = -1 },
        { dict = 'gestures@m@standing@casual', female = 'gestures@f@standing@casual', clip = 'gesture_head_no', ms = -1 },
    },
}

LK.BIG_CHANCE = 0.06
LK.HUGE_CHANCE = 0.015

LK.SOUNDS = 'dlc_vw_casino_lucky_wheel_sounds'
LK.AUDIO_BANK = 'DLC_VINEWOOD/CASINO_GENERAL'

LK.WIN_SOUNDS = {
    { value = 'auto', label = 'Auto' },
    { value = 'Win_Cash', label = 'Cash' },
    { value = 'Win_Chips', label = 'Chips' },
    { value = 'Win_RP', label = 'RP' },
    { value = 'Win_Clothes', label = 'Clothes' },
    { value = 'Win_Car', label = 'Car' },
    { value = 'Win_Big', label = 'Big Win' },
    { value = 'Win_Huge', label = 'Huge Win' },
    { value = 'none', label = 'None' },
}

LK.AUTO_SOUND = {
    cash = 'Win_Cash',
    money = 'Win_Cash',
    chips = 'Win_Chips',
    item = 'Win',
    service = 'Win',
    vehicle = 'Win_Car',
    mystery = 'Win',
    respin = 'Win',
    export = 'Win',
    event = 'Win',
}

LK.PLAY_SOUND = {
    Win_Big = 'Win',
    Win_Huge = 'Win_Car',
    Win_RP = 'Win',
}

LK.GAME_SOUNDS = { Win = true, Win_Car = true, Win_Cash = true, Win_Chips = true, Win_Clothes = true }

LK.JOIN_QUIET_MS = 600

function LK.grouped(amount)
    local whole = tostring(math.floor(tonumber(amount) or 0))

    return (whole:reverse():gsub('(%d%d%d)', '%1,'):reverse():gsub('^,', ''))
end

function LK.money(amount)
    return gg.util.formatMoney(math.floor(tonumber(amount) or 0))
end

function LK.duration(seconds)
    seconds = math.max(0, math.floor(tonumber(seconds) or 0))

    local hours = seconds // 3600
    local minutes = math.max(1, math.ceil((seconds % 3600) / 60))

    if minutes == 60 then hours, minutes = hours + 1, 0 end
    if hours > 0 then return lang:get('lucky_duration_hours', hours, minutes) end

    return lang:get('lucky_duration_minutes', minutes)
end

function LK.shares(segments)
    local count, total = #segments, 0

    for _, slot in ipairs(segments) do total = total + math.max(0, tonumber(slot.weight) or 0) end

    local shares, sum = {}, 0

    for index, slot in ipairs(segments) do
        local share = total > 0 and math.max(0, tonumber(slot.weight) or 0) / total or 1 / count

        shares[index] = math.max(LK.MIN_SHARE, share)
        sum = sum + shares[index]
    end

    for index = 1, count do shares[index] = shares[index] / sum end

    return shares
end

function LK.spans(shares)
    local spans, at = {}, -(shares[1] or 1) * 180.0

    for index, share in ipairs(shares) do
        local width = share * 360.0

        spans[index] = { from = at, mid = at + width / 2, width = width }
        at = at + width
    end

    return spans
end

function LK.fold(roll)
    return ((roll + 180.0) % 360.0) - 180.0
end

function LK.turned(ms, travel)
    local grab, deg, ease = LK.GRAB_MS, LK.GRAB_DEG, LK.GRAB_EASE

    if ms <= 0 then return 0.0, 0.0 end

    if ms < grab then
        local u = ms / grab

        return deg * u ^ ease, u ^ (ease - 1.0)
    end

    local coast = LK.SPIN_MS - grab
    local rest = travel - deg
    local power = (deg * ease / grab) * coast / rest
    local left = 1.0 - math.min(1.0, (ms - grab) / coast)

    return deg + rest * (1.0 - left ^ power), left ^ (power - 1.0)
end

function LK.offset(wheel, x, y, z)
    local h = math.rad(wheel.heading)
    local c, s = math.cos(h), math.sin(h)

    return vec3(wheel.x + x * c - y * s, wheel.y + x * s + y * c, wheel.z + z)
end

function LK.base(wheel)
    return vec3(wheel.x, wheel.y, wheel.z)
end

function LK.hub(wheel)
    return LK.offset(wheel, LK.HUB.x, LK.HUB.y, LK.HUB.z)
end

function LK.front(wheel, distance)
    return LK.offset(wheel, 0.0, -(distance or 1.0), 0.0)
end

function LK.draw(segments, total)
    if not segments or (total or 0) <= 0 then return nil end

    local roll = math.random() * total

    for index = 1, #segments do
        local weight = segments[index].weight

        if weight > 0 then
            if roll < weight then return index end

            roll = roll - weight
        end
    end

    for index = #segments, 1, -1 do
        if segments[index].weight > 0 then return index end
    end

    return nil
end

local function itemLabel(name)
    local ok, label = pcall(function() return gg.items.label(name) end)
    return ok and type(label) == 'string' and label ~= '' and label or name
end

function LK.prizeName(slot, vehicleName)
    if type(slot) ~= 'table' then return '' end

    local byModel = slot.kind == 'vehicle' and vehicleName and type(slot.model) == 'string' and slot.text == slot.model

    if type(slot.text) == 'string' and slot.text:match('%S') and not byModel then return slot.text end

    local kind = slot.kind

    if kind == 'cash' then return LK.money(slot.amount or 0) end
    if kind == 'chips' then return LK.L(tonumber(slot.amount) == 1 and 'auto_chip' or 'auto_chips', { amount = LK.grouped(slot.amount or 0) }) end

    if kind == 'item' then
        local name = slot.item and itemLabel(slot.item) or LK.L('auto_item_unset')
        local count = math.max(1, math.floor(tonumber(slot.amount) or 1))

        return count > 1 and LK.L('auto_item', { count = count, item = name }) or name
    end

    if kind == 'vehicle' then
        if not slot.model then return LK.L('auto_vehicle') end

        return vehicleName and vehicleName(slot.model) or slot.model
    end

    if kind == 'service' and type(slot.service) == 'string' and slot.service:match('%S') then return slot.service end

    return LK.L('auto_' .. tostring(kind))
end

function LK.faceText(slot, vehicleName)
    if type(slot) ~= 'table' or slot.show_text == false then return '' end

    return LK.prizeName(slot, vehicleName)
end

function LK.faceIcon(slot)
    if type(slot) ~= 'table' then return '' end

    local icon = slot.icon

    if type(icon) == 'string' and icon ~= 'auto' then return icon end

    local steps = slot.kind == 'cash' and LK.CASH_ICONS or slot.kind == 'chips' and LK.CHIP_ICONS or nil

    if steps then
        local amount = tonumber(slot.amount) or 0

        for _, step in ipairs(steps) do
            if amount >= step[1] then return step[2] end
        end
    end

    if slot.kind == 'service' and type(slot.image) == 'string' and slot.image ~= '' then return slot.image end

    local auto = LK.KIND_ICONS[slot.kind]

    if auto == 'item' then return slot.item and ('item:' .. slot.item) or 'lib:box' end
    if auto == 'vehicle' then return slot.model and ('vehicle:' .. slot.model) or 'lib:car-side' end

    return auto or ''
end

LK.LOOK_KEYS = {
    'design', 'picture', 'color_a', 'color_b', 'ink', 'upper', 'fill_mode', 'fill_all', 'fill_a', 'fill_b',
    'back', 'back_panels', 'brightness', 'band', 'band_color', 'hub_fill', 'hub_rim', 'rim_color', 'hub_ink', 'font', 'font_url',
    'amount_font', 'slot_width', 'icon_size', 'outline', 'outline_color', 'outline_words',
    'frame', 'frame_paint', 'frame_color', 'frame_color2', 'frame_runs', 'frame_angle', 'frame_pattern',
    'lights', 'lights_color', 'lights_color2', 'lights_runs', 'lights_angle',
    'motion', 'motion_speed', 'motion_opacity', 'motion_color',
    'chase', 'chase_speed', 'chase_color',
}

LK.MOTIONS = { 'none', 'sunburst', 'rings', 'swirl', 'sparkle', 'rays' }
LK.MOTION_SPEED = { 1, 100, 30 }
LK.MOTION_OPACITY = { 5, 100, 35 }

local MOTION = {}

for _, id in ipairs(LK.MOTIONS) do MOTION[id] = true end

local function within(value, range)
    value = tonumber(value)

    if not value or value ~= value then return range[3] end

    return math.max(range[1], math.min(range[2], math.floor(value + 0.5)))
end

function LK.motionOf(row)
    row = type(row) == 'table' and row or {}

    local style = MOTION[row.motion] and row.motion or 'none'

    if style == 'none' then return nil end

    local tint = type(row.motion_color) == 'string' and row.motion_color:match('^#%x%x%x%x%x%x$') and row.motion_color:lower() or nil

    return { style = style, speed = within(row.motion_speed, LK.MOTION_SPEED), opacity = within(row.motion_opacity, LK.MOTION_OPACITY), color = tint }
end

LK.CHASE_SPEED = { 1, 10, 3 }

local CHASE_WHITE = '#ffffff'

local function hexOf(value)
    return type(value) == 'string' and value:match('^#%x%x%x%x%x%x$') and value:lower() or nil
end

function LK.chaseOf(row, lights)
    row = type(row) == 'table' and row or {}

    if row.chase == false then return nil end

    local tint = hexOf(row.chase_color)

    if not tint and type(lights) == 'table' and (lights.kind == 'solid' or lights.kind == 'round' or lights.kind == 'across') then
        tint = hexOf(lights.a)
        if tint == LK.LIGHT_STOCK then tint = nil end
    end

    return { speed = within(row.chase_speed, LK.CHASE_SPEED), color = tint or CHASE_WHITE }
end

LK.LOGO_FITS = { 'fit', 'fill' }
LK.LOGO_ZOOM = { 25, 400, 100 }
LK.LOGO_SHIFT = { -50, 50, 0 }

function LK.cropOf(text)
    if type(text) ~= 'string' then return nil end

    local l, t, r, b = text:match('^%s*([%d%.]+)%s*,%s*([%d%.]+)%s*,%s*([%d%.]+)%s*,%s*([%d%.]+)%s*$')

    l, t, r, b = tonumber(l), tonumber(t), tonumber(r), tonumber(b)

    if not (l and t and r and b) then return nil end
    if l < 0 or t < 0 or r > 1 or b > 1 or r - l < 0.02 or b - t < 0.02 then return nil end
    if l == 0 and t == 0 and r == 1 and b == 1 then return nil end

    return { l = l, t = t, r = r, b = b }
end

function LK.cropText(crop)
    if type(crop) ~= 'table' then return '' end

    local text = ('%.4f,%.4f,%.4f,%.4f'):format(crop.l or 0, crop.t or 0, crop.r or 1, crop.b or 1)

    return LK.cropOf(text) and text or ''
end

function LK.logoOf(value)
    value = type(value) == 'table' and value or {}

    local crop = LK.cropOf(value.crop)

    return {
        fit = value.fit == 'fill' and 'fill' or 'fit',
        zoom = within(value.zoom, LK.LOGO_ZOOM),
        x = within(value.x, LK.LOGO_SHIFT),
        y = within(value.y, LK.LOGO_SHIFT),
        crop = crop and LK.cropText(crop) or '',
    }
end

LK.PACK = {
    { id = 'money', label = 'Money', icon = 'fa-sack-dollar', items = {
        { id = 'money_bills', label = 'Banknotes', file = 'pack/money_bills.webp' },
        { id = 'money_bundle', label = 'Cash Bundle', file = 'pack/money_bundle.webp' },
        { id = 'money_bundles', label = 'Cash Bundles', file = 'pack/money_bundles.webp' },
        { id = 'money_pile', label = 'Cash Heap', file = 'pack/money_pile.webp' },
        { id = 'money_jackpot', label = 'Cash Pyramid', file = 'pack/money_jackpot.webp' },
        { id = 'coin', label = 'Gold Coin', file = 'show/coin.webp', moving = true },
        { id = 'cash_stack', label = 'Cash Stack', file = 'pack/cash_stack.webp', moving = true },
        { id = 'cash_pile', label = 'Cash Pile', file = 'pack/cash_pile.webp' },
        { id = 'cash_roll', label = 'Cash Roll', file = 'pack/cash_roll.webp' },
        { id = 'note_fan', label = 'Banknote Fan', file = 'pack/note_fan.webp' },
        { id = 'money_bag', label = 'Money Bag', file = 'pack/money_bag.webp', moving = true },
        { id = 'cash_case', label = 'Briefcase of Cash', file = 'pack/cash_case.webp' },
        { id = 'gold_bar', label = 'Gold Bar', file = 'pack/gold_bar.webp', moving = true },
        { id = 'gold_stack', label = 'Gold Bars', file = 'pack/gold_stack.webp' },
        { id = 'coin_pile', label = 'Coin Pile', file = 'pack/coin_pile.webp' },
    } },
    { id = 'casino', label = 'Casino', icon = 'fa-dice', items = {
        { id = 'chip', label = 'Casino Chip', file = 'show/chip.webp', moving = true },
        { id = 'dice', label = 'Dice', file = 'show/dice.webp', moving = true },
        { id = 'chips_10', label = '$10 Chips', file = 'pack/chips_10.webp' },
        { id = 'chips_50', label = '$50 Chips', file = 'pack/chips_50.webp' },
        { id = 'chips_100', label = '$100 Chips', file = 'pack/chips_100.webp' },
        { id = 'chips_500', label = '$500 Chips', file = 'pack/chips_500.webp' },
        { id = 'chips_1k', label = '$1K Chips', file = 'pack/chips_1k.webp' },
        { id = 'chips_5k', label = '$5K Chips', file = 'pack/chips_5k.webp' },
        { id = 'chips_10k', label = '$10K Chips', file = 'pack/chips_10k.webp' },
        { id = 'chip_stacks', label = 'Chip Stacks', file = 'pack/chip_stacks.webp' },
        { id = 'chip_pile', label = 'Chip Pile', file = 'pack/chip_pile.webp' },
        { id = 'card_fan', label = 'Royal Flush', file = 'pack/card_fan.webp' },
        { id = 'slot_777', label = 'Triple Seven', file = 'pack/slot_777.webp' },
        { id = 'casino_token', label = 'Casino Token', file = 'pack/casino_token.webp' },
        { id = 'vip_card', label = 'VIP Card', file = 'pack/vip_card.webp' },
        { id = 'champagne', label = 'Champagne', file = 'pack/champagne.webp' },
    } },
    { id = 'valuables', label = 'Valuables', icon = 'fa-gem', items = {
        { id = 'diamond', label = 'Diamond', file = 'show/diamond.webp', moving = true },
        { id = 'pink_diamond', label = 'Pink Diamond', file = 'pack/pink_diamond.webp' },
        { id = 'ruby_necklace', label = 'Ruby Necklace', file = 'pack/ruby_necklace.webp' },
        { id = 'gold_chain', label = 'Gold Chain', file = 'pack/gold_chain.webp' },
        { id = 'gold_watch', label = 'Gold Watch', file = 'pack/gold_watch.webp' },
        { id = 'gold_bracelet', label = 'Gold Bracelet', file = 'pack/gold_bracelet.webp' },
        { id = 'gold_ring', label = 'Ruby Ring', file = 'pack/gold_ring.webp' },
        { id = 'panther', label = 'Panther Statue', file = 'pack/panther.webp' },
        { id = 'golden_egg', label = 'Jewelled Egg', file = 'pack/golden_egg.webp' },
        { id = 'tequila', label = 'Tequila', file = 'pack/tequila.webp' },
        { id = 'bearer_bonds', label = 'Bearer Bonds', file = 'pack/bearer_bonds.webp' },
    } },
    { id = 'cars', label = 'Cars', icon = 'fa-car', items = {
        { id = 'car_key', label = 'Car Key', file = 'pack/car_key.webp', moving = true },
        { id = 'supercar', label = 'Supercar', file = 'pack/supercar.webp' },
        { id = 'muscle_car', label = 'Muscle Car', file = 'pack/muscle_car.webp' },
        { id = 'motorbike', label = 'Motorbike', file = 'pack/motorbike.webp' },
        { id = 'sport_rim', label = 'Sport Rim', file = 'pack/sport_rim.webp' },
        { id = 'steering_wheel', label = 'Steering Wheel', file = 'pack/steering_wheel.webp' },
        { id = 'spare_key', label = 'Spare Key', file = 'pack/spare_key.webp' },
        { id = 'smart_key', label = 'Smart Key', file = 'pack/smart_key.webp' },
        { id = 'fuel_can', label = 'Fuel Can', file = 'pack/fuel_can.webp' },
    } },
    { id = 'gifts', label = 'Gifts & Mystery', icon = 'fa-gift', items = {
        { id = 'gift_box', label = 'Gift Box', file = 'pack/gift_box.webp', moving = true },
        { id = 'present', label = 'Present', file = 'pack/present.webp' },
        { id = 'mystery_box', label = 'Mystery Box', file = 'pack/mystery_box.webp', moving = true },
        { id = 'treasure_chest', label = 'Treasure Chest', file = 'pack/treasure_chest.webp' },
        { id = 'crate', label = 'Wooden Crate', file = 'pack/crate.webp' },
        { id = 'supply_crate', label = 'Supply Crate', file = 'pack/supply_crate.webp' },
        { id = 'loot_bag', label = 'Loot Bag', file = 'pack/loot_bag.webp' },
    } },
    { id = 'rewards', label = 'Rewards', icon = 'fa-trophy', items = {
        { id = 'crown', label = 'Crown', file = 'pack/crown.webp', moving = true },
        { id = 'trophy', label = 'Trophy', file = 'pack/trophy.webp', moving = true },
        { id = 'star_trophy', label = 'Star Trophy', file = 'pack/star_trophy.webp' },
        { id = 'medal', label = 'Medal', file = 'pack/medal.webp' },
        { id = 'star', label = 'Star', file = 'pack/star.webp' },
        { id = 'ticket', label = 'Ticket', file = 'pack/ticket.webp' },
        { id = 'x2', label = 'Double', file = 'pack/x2.webp' },
        { id = 'lightning', label = 'Lightning', file = 'pack/lightning.webp' },
        { id = 'nothing', label = 'Nothing', file = 'pack/nothing.webp' },
    } },
}

local SHOW = ('nui://%s/web/wheel/face/show/'):format(GetCurrentResourceName())

LK.PICTURES = {}

for index, picture in ipairs({
    { 'clouds', 'Purple Clouds' }, { 'galaxy', 'Galaxy' }, { 'waves', 'Black Waves' }, { 'gold', 'Liquid Gold' },
    { 'neon', 'Neon Grid' }, { 'fire', 'Inferno' }, { 'aurora', 'Aurora' }, { 'pool', 'Pool Water' },
}) do
    LK.PICTURES[index] = { value = SHOW .. picture[1] .. '.webp', label = picture[2], image = ('web/wheel/face/show/thumbs/%s.webp'):format(picture[1]) }
end

local function icon(file)
    return 'pack:show/' .. file
end

local function fill(kind, fields)
    local out = { type = kind }

    for key, value in pairs(fields or {}) do out[key] = value end

    return out
end

local JACKPOT = fill('gradient', { color = '#fff1b8', color2 = '#b8860b', style = 'radial' })

local NEON_GOLD = fill('color', { color = '#ffe600' })
local GALAXY_GOLD = '#ffe7a3'

local function pier(index)
    local along = -0.28 + (index - 1) * 3.0

    return { x = -1740.907 - 0.643 * along, y = -1103.767 - 0.766 * along, z = 12.02, heading = 50.0 }
end

LK.SHOWCASE = {
    {
        id = 'purple_cloud',
        label = 'Purple Cloud',
        coords = pier(1),
        design = 'picture',
        picture = SHOW .. 'clouds.webp',
        fill_a = fill('color', { color = '#3740ac' }),
        fill_b = fill('color', { color = '#111f33' }),
        ink = '#ff03f5',
        band = 'color',
        band_color = '#f658ff',
        hub_fill = fill('picture', { picture = SHOW .. 'clouds.webp' }),
        hub_rim = 'color',
        rim_color = '#f658ff',
        hub_ink = '#ffffff',
        hub_logo = 'lib:cloud',
        hub_text = 'Purple Cloud',
        font = 'barlow',
        slots = {
            { kind = 'vehicle', amount = 1, weight = 1, model = 'comet6', value = 100000, icon = icon('pc_car.png') },
            { kind = 'cash', amount = 2500, weight = 12, icon = icon('pc_coins.png') },
            { kind = 'cash', amount = 10000, weight = 5, icon = icon('pc_dollar.png') },
            { kind = 'mystery', amount = 0, weight = 5, icon = icon('pc_mystery.png') },
            { kind = 'cash', amount = 1000, weight = 14, icon = icon('pc_coins.png') },
            { kind = 'cash', amount = 25000, weight = 2, sound = 'Win_Big', icon = icon('pc_dollar.png') },
            { kind = 'cash', amount = 500, weight = 14, icon = icon('pc_coins.png') },
            { kind = 'cash', amount = 7500, weight = 7, icon = icon('pc_dollar.png') },
            { kind = 'mystery', amount = 0, weight = 5, icon = icon('pc_mystery.png') },
            { kind = 'cash', amount = 1500, weight = 12, icon = icon('pc_coins.png') },
            { kind = 'cash', amount = 50000, weight = 1, sound = 'Win_Huge', icon = icon('pc_dollar.png') },
            { kind = 'cash', amount = 5000, weight = 9, icon = icon('pc_dollar.png') },
        },
    },

    {
        id = 'high_roller',
        label = 'High Roller',
        coords = pier(2),
        design = 'highroller',
        fill_a = fill('material', { map = 'felt', color = '#1d6b45' }),
        fill_b = fill('material', { map = 'leather', color = '#3b2416' }),
        ink = '#ead08c',
        band = 'brass',
        hub_fill = fill('material', { map = 'felt', color = '#17462e' }),
        hub_rim = 'brass',
        hub_logo = icon('chip.webp'),
        hub_text = 'High Roller',
        font = 'georgia',
        slots = {
            { kind = 'chips', amount = 10000, weight = 1, sound = 'Win_Huge', text = '10,000', icon = icon('chip.webp'), fill = fill('material', { map = 'brushed', color = '#c8a04a' }), ink = '#2a200f' },
            { kind = 'chips', amount = 100, weight = 14, sound = 'Win_Chips', text = '100', icon = icon('chips.png') },
            { kind = 'chips', amount = 1000, weight = 6, sound = 'Win_Chips', text = '1,000', icon = icon('chip.webp') },
            { kind = 'chips', amount = 250, weight = 12, sound = 'Win_Chips', text = '250', icon = icon('chips.png') },
            { kind = 'chips', amount = 2500, weight = 3, sound = 'Win_Big', text = '2,500', icon = icon('chip.webp') },
            { kind = 'chips', amount = 100, weight = 14, sound = 'Win_Chips', text = '100', icon = icon('chips.png') },
            { kind = 'chips', amount = 500, weight = 9, sound = 'Win_Chips', text = '500', icon = icon('chips.png') },
            { kind = 'chips', amount = 250, weight = 12, sound = 'Win_Chips', text = '250', icon = icon('chips.png') },
            { kind = 'chips', amount = 5000, weight = 2, sound = 'Win_Big', text = '5,000', icon = icon('chip.webp') },
            { kind = 'chips', amount = 500, weight = 9, sound = 'Win_Chips', text = '500', icon = icon('chips.png') },
        },
    },

    {
        id = 'galaxy',
        label = 'Galaxy Jackpot',
        coords = pier(3),
        design = 'picture',
        picture = SHOW .. 'galaxy.webp',
        ink = '#ffffff',
        band = 'chrome',
        hub_fill = fill('picture', { picture = SHOW .. 'galaxy.webp' }),
        hub_rim = 'chrome',
        hub_logo = icon('diamond.webp'),
        hub_text = 'Jackpot',
        font = 'manrope',
        slots = {
            { kind = 'cash', amount = 250000, weight = 1, sound = 'Win_Huge', icon = icon('diamond.webp'), fill = JACKPOT, ink = '#2a1a00' },
            { kind = 'cash', amount = 1000, weight = 14, ink = GALAXY_GOLD },
            { kind = 'cash', amount = 5000, weight = 9, icon = icon('coin.webp'), ink = GALAXY_GOLD },
            { kind = 'mystery', amount = 0, weight = 5 },
            { kind = 'cash', amount = 2500, weight = 12, ink = GALAXY_GOLD },
            { kind = 'vehicle', amount = 1, weight = 1, model = 'zentorno', value = 150000 },
            { kind = 'cash', amount = 1500, weight = 13, ink = GALAXY_GOLD },
            { kind = 'cash', amount = 25000, weight = 2, sound = 'Win_Big', icon = icon('coin.webp'), ink = GALAXY_GOLD },
            { kind = 'cash', amount = 2000, weight = 12, ink = GALAXY_GOLD },
            { kind = 'cash', amount = 7500, weight = 7, icon = icon('coin.webp'), ink = GALAXY_GOLD },
            { kind = 'mystery', amount = 0, weight = 5 },
            { kind = 'cash', amount = 1000, weight = 14, ink = GALAXY_GOLD },
            { kind = 'cash', amount = 15000, weight = 3, sound = 'Win_Big', icon = icon('coin.webp'), ink = GALAXY_GOLD },
            { kind = 'cash', amount = 3000, weight = 11, ink = GALAXY_GOLD },
            { kind = 'cash', amount = 10000, weight = 5, icon = icon('coin.webp'), ink = GALAXY_GOLD },
            { kind = 'cash', amount = 500, weight = 14, ink = GALAXY_GOLD },
        },
    },

    {
        id = 'black_waves',
        label = 'Black Waves',
        coords = pier(4),
        design = 'picture',
        picture = SHOW .. 'waves.webp',
        ink = '#f4f4f6',
        band = 'color',
        band_color = '#202024',
        hub_fill = fill('picture', { picture = SHOW .. 'waves.webp' }),
        hub_rim = 'color',
        rim_color = '#202024',
        hub_logo = 'lib:water',
        hub_text = 'Black Waves',
        font = 'bahnschrift',
        fill_a = fill('color', { color = '#000000' }),
        fill_b = fill('color', { color = '#08080a' }),
        slots = {
            { kind = 'item', item = 'goldbar', amount = 1, value = 5000, weight = 3, sound = 'Win_Big' },
            { kind = 'item', item = 'armour', amount = 3, value = 900, weight = 14, text = '3x Vest' },
            { kind = 'item', item = 'rolex', amount = 1, value = 3500, weight = 6, text = 'Watch' },
            { kind = 'item', item = 'repairkit', amount = 1, value = 300, weight = 14 },
            { kind = 'item', item = 'diamond_ring', amount = 1, value = 4000, weight = 5, text = 'Ring' },
            { kind = 'item', item = 'advancedlockpick', amount = 2, value = 800, weight = 12, text = '2x Picks' },
            { kind = 'item', item = 'goldchain', amount = 2, value = 2000, weight = 8, text = '2x Chain' },
            { kind = 'item', item = 'phone', amount = 1, value = 700, weight = 12 },
        },
    },

    {
        id = 'crazy_arcade',
        label = 'Crazy Arcade',
        coords = pier(5),
        design = 'neon',
        band = 'neon',
        hub_rim = 'neon',
        hub_logo = icon('dice.webp'),
        hub_text = 'Crazy Arcade',
        font = 'impact',
        slots = {
            { kind = 'vehicle', amount = 1, weight = 1, model = 'issi7', value = 60000, fill = NEON_GOLD },
            { kind = 'cash', amount = 500, weight = 14, icon = 'lib:coins' },
            { kind = 'nothing', amount = 0, weight = 8, text = 'Bust', icon = 'lib:skull-crossbones' },
            { kind = 'cash', amount = 2000, weight = 12, icon = icon('dice.webp') },
            { kind = 'mystery', amount = 0, weight = 5, icon = 'lib:gift' },
            { kind = 'cash', amount = 1000, weight = 14, icon = 'lib:bolt' },
            { kind = 'item', item = 'advancedlockpick', amount = 1, value = 500, weight = 8, text = 'Lockpick' },
            { kind = 'cash', amount = 7500, weight = 5, icon = icon('chip.webp') },
            { kind = 'cash', amount = 20000, weight = 2, sound = 'Win_Big', icon = icon('coin.webp'), fill = NEON_GOLD },
            { kind = 'cash', amount = 300, weight = 14, icon = 'lib:rocket' },
            { kind = 'item', item = 'sprunk', amount = 3, value = 150, weight = 12 },
            { kind = 'cash', amount = 1500, weight = 12, icon = 'lib:fire' },
            { kind = 'nothing', amount = 0, weight = 8, text = 'Boom', icon = 'lib:bomb' },
            { kind = 'cash', amount = 5000, weight = 6, icon = icon('dice.webp') },
            { kind = 'item', item = 'firework1', amount = 2, value = 300, weight = 10, text = '2x Fireworks' },
            { kind = 'cash', amount = 10000, weight = 3, sound = 'Win_Big', icon = icon('diamond.webp') },
        },
    },
}

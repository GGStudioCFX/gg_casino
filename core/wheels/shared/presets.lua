casino = casino or {}

local LK = casino.lucky

local function fill(kind, fields)
    local out = { type = kind }

    for key, value in pairs(fields or {}) do out[key] = value end

    return out
end

local function color(hex) return fill('color', { color = hex }) end
local function flat(hex) return fill('gradient', { color = hex, color2 = hex, style = 'radial' }) end
local function lib(name) return 'lib:' .. name end
local function pack(name) return ('pack:pack/%s.webp'):format(name) end

local function prize(kind, amount, weight, more)
    local out = more or {}

    out.kind, out.amount, out.weight = kind, amount, weight

    return out
end

local function cash(amount, weight, more) return prize('cash', amount, weight, more) end
local function chips(amount, weight, more) return prize('chips', amount, weight, more) end
local function mystery(weight, more) return prize('mystery', 0, weight, more) end
local function again(weight, more) return prize('respin', 0, weight, more) end
local function nothing(weight, more) return prize('nothing', 0, weight, more) end

local function item(name, count, value, weight, text, icon, more)
    more = more or {}
    more.item, more.value, more.text, more.icon = name, value, text, icon

    return prize('item', count, weight, more)
end

local function car(model, value, weight, more)
    more = more or {}
    more.model, more.value = model, value

    return prize('vehicle', 1, weight, more)
end

local GOLD = fill('gradient', { color = '#fff1b8', color2 = '#b8860b', style = 'radial' })

local JADE = fill('gradient', { color = '#3fbf86', color2 = '#0b4a33', style = 'radial' })

local SEA_GLASS = fill('gradient', { color = '#8fe6ff', color2 = '#1667b8', style = 'radial' })
local TURQUOISE = fill('gradient', { color = '#5fe0d0', color2 = '#127a74', style = 'radial' })
local BONE = fill('gradient', { color = '#f6eedb', color2 = '#cdb98d', style = 'radial' })
local CORAL = fill('gradient', { color = '#ff9a7f', color2 = '#c8433a', style = 'radial' })

local BALANCED = {
    { 10000, 2 }, { 100, 140 }, { 500, 30 }, { 100, 140 }, { 250, 75 }, { 2500, 6 },
    { 100, 140 }, { 1000, 12 }, { 150, 100 }, { 100, 140 }, { 250, 75 }, { 100, 140 },
}

LK.BALANCED = BALANCED

LK.PICTURE_HOSTS = { 'imgur.com', 'discordapp.com', 'discordapp.net', 'ibb.co', 'postimg.cc', 'fivemanage.com', 'fivemerr.com' }

local function balanced(dress)
    local slots = {}

    for index, entry in ipairs(BALANCED) do
        local amount, weight = entry[1], entry[2]
        local more = {}

        if index == 1 then more.sound, more.fill, more.ink = 'Win_Huge', dress.fill, dress.ink end
        if amount == 2500 then more.sound = 'Win_Big' end

        if dress.chips and dress.chips[amount] then
            slots[index] = chips(amount, weight, more)
        else
            slots[index] = cash(amount, weight, more)
        end
    end

    return slots
end

LK.PRESETS = {
    {
        id = 'gold_classic',
        design = 'gold',
        fill_a = fill('gradient', { color = '#fbe6a2', color2 = '#c99a32', style = 'radial' }),
        fill_b = fill('gradient', { color = '#d9ae4f', color2 = '#7a5717', style = 'radial' }),
        ink = '#2a1c05',
        band = 'gold', hub_fill = fill('material', { map = 'onyx' }), hub_rim = 'gold', hub_ink = '#f3d27a',
        hub_logo = pack('crown'), hub_text = 'Lucky Wheel',
        font = 'palatino', amount_font = 'segoeblack',
        frame = 'gold', lights = 'warm',
        motion = 'sunburst', motion_speed = 18, motion_opacity = 16, motion_color = '#fff6dc',
        slots = {
            car('paragon', 220000, 1, { fill = color('#141215'), ink = '#f3d27a' }),
            cash(1000, 28),
            cash(5000, 6),
            mystery(6, { icon = pack('gift_box') }),
            cash(2500, 14),
            cash(25000, 2, { sound = 'Win_Big', icon = pack('gold_stack') }),
            cash(1500, 20),
            cash(7500, 3),
            again(8),
            cash(2000, 16),
            cash(50000, 1, { sound = 'Win_Huge', icon = pack('gold_bar'), fill = color('#141215'), ink = '#f3d27a' }),
            cash(3000, 10),
            cash(10000, 2, { icon = pack('note_fan') }),
            cash(500, 30),
        },
    },

    {
        id = 'black_gold',
        design = 'gold',
        fill_all = fill('material', { map = 'onyx', color = '#0e0e10' }),
        ink = '#e9c46a',
        band = 'gold', hub_fill = fill('material', { map = 'onyx', color = '#0e0e10' }), hub_rim = 'gold', hub_ink = '#e9c46a',
        hub_logo = pack('chips_10k'), hub_text = 'High Limit',
        font = 'bahnschrift',
        frame = 'blackchrome', lights = 'warm',
        slots = {
            chips(50000, 1, { sound = 'Win_Huge', text = '50,000', icon = pack('chips_10k'), fill = GOLD, ink = '#2a1c05' }),
            chips(500, 14, { text = '500', icon = pack('chips_500') }),
            chips(2500, 8, { text = '2,500', icon = pack('chip_stacks') }),
            chips(1000, 12, { text = '1,000', icon = pack('chips_1k') }),
            chips(10000, 2, { sound = 'Win_Big', text = '10,000', icon = pack('chips_10k'), fill = GOLD, ink = '#2a1c05' }),
            chips(500, 14, { text = '500', icon = pack('chips_500') }),
            chips(5000, 4, { text = '5,000', icon = pack('chips_5k') }),
            chips(1000, 12, { text = '1,000', icon = pack('chips_1k') }),
            chips(25000, 1, { sound = 'Win_Big', text = '25,000', icon = pack('chips_10k'), fill = GOLD, ink = '#2a1c05' }),
            chips(1500, 10, { text = '1,500', icon = pack('chips_1k') }),
            mystery(5, { icon = pack('vip_card') }),
            chips(750, 13, { text = '750', icon = pack('chips_500') }),
        },
    },

    {
        id = 'neon_strip',
        design = 'neon',
        fill_a = color('#e5402c'),
        fill_b = color('#f0a43a'),
        band = 'neon', hub_fill = color('#07070c'), hub_rim = 'neon', hub_ink = '#ffd9a0',
        hub_logo = pack('slot_777'), hub_text = 'Neon Strip',
        font = 'bahnschrift', amount_font = 'impact',
        frame = 'blackchrome', lights = 'warm',
        slots = {
            car('italigto', 180000, 1, { fill = GOLD, ink = '#2a1c05' }),
            cash(1000, 14, { icon = lib('bolt') }),
            cash(2500, 10, { icon = lib('dice') }),
            mystery(5),
            cash(1500, 13, { icon = lib('music') }),
            cash(20000, 2, { sound = 'Win_Big', icon = pack('slot_777'), fill = GOLD, ink = '#2a1c05' }),
            cash(750, 14, { icon = lib('star') }),
            again(6),
            cash(5000, 7, { icon = lib('gem') }),
            cash(1000, 14, { icon = lib('bolt') }),
            cash(10000, 3, { icon = pack('note_fan') }),
            nothing(8, { icon = lib('moon') }),
            cash(2000, 12, { icon = lib('dice') }),
            mystery(5),
        },
    },

    {
        id = 'retro_vegas',
        design = 'carnival',
        fill_a = color('#1aa6a0'),
        fill_b = color('#fff4dc'),
        band = 'chrome', hub_fill = color('#c8102e'), hub_rim = 'chrome', hub_ink = '#fff4dc',
        hub_logo = lib('star'), hub_text = 'Fabulous',
        font = 'trebuchet', amount_font = 'impact',
        frame = 'paint', frame_paint = 'red', lights = 'warm',
        motion = 'sunburst', motion_speed = 14, motion_opacity = 14, motion_color = '#fff4dc',
        slots = {
            car('tornado', 45000, 1, { fill = color('#c8102e'), ink = '#fff4dc' }),
            cash(500, 14),
            cash(2500, 9),
            mystery(5, { icon = pack('present') }),
            cash(1000, 14),
            cash(10000, 2, { sound = 'Win_Big', icon = pack('slot_777'), fill = color('#c8102e'), ink = '#fff4dc' }),
            cash(750, 14),
            again(6),
            cash(5000, 5),
            cash(1500, 12),
            nothing(8),
            cash(2000, 10),
        },
    },

    {
        id = 'vip_purple',
        design = 'royal',
        fill_a = fill('gradient', { color = '#8e44ff', color2 = '#2a0a52', style = 'radial' }),
        fill_b = fill('material', { map = 'onyx', color = '#140a1f' }),
        ink = '#efe6ff',
        band = 'chrome', hub_fill = fill('gradient', { color = '#5b1fa8', color2 = '#12061f', style = 'radial' }), hub_rim = 'chrome', hub_ink = '#ffffff',
        hub_logo = pack('vip_card'), hub_text = 'VIP',
        font = 'manrope',
        frame = 'silver', lights = 'purple',
        motion = 'sparkle', motion_speed = 26, motion_opacity = 22,
        slots = {
            chips(20000, 1, { sound = 'Win_Huge', text = '20,000', icon = pack('crown'), fill = fill('gradient', { color = '#ffffff', color2 = '#b8a6d9', style = 'radial' }), ink = '#2a0a52' }),
            chips(250, 14, { text = '250', icon = pack('chips_100') }),
            chips(1000, 9, { text = '1,000', icon = pack('chips_1k') }),
            mystery(5, { icon = pack('vip_card') }),
            chips(500, 13, { text = '500', icon = pack('chips_500') }),
            chips(5000, 3, { sound = 'Win_Big', text = '5,000', icon = pack('chips_5k') }),
            chips(250, 14, { text = '250', icon = pack('chips_100') }),
            item('champagne', 1, 300, 8, 'Champagne', pack('champagne')),
            chips(2500, 5, { text = '2,500', icon = pack('chip_stacks') }),
            chips(750, 12, { text = '750', icon = pack('chips_500') }),
        },
    },

    {
        id = 'white_minimal',
        design = 'ice',
        fill_a = color('#f5f5f3'),
        fill_b = color('#e4e4e0'),
        ink = '#1c1d20',
        band = 'chrome', hub_fill = color('#ffffff'), hub_rim = 'chrome', hub_ink = '#1c1d20',
        hub_logo = lib('circle-dot'), hub_text = 'Lucky Wheel',
        font = 'inter', upper = true,
        frame = 'paint', frame_paint = 'white', lights = 'white',
        slots = {
            cash(25000, 1, { sound = 'Win_Huge', fill = color('#1c1d20'), ink = '#ffffff', icon = lib('gem') }),
            cash(500, 14, { icon = '' }),
            cash(2500, 9, { icon = '' }),
            mystery(5, { icon = lib('gift') }),
            cash(1000, 14, { icon = '' }),
            cash(10000, 2, { sound = 'Win_Big', icon = '' }),
            cash(750, 14, { icon = '' }),
            again(6, { icon = lib('rotate-right') }),
            cash(5000, 5, { icon = '' }),
            cash(1500, 12, { icon = '' }),
        },
    },

    {
        id = 'fortune',
        design = 'gold',
        fill_a = fill('material', { map = 'lacquer', color = '#b3121e' }),
        fill_b = fill('gradient', { color = '#fbe3a0', color2 = '#c4922e', style = 'radial' }),
        band = 'gold', hub_fill = fill('material', { map = 'marble', color = '#1e7a50' }), hub_rim = 'gold', hub_ink = '#f3d27a',
        hub_logo = lib('yin-yang'), hub_text = 'Good Fortune',
        font = 'georgia', amount_font = 'impact',
        frame = 'gold', lights = 'color', lights_color = '#ff2a36',
        motion = 'sparkle', motion_speed = 18, motion_opacity = 20, motion_color = '#ffe9b0',
        chase_color = '#ffd36b',
        slots = balanced({ fill = JADE, ink = '#f3d27a' }),
    },

    {
        id = 'jade_marble',
        design = 'diamond',
        fill_a = fill('material', { map = 'marble', color = '#efe6d2' }),
        fill_b = fill('material', { map = 'marble', color = '#0f5a42' }),
        band = 'gold', hub_fill = fill('material', { map = 'marble', color = '#0f5a42' }), hub_rim = 'gold', hub_ink = '#f0d48a',
        hub_logo = lib('gem'), hub_text = 'Jade Room',
        font = 'palatino', amount_font = 'dmsans',
        frame = 'gold', lights = 'color', lights_color = '#22e0a8',
        motion = 'sunburst', motion_speed = 12, motion_opacity = 12, motion_color = '#fff3d6',
        slots = balanced({ fill = GOLD, ink = '#2a1c05' }),
    },

    {
        id = 'royal_velvet',
        design = 'royal',
        fill_a = fill('material', { map = 'felt', color = '#5b1a94' }),
        fill_b = fill('material', { map = 'onyx', color = '#0c0a10' }),
        ink = '#f1d58f',
        band = 'gold', hub_fill = fill('material', { map = 'onyx', color = '#0c0a10' }), hub_rim = 'gold', hub_ink = '#f1d58f',
        hub_logo = lib('chess-queen'), hub_text = 'Velvet Room',
        font = 'georgia', amount_font = 'segoeblack',
        frame = 'gold', lights = 'color', lights_color = '#9a3cff',
        motion = 'swirl', motion_speed = 12, motion_opacity = 14, motion_color = '#c58cff',
        slots = (function()
            local slots = balanced({ fill = GOLD, ink = '#2a1c05', chips = { [250] = true, [500] = true, [1000] = true } })

            slots[4] = item('beer', 1, 20, 140, 'Beer', lib('beer-mug-empty'))
            slots[10] = item('water', 1, 10, 140, 'Water', lib('bottle-water'))
            slots[12] = prize('service', 1, 20, {
                service = 'Bottle Service', image = lib('champagne-glasses'), worth = 150,
                about = 'A bottle of champagne brought to your table at the Belladonna.',
                redeem = 'Show this receipt to the Belladonna staff at the bar or the cage.',
            })

            return slots
        end)(),
    },

    {
        id = 'golden_coast',
        design = 'gold',
        fill_a = fill('gradient', { color = '#f8e9c6', color2 = '#caa35c', style = 'radial' }),
        fill_b = fill('material', { map = 'onyx', color = '#0e1114' }),
        band = 'gold', hub_fill = fill('material', { map = 'onyx', color = '#0e1114' }), hub_rim = 'gold', hub_ink = '#5cc2ff',
        hub_logo = lib('sun'), hub_text = 'Golden Coast',
        font = 'barlow', amount_font = 'barlow',
        frame = 'gold', lights = 'color', lights_color = '#2f9bff',
        motion = 'rays', motion_speed = 14, motion_opacity = 16, motion_color = '#fff1cf',
        slots = balanced({ fill = SEA_GLASS, ink = '#ffffff' }),
    },

    {
        id = 'desert_bloom',
        design = 'oak',
        fill_a = fill('gradient', { color = '#e0743a', color2 = '#9c3a16', style = 'radial' }),
        fill_b = fill('gradient', { color = '#6f9b58', color2 = '#2e5a2a', style = 'radial' }),
        ink = '#fff3dc',
        band = 'walnut', hub_fill = fill('material', { map = 'wood', color = '#5a3418' }), hub_rim = 'walnut', hub_ink = '#5fe0d0',
        hub_logo = lib('hat-cowboy'), hub_text = 'High Noon',
        font = 'courier', amount_font = 'impact',
        frame = 'walnut', lights = 'color', lights_color = '#ff8a2a',
        motion = 'sunburst', motion_speed = 10, motion_opacity = 14, motion_color = '#ffd29a',
        slots = balanced({ fill = TURQUOISE, ink = '#fff6e0' }),
    },

    {
        id = 'jungle_amber',
        design = 'highroller',
        fill_a = fill('gradient', { color = '#2e8a3e', color2 = '#0c3517', style = 'radial' }),
        fill_b = fill('gradient', { color = '#ffbf47', color2 = '#b35c06', style = 'radial' }),
        band = 'brass', hub_fill = fill('material', { map = 'granite', color = '#1f2a1a' }), hub_rim = 'brass', hub_ink = '#ffc65a',
        hub_logo = pack('golden_egg'), hub_text = 'Jungle Jackpot',
        font = 'franklin', amount_font = 'impact',
        frame = 'brass', frame_pattern = 'python', lights = 'color', lights_color = '#4bd12a',
        motion = 'rays', motion_speed = 12, motion_opacity = 14, motion_color = '#e8ffb0',
        slots = balanced({ fill = BONE, ink = '#3a2a12' }),
    },

    {
        id = 'pearl_lagoon',
        design = 'carnival',
        fill_a = fill('gradient', { color = '#fffaf3', color2 = '#e6d9dd', style = 'radial' }),
        fill_b = fill('gradient', { color = '#3fd9bf', color2 = '#0b6466', style = 'radial' }),
        band = 'chrome', hub_fill = fill('gradient', { color = '#33d1b8', color2 = '#063f44', style = 'radial' }), hub_rim = 'chrome', hub_ink = '#ffffff',
        hub_logo = lib('water'), hub_text = 'Pearl Lagoon',
        font = 'dmsans', amount_font = 'dmsans',
        frame = 'silver', lights = 'color', lights_color = '#38d8ff',
        motion = 'rings', motion_speed = 16, motion_opacity = 18, motion_color = '#e6fff8',
        chase_color = '#ff9f87',
        slots = balanced({ fill = CORAL, ink = '#ffffff' }),
    },

    {
        id = 'panther_neon',
        design = 'gold',
        fill_a = fill('material', { map = 'onyx', color = '#0e0e10' }),
        fill_b = JADE,
        ink = '#f0d48a',
        band = 'gold', hub_fill = fill('material', { map = 'onyx', color = '#0e0e10' }), hub_rim = 'gold', hub_ink = '#e9c46a',
        hub_logo = pack('panther'), hub_text = 'Night Panther',
        font = 'barlow', amount_font = 'arialblack',
        frame = 'blackchrome', lights = 'color', lights_color = '#1fae74',
        motion = 'sparkle', motion_speed = 18, motion_opacity = 12, motion_color = '#ffe9b0',
        chase_speed = 5, chase_color = '#ffd36b',
        slots = balanced({ fill = GOLD, ink = '#2a1c05' }),
    },

    {
        id = 'cognac_lounge',
        design = 'diamond',
        fill_a = fill('material', { map = 'granite', color = '#3a3d42' }),
        fill_b = fill('material', { map = 'felt', color = '#9a5226' }),
        ink = '#f4e6cf',
        band = 'walnut', hub_fill = fill('material', { map = 'onyx', color = '#1b1c1f' }), hub_rim = 'walnut', hub_ink = '#e9c79a',
        hub_logo = lib('anchor'), hub_text = 'Cognac Lounge',
        font = 'bahnschrift', amount_font = 'bahnschrift',
        frame = 'walnut', lights = 'color', lights_color = '#dce6ff',
        motion = 'rings', motion_speed = 10, motion_opacity = 12, motion_color = '#ffdcae',
        chase_color = '#ffd9a8',
        slots = balanced({ fill = GOLD, ink = '#2a1c05' }),
    },

    {
        id = 'diner',
        design = 'carnival',
        fill_a = color('#c8102e'),
        fill_b = color('#fdf6e3'),
        band = 'chrome', hub_fill = color('#1a1a1c'), hub_rim = 'chrome', hub_ink = '#fdf6e3',
        hub_logo = lib('mug-saucer'), hub_text = 'Daily Special',
        font = 'trebuchet',
        frame = 'silver', lights = 'red',
        slots = {
            item('burger', 5, 25, 1, 'Meal for 5', lib('utensils'), { sound = 'Win_Big', fill = color('#1a1a1c'), ink = '#fdf6e3' }),
            item('coffee', 1, 15, 14, 'Coffee', lib('mug-hot')),
            item('sandwich', 1, 20, 12, 'Sandwich', lib('bread-slice')),
            cash(50, 10),
            item('burger', 1, 25, 12, 'Burger', lib('burger')),
            item('water', 2, 10, 12, '2x Water', lib('bottle-water')),
            again(7),
            item('sprunk', 2, 10, 11, '2x Soda', lib('glass-water')),
            cash(100, 3, { sound = 'Win_Big' }),
            nothing(10),
            item('coffee', 3, 15, 6, '3x Coffee', lib('mug-hot')),
            item('sandwich', 2, 20, 6, '2x Subs', lib('bread-slice')),
        },
    },

    {
        id = 'burger_joint',
        design = 'classic',
        fill_a = fill('material', { map = 'granite', color = '#222224' }),
        fill_b = fill('gradient', { color = '#ff8a2a', color2 = '#c4400c', style = 'radial' }),
        ink = '#ffffff',
        band = 'color', band_color = '#f26b1d', hub_fill = color('#141416'), hub_rim = 'color', rim_color = '#f26b1d', hub_ink = '#ffb36b',
        hub_logo = lib('burger'), hub_text = 'Flame Grill',
        font = 'impact',
        frame = 'paint', frame_paint = 'black', lights = 'orange',
        slots = {
            item('burger', 6, 25, 1, 'Meal for 6', lib('bowl-food'), { sound = 'Win_Big', fill = GOLD, ink = '#2a1c05' }),
            item('burger', 1, 25, 14, 'Burger', lib('burger')),
            item('sprunk', 1, 10, 13, 'Soda', lib('glass-water')),
            cash(75, 9),
            item('burger', 2, 25, 9, '2 Burgers', lib('burger')),
            again(7),
            item('water', 2, 10, 12, '2x Water', lib('bottle-water')),
            nothing(10, { text = 'Burnt', icon = lib('fire') }),
            item('burger', 3, 25, 5, '3 Burgers', lib('burger')),
            cash(100, 3, { sound = 'Win_Big' }),
            item('sprunk', 3, 10, 8, '3x Soda', lib('glass-water')),
            item('sandwich', 1, 20, 9, 'Wrap', lib('drumstick-bite')),
        },
    },

    {
        id = 'pizzeria',
        design = 'oak',
        fill_a = color('#2f7d3a'),
        fill_b = color('#f6efe0'),
        ink = '',
        band = 'walnut', hub_fill = fill('material', { map = 'wood', color = '#8a5a2b' }), hub_rim = 'brass', hub_ink = '#fff6e0',
        hub_logo = lib('pizza-slice'), hub_text = 'Pizza Night',
        font = 'georgia',
        frame = 'walnut', lights = 'warm',
        slots = {
            item('pizza', 4, 30, 1, '4x Pizza', lib('pizza-slice'), { sound = 'Win_Big', fill = color('#c0392b'), ink = '#fff6e0' }),
            item('pizza', 1, 30, 12, 'Slice', lib('pizza-slice')),
            item('sprunk', 1, 10, 13, 'Soda', lib('glass-water')),
            cash(50, 10),
            item('pizza', 2, 30, 8, '2 Pizzas', lib('pizza-slice'), { fill = color('#c0392b'), ink = '#fff6e0' }),
            item('water', 2, 10, 12, '2x Water', lib('bottle-water')),
            again(7),
            item('sandwich', 1, 20, 11, 'Garlic Bun', lib('bread-slice')),
            nothing(10, { icon = lib('cheese') }),
            cash(100, 3, { sound = 'Win_Big' }),
            item('pizza', 1, 30, 12, 'Slice', lib('pizza-slice')),
            item('coffee', 1, 15, 10, 'Espresso', lib('mug-hot')),
        },
    },

    {
        id = 'coffee_house',
        design = 'oak',
        fill_a = fill('material', { map = 'wood', color = '#5b3a24' }),
        fill_b = color('#efe1cc'),
        ink = '',
        band = 'walnut', hub_fill = fill('material', { map = 'leather', color = '#3b2416' }), hub_rim = 'brass', hub_ink = '#efe1cc',
        hub_logo = lib('mug-hot'), hub_text = 'Fresh Brew',
        font = 'palatino',
        frame = 'walnut', lights = 'warm',
        slots = {
            item('coffee', 10, 15, 1, '10x Coffee', lib('mug-hot'), { sound = 'Win_Big', fill = GOLD, ink = '#2a1c05' }),
            item('coffee', 1, 15, 14, 'Coffee', lib('mug-hot')),
            item('sandwich', 1, 20, 11, 'Bagel', lib('bread-slice')),
            cash(40, 10),
            item('coffee', 2, 15, 10, '2x Coffee', lib('mug-saucer')),
            again(7),
            item('water', 1, 10, 12, 'Water', lib('bottle-water')),
            item('donut', 2, 10, 11, '2 Donuts', lib('cookie')),
            nothing(10),
            item('coffee', 4, 15, 4, '4x Coffee', lib('mug-hot')),
            cash(150, 3, { sound = 'Win_Big' }),
            item('donut', 1, 10, 12, 'Donut', lib('cookie')),
        },
    },

    {
        id = 'car_dealer',
        design = 'classic',
        fill_a = fill('material', { map = 'brushed', color = '#a7b0ba' }),
        fill_b = color('#0f1c2e'),
        ink = '',
        band = 'chrome', hub_fill = color('#0f1c2e'), hub_rim = 'chrome', hub_ink = '#ffffff',
        hub_logo = lib('car-side'), hub_text = 'Showroom',
        font = 'bahnschrift',
        frame = 'silver', lights = 'blue',
        slots = {
            car('sultan', 60000, 1, { fill = GOLD, ink = '#2a1c05' }),
            cash(500, 14),
            item('repairkit', 1, 250, 12, 'Repair Kit', lib('screwdriver-wrench')),
            cash(2500, 6),
            cash(1000, 12),
            again(6),
            item('cleaningkit', 1, 100, 12, 'Detail Kit', lib('spray-can-sparkles')),
            cash(5000, 3, { sound = 'Win_Big', icon = pack('note_fan') }),
            cash(750, 13),
            nothing(9),
            item('advancedrepairkit', 1, 500, 6, 'Pro Kit', lib('toolbox')),
            cash(1500, 10),
        },
    },

    {
        id = 'mechanic',
        design = 'classic',
        fill_a = fill('material', { map = 'granite', color = '#34363a' }),
        fill_b = color('#f2b200'),
        ink = '',
        band = 'chrome', hub_fill = fill('material', { map = 'granite', color = '#26282b' }), hub_rim = 'chrome', hub_ink = '#f2b200',
        hub_logo = lib('screwdriver-wrench'), hub_text = 'Workshop',
        font = 'bahnschrift', upper = true,
        frame = 'steel', frame_pattern = 'titanium', lights = 'orange',
        slots = {
            item('advancedrepairkit', 3, 500, 1, '3x Pro Kit', lib('toolbox'), { sound = 'Win_Big', fill = color('#1d1e21'), ink = '#f2b200' }),
            item('repairkit', 1, 250, 14, 'Repair Kit', lib('screwdriver-wrench')),
            cash(100, 12),
            item('cleaningkit', 1, 100, 12, 'Wash Kit', lib('spray-can-sparkles')),
            item('repairkit', 2, 250, 8, '2x Repair', lib('screwdriver-wrench')),
            again(7),
            item('jerry_can', 1, 150, 10, 'Fuel Can', lib('gas-pump')),
            nothing(10, { icon = lib('gear') }),
            item('advancedrepairkit', 1, 500, 5, 'Pro Kit', lib('toolbox')),
            cash(500, 3, { sound = 'Win_Big' }),
            item('repairkit', 1, 250, 14, 'Repair Kit', lib('screwdriver-wrench')),
            cash(250, 8),
        },
    },

    {
        id = 'gas_station',
        design = 'ice',
        fill_a = color('#0b4ea2'),
        fill_b = color('#f7f9fc'),
        ink = '',
        band = 'chrome', hub_fill = color('#0b4ea2'), hub_rim = 'chrome', hub_ink = '#ffffff',
        hub_logo = lib('gas-pump'), hub_text = 'Fuel Stop',
        font = 'franklin', upper = true,
        frame = 'paint', frame_paint = 'blue', lights = 'white',
        slots = {
            item('jerry_can', 3, 150, 1, '3x Fuel', lib('gas-pump'), { sound = 'Win_Big', fill = color('#d62828'), ink = '#ffffff' }),
            item('sprunk', 1, 10, 14, 'Soda', lib('glass-water')),
            item('sandwich', 1, 20, 12, 'Sandwich', lib('bread-slice')),
            cash(50, 10),
            item('jerry_can', 1, 150, 6, 'Fuel Can', lib('gas-pump')),
            item('water', 2, 10, 13, '2x Water', lib('bottle-water')),
            again(7),
            item('lighter', 1, 15, 10, 'Lighter', lib('fire-flame-curved')),
            nothing(10),
            cash(250, 3, { sound = 'Win_Big' }),
            item('coffee', 1, 15, 12, 'Coffee', lib('mug-hot')),
            item('twerks_candy', 2, 10, 10, '2x Candy', lib('candy-cane')),
        },
    },

    {
        id = 'nightclub',
        design = 'classic',
        fill_a = fill('gradient', { color = '#8a2446', color2 = '#3b0d1e', style = 'radial' }),
        fill_b = color('#0c0a0e'),
        ink = '#ffffff',
        band = 'chrome', hub_fill = color('#0c0a0e'), hub_rim = 'chrome', hub_ink = '#e9c7d2',
        hub_logo = lib('compact-disc'), hub_text = 'After Hours',
        font = 'segoeblack', upper = true,
        frame = 'blackchrome', lights = 'color', lights_color = '#b0304f',
        motion = 'rings', motion_speed = 18, motion_opacity = 12, motion_color = '#e9c7d2',
        slots = {
            cash(5000, 1, { sound = 'Win_Huge', text = 'VIP Night', icon = pack('champagne'), fill = GOLD, ink = '#2a0a33' }),
            item('beer', 1, 20, 14, 'Beer', lib('beer-mug-empty')),
            cash(100, 10),
            item('vodka', 1, 40, 10, 'Vodka', lib('martini-glass')),
            again(7),
            item('beer', 3, 20, 8, '3x Beer', lib('beer-mug-empty')),
            nothing(10, { icon = lib('moon') }),
            item('whiskey', 1, 45, 9, 'Whiskey', lib('whiskey-glass')),
            cash(500, 3, { sound = 'Win_Big' }),
            item('water', 1, 10, 12, 'Water', lib('bottle-water')),
            item('vodka', 2, 40, 6, '2x Vodka', lib('martini-glass')),
            cash(250, 6),
        },
    },

    {
        id = 'cocktail_bar',
        design = 'gold',
        fill_a = color('#0e4a4a'),
        fill_b = fill('material', { map = 'brushed', color = '#c8a04a' }),
        ink = '',
        band = 'brass', hub_fill = color('#0b3838'), hub_rim = 'brass', hub_ink = '#e9cf8a',
        hub_logo = lib('martini-glass-citrus'), hub_text = 'Happy Hour',
        font = 'georgia',
        frame = 'brass', lights = 'warm',
        slots = {
            cash(1000, 1, { sound = 'Win_Huge', text = 'Open Bar', icon = lib('champagne-glasses'), fill = color('#0b2e2e'), ink = '#e9cf8a' }),
            item('beer', 1, 20, 14, 'Beer', lib('beer-mug-empty')),
            item('wine', 1, 35, 11, 'Wine', lib('wine-glass')),
            cash(50, 10),
            item('whiskey', 1, 45, 9, 'Whiskey', lib('whiskey-glass')),
            again(7),
            item('vodka', 1, 40, 10, 'Martini', lib('martini-glass-citrus')),
            nothing(10, { text = 'Last Call', icon = lib('clock') }),
            item('wine', 2, 35, 5, '2x Wine', lib('wine-bottle')),
            cash(200, 3, { sound = 'Win_Big' }),
            item('beer', 2, 20, 12, '2x Beer', lib('beer-mug-empty')),
            item('water', 1, 10, 10, 'Water', lib('bottle-water')),
        },
    },

    {
        id = 'gym',
        design = 'classic',
        fill_a = fill('material', { map = 'granite', color = '#2a2a2c' }),
        fill_b = fill('gradient', { color = '#ff2a1a', color2 = '#9e0b00', style = 'radial' }),
        ink = '#ffffff',
        band = 'color', band_color = '#e10600', hub_fill = color('#161618'), hub_rim = 'color', rim_color = '#e10600', hub_ink = '#ffffff',
        hub_logo = lib('dumbbell'), hub_text = 'No Days Off',
        font = 'impact', upper = true,
        frame = 'blackchrome', frame_pattern = 'carbon', lights = 'red',
        slots = {
            cash(1000, 1, { sound = 'Win_Huge', text = 'Free Month', icon = pack('medal'), fill = GOLD, ink = '#2a1c05' }),
            item('water', 1, 10, 14, 'Water', lib('bottle-water')),
            cash(50, 12),
            item('sandwich', 1, 20, 11, 'Power Wrap', lib('drumstick-bite')),
            again(7, { text = 'Extra Rep' }),
            item('water', 3, 10, 10, '3x Water', lib('bottle-water')),
            nothing(10, { text = 'Rest Day', icon = lib('bed') }),
            cash(100, 9),
            item('sandwich', 2, 20, 7, '2x Wrap', lib('drumstick-bite')),
            cash(250, 3, { sound = 'Win_Big', icon = lib('trophy') }),
            item('water', 1, 10, 14, 'Water', lib('bottle-water')),
            cash(150, 6),
        },
    },

    {
        id = 'tattoo',
        design = 'diamond',
        fill_a = color('#121212'),
        fill_b = color('#efe3c8'),
        ink = '',
        band = 'color', band_color = '#a3121a', hub_fill = color('#121212'), hub_rim = 'color', rim_color = '#a3121a', hub_ink = '#efe3c8',
        hub_logo = lib('dragon'), hub_text = 'Ink Shop',
        font = 'georgia',
        frame = 'paint', frame_paint = 'black', frame_pattern = 'python', lights = 'red',
        slots = {
            cash(1500, 1, { sound = 'Win_Huge', text = 'Free Piece', icon = lib('pen-nib'), fill = color('#a3121a'), ink = '#efe3c8' }),
            cash(50, 14),
            cash(100, 12),
            again(7),
            cash(75, 13),
            nothing(10, { icon = lib('skull') }),
            cash(250, 6, { icon = lib('feather') }),
            cash(50, 14),
            cash(500, 3, { sound = 'Win_Big', icon = lib('dragon') }),
            cash(150, 9),
        },
    },

    {
        id = 'dispensary',
        design = 'classic',
        fill_a = fill('gradient', { color = '#3a9b46', color2 = '#0d4019', style = 'radial' }),
        fill_b = color('#eef7e6'),
        ink = '',
        band = 'color', band_color = '#7cb342', hub_fill = color('#0d3016'), hub_rim = 'color', rim_color = '#7cb342', hub_ink = '#c5e1a5',
        hub_logo = lib('cannabis'), hub_text = 'Green Hour',
        font = 'manrope',
        frame = 'paint', frame_paint = 'green', lights = 'green',
        motion = 'swirl', motion_speed = 16, motion_opacity = 14, motion_color = '#c5e1a5',
        slots = {
            item('joint', 10, 25, 1, '10 Joints', lib('cannabis'), { sound = 'Win_Big', fill = GOLD, ink = '#2a1c05' }),
            item('joint', 1, 25, 14, 'Joint', lib('cannabis')),
            item('rolling_paper', 2, 5, 12, '2x Papers', lib('scroll')),
            cash(50, 10),
            item('joint', 2, 25, 9, '2 Joints', lib('cannabis')),
            again(7),
            item('lighter', 1, 15, 12, 'Lighter', lib('fire-flame-curved')),
            nothing(10, { icon = lib('leaf') }),
            item('joint', 4, 25, 4, '4 Joints', lib('cannabis')),
            cash(200, 3, { sound = 'Win_Big' }),
            item('water', 1, 10, 12, 'Water', lib('bottle-water')),
            item('sandwich', 1, 20, 9, 'Snack', lib('cookie-bite')),
        },
    },

    {
        id = 'police_charity',
        design = 'classic',
        fill_a = color('#0b1f4b'),
        fill_b = color('#e6ecf5'),
        ink = '',
        band = 'gold', hub_fill = color('#0b1f4b'), hub_rim = 'gold', hub_ink = '#f3d27a',
        hub_logo = lib('shield-halved'), hub_text = 'Police Charity',
        font = 'bahnschrift', upper = true,
        frame = 'paint', frame_paint = 'blue', lights = 'fade', lights_color = '#ff202c', lights_color2 = '#2254ff', lights_runs = 'across', lights_angle = 90,
        slots = {
            cash(2500, 1, { sound = 'Win_Huge', icon = pack('star_trophy'), fill = GOLD, ink = '#2a1c05' }),
            cash(100, 14),
            item('bandage', 2, 30, 12, '2x Bandage', lib('bandage')),
            cash(250, 9),
            item('firstaid', 1, 100, 8, 'First Aid', lib('kit-medical')),
            again(7),
            cash(150, 12),
            item('radio', 1, 100, 6, 'Radio', lib('walkie-talkie')),
            nothing(10, { text = 'Thank You', icon = lib('hand-holding-heart') }),
            cash(500, 4, { sound = 'Win_Big', icon = pack('medal') }),
            item('water', 2, 10, 12, '2x Water', lib('bottle-water')),
            cash(100, 14),
        },
    },

    {
        id = 'hospital_charity',
        design = 'ice',
        fill_a = color('#ffffff'),
        fill_b = color('#0f9fa0'),
        ink = '',
        band = 'chrome', hub_fill = color('#ffffff'), hub_rim = 'color', rim_color = '#d62839', hub_ink = '#d62839',
        hub_logo = lib('heart-pulse'), hub_text = 'Hospital Fund',
        font = 'dmsans',
        frame = 'paint', frame_paint = 'white', lights = 'cyan',
        slots = {
            cash(2500, 1, { sound = 'Win_Huge', icon = lib('heart'), fill = color('#d62839'), ink = '#ffffff' }),
            item('bandage', 2, 30, 14, '2x Bandage', lib('bandage')),
            cash(100, 12),
            item('painkillers', 1, 40, 11, 'Pain Pills', lib('pills')),
            item('firstaid', 1, 100, 7, 'First Aid', lib('kit-medical')),
            again(7),
            cash(150, 12),
            nothing(10, { text = 'Thank You', icon = lib('hand-holding-heart') }),
            item('water', 2, 10, 13, '2x Water', lib('bottle-water')),
            cash(500, 4, { sound = 'Win_Big' }),
            item('bandage', 4, 30, 6, '4x Bandage', lib('bandage')),
            cash(250, 8),
        },
    },

    {
        id = 'tiki_bar',
        business = true,
        design = 'classic',
        fill_a = fill('gradient', { color = '#ff7a59', color2 = '#c2185b', style = 'across' }),
        fill_b = fill('gradient', { color = '#138a8a', color2 = '#06302f', style = 'radial' }),
        ink = '#ffffff',
        band = 'color', band_color = '#ffd166', hub_fill = color('#06302f'), hub_rim = 'gold', hub_ink = '#ffd166',
        hub_logo = lib('umbrella-beach'), hub_text = 'Island Bar',
        font = 'segoeblack', upper = true,
        frame = 'gold', lights = 'warm',
        motion = 'rays', motion_speed = 22, motion_opacity = 20, motion_color = '#ffd166',
        slots = {
            item('whiskey', 3, 50, 2, '3x Whiskey', 'item:whiskey', { sound = 'Win_Huge', fill = GOLD, ink = '#2a1c05' }),
            item('water', 1, 10, 16, 'Water', 'item:water'),
            item('beer', 1, 20, 14, 'Beer', 'item:beer'),
            item('wine', 1, 35, 10, 'Wine', 'item:wine'),
            item('coffee', 1, 15, 14, 'Coffee', 'item:coffee'),
            item('vodka', 1, 40, 8, 'Vodka', 'item:vodka'),
            item('water', 2, 10, 10, '2x Water', 'item:water'),
            item('whiskey', 1, 50, 6, 'Whiskey', 'item:whiskey'),
            item('beer', 2, 20, 8, '2x Beer', 'item:beer'),
            item('coffee', 2, 15, 6, '2x Coffee', 'item:coffee'),
            item('wine', 2, 35, 4, '2x Wine', 'item:wine', { sound = 'Win_Big' }),
            item('vodka', 2, 40, 3, '2x Vodka', 'item:vodka'),
        },
    },

    {
        id = 'food_truck',
        business = true,
        design = 'carnival',
        fill_a = color('#ffc93c'),
        fill_b = color('#d62828'),
        ink = '',
        band = 'chrome', hub_fill = color('#1a1a1a'), hub_rim = 'color', rim_color = '#ffc93c', hub_ink = '#ffc93c',
        hub_logo = lib('truck'), hub_text = 'Street Eats',
        font = 'impact', upper = true,
        frame = 'silver', lights = 'warm',
        slots = {
            cash(500, 1, { sound = 'Win_Huge', text = 'Free Lunch', icon = lib('trophy'), fill = GOLD, ink = '#2a1c05' }),
            item('burger', 1, 25, 14, 'Burger', lib('burger')),
            item('sprunk', 1, 10, 13, 'Soda', lib('glass-water')),
            nothing(9, { text = 'Sold Out', icon = lib('clock') }),
            item('sandwich', 1, 20, 11, 'Sandwich', lib('bread-slice')),
            again(7),
            item('burger', 2, 25, 6, '2x Burger', lib('burger')),
            item('water', 1, 10, 12, 'Water', lib('bottle-water')),
            cash(50, 8),
            item('sprunk', 3, 10, 6, '3x Soda', lib('glass-water')),
            cash(100, 3, { sound = 'Win_Big' }),
            item('sandwich', 2, 20, 6, '2x Subs', lib('bread-slice')),
        },
    },

    {
        id = 'arcade',
        business = true,
        design = 'ice',
        fill_a = flat('#1c4c9c'),
        fill_b = flat('#e3b51c'),
        band = 'color', band_color = '#0f2147', hub_fill = color('#0f2147'), hub_rim = 'color', rim_color = '#e3b51c', hub_ink = '#e3b51c',
        hub_logo = lib('gamepad'), hub_text = 'Game On',
        font = 'segoeblack', upper = true,
        frame = 'paint', frame_paint = 'blue', lights = 'warm', chase_color = '#ffd968',
        slots = {
            cash(1000, 1, { sound = 'Win_Huge', text = 'High Score', icon = lib('trophy'), fill = flat('#c3301f'), ink = '#ffffff' }),
            cash(25, 14, { icon = lib('coins') }),
            item('sprunk', 1, 10, 12, 'Soda', lib('glass-water')),
            again(9, { text = 'Extra Life', icon = lib('heart') }),
            cash(50, 11, { icon = lib('coins') }),
            nothing(10, { text = 'Game Over', icon = lib('skull') }),
            item('burger', 1, 25, 9, 'Burger', lib('burger')),
            cash(100, 7, { icon = lib('star') }),
            item('sprunk', 2, 10, 8, '2x Soda', lib('glass-water')),
            cash(250, 3, { sound = 'Win_Big', icon = lib('star') }),
            cash(75, 8, { icon = lib('coins') }),
            nothing(8, { text = 'Game Over', icon = lib('circle-dot') }),
        },
    },

    {
        id = 'pawn_shop',
        business = true,
        design = 'oak',
        fill_a = color('#5a1414'),
        fill_b = fill('material', { map = 'brushed', color = '#b8862e' }),
        ink = '',
        band = 'brass', hub_fill = color('#2a0a0a'), hub_rim = 'brass', hub_ink = '#e9cf8a',
        hub_logo = lib('ring'), hub_text = 'Cash For Gold',
        font = 'georgia',
        frame = 'brass', lights = 'warm',
        slots = {
            item('diamond_ring', 1, 2500, 1, 'Diamond', pack('gold_ring'), { sound = 'Win_Huge', fill = GOLD, ink = '#2a1c05' }),
            cash(100, 14),
            item('goldchain', 1, 500, 6, 'Gold Chain', pack('gold_chain')),
            nothing(12, { text = 'No Deal', icon = lib('scroll') }),
            cash(250, 9),
            item('rolex', 1, 1500, 2, 'Gold Watch', pack('gold_watch'), { sound = 'Win_Big' }),
            again(7),
            cash(50, 14),
            item('goldchain', 2, 500, 2, '2x Chain', pack('gold_chain')),
            cash(500, 4, { icon = pack('cash_stack') }),
            nothing(10, { text = 'Lowball', icon = lib('coins') }),
            cash(150, 10),
        },
    },

    {
        id = 'fuel_24',
        business = true,
        design = 'ice',
        fill_a = color('#0b4ea2'),
        fill_b = color('#d7262e'),
        ink = '#ffffff',
        band = 'chrome', hub_fill = color('#ffffff'), hub_rim = 'color', rim_color = '#d7262e', hub_ink = '#0b4ea2',
        hub_logo = lib('store'), hub_text = '',
        font = 'franklin', upper = true,
        frame = 'paint', frame_paint = 'blue', lights = 'white',
        slots = {
            item('sandwich', 1, 20, 12, 'Sandwich', lib('bread-slice'), { fill = color('#ffffff'), ink = '#0b4ea2' }),
            nothing(14, { fill = color('#d7262e') }),
            item('sprunk', 1, 10, 14, 'Soda', lib('glass-water'), { fill = color('#0b4ea2') }),
            item('jerry_can', 3, 150, 2, 'Free Fuel', lib('gas-pump'), { sound = 'Win_Big', fill = color('#ffffff'), ink = '#0b4ea2' }),
            item('coffee', 1, 15, 12, 'Coffee', lib('mug-hot'), { fill = color('#d7262e') }),
            again(8, { fill = color('#0b4ea2') }),
            item('burger', 1, 25, 10, 'Burger', lib('burger'), { fill = color('#ffffff'), ink = '#0b4ea2' }),
            nothing(14, { fill = color('#d7262e') }),
            item('sprunk', 2, 10, 6, '2x Soda', lib('glass-water'), { fill = color('#0b4ea2') }),
            nothing(14, { fill = color('#d7262e') }),
        },
    },

    {
        id = 'winter_holiday',
        design = 'carnival',
        fill_a = fill('gradient', { color = '#d0102f', color2 = '#7a0718', style = 'radial' }),
        fill_b = fill('gradient', { color = '#1b8a3c', color2 = '#0a3d1a', style = 'radial' }),
        ink = '#ffffff',
        band = 'gold', hub_fill = fill('material', { map = 'marble', color = '#f4f6f8' }), hub_rim = 'gold', hub_ink = '#b0102a',
        hub_logo = lib('snowflake'), hub_text = 'Happy Holidays',
        font = 'georgia',
        frame = 'paint', frame_paint = 'white', lights = 'warm',
        motion = 'sparkle', motion_speed = 22, motion_opacity = 30,
        slots = {
            car('tropos', 80000, 1, { fill = GOLD, ink = '#2a1c05' }),
            cash(500, 14, { icon = lib('candy-cane') }),
            cash(2500, 9, { icon = pack('present') }),
            mystery(6, { icon = pack('gift_box') }),
            cash(1000, 14, { icon = lib('snowflake') }),
            cash(10000, 2, { sound = 'Win_Big', icon = pack('treasure_chest') }),
            cash(750, 14, { icon = lib('tree') }),
            again(6, { icon = lib('sleigh') }),
            cash(5000, 5, { icon = pack('present') }),
            cash(1500, 12, { icon = lib('mitten') }),
            mystery(6, { icon = pack('gift_box') }),
            cash(2000, 10, { icon = lib('holly-berry') }),
        },
    },

    {
        id = 'spooky',
        design = 'classic',
        fill_a = fill('gradient', { color = '#5b1f8f', color2 = '#1c0730', style = 'radial' }),
        fill_b = color('#0d0d10'),
        ink = '#a6ff4d',
        band = 'color', band_color = '#ff7518', hub_fill = color('#0d0d10'), hub_rim = 'color', rim_color = '#ff7518', hub_ink = '#ff9a3c',
        hub_logo = lib('ghost'), hub_text = 'Trick or Treat',
        font = 'impact', upper = true,
        frame = 'paint', frame_paint = 'purple', lights = 'green',
        motion = 'swirl', motion_speed = 20, motion_opacity = 22, motion_color = '#8f4dff',
        slots = {
            cash(13000, 1, { sound = 'Win_Huge', icon = lib('skull'), fill = color('#ff7518'), ink = '#0d0d10' }),
            item('twerks_candy', 2, 10, 14, '2x Candy', lib('candy-cane')),
            cash(300, 12, { icon = lib('spider') }),
            nothing(10, { text = 'Trick', icon = lib('ghost') }),
            cash(666, 6, { icon = lib('skull-crossbones') }),
            mystery(6, { icon = lib('hat-wizard') }),
            item('snikkel_candy', 3, 10, 12, '3x Treats', lib('cookie')),
            cash(1300, 4, { sound = 'Win_Big', icon = lib('moon') }),
            again(6, { icon = lib('broom') }),
            cash(500, 10, { icon = lib('spider') }),
            nothing(10, { text = 'Trick', icon = lib('ghost') }),
            cash(3100, 2, { sound = 'Win_Big', icon = lib('dragon') }),
        },
    },

    {
        id = 'sweetheart',
        design = 'gold',
        fill_a = fill('gradient', { color = '#e5383b', color2 = '#660708', style = 'radial' }),
        fill_b = color('#ffd9e2'),
        ink = '',
        band = 'gold', hub_fill = fill('gradient', { color = '#c9184a', color2 = '#590d22', style = 'radial' }), hub_rim = 'gold', hub_ink = '#ffe5ec',
        hub_logo = lib('heart'), hub_text = 'Sweetheart',
        font = 'palatino',
        frame = 'paint', frame_paint = 'pink', lights = 'pink',
        motion = 'sparkle', motion_speed = 18, motion_opacity = 18, motion_color = '#ffd9e2',
        slots = {
            item('diamond_ring', 1, 4000, 1, 'Diamond', pack('gold_ring'), { sound = 'Win_Huge', fill = GOLD, ink = '#590d22' }),
            cash(250, 14, { icon = lib('heart') }),
            item('snikkel_candy', 2, 10, 12, 'Chocolates', lib('cookie')),
            cash(1000, 8, { icon = lib('envelope') }),
            mystery(5, { icon = pack('present') }),
            cash(500, 13, { icon = lib('heart') }),
            item('wine', 1, 35, 10, 'Wine', lib('wine-glass')),
            again(6),
            item('goldchain', 1, 2000, 2, 'Gold Chain', pack('gold_chain'), { sound = 'Win_Big' }),
            cash(750, 12, { icon = lib('heart') }),
            nothing(9, { text = 'Heartbreak', icon = lib('heart-crack') }),
            cash(2500, 4, { icon = lib('gem') }),
        },
    },

    {
        id = 'new_year',
        design = 'gold',
        fill_a = fill('gradient', { color = '#26318f', color2 = '#05071f', style = 'radial' }),
        fill_b = fill('material', { map = 'brushed', color = '#d4af37' }),
        ink = '',
        band = 'gold', hub_fill = fill('gradient', { color = '#1d2470', color2 = '#05071f', style = 'radial' }), hub_rim = 'gold', hub_ink = '#f3d27a',
        hub_logo = lib('champagne-glasses'), hub_text = 'Happy New Year',
        font = 'segoeblack',
        frame = 'gold', lights = 'warm',
        motion = 'sparkle', motion_speed = 28, motion_opacity = 30, motion_color = '#ffe7a3',
        slots = {
            cash(100000, 1, { sound = 'Win_Huge', icon = pack('gold_bar'), fill = color('#05071f'), ink = '#f3d27a' }),
            cash(1000, 14, { icon = lib('star') }),
            item('firework1', 2, 150, 11, 'Fireworks', lib('wand-magic-sparkles')),
            cash(2026, 8, { icon = lib('champagne-glasses') }),
            mystery(5, { icon = pack('gift_box') }),
            cash(1500, 13, { icon = lib('star') }),
            item('wine', 1, 35, 11, 'Bubbly', pack('champagne')),
            cash(10000, 2, { sound = 'Win_Big', icon = pack('note_fan') }),
            again(6, { icon = lib('clock') }),
            cash(5000, 4, { icon = lib('gem') }),
            item('firework3', 3, 150, 6, 'Big Boom', lib('wand-magic-sparkles')),
            cash(2500, 10, { icon = lib('champagne-glasses') }),
        },
    },
}

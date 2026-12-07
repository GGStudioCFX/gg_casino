casino = casino or {}

casino.wheel = casino.wheel or {}

local W = casino.wheel

W.TYPES = { "lucky" }

W.LOOKS = {
    type    = W.TYPES,
    size    = { lucky = { "floor" } },
    theme   = { "gold", "neon", "royal", "candy", "mono", "clean" },
}

W.LOOK_FIELDS = { "type", "size", "theme", "accent", "lucky" }

W.ANCHORS = {
    lucky = {
        floor = {
            axle    = vector3(0.0, 0.0087, 1.5079),
            radius  = 1.30,
            face    = 1.20,
            spot    = { x = -1.21, y = -0.88, heading = -15.8 },
            scene   = { x = 0.0, y = 0.0 },
            edit    = { eye = vector3(-1.3, -4.6, 1.6), aim = vector3(-1.3, 0.0, 1.5), fov = 50.0 },
        },
    },
}

W.MOST = 48

function W.anchorsOf(look)
    local byType = W.ANCHORS[look and look.type] or W.ANCHORS.lucky

    return byType[look and look.size] or byType.floor or W.ANCHORS.lucky.floor
end

W.EFFORT = {
    lucky = {
        floor = {
            low  = { ms = 8000 },
            med  = { ms = 8000 },
            high = { ms = 8000 },
        },
    },
}

W.JITTER_MS = 800

W.GRAB = {
    pull   = { ms = 505, deg = 65.0, ease = 2.0 },
}

W.COAST = 2.5

W.HAND_WAIT_MS = 1500

W.EASE = 2.6

W.TEASE_MS = 1500

W.REVEAL_MS = 4000

W.SPIN_BAG = "ggCasinoWheel"
W.BAG_KEEP_MS = W.REVEAL_MS + 2000

function W.effortOf(look, effort)
    local byType = W.EFFORT[look and look.type] or W.EFFORT.lucky
    local bySize = byType[look and look.size] or byType.any or byType.floor

    return bySize[effort] or bySize.med
end

function W.grabOf()
    local grab = W.GRAB.pull

    return { ms = grab.ms, deg = grab.deg, ease = grab.ease }
end

function W.travelFor(grab, ms, base, lean)
    local release = grab.deg * (grab.ease or 2.0) / math.max(1, grab.ms)
    local ideal = grab.deg + release * math.max(0, ms - grab.ms) / W.COAST + (lean or 0.0) * 90.0

    return base + math.max(1, math.floor((ideal - base) / 360.0 + 0.5)) * 360.0
end

function W.turnedAt(spin, elapsed)
    local travel = spin.to - spin.from
    local ms = math.max(1, spin.ms)
    local grab = spin.grab

    if type(grab) ~= "table" or not grab.ms or grab.ms <= 0 or not grab.deg or grab.deg <= 0 or grab.deg >= travel or grab.ms >= ms then
        local u = math.max(0.0, math.min(1.0, elapsed / ms))

        return travel * (1.0 - (1.0 - u) ^ W.EASE), (1.0 - u) ^ (W.EASE - 1.0)
    end

    if elapsed <= 0 then return 0.0, 0.0 end

    local ease = grab.ease or 2.0

    if elapsed < grab.ms then
        local u = elapsed / grab.ms

        return grab.deg * u ^ ease, u ^ (ease - 1.0)
    end

    local coast = ms - grab.ms
    local rest = travel - grab.deg
    local power = math.max(1.2, (grab.deg * ease / grab.ms) * coast / rest)
    local left = 1.0 - math.min(1.0, (elapsed - grab.ms) / coast)

    return grab.deg + rest * (1.0 - left ^ power), left ^ (power - 1.0)
end

function W.angleAt(spin, elapsed)
    local turned = W.turnedAt(spin, elapsed)

    return spin.from + turned
end

function W.speedAt(spin, elapsed)
    local _, speed = W.turnedAt(spin, elapsed)

    return speed
end

function W.wedges(wheel)
    local segments = type(wheel) == "table" and type(wheel.segments) == "table" and wheel.segments or {}
    local count = math.max(1, #segments)

    if wheel and wheel.type == "lucky" and casino.lucky then
        local LK = casino.lucky
        local shares = nil

        if type(wheel.lucky) == "table" and wheel.lucky.slot_width == "chance" then shares = LK.shares(segments) end

        if not shares then
            shares = {}

            for index = 1, count do shares[index] = 1.0 / count end
        end

        return LK.spans(shares)
    end

    local size, out = 360.0 / count, {}

    for index = 1, count do
        local from = (index - 1) * size

        out[index] = { from = from, mid = from + size / 2, width = size }
    end

    return out
end

W.KINDS = {
    { id = "nothing", label = "Nothing" },
    { id = "chips",   label = "Chips" },
    { id = "money",   label = "Money" },
    { id = "item",    label = "Item" },
    { id = "vehicle", label = "Vehicle",      staff = true },
    { id = "respin",  label = "Spin again" },
    { id = "mystery", label = "Mystery gift" },
    { id = "service", label = "Service" },
    { id = "export",  label = "Export",       staff = true },
    { id = "event",   label = "Server event", staff = true },
}

local KIND = {}

for _, kind in ipairs(W.KINDS) do KIND[kind.id] = kind end

W.KIND = KIND

W.COLORS = { "#d9b45a", "#151515", "#e9e4d8", "#1f6f4a", "#151515", "#b23a3a", "#e9e4d8", "#2a4f8f" }

W.GLYPHS = { "chips", "cash", "bank", "gift", "respin", "nothing", "star" }

local function text(value, most, fallback)
    if type(value) ~= "string" then return fallback end

    value = value:gsub("[%c]", ""):gsub("^%s+", ""):gsub("%s+$", "")

    if value == "" then return fallback end

    local letters = utf8 and utf8.len(value)

    if letters then return letters <= most and value or value:sub(1, utf8.offset(value, most + 1) - 1) end

    return value:sub(1, most)
end

W.DEFAULT_NAME = "Lucky Wheel"

function W.defaultName()
    return lang and lang.strings and lang.strings.lucky_title or W.DEFAULT_NAME
end

function W.nameOf(label)
    if type(label) ~= "string" or label == "" or label == "GG Prize Wheel" then return W.defaultName() end

    return label
end

local function whole(value, least, most, fallback)
    value = tonumber(value)

    if not value then return fallback end

    value = math.floor(value)

    if value < least then return least end
    if value > most then return most end

    return value
end

local function name(value, pattern, most)
    if type(value) ~= "string" or #value == 0 or #value > most or not value:match(pattern) then return nil end

    return value
end

local function color(value, fallback)
    if type(value) == "string" and value:match("^#%x%x%x%x%x%x$") then return value:lower() end

    return fallback
end

local function oneOf(list, value, fallback)
    for _, entry in ipairs(list or {}) do
        if entry == value then return value end
    end

    return fallback
end

local cleanPrize

local function words(value, most)
    if type(value) ~= "string" then return nil end

    value = value:gsub("[%c<>]", " "):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")

    if value == "" then return nil end

    return value:sub(1, most)
end

W.words = words

function W.serviceImage(spec)
    if type(spec) ~= "string" or spec == "" or #spec > 300 then return nil end
    if spec:match("^lib:[%w%-]+$") or spec:match("^pack:pack/[%w_%-]+%.webp$") then return spec end
    if spec:find("[%s\"'()<>\\`]") then return nil end
    if spec:match("^url:https://[%w%-%.]+/") or spec:match("^url:nui://[%w_%-]+/") then return spec end

    return nil
end

local REF = "abcdefghjkmnpqrstuvwxyz23456789"

function W.serviceRef(ref)
    if type(ref) == "string" and ref:match("^[%w]+$") and #ref >= 4 and #ref <= 16 then return ref end

    local out = {}

    for index = 1, 8 do
        local at = math.random(1, #REF)

        out[index] = REF:sub(at, at)
    end

    return table.concat(out)
end

function W.uniqueRefs(segments)
    local seen = {}

    for _, segment in ipairs(segments or {}) do
        local prize = type(segment) == "table" and segment.prize or nil

        if type(prize) == "table" and prize.kind == "service" then
            while seen[prize.ref] do prize.ref = W.serviceRef(nil) end

            seen[prize.ref] = true
        end
    end

    return segments
end

local function chipValue()
    local s = cfg and cfg.settings and cfg.settings.cage

    return math.max(1, tonumber(s and s.chip_value) or 1)
end

local function cleanBox(box, staff)
    if type(box) ~= "table" then return nil, "wheel_box_empty" end

    local out = {}

    for index, entry in ipairs(box) do
        if index > 24 then break end
        if type(entry) ~= "table" then return nil, "wheel_bad_prize" end

        local prize, why = cleanPrize(entry.prize, staff, true)

        if not prize then return nil, why end

        out[#out + 1] = {
            label  = text(entry.label, 24, "?"),
            weight = whole(entry.weight, 1, 1000000, 1),
            prize  = prize,
        }
    end

    if #out == 0 then return nil, "wheel_box_empty" end

    return out
end

cleanPrize = function(prize, staff, inBox)
    if type(prize) ~= "table" then return { kind = "nothing" } end

    local kind = KIND[prize.kind]

    if not kind then return nil, "wheel_bad_prize" end
    if kind.staff and not staff then return nil, "wheel_staff_prize" end
    if inBox and (prize.kind == "mystery" or prize.kind == "respin") then return nil, "wheel_box_nested" end

    local worth = prize.worth ~= nil and whole(prize.worth, 0, 1000000000, 0) or nil

    if prize.kind == "nothing" or prize.kind == "respin" then return { kind = prize.kind } end

    if prize.kind == "chips" then
        local amount = whole(prize.amount, 1, 1000000000, nil)

        if not amount then return nil, "wheel_bad_amount" end

        return { kind = "chips", amount = amount }
    end

    if prize.kind == "money" then
        local amount = whole(prize.amount, 1, 1000000000, nil)
        local account = name(prize.account or "cash", "^[%w_]+$", 32)

        if not amount then return nil, "wheel_bad_amount" end
        if not account then return nil, "wheel_bad_account" end

        return { kind = "money", account = account, amount = amount, worth = worth }
    end

    if prize.kind == "item" then
        local item = name(prize.item, "^[%w_%-%.]+$", 64)

        if not item then return nil, "wheel_bad_item" end

        local count = whole(prize.count, 1, 10000, 1)
        local value = whole(prize.value, 0, 1000000000, 0)

        if not worth and value > 0 then worth = math.floor(value * count / chipValue() + 0.5) end

        if value <= 0 and worth and worth > 0 then value = math.max(1, math.floor(worth * chipValue() / count + 0.5)) end

        return { kind = "item", item = item, count = count, value = value > 0 and value or nil, worth = worth }
    end

    if prize.kind == "vehicle" then
        local model = name(prize.model, "^[%w_]+$", 32)

        if not model then return nil, "wheel_bad_vehicle" end

        local value = whole(prize.value, 0, 1000000000, 0)

        if not worth and value > 0 then worth = math.floor(value / chipValue() + 0.5) end
        if value <= 0 and worth and worth > 0 then value = math.floor(worth * chipValue() + 0.5) end

        return { kind = "vehicle", model = model:lower(), value = value > 0 and value or nil, worth = worth }
    end

    if prize.kind == "mystery" then
        if prize.box == nil or (type(prize.box) == "table" and next(prize.box) == nil) then return { kind = "mystery" } end

        local box, why = cleanBox(prize.box, staff)

        if not box then return nil, why end

        return { kind = "mystery", box = box }
    end

    if prize.kind == "export" then
        local resource = name(prize.resource, "^[%w_%-]+$", 64)
        local export = name(prize.export, "^[%w_]+$", 64)

        if not resource or not export then return nil, "wheel_bad_export" end

        return { kind = "export", resource = resource, export = export, args = text(prize.args, 256, nil), worth = worth }
    end

    if prize.kind == "event" then
        local event = name(prize.event, "^[%w_%-:%.]+$", 96)

        if not event then return nil, "wheel_bad_event" end

        return { kind = "event", event = event, args = text(prize.args, 256, nil), worth = worth }
    end

    if prize.kind == "service" then
        local named = words(prize.name, 40)

        if not named then return nil, "wheel_bad_service" end

        return {
            kind   = "service",
            name   = named,
            desc   = words(prize.desc, 200),
            redeem = words(prize.redeem, 200),
            image  = W.serviceImage(prize.image),
            ref    = W.serviceRef(prize.ref),
            worth  = worth,
        }
    end

    return nil, "wheel_bad_prize"
end

W.cleanPrize = cleanPrize

function W.filled(prize)
    if type(prize) ~= "table" or prize.biz then return prize end

    if (prize.kind == "item" or prize.kind == "vehicle") and prize.value == nil and prize.worth ~= nil then
        local clean = cleanPrize(prize, true, true)

        if clean then prize.value = clean.value end
    elseif prize.kind == "mystery" and type(prize.box) == "table" then
        for _, entry in ipairs(prize.box) do
            if type(entry) == "table" then W.filled(entry.prize) end
        end
    end

    return prize
end

function W.mysteryPool(segments, index)
    local pool = {}

    for other, segment in ipairs(segments or {}) do
        local prize = type(segment) == "table" and segment.prize or nil
        local kind = type(prize) == "table" and prize.kind or "nothing"

        if other ~= index and kind ~= "mystery" and kind ~= "nothing" and kind ~= "respin" and (tonumber(segment.weight) or 0) > 0 then
            pool[#pool + 1] = { index = other, label = segment.label, weight = segment.weight, prize = prize }
        end
    end

    return pool
end

local OUTLINE = { wheel = true, none = true, thin = true, medium = true, thick = true }

local function cleanFace(face)
    if type(face) ~= "table" then return nil end

    local LK = casino.lucky
    local fill = nil

    if LK and type(face.fill) == "table" then
        fill = LK.fill(face.fill, true)

        if fill.type == "none" then fill = nil end
    end

    return {
        text          = type(face.text) == "string" and face.text:gsub("[%c]", ""):sub(1, 48) or "",
        show_text     = face.show_text ~= false,
        icon          = type(face.icon) == "string" and #face.icon <= 512 and face.icon or "auto",
        icon_size     = whole(face.icon_size, 30, 300, 100),
        outline       = OUTLINE[face.outline] and face.outline or "wheel",
        outline_color = color(face.outline_color, ""),
        fill          = fill,
        ink           = color(face.ink, ""),
        sound         = type(face.sound) == "string" and #face.sound <= 32 and face.sound:match("^[%w_]+$") and face.sound or "auto",
    }
end

W.cleanFace = cleanFace

local LUCKY_EXTRA = { "hub_logo", "logo_size", "hub_text", "logo" }
local FILLS = { fill_all = true, fill_a = true, fill_b = true, back = true, hub_fill = true }

local function cleanLucky(look)
    local LK = casino.lucky

    if not LK then return nil end

    look = type(look) == "table" and look or {}

    local out = {}

    local function keep(key)
        local value = look[key]
        local kind = type(value)

        if kind == "string" then
            out[key] = value:gsub("[%c]", ""):sub(1, 512)
        elseif kind == "number" and value == value and value > -1e9 and value < 1e9 then
            out[key] = value
        elseif kind == "boolean" then
            out[key] = value
        elseif kind == "table" and FILLS[key] then
            out[key] = LK.fill(value, true)
        elseif kind == "table" and key == "logo" then
            out.logo = LK.logoOf(value)
        end
    end

    for _, key in ipairs(LK.LOOK_KEYS) do keep(key) end
    for _, key in ipairs(LUCKY_EXTRA) do keep(key) end

    out.slot_width = out.slot_width == "chance" and "chance" or "even"

    return out
end

W.cleanLucky = cleanLucky

function W.cleanLook(def)
    def = type(def) == "table" and def or {}

    return {
        type    = "lucky",
        size    = "floor",
        theme   = oneOf(W.LOOKS.theme, def.theme, "gold"),
        accent  = color(def.accent, nil),
        lucky   = cleanLucky(def.lucky),
    }
end

function W.clean(def, staff)
    if type(def) ~= "table" then return nil, "wheel_no_segments" end
    if type(def.segments) ~= "table" or #def.segments == 0 then return nil, "wheel_no_segments" end

    local wheel = W.cleanLook(def)

    if #def.segments > W.mostOf(wheel) then return nil, "wheel_too_many" end

    local segments, total = {}, 0

    for index, segment in ipairs(def.segments) do
        if type(segment) ~= "table" then return nil, "wheel_bad_prize" end

        local prize, why = cleanPrize(segment.prize, staff, false)

        if not prize then return nil, why end

        local limited = prize.kind ~= "nothing" and prize.kind ~= "respin"
        local most = limited and whole(segment.day_most, 0, 100000, 0) or 0

        segments[index] = {
            label  = text(segment.label, 24, "?"),
            color  = color(segment.color, nil),
            weight = whole(segment.weight, staff and 0 or 1, 1000000, 1),
            prize  = prize,
            face   = cleanFace(segment.face),
            stock  = limited and segment.stock ~= nil and whole(segment.stock, 0, 1000000, nil) or nil,
            day_most = most > 0 and most or nil,
        }

        total = total + segments[index].weight
    end

    if total <= 0 then return nil, "wheel_bad_weight" end

    W.uniqueRefs(segments)

    for index, segment in ipairs(segments) do
        if segment.prize.kind == "mystery" and not segment.prize.box then
            local weight, sum = 0, 0

            for _, entry in ipairs(W.mysteryPool(segments, index)) do
                weight = weight + entry.weight
                sum = sum + entry.weight * casino.odds.worth(entry.prize)
            end

            if weight <= 0 then return nil, "wheel_box_empty" end

            segment.prize.worth = math.floor(sum / weight + 0.5)
        end
    end

    wheel.label    = W.nameOf(text(def.label, 40, W.defaultName()))
    wheel.price   = whole(def.price, staff and 0 or 1, 1000000000, staff and 0 or 1)
    wheel.every    = whole(def.every, 0, 604800, 0)
    wheel.boost    = def.boost == true
    wheel.segments = segments
    wheel.pay      = (def.pay == "cash" or def.pay == "bank" or def.pay == "item") and def.pay or "chips"

    if wheel.pay == "item" then
        wheel.pay_item = name(def.pay_item, "^[%w_%-%.]+$", 64)

        if not wheel.pay_item then return nil, "wheel_bad_ticket" end

        wheel.price = whole(def.price, 1, 1000, 1)
    end

    local limit = whole(def.limit, 0, 1000, 0)

    wheel.limit    = limit > 0 and limit or nil
    wheel.garage   = type(def.garage) == "string" and def.garage:match("^%s*([%w_%-%.' ]-)%s*$") or nil

    if wheel.garage == "" then wheel.garage = nil end
    if wheel.garage then wheel.garage = wheel.garage:sub(1, 64) end
    wheel.daily    = def.daily == true
    wheel.off      = def.off == true or nil

    if type(def.blip) == "table" then
        wheel.blip = { sprite = whole(def.blip.sprite, 1, 1000, 679), color = whole(def.blip.color, 0, 85, 27) }
    end

    return wheel
end

function W.chipPrice(wheel)
    local price = tonumber(wheel and wheel.price) or 0

    if wheel and (wheel.pay == "cash" or wheel.pay == "bank") then return price / chipValue() end
    if wheel and wheel.pay == "item" then return 0 end

    return price
end

function W.dollarPrice(wheel)
    local price = tonumber(wheel and wheel.price) or 0

    if wheel and (wheel.pay == "cash" or wheel.pay == "bank") then return price end
    if wheel and wheel.pay == "item" then return 0 end

    return price * chipValue()
end

function W.dollarsOf(prize, segments, index, depth)
    if type(prize) ~= "table" then return 0 end

    local kind = prize.kind

    if kind == "nothing" or kind == "respin" then return 0 end
    if kind == "money" then return math.max(0, tonumber(prize.amount) or 0) end
    if kind == "chips" then return math.max(0, tonumber(prize.amount) or 0) * chipValue() end

    if kind == "item" or kind == "vehicle" then
        local value = tonumber(prize.value) or 0

        if value > 0 then
            return kind == "item" and value * math.max(1, math.floor(tonumber(prize.count) or tonumber(prize.amount) or 1)) or value
        end
    end

    if kind == "mystery" then
        depth = depth or 0

        local box = type(prize.box) == "table" and #prize.box > 0 and prize.box or nil

        if not box and segments and index then box = W.mysteryPool(segments, index) end
        if not box or depth >= 4 then return 0 end

        local total, sum = 0, 0

        for _, entry in ipairs(box) do
            local weight = math.max(0, math.floor(tonumber(type(entry) == "table" and entry.weight) or 0))

            if weight > 0 then
                total = total + weight
                sum = sum + weight * W.dollarsOf(entry.prize, nil, nil, depth + 1)
            end
        end

        return total > 0 and sum / total or 0
    end

    return math.max(0, tonumber(prize.worth) or 0) * chipValue()
end

function W.dollarOdds(segments, price, boost)
    local priced = {}

    for index, segment in ipairs(segments or {}) do
        local prize = type(segment.prize) == "table" and segment.prize or { kind = "nothing" }

        priced[index] = {
            label = segment.label, weight = segment.weight,
            prize = { kind = prize.kind, amount = prize.amount, worth = W.dollarsOf(prize, segments, index) },
        }
    end

    return casino.odds.wheel(priced, price, boost)
end

function W.mostOf(look)
    if look and look.type == "lucky" and casino.lucky then return casino.lucky.MAX_SLOTS end

    return W.MOST
end

local GLYPH = { chips = "chips", mystery = "gift", respin = "respin", nothing = "nothing", export = "star", event = "star", service = "gift" }

function W.imageOf(item)
    if type(item) ~= "string" or item == "" then return nil end

    local inventory = gg.inventory

    if not inventory or type(inventory.getImageUrl) ~= "function" then return nil end

    local ok, url = pcall(inventory.getImageUrl, item)

    if ok and type(url) == "string" and url ~= "" then return url end

    return nil
end

function W.iconOf(prize)
    if type(prize) ~= "table" then return "nothing" end
    if prize.kind == "money" then return prize.account == "bank" and "bank" or "cash" end
    if prize.kind == "item" then return W.imageOf(prize.item) or "star" end

    return GLYPH[prize.kind] or "star"
end

function W.boxOf(prize, segments, index)
    if type(prize) ~= "table" or prize.kind ~= "mystery" then return nil end

    local box = prize.box

    if type(box) ~= "table" then box = segments and W.mysteryPool(segments, index) or nil end
    if type(box) ~= "table" or #box == 0 then return nil end

    local out = {}

    for index, entry in ipairs(box) do
        local inner = type(entry) == "table" and type(entry.prize) == "table" and entry.prize or { kind = "nothing" }

        out[index] = {
            label  = type(entry) == "table" and entry.label or "?",
            kind   = inner.kind or "nothing",
            icon   = W.iconOf(inner),
            weight = type(entry) == "table" and tonumber(entry.weight) or 1,
        }
    end

    return out
end

function W.public(wheel, outOf)
    if not wheel then return nil end

    local segments = {}
    local live = nil

    for index, segment in ipairs(wheel.segments or {}) do
        if outOf and outOf(index) then
            live = live or {}
            live[index] = true
        end
    end

    for index, segment in ipairs(wheel.segments or {}) do
        local prize = type(segment.prize) == "table" and segment.prize or { kind = "nothing" }

        segments[index] = {
            label   = segment.label,
            color   = segment.color,
            weight  = segment.weight,
            kind    = prize.kind or "nothing",
            icon    = W.iconOf(prize),
            item    = prize.kind == "item" and prize.item or nil,
            count   = prize.kind == "item" and prize.count or nil,
            amount  = (prize.kind == "chips" or prize.kind == "money") and prize.amount or nil,
            account = prize.kind == "money" and prize.account or nil,
            model   = prize.kind == "vehicle" and prize.model or nil,
            service = prize.kind == "service" and prize.name or nil,
            image   = prize.kind == "service" and prize.image or nil,
            worth   = casino.odds.worth(prize),
            face    = segment.face,
            box     = W.boxOf(prize, wheel.segments, index),
            boost   = wheel.boost and casino.odds.boostable(segment) and not (live and live[index]) or nil,
            gone    = live and live[index] or nil,
            left    = segment.stock,
        }
    end

    local drawn = wheel.segments

    if live then
        drawn = {}

        for index, segment in ipairs(wheel.segments) do
            local copy = {}

            for key, value in pairs(segment) do copy[key] = value end

            if live[index] then copy.weight = 0 end

            drawn[index] = copy
        end
    end

    local odds = W.dollarOdds(drawn, W.dollarPrice(wheel), wheel.boost)

    local top, topWorth = nil, 0

    for _, row in ipairs(odds.rows) do
        if row.worth > topWorth then top, topWorth = row.label, row.worth end
    end

    local out = W.cleanLook(wheel)

    out.top      = top
    out.id       = wheel.id
    out.label    = W.nameOf(wheel.label)
    out.price    = wheel.price
    out.every    = wheel.every
    out.boost    = wheel.boost and odds.boost ~= nil or nil
    out.ret      = odds.ret
    out.segments = segments
    out.lucky    = wheel.lucky
    out.pay      = wheel.pay
    out.pay_item = wheel.pay_item
    out.limit    = wheel.limit
    out.daily    = wheel.daily or nil
    out.off      = wheel.off or nil
    out.blip     = wheel.blip

    return out
end

function W.sizeOf(wheel, index, kind, worth)
    if kind == "nothing" or kind == "respin" then return nil end
    if kind == "vehicle" then return "huge" end

    worth = tonumber(worth) or 0

    local segment = wheel.segments[index]
    local sound = segment and segment.face and segment.face.sound

    if kind ~= "mystery" and sound == "Win_Huge" then return "huge" end
    if kind ~= "mystery" and sound == "Win_Big" then return "big" end
    if worth <= 0 then return nil end

    local best, total, asGood = 0, 0, 0

    for _, other in ipairs(wheel.segments) do
        local weight = math.max(0, tonumber(other.weight) or 0)
        local otherKind = type(other.prize) == "table" and other.prize.kind or "nothing"
        local real = otherKind ~= "nothing" and otherKind ~= "mystery" and otherKind ~= "respin"
        local value = real and casino.odds.worth(other.prize) or 0

        if real then best = math.max(best, value) end

        total = total + weight

        if real and value >= worth then asGood = asGood + weight end
    end

    if worth >= best then return "huge" end

    local chance = total > 0 and asGood / total or 1.0
    local LK = casino.lucky

    if chance <= (LK and LK.HUGE_CHANCE or 0.015) then return "huge" end
    if chance <= (LK and LK.BIG_CHANCE or 0.06) then return "big" end

    return "win"
end

W.TEMPLATES = {
    {
        id    = "chips",
        label = "Casino chips",
        def   = {
            label = "Chip Wheel", price = 100, every = 0, boost = true,
            segments = {
                { label = "30 Chips",     weight = 22, prize = { kind = "chips", amount = 30 } },
                { label = "50 Chips",     weight = 20, prize = { kind = "chips", amount = 50 } },
                { label = "Nothing",      weight = 20, prize = { kind = "nothing" } },
                { label = "100 Chips",    weight = 16, prize = { kind = "chips", amount = 100 } },
                { label = "Spin Again",   weight = 6,  prize = { kind = "respin" } },
                { label = "200 Chips",    weight = 6,  prize = { kind = "chips", amount = 200 } },
                { label = "Nothing",      weight = 24, prize = { kind = "nothing" } },
                { label = "500 Chips",    weight = 3,  prize = { kind = "chips", amount = 500 } },
                { label = "70 Chips",     weight = 14, prize = { kind = "chips", amount = 70 } },
                { label = "2,500 Chips",  weight = 1,  prize = { kind = "chips", amount = 2500 } },
            },
        },
    },
    {
        id    = "cash",
        label = "Cash giveaway",
        def   = {
            label = "Cash Giveaway", price = 250, every = 0, boost = true,
            segments = {
                { label = "$100",         weight = 22, prize = { kind = "money", account = "cash", amount = 100 } },
                { label = "Nothing",      weight = 21, prize = { kind = "nothing" } },
                { label = "$250",         weight = 19, prize = { kind = "money", account = "cash", amount = 250 } },
                { label = "Bank $500",    weight = 7,  prize = { kind = "money", account = "bank", amount = 500 } },
                { label = "Spin Again",   weight = 5,  prize = { kind = "respin" } },
                { label = "$150",         weight = 18, prize = { kind = "money", account = "cash", amount = 150 } },
                { label = "Nothing",      weight = 26, prize = { kind = "nothing" } },
                { label = "$1,000",       weight = 3,  prize = { kind = "money", account = "cash", amount = 1000 } },
                { label = "Bank $5,000",  weight = 1,  prize = { kind = "money", account = "bank", amount = 5000 } },
            },
        },
    },
    {
        id    = "shop",
        label = "Shop items",
        def   = {
            label = "Shop Wheel", price = 40, every = 0, boost = false,
            segments = {
                { label = "Bandage",   weight = 18, prize = { kind = "item", item = "bandage",  count = 1, worth = 20 } },
                { label = "Nothing",   weight = 12, prize = { kind = "nothing" } },
                { label = "Lockpick",  weight = 14, prize = { kind = "item", item = "lockpick", count = 1, worth = 40 } },
                { label = "Radio",     weight = 11, prize = { kind = "item", item = "radio",    count = 1, worth = 100 } },
                { label = "Water",     weight = 18, prize = { kind = "item", item = "water",    count = 1, worth = 10 } },
                { label = "Phone",     weight = 2,  prize = { kind = "item", item = "phone",    count = 1, worth = 300 } },
                { label = "Nothing",   weight = 16, prize = { kind = "nothing" } },
                { label = "Armour",    weight = 3,  prize = { kind = "item", item = "armour",   count = 1, worth = 250 } },
                { label = "Spin Again", weight = 6, prize = { kind = "respin" } },
            },
        },
    },
    {
        id    = "food",
        label = "Food and drink",
        def   = {
            label = "Snack Wheel", price = 20, every = 0, boost = false,
            segments = {
                { label = "Water",      weight = 18, prize = { kind = "item", item = "water",    count = 1, worth = 10 } },
                { label = "Burger",     weight = 16, prize = { kind = "item", item = "burger",   count = 1, worth = 25 } },
                { label = "Sprunk",     weight = 16, prize = { kind = "item", item = "sprunk",   count = 1, worth = 12 } },
                { label = "Nothing",    weight = 8,  prize = { kind = "nothing" } },
                { label = "Sandwich",   weight = 14, prize = { kind = "item", item = "sandwich", count = 1, worth = 20 } },
                { label = "Coffee",     weight = 14, prize = { kind = "item", item = "coffee",   count = 1, worth = 15 } },
                { label = "Spin Again", weight = 6,  prize = { kind = "respin" } },
                { label = "2 Burgers",  weight = 12, prize = { kind = "item", item = "burger",   count = 2, worth = 50 } },
            },
        },
    },
    {
        id    = "mystery",
        label = "Mystery night",
        def   = {
            label = "Mystery Night", price = 220, every = 0, boost = false,
            segments = {
                { label = "Gift", weight = 10, prize = { kind = "mystery", box = {
                    { label = "250 Chips",   weight = 10, prize = { kind = "chips", amount = 250 } },
                    { label = "Burger",      weight = 8,  prize = { kind = "item", item = "burger", count = 1, worth = 25 } },
                    { label = "1,000 Chips", weight = 3,  prize = { kind = "chips", amount = 1000 } },
                    { label = "Nothing",     weight = 6,  prize = { kind = "nothing" } },
                } } },
                { label = "Nothing", weight = 16, prize = { kind = "nothing" } },
                { label = "Gold Gift", weight = 4, prize = { kind = "mystery", box = {
                    { label = "Gold Chain", weight = 6, prize = { kind = "item", item = "goldchain",    count = 1, worth = 600 } },
                    { label = "Rolex",      weight = 3, prize = { kind = "item", item = "rolex",        count = 1, worth = 1500 } },
                    { label = "Ring",       weight = 2, prize = { kind = "item", item = "diamond_ring", count = 1, worth = 2500 } },
                    { label = "Gold Bar",   weight = 1, prize = { kind = "item", item = "goldbar",      count = 1, worth = 5000 } },
                } } },
                { label = "200 Chips", weight = 24, prize = { kind = "chips", amount = 200 } },
                { label = "Cash Gift", weight = 8, prize = { kind = "mystery", box = {
                    { label = "$250",   weight = 10, prize = { kind = "money", account = "cash", amount = 250 } },
                    { label = "$1,000", weight = 4,  prize = { kind = "money", account = "cash", amount = 1000 } },
                    { label = "$2,500", weight = 1,  prize = { kind = "money", account = "cash", amount = 2500 } },
                } } },
                { label = "Spin Again", weight = 6, prize = { kind = "respin" } },
                { label = "Nothing", weight = 22, prize = { kind = "nothing" } },
                { label = "Gift", weight = 10, prize = { kind = "mystery", box = {
                    { label = "500 Chips", weight = 6, prize = { kind = "chips", amount = 500 } },
                    { label = "Coffee",    weight = 8, prize = { kind = "item", item = "coffee", count = 1, worth = 15 } },
                    { label = "Nothing",   weight = 4, prize = { kind = "nothing" } },
                } } },
            },
        },
    },
}

local function chipsName(amount)
    local LK = casino.lucky

    return amount == 1 and "1 Chip" or ("%s Chips"):format(LK and LK.grouped and LK.grouped(amount) or amount)
end

local READY_WORDS = {
    ["Nothing"] = "wheel_ready_nothing", ["Spin Again"] = "wheel_ready_respin", ["Grand Prize"] = "wheel_ready_grand",
    ["Gift"] = "wheel_ready_gift", ["Gold Gift"] = "wheel_ready_gold_gift", ["Cash Gift"] = "wheel_ready_cash_gift",
    ["Bandage"] = "wheel_ready_bandage", ["Lockpick"] = "wheel_ready_lockpick", ["Radio"] = "wheel_ready_radio",
    ["Water"] = "wheel_ready_water", ["Phone"] = "wheel_ready_phone", ["Armour"] = "wheel_ready_armour",
    ["Burger"] = "wheel_ready_burger", ["Sprunk"] = "wheel_ready_sprunk", ["Sandwich"] = "wheel_ready_sandwich",
    ["Coffee"] = "wheel_ready_coffee", ["Gold Chain"] = "wheel_ready_gold_chain", ["Rolex"] = "wheel_ready_rolex",
    ["Ring"] = "wheel_ready_ring", ["Gold Bar"] = "wheel_ready_gold_bar",
}

local function said(key, ...)
    local line = lang and lang.strings and lang.strings[key]

    if type(line) ~= "string" or line == "" then return nil end
    if select("#", ...) == 0 then return line end

    local ok, out = pcall(string.format, line, ...)

    return ok and out or nil
end

local function counted(amount)
    return gg.util.formatNumber(amount, 0)
end

local function readyWords(entry)
    local prize = type(entry) == "table" and entry.prize or nil

    if type(prize) ~= "table" then return end

    local LK, label, kind = casino.lucky, entry.label, prize.kind
    local amount = math.floor(tonumber(prize.amount) or 0)
    local grouped = LK and LK.grouped and LK.grouped(amount) or tostring(amount)
    local out

    if kind == "chips" and label == chipsName(amount) then
        out = amount == 1 and said("wheel_ready_chip") or said("wheel_ready_chips", counted(amount))
    elseif kind == "money" and label == "$" .. grouped and lang and lang.money then
        out = lang.money(amount)
    elseif kind == "money" and label == "Bank $" .. grouped and lang and lang.money then
        out = said("wheel_ready_bank", lang.money(amount))
    elseif kind == "item" and prize.item == "burger" and label == ("%d Burgers"):format(math.floor(tonumber(prize.count) or 0)) then
        out = said("wheel_ready_burgers", math.floor(tonumber(prize.count) or 0))
    elseif READY_WORDS[label] then
        out = said(READY_WORDS[label])
    end

    if out then entry.label = text(out, 24, label) end

    if kind == "mystery" and type(prize.box) == "table" then
        for _, inner in ipairs(prize.box) do readyWords(inner) end
    end
end

local function readyPrize(entry, LK)
    local prize = entry.prize

    if type(prize) ~= "table" then return end

    if prize.kind == "chips" then
        local was = tonumber(prize.amount) or 0

        prize.amount = LK.inChips(was, 1)

        if prize.amount ~= was and entry.label == chipsName(was) then entry.label = chipsName(prize.amount) end
    elseif prize.kind == "item" and tonumber(prize.worth) and prize.value == nil then
        prize.value = math.max(1, math.floor(prize.worth / math.max(1, tonumber(prize.count) or 1) + 0.5))
        prize.worth = nil
    elseif prize.kind == "mystery" and type(prize.box) == "table" then
        for _, inner in ipairs(prize.box) do readyPrize(inner, LK) end
    end
end

local function writtenPrize(entry)
    local prize = entry.prize

    if type(prize) ~= "table" then return end

    if prize.kind == "chips" then
        entry.prize = { kind = "money", account = "cash", amount = tonumber(prize.amount) or 0 }
    elseif prize.kind == "item" and tonumber(prize.worth) and prize.value == nil then
        prize.value = math.max(1, math.floor(prize.worth / math.max(1, tonumber(prize.count) or 1) + 0.5))
        prize.worth = nil
    elseif prize.kind == "mystery" and type(prize.box) == "table" then
        for _, inner in ipairs(prize.box) do writtenPrize(inner) end
    end
end

local function readyNamed(list)
    for _, ready in ipairs(list) do
        local def = ready.def

        if type(def) == "table" then
            def.label = said("wheel_ready_name_" .. tostring(ready.id)) or def.label

            for _, segment in ipairs(def.segments or {}) do readyWords(segment) end
        end
    end

    return list
end

function W.readyWheels()
    local LK = casino.lucky
    local out = schema.copy(W.TEMPLATES)

    if not (LK and LK.inChips and LK.chipPrice) then return readyNamed(out) end

    for _, ready in ipairs(out) do
        local def = ready.def

        if type(def) == "table" then
            local written = schema.copy(def.segments or {})

            for _, segment in ipairs(written) do writtenPrize(segment) end
            for _, segment in ipairs(def.segments or {}) do readyPrize(segment, LK) end

            local price = tonumber(def.price)

            if price and price > 0 then
                local was = W.dollarOdds(written, 1, def.boost).expected
                local now = W.dollarOdds(def.segments or {}, 1, def.boost).expected
                local dollars = was > 0 and price * now / was or price
                local chips = LK.chipPrice(dollars)

                def.dollars = math.max(1, math.floor(dollars + 0.5))

                if chips then
                    def.pay, def.price = "chips", chips
                else
                    def.pay, def.price = "cash", def.dollars
                end
            end
        end
    end

    return readyNamed(out)
end

local STARTER = {
    { label = "100 Chips",    weight = 5000, prize = { kind = "chips", amount = 100 } },
    { label = "Nothing",      weight = 1700, prize = { kind = "nothing" } },
    { label = "Nothing",      weight = 1700, prize = { kind = "nothing" } },
    { label = "Nothing",      weight = 1700, prize = { kind = "nothing" } },
    { label = "Nothing",      weight = 1700, prize = { kind = "nothing" } },
    { label = "Nothing",      weight = 1700, prize = { kind = "nothing" } },
    { label = "Spin Again",   weight = 800,  prize = { kind = "respin" } },
    { label = "Nothing",      weight = 1700, prize = { kind = "nothing" } },
    { label = "Nothing",      weight = 1700, prize = { kind = "nothing" } },
    { label = "Nothing",      weight = 1700, prize = { kind = "nothing" } },
    { label = "Nothing",      weight = 1700, prize = { kind = "nothing" } },
    { label = "25,000 Chips", weight = 6,    prize = { kind = "chips", amount = 25000 } },
}

W.STARTER_CAR_VALUE = 150000

function W.starter(count, car)
    count = math.max(1, math.min(W.MOST, math.floor(tonumber(count) or #STARTER)))

    local segments = {}

    for index = 1, count do
        segments[index] = schema.copy(STARTER[(index - 1) % #STARTER + 1])
    end

    if count == 1 then segments[1] = { label = "100 Chips", weight = 1, prize = { kind = "chips", amount = 100 } } end

    local model = type(car) == "string" and car:match("^%s*([%w_]+)%s*$") or nil

    if model and count > 1 and count < W.MOST then
        for index = #segments, 1, -1 do
            local prize = segments[index].prize

            if prize.kind == "chips" and prize.amount == 25000 then
                table.remove(segments, index)
                break
            end
        end

        table.insert(segments, 1, { label = "Grand Prize", weight = 1, prize = { kind = "vehicle", model = model:lower(), value = W.STARTER_CAR_VALUE } })
    end

    local LK = casino.lucky
    local price = 100

    if LK and LK.inChips then
        price = LK.inChips(price, 1)

        for _, segment in ipairs(segments) do
            if segment.prize.kind == "chips" then
                local was = segment.prize.amount

                segment.prize.amount = LK.inChips(was, 1)

                if segment.prize.amount ~= was then
                    local amount = segment.prize.amount

                    segment.label = amount == 1 and "1 Chip" or ("%s Chips"):format(LK.grouped and LK.grouped(amount) or amount)
                end
            end
        end
    end

    for _, segment in ipairs(segments) do readyWords(segment) end

    local wheel = W.cleanLook({})

    wheel.label, wheel.price, wheel.every, wheel.boost, wheel.segments = W.defaultName(), price, 0, false, segments

    return wheel
end

local function carName(model)
    local LW = casino.luckyWheel

    if LW and LW.face and LW.face.vehicleName then return LW.face.vehicleName(model) end

    local ok, label = pcall(function() return gg.vehicles.label(model) end)
    return ok and type(label) == "string" and label ~= "" and label or model
end

function W.fromTemplate(id, starter, over, vehicleName)
    local LK = casino.lucky
    local template = LK and LK.templateFor(id, true)

    if not template then return nil end

    vehicleName = vehicleName or carName

    local base = schema.copy(LK.NEW_WHEEL)

    base.account = "cash"

    local whole = LK.applyTemplate(base, template, "all")

    if whole then
        local row = LK.overRow(whole, over)

        if LK.paysChips(row) and tonumber(row.price) then LK.pricedIn(row, row.price) end

        return LK.defOf(row, nil, vehicleName)
    end

    local look = LK.applyTemplate(LK.rowOf(starter), template, "look")

    return look and LK.defOf(LK.overRow(look, over), starter, vehicleName) or nil
end

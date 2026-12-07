casino = casino or {}

local W = casino.wheel
local S = casino.wheels
local P = casino.places
local LK = casino.lucky

local B = {}

casino.bizWheels = B
S.biz = B

B.ITEM = "gg_casino_wheel"
B.PREFIX = "biz:"
B.SLOTS_LEAST = 2
B.SLOTS_MOST = 24
B.NAME_MOST = 32
B.WORDS_MOST = 24
B.PRIZE_MOST = 10000000
B.COUNT_MOST = 1000
B.STOCK_MOST = 10000
B.GIFTS_SHOWN = 30
B.PRICE_MOST = 1000000
B.TICKETS_MOST = 100
B.WEIGHT_MOST = 1000
B.FLOAT_MOST = 1000000000
B.HELPERS_MOST = 8
B.HELPER_REACH = 10.0
B.PRESETS_MOST = 20
B.LOG_SHOWN = 60
B.LOG_DAYS = 30
B.CF_DAYS = 365
B.CF_SHOWN = 30
B.CF_BASE = 1000
B.APART = 1.5
B.APART_WHEELS = 4.0
B.CASINO_NEAR = 10.0
B.REACH = 4.0

local KINDS = { money = true, item = true, service = true, nothing = true, respin = true }

B.PRESETS = {
    "diner", "burger_joint", "pizzeria", "coffee_house", "car_dealer", "mechanic", "gas_station", "nightclub",
    "cocktail_bar", "gym", "tattoo", "dispensary", "police_charity", "hospital_charity",
}

do
    local listed = {}

    for _, id in ipairs(B.PRESETS) do listed[id] = true end

    for _, preset in ipairs(LK.PRESETS or {}) do
        if preset.business and not listed[preset.id] then
            B.PRESETS[#B.PRESETS + 1], listed[preset.id] = preset.id, true
        end
    end

    for _, id in ipairs({ "winter_holiday", "spooky", "sweetheart", "new_year" }) do
        if not listed[id] then B.PRESETS[#B.PRESETS + 1], listed[id] = id, true end
    end
end

local rows = {}
local presets = {}
local watching = {}
local busy = {}
local lastAsk = {}
local loaded = false

local TEMPLATE = {}

for _, template in ipairs(LK.TEMPLATES or {}) do TEMPLATE[template.id] = template end

local function wheels()
    return cfg.settings and cfg.settings.wheels or {}
end

local function whole(value, least, most, fallback)
    local n = tonumber(value)

    if not n or n ~= n then return fallback end

    n = math.floor(n)

    if least and n < least then return fallback end
    if most and n > most then return fallback end

    return n
end

local function clamp(value, least, most, fallback)
    local n = tonumber(value)

    if not n or n ~= n then return fallback end

    return math.max(least, math.min(most, math.floor(n)))
end

function B.on()
    return wheels().business ~= false
end

function B.price()
    return clamp(wheels().business_price, 0, 100000000, 25000)
end

function B.most()
    return clamp(wheels().business_most, 1, 50, 1)
end

function B.mayOwn(source)
    if not (casino.owners and casino.owners.mayOwn) then return true end

    local ok, may, why = pcall(casino.owners.mayOwn, source)

    if not ok then return true end
    if may == false then return false, type(why) == "string" and why or "owners_not_listed" end

    return true
end

local function money(n)
    return LK.money(n)
end

local function tell(source, key, status, ...)
    functions.Notify(source, key, status or "error", ...)
end

local function no(why, ...)
    return { ok = false, why = why, text = lang:get(why, ...) }
end

local function cleanText(value, most)
    if type(value) ~= "string" then return "" end

    value = value:gsub("[%c]", " "):gsub("^%s+", ""):gsub("%s+$", ""):gsub("%s%s+", " ")

    if #value > most then value = value:sub(1, most) end

    return value
end

local function copy(value)
    if type(value) ~= "table" then return value end

    local out = {}

    for key, inner in pairs(value) do out[key] = copy(inner) end

    return out
end

local function decode(text)
    if type(text) ~= "string" or text == "" then return nil end

    local ok, value = pcall(json.decode, text)

    return ok and type(value) == "table" and value or nil
end

local function sourceOf(identifier)
    for _, id in ipairs(GetPlayers()) do
        local source = tonumber(id)

        if source and functions.Identifier(source) == identifier then return source end
    end

    return nil
end

local function known(item)
    local ok, data = pcall(gg.inventory.getItemTable, item)

    return ok and data ~= nil and data ~= false
end

local function itemName(item)
    local ok, label = pcall(function() return gg.items.label(item) end)
    return ok and type(label) == "string" and label ~= "" and label or tostring(item)
end

local function dirtyItems()
    local cage = cfg.settings and cfg.settings.cage or {}
    local out = { black_money = true, markedbills = true }

    if type(cage.dirty_item) == "string" and cage.dirty_item ~= "" then out[cage.dirty_item:lower()] = true end

    return out
end

local function defOf(item)
    local ok, data = pcall(gg.inventory.getItemTable, item)

    return ok and type(data) == "table" and data or nil
end

local function chipItems()
    local out = {}
    local cage = cfg.settings and cfg.settings.cage or {}

    for _, row in ipairs(casino.chipKinds and casino.chipKinds.SEVEN or {}) do out[row.item:lower()] = true end

    for _, row in ipairs(type(cage.chips) == "table" and cage.chips or {}) do
        if type(row) == "table" and type(row.item) == "string" and row.item ~= "" then out[row.item:lower()] = true end
    end

    if type(cage.chip_item) == "string" and cage.chip_item ~= "" then out[cage.chip_item:lower()] = true end

    return out
end

function B.isWeapon(item)
    if type(item) ~= "string" then return false end
    if item:lower():find("^weapon_") then return true end

    local def = defOf(item)

    return def ~= nil and (def.weapon == true or (type(def.type) == "string" and def.type:lower() == "weapon"))
end

function B.detailed(item)
    if B.isWeapon(item) then return true end

    local def = defOf(item)

    if not def then return false end

    return def.unique == true or (tonumber(def.degrade) or 0) > 0 or (tonumber(def.decay) or 0) > 0
end

function B.ruledOut(item)
    if type(item) ~= "string" then return nil end

    local list = wheels().not_allowed
    local lower = item:lower()

    for _, name in ipairs(type(list) == "table" and list or {}) do
        if type(name) == "string" and name:lower() == lower then return "bizwheel_not_allowed_item" end
    end

    if wheels().block_weapons ~= false and B.isWeapon(item) then return "bizwheel_weapon_item" end
    if wheels().plain_only ~= false and B.detailed(item) then return "bizwheel_detailed_item" end

    return nil
end

B.RULED = { bizwheel_not_allowed_item = true, bizwheel_weapon_item = true, bizwheel_detailed_item = true }

function B.notAllowed(item)
    return B.ruledOut(item) ~= nil
end

local function bannedOn(wheel)
    local out, seen = {}, {}

    local function add(item)
        if type(item) == "string" and not seen[item] and B.notAllowed(item) then seen[item], out[#out + 1] = true, item end
    end

    for _, segment in ipairs(wheel and wheel.segments or {}) do
        if type(segment) == "table" and type(segment.prize) == "table" and segment.prize.kind == "item" then add(segment.prize.item) end
    end

    if wheel and wheel.pay == "item" then add(wheel.pay_item) end

    return out
end

B.bannedOn = bannedOn

function B.refusedItem(item)
    if type(item) ~= "string" or not item:match("^[%w_%-%.]+$") or #item > 64 then return "bizwheel_bad_item" end

    local lower = item:lower()

    if dirtyItems()[lower] then return "bizwheel_dirty_item" end
    if lower:find("^gg_casino") or chipItems()[lower] then return "bizwheel_casino_item" end

    local ruled = B.ruledOut(item)

    if ruled then return ruled end
    if not known(item) then return "bizwheel_unknown_item" end

    return nil
end

local NEW = 100

local HARMLESS = {
    quality = function(value) return (tonumber(value) or 0) >= NEW end,
    durability = function(value) local n = tonumber(value) return n ~= nil and math.abs(n - NEW) < 0.001 end,
    created = function(value) return tonumber(value) ~= nil end,
}

local WEAR = { quality = true, durability = true, degrade = true, created = true }

local function plainMeta(meta)
    if type(meta) ~= "table" or next(meta) == nil then return true end

    local strict = wheels().plain_only ~= false

    for key, value in pairs(meta) do
        local fine = HARMLESS[key]

        if not ((fine and fine(value)) or (not strict and WEAR[key])) then return false end
    end

    return true
end

B.plainMeta = plainMeta

local function pocketsOf(source)
    local ok, list = pcall(gg.inventory.getItems, source)
    local out = {}

    if not ok or type(list) ~= "table" then return out end

    for key, entry in pairs(list) do
        if type(entry) == "table" and type(entry.name) == "string" then
            local count = math.floor(tonumber(entry.count or entry.amount) or 0)
            local meta = entry.metadata

            if meta == nil then meta = entry.info end

            if count > 0 then
                local mine = out[entry.name] or { count = 0, plain = 0, slots = {} }

                mine.count = mine.count + count

                if plainMeta(meta) then
                    mine.plain = mine.plain + count
                    mine.slots[#mine.slots + 1] = { slot = tonumber(entry.slot) or tonumber(key), count = count, metadata = type(meta) == "table" and meta or nil }
                end

                out[entry.name] = mine
            end
        end
    end

    return out
end

local function takePlain(source, item, count)
    local mine = pocketsOf(source)[item]

    if not mine or mine.plain < count then return 0 end

    local taken = 0

    for _, slot in ipairs(mine.slots) do
        if taken >= count then break end

        local n = math.min(slot.count, count - taken)
        local ok, removed = pcall(gg.inventory.removeItem, source, { item = item, count = n, slot = slot.slot, metadata = functions.MatchMeta(slot.metadata) })

        if ok and removed ~= false and removed ~= nil then taken = taken + n end
    end

    return taken
end

local function canCarry(source, item, count, metadata)
    local ok, yes = pcall(gg.inventory.canCarryitem, source, { item = item, count = count, metadata = metadata })

    return not ok or yes ~= false
end

local function giveOne(source, item, metadata)
    local ok, added = pcall(gg.inventory.addItem, source, { item = item, count = 1, metadata = metadata })

    return ok and added ~= false and added ~= nil
end

local function giveItems(source, item, count)
    if not canCarry(source, item, count) then return false end

    local ok, added = pcall(gg.inventory.addItem, source, { item = item, count = count })

    return ok and added ~= false and added ~= nil
end

local SQL = {
    wheels = [[CREATE TABLE IF NOT EXISTS `gg_studio_casino_bizwheels` (
        `wheel` INT UNSIGNED NOT NULL,
        `place` INT UNSIGNED NOT NULL DEFAULT 0,
        `owner` VARCHAR(64) NOT NULL,
        `owner_name` VARCHAR(64) NULL DEFAULT NULL,
        `name` VARCHAR(64) NOT NULL,
        `cash` BIGINT NOT NULL DEFAULT 0,
        `stock` TEXT NULL,
        `helpers` TEXT NULL,
        `taken` BIGINT UNSIGNED NOT NULL DEFAULT 0,
        `paid` BIGINT UNSIGNED NOT NULL DEFAULT 0,
        `items` INT UNSIGNED NOT NULL DEFAULT 0,
        `tickets` INT UNSIGNED NOT NULL DEFAULT 0,
        `spins` INT UNSIGNED NOT NULL DEFAULT 0,
        `created_at` INT UNSIGNED NOT NULL,
        PRIMARY KEY (`wheel`),
        KEY `owner` (`owner`)
    ) COLLATE utf8mb4_general_ci ENGINE=InnoDB]],

    log = [[CREATE TABLE IF NOT EXISTS `gg_studio_casino_bizwheel_log` (
        `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
        `wheel` INT UNSIGNED NOT NULL,
        `at` INT UNSIGNED NOT NULL,
        `who` VARCHAR(64) NULL DEFAULT NULL,
        `what` VARCHAR(16) NOT NULL,
        `label` VARCHAR(64) NULL DEFAULT NULL,
        `amount` BIGINT NOT NULL DEFAULT 0,
        `item` VARCHAR(64) NULL DEFAULT NULL,
        `count` INT NOT NULL DEFAULT 0,
        `price` BIGINT NOT NULL DEFAULT 0,
        `pay` VARCHAR(8) NULL DEFAULT NULL,
        `flag` VARCHAR(8) NULL DEFAULT NULL,
        PRIMARY KEY (`id`),
        KEY `wheel_at` (`wheel`, `at`)
    ) COLLATE utf8mb4_general_ci ENGINE=InnoDB]],

    presets = [[CREATE TABLE IF NOT EXISTS `gg_studio_casino_bizwheel_presets` (
        `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
        `owner` VARCHAR(64) NOT NULL,
        `name` VARCHAR(64) NOT NULL,
        `setup` MEDIUMTEXT NOT NULL,
        `why` VARCHAR(16) NOT NULL,
        `at` INT UNSIGNED NOT NULL,
        PRIMARY KEY (`id`),
        KEY `owner` (`owner`)
    ) COLLATE utf8mb4_general_ci ENGINE=InnoDB]],

    owed = [[CREATE TABLE IF NOT EXISTS `gg_studio_casino_bizwheel_owed` (
        `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
        `identifier` VARCHAR(64) NOT NULL,
        `kind` VARCHAR(8) NOT NULL,
        `account` VARCHAR(16) NULL DEFAULT NULL,
        `item` VARCHAR(64) NULL DEFAULT NULL,
        `count` INT UNSIGNED NOT NULL DEFAULT 0,
        `amount` BIGINT UNSIGNED NOT NULL DEFAULT 0,
        `why` VARCHAR(16) NULL DEFAULT NULL,
        `at` INT UNSIGNED NOT NULL,
        PRIMARY KEY (`id`),
        KEY `identifier` (`identifier`)
    ) COLLATE utf8mb4_general_ci ENGINE=InnoDB]],

    cf = [[CREATE TABLE IF NOT EXISTS `gg_studio_casino_bizwheel_confiscations` (
        `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
        `at` INT UNSIGNED NOT NULL,
        `wheel` INT UNSIGNED NOT NULL,
        `wheel_name` VARCHAR(64) NULL DEFAULT NULL,
        `place` INT UNSIGNED NOT NULL DEFAULT 0,
        `coords` VARCHAR(64) NULL DEFAULT NULL,
        `area` VARCHAR(96) NULL DEFAULT NULL,
        `house` INT UNSIGNED NULL DEFAULT NULL,
        `casino_name` VARCHAR(64) NULL DEFAULT NULL,
        `owner` VARCHAR(64) NOT NULL,
        `owner_name` VARCHAR(64) NULL DEFAULT NULL,
        `officer` VARCHAR(64) NULL DEFAULT NULL,
        `officer_id` VARCHAR(64) NULL DEFAULT NULL,
        `job` VARCHAR(32) NULL DEFAULT NULL,
        `job_label` VARCHAR(64) NULL DEFAULT NULL,
        `grade` INT NULL DEFAULT NULL,
        `grade_label` VARCHAR(64) NULL DEFAULT NULL,
        `items` TEXT NULL,
        PRIMARY KEY (`id`),
        KEY `owner_at` (`owner`, `at`)
    ) COLLATE utf8mb4_general_ci ENGINE=InnoDB]],

    cfInsert = "INSERT INTO gg_studio_casino_bizwheel_confiscations (at, wheel, wheel_name, place, coords, area, house, casino_name, owner, owner_name, officer, officer_id, job, job_label, grade, grade_label, items) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
    cfItems = "UPDATE gg_studio_casino_bizwheel_confiscations SET items = ? WHERE id = ?",
    cfDrop = "DELETE FROM gg_studio_casino_bizwheel_confiscations WHERE id = ?",
    cfOf = "SELECT * FROM gg_studio_casino_bizwheel_confiscations WHERE owner = ? ORDER BY id DESC LIMIT ?",

    save = "UPDATE gg_studio_casino_bizwheels SET place = ?, name = ?, owner_name = ?, cash = ?, stock = ?, helpers = ?, taken = ?, paid = ?, items = ?, tickets = ?, spins = ? WHERE wheel = ?",
    insert = "INSERT INTO gg_studio_casino_bizwheels (wheel, place, owner, owner_name, name, cash, stock, helpers, created_at) VALUES (?, ?, ?, ?, ?, 0, '{}', '[]', ?)",
    delete = "DELETE FROM gg_studio_casino_bizwheels WHERE wheel = ?",
    logRow = "INSERT INTO gg_studio_casino_bizwheel_log (wheel, at, who, what, label, amount, item, count, price, pay, flag) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
    logOf = "SELECT * FROM gg_studio_casino_bizwheel_log WHERE wheel = ? ORDER BY id DESC LIMIT ?",
    owe = "INSERT INTO gg_studio_casino_bizwheel_owed (identifier, kind, account, item, count, amount, why, at) VALUES (?, ?, ?, ?, ?, ?, ?, ?)",
}

local function stockText(stock)
    local out = {}

    for item, count in pairs(stock or {}) do
        if count > 0 then out[item] = count end
    end

    return next(out) and json.encode(out) or "{}"
end

local function persist(row)
    row.dirty = true

    if row.saving or row.gone then return end

    row.saving = true

    CreateThread(function()
        while row.dirty and not row.gone do
            row.dirty = false

            local ok, err = pcall(MySQL.update.await, SQL.save, {
                row.place, row.name, row.owner_name, row.cash, stockText(row.stock), json.encode(row.helpers or {}),
                row.taken, row.paid, row.items, row.tickets, row.spins, row.wheel,
            })

            if not ok then gg.print.error(("Business wheel %s not saved: %s"):format(tostring(row.wheel), tostring(err))) end
        end

        row.saving = false
    end)
end

local function setStock(row, item, count)
    row.stock[item] = count > 0 and count or nil
end

local function todayOf(row)
    local day = S.dayStart()

    if not row.today or row.today.day ~= day then row.today = { day = day, spins = 0, taken = 0, paid = 0 } end

    return row.today
end

local function log(row, who, what, fields)
    fields = fields or {}

    MySQL.insert(SQL.logRow, {
        row.wheel, os.time(), who and tostring(who):sub(1, 64) or nil, what, fields.label and tostring(fields.label):sub(1, 64) or nil,
        math.floor(tonumber(fields.amount) or 0), fields.item, math.floor(tonumber(fields.count) or 0),
        math.floor(tonumber(fields.price) or 0), fields.pay, fields.flag,
    })
end

local function nameOf(source)
    return functions.PlayerName(source) or ("#" .. tostring(source))
end

function B.roleOf(row, identifier)
    if not row or type(identifier) ~= "string" then return nil end
    if row.owner == identifier then return "owner" end

    for _, helper in ipairs(row.helpers or {}) do
        if helper.id == identifier then return "helper" end
    end

    return nil
end

function B.rowOf(wheel)
    return rows[tonumber(wheel)]
end

function B.mineOf(identifier)
    local out = {}

    for _, row in pairs(rows) do
        if not row.gone and B.roleOf(row, identifier) then out[#out + 1] = row end
    end

    table.sort(out, function(a, b) return a.wheel < b.wheel end)
    return out
end

local function ownedCount(identifier)
    local n = 0

    for _, row in pairs(rows) do
        if not row.gone and row.owner == identifier then n = n + 1 end
    end

    return n
end

function B.sendMine(source)
    local identifier = functions.Identifier(source)
    local out = {}

    if identifier then
        for _, row in ipairs(B.mineOf(identifier)) do out[#out + 1] = { place = row.place, wheel = row.wheel, role = B.roleOf(row, identifier) } end
    end

    local on = B.on() == true
    local RC = casino.giftReceipts
    local gifts = identifier ~= nil and #out == 0 and not on and RC ~= nil and RC.waitingFor ~= nil and RC.waitingFor(identifier) == true

    TriggerClientEvent("gg_casino:bizwheel:mine", source, out, on, gifts)
end

local function crewOf(row)
    local out = {}

    for _, player in ipairs(GetPlayers()) do
        local source = tonumber(player)

        if source and B.roleOf(row, functions.Identifier(source)) then out[#out + 1] = source end
    end

    return out
end

local function cleanIcon(spec)
    if spec == nil or spec == "" or spec == "auto" then return "auto" end
    if type(spec) ~= "string" or #spec > 96 then return nil end
    if spec == "none" then return "none" end
    if spec:match("^lib:[%w%-]+$") then return spec end
    if spec:match("^pack:pack/[%w_%-]+%.webp$") then return spec end

    return nil
end

function B.cleanLogo(spec)
    if spec == nil or spec == "" then return "" end
    if type(spec) ~= "string" or #spec > 300 then return nil end
    if spec:match("^lib:[%w%-]+$") or spec:match("^pack:pack/[%w_%-]+%.webp$") then return spec end

    if not spec:match("^url:https://[%w%.%-]+/[%w%-%._~/%%%?&=]*$") then return nil end

    return LK.pictureHost(spec:sub(5)) and spec or nil
end

function B.cleanPicture(url)
    if url == nil or url == "" then return "" end
    if type(url) ~= "string" or #url > 512 then return nil end
    if url:match("^nui://[%w_%-]+/web/wheel/[%w_%-/%.]+$") and not url:find("%.%.") then return url end

    if not url:match("^https://[%w%.%-]+/[%w%-%._~/%%%?&=]*$") then return nil end

    return LK.pictureHost(url) and url or nil
end

function B.cleanFill(fill, soft)
    if type(fill) ~= "table" then return LK.fill({}, true) end

    local raw = type(fill.picture) == "string" and fill.picture or ""
    local picture = B.cleanPicture(raw)
    local out = LK.fill(fill, true)

    if not picture then
        if out.type == "picture" and not soft then return nil, "bizwheel_bad_picture" end

        picture = ""
    end

    out.picture = picture

    if out.type == "picture" and out.picture == "" then out.type = out.color ~= "" and "color" or "none" end

    return out
end

local FILL_KEYS = { "fill_all", "fill_a", "fill_b", "back", "hub_fill" }

function B.pictureLinks(lucky, segments)
    local seen, count = {}, 0

    local function add(fill)
        if type(fill) ~= "table" or fill.type ~= "picture" or type(fill.picture) ~= "string" or fill.picture == "" then return end
        if seen[fill.picture] then return end

        seen[fill.picture] = true
        count = count + 1
    end

    for _, key in ipairs(FILL_KEYS) do add(type(lucky) == "table" and lucky[key] or nil) end

    for _, segment in ipairs(type(segments) == "table" and segments or {}) do
        add(type(segment) == "table" and type(segment.face) == "table" and segment.face.fill or nil)
    end

    return count
end

function B.cleanLook(lucky)
    lucky = type(lucky) == "table" and lucky or {}

    local out = {}

    for _, key in ipairs(LK.FACE_KEYS) do
        local value = lucky[key]

        if value == nil then value = LK.NEW_WHEEL[key] end

        out[key] = copy(value)
    end

    if type(out.picture) ~= "string" or not out.picture:match("^nui://[%w_%-]+/web/wheel/[%w_%-/%.]+$") then out.picture = "" end
    if out.design == "picture" and out.picture == "" then out.design = LK.NEW_WHEEL.design end
    if out.font == "custom" or (type(out.font_url) == "string" and out.font_url ~= "") then out.font, out.font_url = LK.NEW_WHEEL.font, "" end

    out.hub_logo = B.cleanLogo(out.hub_logo) or LK.HUB_LOGO
    out.hub_text = cleanText(out.hub_text, B.WORDS_MOST)
    out.logo = LK.logoOf(out.logo)
    out.logo_size = clamp(out.logo_size, 40, 160, 100)
    out.slot_width = out.slot_width == "chance" and "chance" or "even"

    for _, key in ipairs(FILL_KEYS) do out[key] = B.cleanFill(out[key], true) end

    if out.fill_mode ~= nil and out.fill_mode ~= "design" and out.fill_mode ~= "all" and out.fill_mode ~= "alternate" then out.fill_mode = "design" end

    out.back_panels = clamp(out.back_panels, 0, 100, LK.BACK_PANELS[3])
    out.brightness = clamp(out.brightness, LK.BRIGHTNESS[1], LK.BRIGHTNESS[2], LK.BRIGHTNESS[3])
    if out.band ~= nil then out.band = LK.oneOf(LK.BANDS, out.band, "design") end

    return out
end

local function cleanPrize(prize, keep)
    if type(prize) ~= "table" then return nil, "bizwheel_bad_prize" end

    local kind = prize.kind == "cash" and "money" or prize.kind

    if not KINDS[kind] then return nil, "bizwheel_bad_prize" end
    if kind == "nothing" or kind == "respin" then return { kind = kind } end

    if kind == "money" then
        local amount = whole(prize.amount, 1, B.PRIZE_MOST, nil)

        if not amount then return nil, "wheel_bad_amount" end

        return { kind = "money", amount = amount, account = prize.account == "bank" and "bank" or "cash" }
    end

    if kind == "service" then
        local image = B.cleanLogo(prize.image)

        if image == nil then return nil, "bizwheel_bad_picture" end

        local out, why = W.cleanPrize({ kind = "service", name = prize.name, desc = prize.desc, redeem = prize.redeem, image = image, ref = prize.ref }, false, false)

        if not out then return nil, why end

        out.worth = nil

        return out
    end

    local refused = B.refusedItem(prize.item)

    if refused and not (B.RULED[refused] and keep and keep[prize.item]) then return nil, refused end

    return { kind = "item", item = prize.item, count = whole(prize.count or prize.amount, 1, B.COUNT_MOST, 1) }
end

B.cleanPrize = cleanPrize

local function autoLabel(prize)
    if prize.kind == "money" then return money(prize.amount) end
    if prize.kind == "item" then
        local name = itemName(prize.item)

        return prize.count > 1 and ("%dx %s"):format(prize.count, name) or name
    end

    if prize.kind == "service" then return prize.name end

    return LK.L("auto_" .. prize.kind)
end

function B.cleanDef(def, keep)
    if type(def) ~= "table" then return nil, "bizwheel_bad_prize" end

    local list = type(def.segments) == "table" and def.segments or {}

    if #list < B.SLOTS_LEAST then return nil, "bizwheel_few_slots" end
    if #list > B.SLOTS_MOST then return nil, "bizwheel_many_slots" end

    local segments, real = {}, false

    for index, segment in ipairs(list) do
        if type(segment) ~= "table" then return nil, "bizwheel_bad_prize", index end

        local prize, why = cleanPrize(segment.prize, keep)

        if not prize then return nil, why, index end
        if prize.kind ~= "respin" then real = true end

        local face = type(segment.face) == "table" and copy(segment.face) or {}

        face.text = cleanText(face.text, B.WORDS_MOST)
        face.icon = cleanIcon(face.icon) or "auto"

        if face.fill ~= nil then
            local fill = B.cleanFill(face.fill, true)

            face.fill = fill.type ~= "none" and fill or nil
        end

        segments[index] = {
            label  = face.text ~= "" and face.text or autoLabel(prize),
            weight = clamp(segment.weight, 1, B.WEIGHT_MOST, 1),
            color  = segment.color,
            face   = face,
            prize  = prize,
            stock  = prize.kind == "service" and tonumber(segment.stock) and clamp(segment.stock, 0, B.STOCK_MOST, 0) or nil,
        }
    end

    if not real then return nil, "bizwheel_all_again" end

    local lucky = B.cleanLook(def.lucky)

    if B.pictureLinks(lucky, segments) > LK.PICTURE_LINKS then return nil, "bizwheel_many_pictures" end

    local name = cleanText(def.label, B.NAME_MOST)
    local pay, price, ticket = def.pay, 0, nil

    if pay == "item" then
        ticket = def.pay_item

        local refused = B.refusedItem(ticket)

        if B.RULED[refused] and keep and keep[ticket] then refused = nil end
        if refused then return nil, refused == "bizwheel_unknown_item" and "wheel_bad_ticket" or refused end

        price = clamp(def.price, 1, B.TICKETS_MOST, 1)
    elseif pay == "cash" or pay == "bank" then
        price = clamp(def.price, 0, B.PRICE_MOST, 0)
    else
        pay = "cash"
    end

    local every = clamp(def.every, 0, 604800, 0)
    local limit = clamp(def.limit, 0, 1000, 0)

    if pay ~= "item" and price == 0 and limit < 1 and every < 60 then limit = 1 end

    local source = {
        type = "lucky", size = "floor", theme = def.theme, accent = def.accent,
        label = name ~= "" and name or lang:get("bizwheel_default_name"), segments = segments, lucky = lucky,
        price = price, pay = pay, pay_item = ticket, every = every, limit = limit, off = def.off == true,
        boost = false, daily = false,
    }

    local wheel, why = W.clean(source, true)

    if not wheel then return nil, why end

    for index, segment in ipairs(wheel.segments) do
        if not KINDS[segment.prize.kind] then return nil, "bizwheel_bad_prize", index end

        if segment.prize.kind ~= "service" then segment.stock = nil end

        segment.day_most = nil

        if segment.prize.kind == "item" then segment.prize.value, segment.prize.worth = nil, nil end
        if segment.prize.kind == "money" then segment.prize.worth = nil end
    end

    wheel.daily, wheel.boost, wheel.blip, wheel.garage = false, false, nil, nil

    return wheel
end

function B.setupOf(wheel)
    return {
        v = 1, label = wheel.label, segments = copy(wheel.segments), lucky = copy(wheel.lucky), theme = wheel.theme, accent = wheel.accent,
        price = wheel.price, pay = wheel.pay, pay_item = wheel.pay_item, every = wheel.every,
        limit = wheel.limit,
    }
end

function B.keptOf(wheel)
    local out = {}

    for _, segment in ipairs(wheel and wheel.segments or {}) do
        local prize = type(segment) == "table" and segment.prize or nil

        if type(prize) == "table" and prize.kind == "item" and type(prize.item) == "string" then out[prize.item] = true end
    end

    if wheel and type(wheel.pay_item) == "string" then out[wheel.pay_item] = true end

    return out
end

local function asMoney(amount)
    amount = math.floor(tonumber(amount) or 0)

    if amount < 1 then return nil end

    return { kind = "money", amount = math.min(amount, B.PRIZE_MOST), account = "cash" }
end

function B.presetDef(id, was)
    local template = TEMPLATE[id]

    if not template or not template.prizes then return nil end

    local row = LK.templateRow(template)
    local def = copy(was or {})

    def.lucky = {}

    for _, key in ipairs(LK.FACE_KEYS) do def.lucky[key] = copy(row[key]) end

    def.segments = {}

    for index, slot in ipairs(row.slots or {}) do
        local segment = LK.segmentOf(slot)
        local prize = segment.prize
        local made = nil

        if prize.kind == "money" then
            made = { kind = "money", amount = prize.amount, account = prize.account == "bank" and "bank" or "cash" }
        elseif prize.kind == "item" then
            if not B.refusedItem(prize.item) then
                made = { kind = "item", item = prize.item, count = prize.count }
            else
                made = asMoney((tonumber(prize.value) or 0) * (tonumber(prize.count) or 1))
            end
        elseif prize.kind == "chips" then
            made = asMoney((tonumber(prize.amount) or 0) * math.max(1, tonumber(cfg.settings.cage and cfg.settings.cage.chip_value) or 1))
        elseif prize.kind == "vehicle" then
            made = asMoney(prize.value)
        elseif prize.kind == "nothing" or prize.kind == "respin" then
            made = { kind = prize.kind }
        end

        local face = copy(segment.face)

        if not made or made.kind ~= prize.kind then face.text, face.icon = "", "auto" end

        def.segments[index] = { weight = segment.weight > 0 and segment.weight or 1, face = face, prize = made or { kind = "respin" } }
    end

    if def.pay ~= "item" then def.price = row.price or LK.STARTER_PRICE end

    return def
end

function B.blankDef(name)
    local function slot(prize, weight) return { weight = weight, face = {}, prize = prize } end

    local lucky = {}

    for _, key in ipairs(LK.FACE_KEYS) do lucky[key] = copy(LK.NEW_WHEEL[key]) end

    lucky.hub_logo, lucky.hub_text, lucky.motion = "lib:store", name or "", "none"

    return {
        label = name, lucky = lucky, pay = "cash", price = LK.STARTER_PRICE, every = 0, limit = 0,
        segments = {
            slot({ kind = "money", amount = LK.STARTER_CASH, account = "cash" }, 1),
            slot({ kind = "nothing" }, 1),
            slot({ kind = "nothing" }, 1),
            slot({ kind = "nothing" }, 1),
            slot({ kind = "respin" }, 1),
            slot({ kind = "nothing" }, 1),
            slot({ kind = "nothing" }, 1),
            slot({ kind = "nothing" }, 1),
        },
    }
end

function B.shortsOf(row, wheel)
    local out, n = {}, 0

    for index, segment in ipairs(wheel and wheel.segments or {}) do
        local prize = segment.prize or {}
        local why = nil

        if (tonumber(segment.weight) or 0) > 0 then
            if not KINDS[prize.kind] then
                why = "prize"
            elseif prize.kind == "money" and (row.cash or 0) < (tonumber(prize.amount) or 0) then
                why = "cash"
            elseif prize.kind == "item" and B.notAllowed(prize.item) then
                why = "banned"
            elseif prize.kind == "item" and (row.stock[prize.item] or 0) < (tonumber(prize.count) or 1) then
                why = "stock"
            end
        end

        if why then out[index], n = why, n + 1 end
    end

    return out, n
end

function B.itemOut(wheel, index)
    local row = wheel and rows[wheel.id]
    local segment = row and wheel.segments[index]
    local prize = segment and segment.prize

    if not prize or prize.kind ~= "item" then return false end
    if B.notAllowed(prize.item) then return true end

    return (row.stock[prize.item] or 0) < (tonumber(prize.count) or 1)
end

function B.gateOf(row, wheel)
    local items, stocked, cash, bad, real = 0, 0, nil, false, false

    for index, segment in ipairs(wheel and wheel.segments or {}) do
        local prize = segment.prize or {}

        if (tonumber(segment.weight) or 0) > 0 then
            if not KINDS[prize.kind] then
                bad = true
            elseif prize.kind == "money" then
                real = true

                if (row.cash or 0) < (tonumber(prize.amount) or 0) and (not cash or prize.amount > cash) then cash = prize.amount end
            elseif prize.kind == "item" then
                items = items + 1

                if not B.itemOut(wheel, index) then stocked, real = stocked + 1, true end
            elseif prize.kind == "nothing" then
                real = true
            elseif prize.kind == "service" then
                if not S.outOf(wheel, index) then real = true end
            end
        end
    end

    local need = math.ceil(items / 2)
    local gate = { open = true, items = items, stocked = stocked, need = need, cash = cash }

    if bad then
        gate.open, gate.why = false, "bizwheel_short"
    elseif wheel and wheel.pay == "item" and B.notAllowed(wheel.pay_item) then
        gate.open, gate.why, gate.said = false, "bizwheel_short_ticket", itemName(wheel.pay_item)
    elseif cash then
        gate.open, gate.why, gate.said = false, "bizwheel_short_cash", money(cash)
    elseif items > 0 and stocked < need then
        gate.open, gate.why, gate.said = false, "bizwheel_short_stock", ("%d/%d"):format(stocked, items)
    elseif not real then
        gate.open, gate.why, gate.said = false, "bizwheel_short_stock", ("%d/%d"):format(stocked, items)
    end

    return gate
end

function B.refuse(place, wheel)
    if not B.on() or not loaded then return "wheel_closed" end

    local row = wheel and rows[wheel.id]

    if not row or row.gone then return "wheel_closed" end

    local gate = B.gateOf(row, wheel)

    if not gate.open then return gate.why, gate.said end

    return nil
end

local function gateView(row, wheel)
    local gate = B.gateOf(row, wheel)

    gate.text = not gate.open and lang:get(gate.why, gate.said) or nil

    return gate
end

function B.reserve(place, wheel, index, deal)
    local row = wheel and rows[wheel.id]
    local segment = wheel and wheel.segments[index]

    if not row or row.gone or not segment then return nil end

    local prize = segment.prize
    local held = { wheel = row.wheel, index = index, kind = prize.kind, label = segment.label, price = 0 }

    if prize.kind == "money" then
        if row.cash < prize.amount then return nil end

        row.cash = row.cash - prize.amount
        held.amount = prize.amount
    elseif prize.kind == "item" then
        local have = row.stock[prize.item] or 0

        if have < prize.count then return nil end

        setStock(row, prize.item, have - prize.count)
        held.item, held.count = prize.item, prize.count
    elseif prize.kind == "service" then
        if segment.stock ~= nil and segment.stock <= 0 then return nil end
    elseif prize.kind ~= "nothing" and prize.kind ~= "respin" then
        return nil
    end

    if deal and deal.price and (deal.pay == "cash" or deal.pay == "bank") then
        row.cash = row.cash + deal.price
        held.price, held.pay = deal.price, deal.pay
    elseif deal and deal.price and deal.pay == "item" then
        held.tickets, held.ticket, held.pay = deal.price, deal.item, "item"
    else
        held.pay = "free"
    end

    persist(row)

    return held
end

function B.refund(source, deal)
    if not deal or (tonumber(deal.price) or 0) < 1 then return end

    if deal.pay == "item" then
        giveItems(source, deal.item, deal.price)
    elseif deal.pay == "cash" or deal.pay == "bank" then
        pcall(gg.framework.AddMoney, source, deal.pay, deal.price, "casino-bizwheel")
    end
end

local function release(row, held)
    if held.amount then row.cash = row.cash + held.amount end
    if held.item then setStock(row, held.item, (row.stock[held.item] or 0) + held.count) end

    persist(row)
end

function B.paidAs(prize, wheel)
    if type(prize) ~= "table" then return prize end

    local out = copy(prize)

    out.biz = wheel and wheel.id or true

    return out
end

function B.give(source, prize)
    if prize.kind == "money" then
        local ok, done = pcall(gg.framework.AddMoney, source, prize.account == "bank" and "bank" or "cash", prize.amount, "casino-bizwheel")

        return ok and done ~= false
    end

    if prize.kind == "item" then return giveItems(source, prize.item, prize.count or 1) end

    return true
end

function B.owe(identifier, prize, now, why)
    if type(identifier) ~= "string" or type(prize) ~= "table" then return false end

    local args

    if prize.kind == "money" then
        args = { identifier, "money", prize.account == "bank" and "bank" or "cash", nil, 0, math.floor(tonumber(prize.amount) or 0), why or "prize", os.time() }
    elseif prize.kind == "item" then
        args = { identifier, "item", nil, prize.item, math.floor(tonumber(prize.count) or 1), 0, why or "prize", os.time() }
    else
        return prize.kind == "nothing" or prize.kind == "respin"
    end

    if now then
        MySQL.insert(SQL.owe, args)

        return true
    end

    local ok, id = pcall(MySQL.insert.await, SQL.owe, args)

    return ok and id ~= nil
end

local paying = {}

function B.payOwed(source, identifier)
    identifier = identifier or functions.Identifier(source)

    if not identifier or paying[identifier] or not functions.Online(source) then return end

    paying[identifier] = true

    local ok, err = pcall(function()
        local list = MySQL.query.await("SELECT * FROM gg_studio_casino_bizwheel_owed WHERE identifier = ? ORDER BY id", { identifier }) or {}
        local given = 0

        for _, owed in ipairs(list) do
            local taken = MySQL.update.await("DELETE FROM gg_studio_casino_bizwheel_owed WHERE id = ?", { owed.id })

            if (tonumber(taken) or 0) > 0 then
                local done

                if owed.kind == "money" then
                    done = B.give(source, { kind = "money", amount = tonumber(owed.amount) or 0, account = owed.account })
                else
                    done = B.give(source, { kind = "item", item = owed.item, count = tonumber(owed.count) or 1 })
                end

                if done then
                    given = given + 1
                else
                    MySQL.insert.await(SQL.owe, { identifier, owed.kind, owed.account, owed.item, owed.count, owed.amount, owed.why, owed.at })
                end
            end
        end

        if given > 0 then tell(source, "bizwheel_owed_given", "success") end
    end)

    paying[identifier] = nil

    if not ok then gg.print.error(("Business wheel: what was kept was not given: %s"):format(tostring(err))) end
end

local function owedOf(identifier)
    local list = MySQL.query.await("SELECT kind, account, item, count, amount FROM gg_studio_casino_bizwheel_owed WHERE identifier = ? ORDER BY id LIMIT 50", { identifier }) or {}
    local out = {}

    for _, owed in ipairs(list) do
        out[#out + 1] = owed.kind == "money"
            and { kind = "money", amount = tonumber(owed.amount) or 0, account = owed.account }
            or { kind = "item", item = owed.item, label = itemName(owed.item), image = W.imageOf(owed.item), count = tonumber(owed.count) or 1 }
    end

    return out
end

local function touch(row)
    local wheel = S.get(row.wheel)

    if wheel then
        local stand = S.stands and S.stands[row.place]

        if S.sendWheel and not (stand and stand.spin) then pcall(S.sendWheel, wheel) end
        if row.warned and B.gateOf(row, wheel).open then row.warned = nil end
    end

    for source, id in pairs(watching) do
        if id == row.wheel then
            if functions.Online(source) then
                TriggerClientEvent("gg_casino:bizwheel:changed", source, row.wheel)
            else
                watching[source] = nil
            end
        end
    end
end

local function warnShort(row, wheel)
    local gate = B.gateOf(row, wheel)

    if gate.open then
        row.warned = nil

        return
    end

    if row.warned then return end

    row.warned = true

    local why = lang:get(gate.why, gate.said)

    for _, source in ipairs(crewOf(row)) do tell(source, "bizwheel_now_short", "info", row.name, why) end
end

function B.landed(place, wheel, spin, result)
    local held = spin.held
    local row = held and rows[held.wheel]

    if not row then return end

    result = result or {}

    local got = not spin.forfeit and not (result.given == false and not result.kept)

    if not got then release(row, held) end

    local today = todayOf(row)
    local taken = held.pay ~= "item" and held.price or 0
    local paid = got and held.amount or 0

    row.spins = row.spins + 1
    row.taken = row.taken + taken
    row.tickets = row.tickets + (held.tickets or 0)
    row.paid = row.paid + paid
    row.items = row.items + (got and held.count or 0)
    today.spins, today.taken, today.paid = today.spins + 1, today.taken + taken, today.paid + paid

    persist(row)

    log(row, spin.by and functions.Online(spin.by) and nameOf(spin.by) or nil, "spin", {
        label = held.label, amount = paid, item = got and held.item or nil, count = got and held.count or 0,
        price = held.pay == "item" and (held.tickets or 0) or held.price, pay = held.pay,
        flag = spin.forfeit and "forfeit" or (result.kept and "kept") or (not got and "failed") or nil,
    })

    if wheel then warnShort(row, wheel) end

    touch(row)
end

local function near(source, place)
    return place ~= nil and (place.bucket or 0) == (GetPlayerRoutingBucket(source) or 0) and functions.Near(source, place, B.REACH)
end

local function payOf(wheel)
    if wheel.pay == "item" then return "item" end
    if (tonumber(wheel.price) or 0) <= 0 then return "free" end

    return wheel.pay == "bank" and "bank" or "cash"
end

local function templatesList()
    local looks, wheels = {}, {}

    for _, template in ipairs(LK.TEMPLATES or {}) do
        if not template.prizes then looks[#looks + 1] = { id = template.id, name = LK.templateName(template.id) } end
    end

    for _, id in ipairs(B.PRESETS) do
        if TEMPLATE[id] then
            local ok, row = pcall(LK.templateRow, TEMPLATE[id])
            local logo = ok and type(row) == "table" and B.cleanLogo(row.hub_logo) or nil

            wheels[#wheels + 1] = { id = id, name = LK.templateName(id), help = LK.templateName(id, true), hub_logo = logo ~= "" and logo or nil }
        end
    end

    return looks, wheels
end

local function presetsList(identifier)
    local out = {}

    for _, preset in ipairs(presets[identifier] or {}) do
        out[#out + 1] = { id = preset.id, name = preset.name, why = preset.why, at = preset.at, slots = #(preset.setup.segments or {}) }
    end

    return out
end

local function cardOf(row, identifier)
    local wheel = S.get(row.wheel)

    if not wheel then return nil end

    local _, short = B.shortsOf(row, wheel)
    local today = todayOf(row)
    local gate = gateView(row, wheel)

    return {
        id = row.wheel, place = row.place, name = row.name, role = B.roleOf(row, identifier), on = not wheel.off and B.on(), cash = row.cash,
        short = short, ready = gate.open, why = gate.text, stocked = gate.stocked, items = gate.items, spins = today.spins, taken = today.taken, paid = today.paid, slots = #wheel.segments,
        pay = payOf(wheel), price = wheel.price, logo = wheel.lucky and wheel.lucky.hub_logo or nil,
        at = P.get(row.place) and { x = P.get(row.place).x, y = P.get(row.place).y } or nil,
    }
end

local function nearOf(source, row)
    local out = {}
    local at = functions.PedCoords(source)
    local bucket = GetPlayerRoutingBucket(source) or 0

    if not at then return out end

    for _, id in ipairs(GetPlayers()) do
        local other = tonumber(id)
        local identifier = other and other ~= source and functions.Online(other) and functions.Identifier(other)

        if identifier and identifier ~= row.owner and not B.roleOf(row, identifier)
            and (GetPlayerRoutingBucket(other) or 0) == bucket and functions.Near(other, at, B.HELPER_REACH) then
            out[#out + 1] = { server = other, name = nameOf(other) }
        end
    end

    table.sort(out, function(a, b) return a.server < b.server end)
    return out
end

local function viewOf(row, source, identifier)
    local wheel = S.get(row.wheel)
    local place = P.get(row.place)

    if not wheel then return nil end

    local role = B.roleOf(row, identifier)
    local shorts, short = B.shortsOf(row, wheel)
    local total = 0

    for _, segment in ipairs(wheel.segments) do total = total + math.max(0, tonumber(segment.weight) or 0) end

    local slots, needs, back = {}, {}, 0

    for index, segment in ipairs(wheel.segments) do
        local prize = segment.prize or {}
        local face = segment.face or {}
        local chance = total > 0 and (segment.weight / total) or 0

        slots[index] = {
            kind = prize.kind, amount = prize.amount, account = prize.account, item = prize.item, count = prize.count,
            weight = segment.weight, text = face.text or "", icon = face.icon or "auto", ink = face.ink or "", label = segment.label,
            chance = math.floor(chance * 10000 + 0.5) / 100, short = shorts[index],
            out = (prize.kind == "item" and B.itemOut(wheel, index)) or (prize.kind == "service" and segment.stock ~= nil and segment.stock <= 0) or nil,
            itemLabel = prize.item and itemName(prize.item) or nil, image = prize.item and W.imageOf(prize.item) or nil,
            service = prize.kind == "service" and prize.name or nil, desc = prize.kind == "service" and prize.desc or nil,
            redeem = prize.kind == "service" and prize.redeem or nil, picture = prize.kind == "service" and prize.image or nil,
            ref = prize.kind == "service" and prize.ref or nil, stock = prize.kind == "service" and segment.stock or nil,
        }

        if prize.kind == "money" then back = back + chance * prize.amount end
        if prize.kind == "item" then needs[prize.item] = math.max(needs[prize.item] or 0, prize.count or 1) end
    end

    local stock = {}

    for item, count in pairs(row.stock) do
        stock[#stock + 1] = { item = item, label = itemName(item), image = W.imageOf(item), count = count, per = needs[item], wins = needs[item] and math.floor(count / needs[item]) or nil }
    end

    for item, per in pairs(needs) do
        if not row.stock[item] then stock[#stock + 1] = { item = item, label = itemName(item), image = W.imageOf(item), count = 0, per = per, wins = 0 } end
    end

    table.sort(stock, function(a, b) return a.label:lower() < b.label:lower() end)
    local here = near(source, place)
    local pockets = {}

    for item, mine in pairs(pocketsOf(source)) do
        if not B.refusedItem(item) then
            pockets[#pockets + 1] = { item = item, label = itemName(item), image = W.imageOf(item), count = mine.count, plain = mine.plain }
        end
    end

    table.sort(pockets, function(a, b) return a.label:lower() < b.label:lower() end)
    local helpers = nil

    if role == "owner" then
        helpers = {}

        for index, helper in ipairs(row.helpers or {}) do helpers[index] = { n = index, name = helper.name } end
    end

    local today = todayOf(row)
    local lucky = wheel.lucky or {}
    local price = tonumber(wheel.price) or 0

    return {
        id = row.wheel, place = row.place, name = row.name, role = role, here = here, on = not wheel.off, setting = B.on(),
        cash = row.cash, short = short, gate = gateView(row, wheel), busy =(S.stands[row.place] and S.stands[row.place].spin) ~= nil,
        banned = bannedOn(wheel),
        slots = slots, stock = stock, pockets = pockets, helpers = helpers,
        near = helpers and #helpers < B.HELPERS_MOST and nearOf(source, row) or nil,
        pay = payOf(wheel), price = price, ticket = wheel.pay_item, ticketLabel = wheel.pay_item and itemName(wheel.pay_item) or nil,
        ticketImage = wheel.pay_item and W.imageOf(wheel.pay_item) or nil,
        limit = wheel.limit or 0, every = math.floor((wheel.every or 0) / 60),
        look = {
            hub_logo = lucky.hub_logo or "", logo = lucky.logo, logo_size = lucky.logo_size or 100, hub_text = lucky.hub_text or "",
            slot_width = lucky.slot_width or "even", design = lucky.design, brightness = lucky.brightness or LK.BRIGHTNESS[3],
        },
        row = LK.rowOf(wheel),
        stats = {
            spins = row.spins, taken = row.taken, paid = row.paid, items = row.items, tickets = row.tickets,
            today = { spins = today.spins, taken = today.taken, paid = today.paid },
            odds = price > 0 and wheel.pay ~= "item" and math.floor(back / price * 1000 + 0.5) / 10 or nil,
            back = row.taken > 0 and math.floor(row.paid / row.taken * 1000 + 0.5) / 10 or nil,
        },
        presets = role == "owner" and presetsList(identifier) or nil,
        limits = {
            slots = { B.SLOTS_LEAST, B.SLOTS_MOST }, prize = B.PRIZE_MOST, count = B.COUNT_MOST, price = B.PRICE_MOST,
            tickets = B.TICKETS_MOST, weight = B.WEIGHT_MOST, name = B.NAME_MOST, words = B.WORDS_MOST, helpers = B.HELPERS_MOST,
            hosts = LK.pictureHosts(),
        },
    }
end

local function keepPreset(owner, name, setup, why)
    local id = MySQL.insert.await("INSERT INTO gg_studio_casino_bizwheel_presets (owner, name, setup, why, at) VALUES (?, ?, ?, ?, ?)", {
        owner, cleanText(name, 64), json.encode(setup), why, os.time(),
    })

    if not id then return nil end

    local list = presets[owner] or {}

    table.insert(list, 1, { id = id, name = cleanText(name, 64), setup = setup, why = why, at = os.time() })

    while #list > B.PRESETS_MOST do
        local last = table.remove(list)

        MySQL.update("DELETE FROM gg_studio_casino_bizwheel_presets WHERE id = ?", { last.id })
    end

    presets[owner] = list

    return id
end

B.keepPreset = keepPreset

local function presetOf(owner, id)
    for index, preset in ipairs(presets[owner] or {}) do
        if preset.id == tonumber(id) then return preset, index end
    end

    return nil
end

local function slotFrom(edit, was, old)
    if type(edit) ~= "table" then return nil end

    local face = copy(was and was.face or {})

    face.text = cleanText(edit.text, B.WORDS_MOST)
    face.icon = cleanIcon(edit.icon) or "auto"

    if edit.ink ~= nil then face.ink = type(edit.ink) == "string" and edit.ink:match("^#%x%x%x%x%x%x$") and edit.ink:lower() or "" end

    if edit.fill == false then
        face.fill = nil
    elseif type(edit.fill) == "table" then
        local fill, why = B.cleanFill(edit.fill)

        if not fill then return nil, why end

        face.fill = fill.type ~= "none" and fill or nil
    end

    if edit.kind == "service" then
        local prize = { kind = "service", name = edit.service, desc = edit.desc, redeem = edit.redeem, image = edit.picture, ref = edit.ref }
        local stock = tonumber(edit.stock)
        local same

        if stock and stock < 0 then stock = nil end

        for _, segment in ipairs(type(old) == "table" and old or {}) do
            local prize = type(segment) == "table" and segment.prize or nil

            if type(prize) == "table" and prize.kind == "service" and type(edit.ref) == "string" and prize.ref == edit.ref then
                same = segment
                break
            end
        end

        if same and tonumber(edit.stockWas) == tonumber(edit.stock) then stock = same.stock end

        return { weight = edit.weight, color = was and was.color or nil, face = face, prize = prize, stock = stock }
    end

    return {
        weight = edit.weight, color = was and was.color or nil, face = face,
        prize = { kind = edit.kind, amount = edit.amount, account = edit.account, item = edit.item, count = edit.count },
    }
end

local function itemsOn(row, def)
    local out = {}

    for item, count in pairs(row.stock or {}) do
        if (tonumber(count) or 0) > 0 then out[item] = true end
    end

    for _, segment in ipairs(def and def.segments or {}) do
        local prize = type(segment) == "table" and segment.prize or nil

        if type(prize) == "table" and prize.kind == "item" and type(prize.item) == "string" then out[prize.item] = true end
    end

    return out
end

local function draftOf(row, wheel, edit, identifier, source)
    local def = B.setupOf(wheel)
    local carried = nil

    local function carries(item)
        carried = carried or (source and pocketsOf(source) or {})

        return carried[item] ~= nil
    end

    def.off = wheel.off

    if type(edit.saved) == "number" or type(edit.saved) == "string" then
        local preset = presetOf(identifier, edit.saved)

        if not preset then return nil, "bizwheel_preset_gone" end

        def = copy(preset.setup)
        def.label, def.off = wheel.label, wheel.off
    end

    if type(edit.preset) == "string" then
        def = B.presetDef(edit.preset, def)

        if not def then return nil, "bizwheel_preset_gone" end
    end

    if type(edit.name) == "string" then def.label = edit.name end

    if type(edit.slots) == "table" then
        local segments = {}
        local known = itemsOn(row, wheel)

        for item in pairs(itemsOn(row, def)) do known[item] = true end

        for index, slot in ipairs(edit.slots) do
            if type(slot) == "table" and slot.kind == "item" and type(slot.item) == "string" and not known[slot.item] and not carries(slot.item) then
                return nil, "bizwheel_item_carry", index
            end

            local why

            segments[index], why = slotFrom(slot, def.segments[index], def.segments)

            if not segments[index] then return nil, why or "bizwheel_bad_prize", index end
        end

        def.segments = segments
    end

    if type(edit.rules) == "table" then
        local rules = edit.rules

        if rules.pay == "free" then
            def.pay, def.price = "cash", 0
        elseif rules.pay == "cash" or rules.pay == "bank" then
            def.pay, def.price = rules.pay, whole(rules.price, 1, B.PRICE_MOST, nil)

            if not def.price then return nil, "bizwheel_bad_price" end
        elseif rules.pay == "item" then
            if type(rules.ticket) == "string" and rules.ticket ~= def.pay_item and rules.ticket ~= wheel.pay_item and not carries(rules.ticket) then
                return nil, "bizwheel_ticket_carry"
            end

            def.pay, def.pay_item, def.price = "item", rules.ticket, whole(rules.price, 1, B.TICKETS_MOST, nil)

            if not def.price then return nil, "bizwheel_bad_price" end
        end

        def.limit = clamp(rules.limit, 0, 1000, 0)
        def.every = clamp(rules.every, 0, 10080, 0) * 60
    end

    if type(edit.template) == "string" then
        local template = TEMPLATE[edit.template]

        if not template then return nil, "bizwheel_preset_gone" end

        local look = LK.templateRow(template)

        def.lucky = copy(def.lucky or {})

        for _, key in ipairs(LK.LOOK_KEYS) do def.lucky[key] = copy(look[key]) end
    end

    if type(edit.look) == "table" then
        local look = edit.look

        def.lucky = copy(def.lucky or {})

        if look.hub_logo ~= nil then
            local logo = B.cleanLogo(look.hub_logo)

            if not logo then return nil, "bizwheel_bad_logo" end

            def.lucky.hub_logo = logo
        end

        if look.logo ~= nil then def.lucky.logo = LK.logoOf(look.logo) end
        if look.logo_size ~= nil then def.lucky.logo_size = clamp(look.logo_size, 40, 160, 100) end
        if look.hub_text ~= nil then def.lucky.hub_text = cleanText(look.hub_text, B.WORDS_MOST) end
        if look.slot_width ~= nil then def.lucky.slot_width = look.slot_width == "chance" and "chance" or "even" end
        if look.brightness ~= nil then def.lucky.brightness = clamp(look.brightness, LK.BRIGHTNESS[1], LK.BRIGHTNESS[2], LK.BRIGHTNESS[3]) end

        for _, key in ipairs({ "fill_all", "fill_a", "fill_b", "back" }) do
            if type(look[key]) == "table" then
                local fill, why = B.cleanFill(look[key])

                if not fill then return nil, why end

                def.lucky[key] = fill
            end
        end

        if look.fill_mode == "design" or look.fill_mode == "all" or look.fill_mode == "alternate" then def.lucky.fill_mode = look.fill_mode end
        if look.back_panels ~= nil then def.lucky.back_panels = clamp(look.back_panels, 0, 100, LK.BACK_PANELS[3]) end

        if look.band == "back" then
            def.lucky.band = "back"
        elseif look.band ~= nil and def.lucky.band == "back" then
            def.lucky.band = "design"
        end
    end

    return def
end

local function apply(row, wheel, clean)
    S.update(wheel, clean)

    row.name = wheel.label

    persist(row)

    local place = P.get(row.place)

    if place then P.send(place) end

    if casino.wheelStudio and casino.wheelStudio.refresh then pcall(casino.wheelStudio.refresh) end
end

B.ACT = {}

local function rowFor(args, identifier, need)
    local row = rows[tonumber(args.id)]

    if not row or row.gone then return nil, no("bizwheel_gone") end

    local role = B.roleOf(row, identifier)

    if not role then return nil, no("bizwheel_not_yours") end
    if need == "owner" and role ~= "owner" then return nil, no("bizwheel_owner_only") end

    return row
end

local function answer(row, source, identifier, key, ...)
    local view = row and viewOf(row, source, identifier) or nil
    local out = { ok = true, view = view }

    if key then out.text = lang:get(key, ...) end

    return out
end

local function shopOn()
    local O = casino.owners

    return not (O and O.shopOn) or O.shopOn()
end

B.ACT.list = function(source, args, me)
    B.payOwed(source, me.identifier)

    local cards = {}

    for _, row in ipairs(B.mineOf(me.identifier)) do cards[#cards + 1] = cardOf(row, me.identifier) end

    local looks, readyMade = templatesList()

    return {
        ok = true, wheels = cards, on = B.on(), shop = shopOn(), price = B.price(), most = B.most(), owned = ownedCount(me.identifier),
        owed = owedOf(me.identifier), looks = looks, ready = readyMade, presets = presetsList(me.identifier),
        confiscations = B.cfList(me.identifier),
        gifts = casino.giftReceipts and casino.giftReceipts.listFor(source, me.identifier) or nil,
        tablet = B.tabletBack ~= nil and B.tabletBack(source) or false,
    }
end

B.ACT.open = function(source, args, me)
    local row, why = rowFor(args, me.identifier)

    if not row then return why end

    watching[source] = row.wheel

    return answer(row, source, me.identifier)
end

B.ACT.close = function(source)
    watching[source] = nil

    return { ok = true }
end

B.ACT.buy = function(source, args, me)
    if not B.on() then return no("bizwheel_off") end
    if not shopOn() then return no("bizwheel_shop_off") end

    local may, notListed = B.mayOwn(source)

    if not may then return no(notListed) end

    local price = B.price()

    if not canCarry(source, B.ITEM, 1) then return no("bizwheel_no_room_item") end

    if price > 0 then
        local okHas, has = pcall(gg.framework.GetMoney, source, "bank")

        if not okHas or (tonumber(has) or 0) < price then return no("bizwheel_bank_short", money(price)) end

        local okPay, paid = pcall(gg.framework.RemoveMoney, source, "bank", price, "casino-bizwheel-buy")

        if not okPay or paid == false then return no("bizwheel_bank_short", money(price)) end
    end

    local okGive, added = pcall(gg.inventory.addItem, source, { item = B.ITEM, count = 1 })

    if not okGive or added == false or added == nil then
        if price > 0 then pcall(gg.framework.AddMoney, source, "bank", price, "casino-bizwheel-buy") end

        return no("bizwheel_no_room_item")
    end

    return { ok = true, text = lang:get(price > 0 and "bizwheel_bought" or "bizwheel_bought_free", money(price)) }
end

B.ACT.deposit = function(source, args, me)
    local row, why = rowFor(args, me.identifier)

    if not row then return why end

    local amount = whole(args.amount, 1, B.FLOAT_MOST, nil)

    if not amount then return no("bizwheel_bad_amount") end
    if row.cash + amount > B.FLOAT_MOST then return no("bizwheel_float_full") end

    local okHas, has = pcall(gg.framework.GetMoney, source, "bank")

    if not okHas or (tonumber(has) or 0) < amount then return no("bizwheel_bank_short", money(amount)) end

    local okPay, paid = pcall(gg.framework.RemoveMoney, source, "bank", amount, "casino-bizwheel-float")

    if not okPay or paid == false then return no("bizwheel_bank_short", money(amount)) end

    if row.gone then
        pcall(gg.framework.AddMoney, source, "bank", amount, "casino-bizwheel-float")

        return no("bizwheel_gone")
    end

    row.cash = row.cash + amount

    persist(row)
    log(row, me.name, "deposit", { amount = amount })
    touch(row)

    return answer(row, source, me.identifier, "bizwheel_deposited", money(amount))
end

B.ACT.withdraw = function(source, args, me)
    local row, why = rowFor(args, me.identifier, "owner")

    if not row then return why end

    local amount = whole(args.amount, 1, B.FLOAT_MOST, nil)

    if not amount then return no("bizwheel_bad_amount") end
    if amount > row.cash then return no("bizwheel_float_short", money(row.cash)) end

    row.cash = row.cash - amount

    persist(row)

    local ok, done = pcall(gg.framework.AddMoney, source, "bank", amount, "casino-bizwheel-float")

    if not ok or done == false then
        row.cash = row.cash + amount
        persist(row)

        return no("bizwheel_failed")
    end

    log(row, me.name, "withdraw", { amount = amount })
    touch(row)

    return answer(row, source, me.identifier, "bizwheel_withdrew", money(amount))
end

B.ACT.stock = function(source, args, me)
    local row, why = rowFor(args, me.identifier)

    if not row then return why end
    if not near(source, P.get(row.place)) then return no("bizwheel_stock_here") end

    local item = args.item
    local refused = B.refusedItem(item)

    if refused then return no(refused) end

    local count = whole(args.count, 1, 10000, nil)

    if not count then return no("bizwheel_bad_amount") end

    local mine = pocketsOf(source)[item]

    if not mine or mine.count < count then return no("bizwheel_not_carried") end
    if mine.plain < count then return no("bizwheel_item_plain") end

    local taken = takePlain(source, item, count)

    if taken < 1 then return no("bizwheel_failed") end

    if row.gone then
        giveItems(source, item, taken)

        return no("bizwheel_gone")
    end

    setStock(row, item, (row.stock[item] or 0) + taken)
    persist(row)
    log(row, me.name, "stock", { item = item, count = taken, label = itemName(item) })
    touch(row)

    return answer(row, source, me.identifier, "bizwheel_stocked", taken, itemName(item))
end

B.ACT.unstock = function(source, args, me)
    local row, why = rowFor(args, me.identifier, "owner")

    if not row then return why end
    if not near(source, P.get(row.place)) then return no("bizwheel_stock_here") end

    local item = type(args.item) == "string" and args.item or ""
    local have = row.stock[item] or 0
    local count = whole(args.count, 1, 10000, nil)

    if not count then return no("bizwheel_bad_amount") end
    if count > have then return no("bizwheel_stock_short", have) end
    if not canCarry(source, item, count) then return no("bizwheel_no_room") end

    setStock(row, item, have - count)
    persist(row)

    if not giveItems(source, item, count) then
        setStock(row, item, (row.stock[item] or 0) + count)
        persist(row)

        return no("bizwheel_no_room")
    end

    log(row, me.name, "unstock", { item = item, count = count, label = itemName(item) })
    touch(row)

    return answer(row, source, me.identifier, "bizwheel_unstocked", count, itemName(item))
end

B.ACT.save = function(source, args, me)
    local row, why = rowFor(args, me.identifier, "owner")

    if not row then return why end

    local wheel = S.get(row.wheel)

    if not wheel then return no("bizwheel_gone") end

    local stand = S.stands[row.place]

    if stand and (stand.spin or stand.paying or (stand.user and GetGameTimer() < (stand.till or 0))) then return no("wheel_busy") end

    local def, bad, index = draftOf(row, wheel, type(args.edit) == "table" and args.edit or {}, me.identifier, source)

    if not def then
        local out = no(bad)

        out.slot = index

        return out
    end

    local edit = type(args.edit) == "table" and args.edit or {}
    local loading = edit.saved ~= nil or edit.preset ~= nil
    local clean
    clean, bad, index = B.cleanDef(def, not loading and B.keptOf(wheel) or nil)

    if not clean then
        local out = no(bad)

        out.slot = index

        return out
    end

    apply(row, wheel, clean)
    log(row, me.name, "save", { label = clean.label })
    touch(row)
    B.sendMine(source)

    return answer(row, source, me.identifier, "bizwheel_saved")
end

B.ACT.power = function(source, args, me)
    local row, why = rowFor(args, me.identifier)

    if not row then return why end

    local wheel = S.get(row.wheel)

    if not wheel then return no("bizwheel_gone") end

    local def = B.setupOf(wheel)

    def.off = args.on ~= true

    local clean, bad = B.cleanDef(def, B.keptOf(wheel))

    if not clean then return no(bad) end

    apply(row, wheel, clean)
    log(row, me.name, args.on == true and "on" or "off")
    touch(row)

    return answer(row, source, me.identifier, args.on == true and "bizwheel_turned_on" or "bizwheel_turned_off")
end

B.ACT.log = function(source, args, me)
    local row, why = rowFor(args, me.identifier)

    if not row then return why end

    local list = MySQL.query.await(SQL.logOf, { row.wheel, B.LOG_SHOWN }) or {}
    local out = {}

    for index, entry in ipairs(list) do
        out[index] = {
            at = tonumber(entry.at), who = entry.who, what = entry.what, label = entry.label, amount = tonumber(entry.amount) or 0,
            item = entry.item, itemLabel = entry.item and itemName(entry.item) or nil, count = tonumber(entry.count) or 0,
            price = tonumber(entry.price) or 0, pay = entry.pay, flag = entry.flag,
        }
    end

    return { ok = true, log = out }
end

B.INVITE_MS = 60000
B.INVITE_GAP_MS = 10000
B.INVITE_QUIET_MS = 120000

local invites = {}
local invitedAt = {}
local turnedDown = {}
local inviteSeq = 0

local function standsNear(source, target)
    local at = functions.PedCoords(source)

    return at ~= nil and (GetPlayerRoutingBucket(source) or 0) == (GetPlayerRoutingBucket(target) or 0)
        and functions.Near(target, at, B.HELPER_REACH) == true
end

local function addHelper(row, by, target, identifier)
    row.helpers[#row.helpers + 1] = { id = identifier, name = nameOf(target) }

    persist(row)
    log(row, by, "helper", { label = nameOf(target) })
    tell(target, "bizwheel_helper_added", "info", row.name)
    B.sendMine(target)
end

B.ACT.helper_add = function(source, args, me)
    local row, why = rowFor(args, me.identifier, "owner")

    if not row then return why end
    if #row.helpers >= B.HELPERS_MOST then return no("bizwheel_helpers_full", B.HELPERS_MOST) end

    local target = whole(args.player, 1, 100000, nil)
    local identifier = target and functions.Online(target) and functions.Identifier(target)

    if not identifier then return no("bizwheel_helper_none") end
    if identifier == row.owner or B.roleOf(row, identifier) then return no("bizwheel_helper_already") end

    if standsNear(source, target) then
        addHelper(row, me.name, target, identifier)

        return answer(row, source, me.identifier, "bizwheel_helper_saved", nameOf(target))
    end

    local now = GetGameTimer()
    local open = invites[target]
    local key = me.identifier .. "|" .. identifier

    if invitedAt[source] and now - invitedAt[source] < B.INVITE_GAP_MS then return no("bizwheel_helper_wait") end
    if open and now < open.till then return no("bizwheel_helper_wait") end
    if turnedDown[key] and now - turnedDown[key] < B.INVITE_QUIET_MS then return no("bizwheel_helper_wait") end

    inviteSeq = inviteSeq + 1
    invitedAt[source] = now
    invites[target] = { token = inviteSeq, row = row.wheel, from = source, owner = me.identifier, identifier = identifier, till = now + B.INVITE_MS }

    TriggerClientEvent("gg_casino:bizwheel:invite", target, inviteSeq, me.name, row.name)

    return answer(row, source, me.identifier, "bizwheel_helper_asked")
end

B.ACT.helper_remove = function(source, args, me)
    local row, why = rowFor(args, me.identifier, "owner")

    if not row then return why end

    local index = whole(args.n, 1, #row.helpers, nil)
    local helper = index and row.helpers[index]

    if not helper or helper.name ~= args.name then return no("bizwheel_helper_none") end

    table.remove(row.helpers, index)
    persist(row)
    log(row, me.name, "unhelper", { label = helper.name })

    local them = sourceOf(helper.id)

    if them then B.sendMine(them) end

    return answer(row, source, me.identifier, "bizwheel_helper_removed", helper.name)
end

B.ACT.preset_save = function(source, args, me)
    local row, why = rowFor(args, me.identifier, "owner")

    if not row then return why end

    local wheel = S.get(row.wheel)

    if not wheel then return no("bizwheel_gone") end

    local name = cleanText(args.name, B.NAME_MOST)

    if not keepPreset(me.identifier, name ~= "" and name or wheel.label, B.setupOf(wheel), "saved") then return no("bizwheel_failed") end

    return answer(row, source, me.identifier, "bizwheel_preset_saved")
end

B.ACT.preset_delete = function(source, args, me)
    local preset, index = presetOf(me.identifier, args.preset)

    if not preset then return no("bizwheel_preset_gone") end

    table.remove(presets[me.identifier], index)
    MySQL.update("DELETE FROM gg_studio_casino_bizwheel_presets WHERE id = ? AND owner = ?", { preset.id, me.identifier })

    local row = args.id and rows[tonumber(args.id)]

    if row and B.roleOf(row, me.identifier) then return answer(row, source, me.identifier, "bizwheel_preset_deleted") end

    return { ok = true, text = lang:get("bizwheel_preset_deleted"), presets = presetsList(me.identifier) }
end

B.ACT.rack = function(source, args, me)
    local placeId = tonumber(args.place)
    local row = nil

    for _, each in pairs(rows) do
        if each.place == placeId and not each.gone then row = each end
    end

    if not row then return no("bizwheel_gone") end
    if not B.roleOf(row, me.identifier) then return no("bizwheel_not_yours") end
    if not near(source, P.get(row.place)) then return no("bizwheel_stock_here") end

    watching[source] = row.wheel

    return answer(row, source, me.identifier)
end

function B.stockOf(identifier)
    local out = {}

    for _, row in ipairs(B.mineOf(identifier)) do
        local wheel = S.get(row.wheel)

        if wheel then
            local gate = gateView(row, wheel)
            local needs, uses, most = {}, {}, 0

            for index, segment in ipairs(wheel.segments) do
                local prize = segment.prize or {}

                if prize.kind == "item" and (tonumber(segment.weight) or 0) > 0 then
                    needs[prize.item] = math.max(needs[prize.item] or 0, prize.count or 1)
                    uses[prize.item] = (uses[prize.item] or 0) + 1
                elseif prize.kind == "money" and (tonumber(segment.weight) or 0) > 0 then
                    most = math.max(most, tonumber(prize.amount) or 0)
                end
            end

            local items = {}

            for item, per in pairs(needs) do
                local count = row.stock[item] or 0

                items[#items + 1] = {
                    item = item, label = itemName(item), image = W.imageOf(item), count = count, per = per,
                    wins = math.floor(count / per), slots = uses[item], out = count < per or nil,
                }
            end

            for item, count in pairs(row.stock) do
                if not needs[item] then items[#items + 1] = { item = item, label = itemName(item), image = W.imageOf(item), count = count, spare = true } end
            end

            table.sort(items, function(a, b) return a.label:lower() < b.label:lower() end)
            out[#out + 1] = {
                id = row.wheel, name = row.name, role = B.roleOf(row, identifier), on = not wheel.off and B.on(),
                ready = gate.open, why = gate.text, stocked = gate.stocked, itemSlots = gate.items, need = gate.need,
                cash = row.cash, most = most, items = items,
            }
        end
    end

    return out
end

B.ACT.stock_view = function(source, args, me)
    return { ok = true, wheels = B.stockOf(me.identifier) }
end

local function tabletBack(source)
    local TB = casino.tablet

    if type(TB) ~= "table" or type(TB.reopen) ~= "function" or type(TB.ITEM) ~= "string" then return false end

    local ok, count = pcall(gg.inventory.getCount, source, TB.ITEM)

    return ok and (tonumber(count) or 0) > 0
end

B.tabletBack = tabletBack

RegisterNetEvent("gg_casino:bizwheel:home", function()
    local source = source

    if not tabletBack(source) then return end

    watching[source] = nil

    pcall(casino.tablet.reopen, source)
end)

local GAP_MS = 150

function B.ask(source, action, args)
    local run = type(action) == "string" and B.ACT[action]

    if not run then return no("phone_err_refused") end
    if not loaded then return no("bizwheel_loading") end

    local identifier = functions.Identifier(source)

    if not identifier then return no("phone_err_refused") end

    local now = GetGameTimer()

    if busy[source] or now - (lastAsk[source] or 0) < GAP_MS then return no("phone_err_slow") end

    busy[source], lastAsk[source] = true, now

    local ok, reply = pcall(run, source, type(args) == "table" and args or {}, { identifier = identifier, name = nameOf(source) })

    busy[source] = nil

    if not ok then
        gg.print.error(("Business wheel %s: %s"):format(action, tostring(reply)))

        return no("bizwheel_failed")
    end

    return reply or no("bizwheel_failed")
end

RegisterNetEvent("gg_casino:bizwheel:act", function(seq, action, args)
    local source = source

    if type(seq) ~= "number" then return end

    TriggerClientEvent("gg_casino:bizwheel:reply", source, seq, B.ask(source, action, args))
end)

local function inCasino(at, bucket)
    if casino.business and casino.business.rowAt and casino.business.rowAt(at.x, at.y, at.z, bucket) then return true end

    return P.nearest(at, B.CASINO_NEAR, function(other)
        return (other.bucket or 0) == bucket and type(other.data) == "table" and tonumber(other.data.house) ~= nil
    end) ~= nil
end

function B.blocked(at, bucket)
    if inCasino(at, bucket) then return "bizwheel_in_casino" end

    if P.nearest(at, B.APART, function(other) return (other.bucket or 0) == bucket end) then return "owners_too_close" end

    if P.nearest(at, B.APART_WHEELS, function(other) return (other.bucket or 0) == bucket and other.kind == "prize_wheel" end) then
        return "bizwheel_too_close"
    end

    return nil
end

local function setupFromItem(meta, name)
    local why = nil

    if type(meta) == "table" and type(meta.setup) == "table" then
        local clean
        clean, why = B.cleanDef(meta.setup)

        if clean then return clean, false end
    end

    local blank = B.cleanDef(B.blankDef(name))

    return blank, true, why
end

local function use(source, item)
    if not B.on() then return tell(source, "bizwheel_off") end
    if not loaded or not P.ready() then return tell(source, "bizwheel_loading") end

    local identifier = functions.Identifier(source)

    if not identifier then return end

    local may, notListed = B.mayOwn(source)

    if not may then return tell(source, notListed, "error") end
    if ownedCount(identifier) >= B.most() then return tell(source, "bizwheel_full", "error", B.most()) end

    local meta = type(item) == "table" and type(item.metadata) == "table" and item.metadata or {}
    local name = type(meta.setup) == "table" and cleanText(meta.setup.label, B.NAME_MOST) or nil

    TriggerClientEvent("gg_casino:bizwheel:place", source, {
        slot = type(item) == "table" and item.slot or nil,
        label = name and name ~= "" and lang:get("bizwheel_item_label", name) or lang:get("bizwheel_place_title"),
    })
end

CreateThread(function()
    while true do
        local ok, done = pcall(gg.inventory.registerUsable, B.ITEM, use)

        if ok and done ~= false then return end

        Wait(5000)
    end
end)

local function setDown(source, slot, at)
    if not B.on() then return tell(source, "bizwheel_off") end
    if not loaded or not P.ready() then return tell(source, "bizwheel_loading") end

    at = schema.toCoords(at)

    local identifier = functions.Identifier(source)

    if not at or not identifier then return end

    local item = gg.inventory.getSlot(source, slot)

    if not item or item.name ~= B.ITEM then return tell(source, "bizwheel_item_gone") end

    local may, notListed = B.mayOwn(source)

    if not may then return tell(source, notListed, "error") end
    if not functions.Near(source, at, B.REACH + 1.0) then return tell(source, "owners_too_far") end
    if ownedCount(identifier) >= B.most() then return tell(source, "bizwheel_full", "error", B.most()) end

    local bucket = GetPlayerRoutingBucket(source) or 0
    local blocked = B.blocked(at, bucket)

    if blocked then return tell(source, blocked) end

    local def, fresh, refused = setupFromItem(item.metadata, lang:get("bizwheel_default_name"))

    if not def then return tell(source, "bizwheel_failed") end

    local removed = gg.inventory.removeItem(source, { item = item.name, count = 1, slot = item.slot, metadata = functions.MatchMeta(item.metadata) })

    if not removed then return tell(source, "bizwheel_item_gone") end

    local function giveBack()
        if not giveOne(source, item.name, item.metadata) then
            gg.print.error(("Business wheels: the Prize Wheel could not go back to %s"):format(identifier))
        end
    end

    local place, why = S.place(at, { def = def, owner = B.PREFIX .. identifier, staff = true, data = { biz = true }, bucket = bucket })

    if not place then
        giveBack()
        gg.print.error(("Business wheels: a wheel did not stand for %s: %s"):format(identifier, tostring(why)))

        return tell(source, "bizwheel_failed")
    end

    local wheelId = place.data.wheel
    local name = S.get(wheelId) and S.get(wheelId).label or def.label
    local ok = pcall(MySQL.insert.await, SQL.insert, { wheelId, place.id, identifier, nameOf(source), name, os.time() })

    if not ok then
        P.remove(place.id)
        giveBack()

        return tell(source, "bizwheel_failed")
    end

    rows[wheelId] = {
        wheel = wheelId, place = place.id, owner = identifier, owner_name = nameOf(source), name = name, cash = 0, stock = {},
        helpers = {}, taken = 0, paid = 0, items = 0, tickets = 0, spins = 0,
    }

    log(rows[wheelId], nameOf(source), "placed", { label = name })
    tell(source, "bizwheel_placed", "success", name)

    if B.RULED[refused] then tell(source, "bizwheel_setup_not_allowed", "info") end
    B.sendMine(source)

    TriggerClientEvent("gg_casino:bizwheel:open", source, { id = wheelId, setup = fresh or nil })
end

RegisterNetEvent("gg_casino:bizwheel:place", function(slot, at)
    local source = source

    if busy[source] then return end

    busy[source] = true

    local ok, err = pcall(setDown, source, slot, at)

    busy[source] = nil

    if not ok then gg.print.error(("Setting a business wheel down for %s: %s"):format(tostring(source), tostring(err))) end
end)

local function itemMeta(wheel)
    return {
        setup = B.setupOf(wheel),
        label = lang:get("bizwheel_item_label", wheel.label),
        description = lang:get("bizwheel_item_text", wheel.label),
    }
end

local function payBack(row, why)
    local owner = sourceOf(row.owner)
    local cash, stock = row.cash, row.stock

    row.cash, row.stock = 0, {}

    if cash > 0 then
        local paid = owner and B.give(owner, { kind = "money", amount = cash, account = "bank" })

        if not paid then B.owe(row.owner, { kind = "money", amount = cash, account = "bank" }, false, why) end
    end

    for item, count in pairs(stock) do
        if count > 0 then
            local given = owner and why == "picked" and giveItems(owner, item, count)

            if not given then B.owe(row.owner, { kind = "item", item = item, count = count }, false, why) end
        end
    end

    return owner
end

local function forget(row)
    row.gone = true
    rows[row.wheel] = nil

    MySQL.update(SQL.delete, { row.wheel })

    for _, source in ipairs(crewOf(row)) do B.sendMine(source) end

    for source, id in pairs(watching) do
        if id == row.wheel then TriggerClientEvent("gg_casino:bizwheel:changed", source, row.wheel, true) end
    end
end

local function seizer(source)
    local ok, job = pcall(gg.framework.GetPlayerJobInfo, source)

    return ok and type(job) == "table" and casino.owners and casino.owners.seizes and casino.owners.seizes(job.name) == true
end

function B.takeAway(source, placeId, how)
    local place = P.get(placeId)
    local row = place and place.kind == "prize_wheel" and type(place.data) == "table" and place.data.biz and rows[tonumber(place.data.wheel)]
    local wheel = row and S.get(row.wheel)

    if not row or not wheel then return tell(source, "bizwheel_gone") end
    if not near(source, place) then return tell(source, "seat_too_far") end

    local identifier = functions.Identifier(source)

    if how == "pickup" then
        if row.owner ~= identifier then return tell(source, "bizwheel_owner_only") end
    elseif how == "seize" then
        if not seizer(source) then return end
    elseif how == "remove" then
        if not S.staff(source) then return end
    else
        return
    end

    local stand = S.stands[place.id]

    if stand and (stand.spin or stand.paying or (stand.user and stand.user ~= source and GetGameTimer() < (stand.till or 0))) then
        return tell(source, "wheel_busy")
    end

    local meta = how == "pickup" and itemMeta(wheel) or nil

    if not canCarry(source, B.ITEM, 1, meta) then return tell(source, "owners_no_room_item") end

    if not giveOne(source, B.ITEM, meta) then return tell(source, "owners_no_room_item") end

    row.gone = true

    local setup = B.setupOf(wheel)
    local owner = payBack(row, how == "pickup" and "picked" or how)

    if how ~= "pickup" then keepPreset(row.owner, wheel.label, setup, how) end

    log(row, nameOf(source), how, { label = wheel.label })
    P.remove(place.id)
    forget(row)

    if how == "pickup" then
        tell(source, "bizwheel_picked", "success", wheel.label)
    else
        tell(source, how == "seize" and "bizwheel_seized" or "bizwheel_removed", "success", wheel.label)

        if owner then tell(owner, how == "seize" and "bizwheel_seized_owner" or "bizwheel_removed_owner", "info", wheel.label) end
    end
end

RegisterNetEvent("gg_casino:bizwheel:take", function(placeId, how)
    local source = source

    if busy[source] then return end

    busy[source] = true

    local ok, err = pcall(B.takeAway, source, tonumber(placeId), how)

    busy[source] = nil

    if not ok then gg.print.error(("Taking business wheel %s away (%s): %s"):format(tostring(placeId), tostring(how), tostring(err))) end
end)

function B.cfRef(id)
    return ("CF-%d"):format(B.CF_BASE + math.floor(tonumber(id) or 0))
end

local function jobOf(source)
    local ok, job = pcall(gg.framework.GetPlayerJobInfo, source)

    if not ok or type(job) ~= "table" then return {} end

    local grade = job.grade
    local level = type(grade) == "table" and tonumber(grade.level) or tonumber(grade)
    local gradeName = job.gradeName or (type(grade) == "table" and grade.name) or nil

    return {
        name = cleanText(tostring(job.name or ""), 32),
        label = cleanText(tostring(job.label or job.name or ""), 64),
        grade = level and math.floor(level) or nil,
        grade_label = gradeName and cleanText(tostring(gradeName), 64) or nil,
    }
end

local function ownersCasino(identifier)
    local O = casino.owners

    if not (O and O.housesOf and O.get) then return nil end

    local ok, houses = pcall(O.housesOf, identifier)

    if not ok or type(houses) ~= "table" then return nil end

    for _, entry in ipairs(houses) do
        if entry.role == "owner" then
            local house = O.get(entry.id)

            if house then return { id = tonumber(entry.id), name = tostring(house.name or "") } end
        end
    end

    return nil
end

local function itemsText(list)
    local out = {}

    for index, entry in ipairs(list) do out[index] = ("%dx %s"):format(entry.count, entry.label) end

    return table.concat(out, ", ")
end

local function mostFits(source, item, count)
    if canCarry(source, item, count) then return count end

    local least, most = 0, count - 1

    while least < most do
        local mid = math.floor((least + most + 1) / 2)

        if canCarry(source, item, mid) then least = mid else most = mid - 1 end
    end

    return least
end

local function stockRows(row)
    local out = {}

    for item, count in pairs(row.stock) do
        if count > 0 then out[#out + 1] = { item = item, label = itemName(item), image = W.imageOf(item), count = count } end
    end

    table.sort(out, function(a, b) return a.label < b.label end)
    return out
end

local function receiptOf(entry)
    local items = {}

    for _, item in ipairs(decode(entry.items) or {}) do
        if type(item) == "table" and type(item.item) == "string" then
            local count = math.floor(tonumber(item.count) or 0)

            if count > 0 then items[#items + 1] = { item = item.item, label = itemName(item.item), image = W.imageOf(item.item), count = count } end
        end
    end

    if #items == 0 then return nil end

    return {
        ref = B.cfRef(entry.id), at = tonumber(entry.at) or 0, wheel = tonumber(entry.wheel), wheel_name = entry.wheel_name or "",
        area = entry.area or "", casino = entry.casino_name or "", officer = entry.officer or "", job = entry.job_label or entry.job or "",
        grade = entry.grade_label or "", items = items,
    }
end

function B.cfList(identifier)
    local ok, list = pcall(MySQL.query.await, SQL.cfOf, { identifier, B.CF_SHOWN })
    local out = {}

    if not ok or type(list) ~= "table" then return out end

    for _, entry in ipairs(list) do out[#out + 1] = receiptOf(entry) end

    return out
end

local function cfCheck(source, args, me)
    if not seizer(source) then return nil, nil, no("bizwheel_cf_police_only") end

    local place = P.get(tonumber(args.place))
    local row = place and place.kind == "prize_wheel" and type(place.data) == "table" and place.data.biz and rows[tonumber(place.data.wheel)]

    if not row or row.gone then return nil, nil, no("bizwheel_gone") end
    if not near(source, place) then return nil, nil, no("seat_too_far") end
    if B.roleOf(row, me.identifier) then return nil, nil, no("bizwheel_cf_yours") end

    return row, place
end

B.ACT.cf_stock = function(source, args, me)
    local row, place, why = cfCheck(source, args, me)

    if not row then return why end

    local wheel = S.get(row.wheel)

    return { ok = true, place = place.id, name = wheel and wheel.label or row.name, items = stockRows(row) }
end

B.ACT.confiscate = function(source, args, me)
    local row, place, why = cfCheck(source, args, me)

    if not row then return why end

    local want, order = {}, {}

    if args.all == true then
        for item, count in pairs(row.stock) do
            if count > 0 then want[item] = count end
        end
    elseif type(args.items) == "table" then
        for item, count in pairs(args.items) do
            count = whole(count, 1, 1000000, nil)

            local have = type(item) == "string" and row.stock[item] or 0

            if count and have > 0 then want[item] = math.min(count, have) end
        end
    end

    for item in pairs(want) do order[#order + 1] = item end

    if #order == 0 then return no("bizwheel_cf_none") end

    table.sort(order, function(a, b) return itemName(a) < itemName(b) end)
    local wheel = S.get(row.wheel)
    local name = wheel and wheel.label or row.name
    local job = jobOf(source)
    local house = ownersCasino(row.owner)
    local officer = nameOf(source)
    local area = cleanText(args.area, 96)
    local coords = ("%.1f, %.1f, %.1f"):format(tonumber(place.x) or 0, tonumber(place.y) or 0, tonumber(place.z) or 0)

    local okId, id = pcall(MySQL.insert.await, SQL.cfInsert, {
        os.time(), row.wheel, name, place.id, coords, area ~= "" and area or nil, house and house.id or nil, house and house.name or nil,
        row.owner, row.owner_name, officer, me.identifier, job.name, job.label, job.grade, job.grade_label, "[]",
    })

    id = okId and tonumber(id) or nil

    if not id or id < 1 then return no("bizwheel_failed") end

    if row.gone then
        pcall(MySQL.update, SQL.cfDrop, { id })

        return no("bizwheel_gone")
    end

    local taken, left = {}, {}

    for _, item in ipairs(order) do
        local count = math.min(want[item], row.stock[item] or 0)
        local fit = count > 0 and mostFits(source, item, count) or 0

        if fit > 0 then
            setStock(row, item, (row.stock[item] or 0) - fit)

            if giveItems(source, item, fit) then
                taken[#taken + 1] = { item = item, label = itemName(item), count = fit }
            else
                setStock(row, item, (row.stock[item] or 0) + fit)
                fit = 0
            end
        end

        if fit < count then left[#left + 1] = { item = item, label = itemName(item), count = count - fit } end
    end

    if #taken == 0 then
        pcall(MySQL.update, SQL.cfDrop, { id })

        return no("bizwheel_cf_no_room")
    end

    persist(row)

    local kept = {}

    for index, entry in ipairs(taken) do kept[index] = { item = entry.item, count = entry.count } end

    pcall(MySQL.update, SQL.cfItems, { json.encode(kept), id })

    local ref = B.cfRef(id)
    local what = itemsText(taken)
    local who = job.label and job.label ~= "" and ("%s (%s)"):format(officer, job.label) or officer

    for _, entry in ipairs(taken) do log(row, officer, "confiscate", { item = entry.item, count = entry.count, label = ref }) end

    local A = house and casino.owners and casino.owners.activity

    if A and A.note then
        local kind = A.GROUPS and A.GROUPS.confiscated and "confiscated" or "seized"

        pcall(A.note, house.id, source, kind, 0, lang:get("bizwheel_cf_casino_line", what, name, ref))
    end

    pcall(function()
        exports.gg_lib:ggLogChange({ {
            path = ("wheels.confiscations.%s"):format(ref),
            action = "confiscate",
            new = {
                ref = ref, at = os.time(), wheel = row.wheel, wheel_name = name, place = place.id, coords = coords, area = area,
                casino = house and ("%s (%d)"):format(house.name, house.id) or "", owner = row.owner, owner_name = row.owner_name,
                officer = officer, citizenid = me.identifier, job = job.name, job_label = job.label, grade = job.grade,
                grade_label = job.grade_label, items = kept,
            },
        } }, ("%s (%s)"):format(officer, me.identifier))
    end)

    for _, player in ipairs(GetPlayers()) do
        local target = tonumber(player)

        if target and functions.Identifier(target) == row.owner then
            tell(target, "bizwheel_cf_owner", "info", who, what, name, ref)
            TriggerClientEvent("gg_casino:bizwheel:changed", target, row.wheel)
        end
    end

    tell(source, "bizwheel_cf_done", "success", what, ref)

    if #left > 0 then tell(source, "bizwheel_cf_left", "info", itemsText(left)) end

    touch(row)

    if wheel then warnShort(row, wheel) end

    return { ok = true, ref = ref }
end

P.watch(function(place, what)
    if what ~= "removed" or place.kind ~= "prize_wheel" or type(place.data) ~= "table" or not place.data.biz then return end

    local row = rows[tonumber(place.data.wheel)]

    if not row or row.gone then return end

    row.gone = true

    CreateThread(function()
        payBack(row, "remove")

        if row.setup then keepPreset(row.owner, row.name, row.setup, "remove") end

        log(row, nil, "remove", { label = row.name })
        forget(row)
    end)
end)

local base = P.hooks.prize_wheel

P.hooks.prize_wheel = {
    public = function(place)
        local out = base.public(place)

        if type(out) == "table" and type(place.data) == "table" and place.data.biz then
            out.biz = true

            if type(out.wheel) == "table" then out.wheel.biz = true end
        end

        return out
    end,

    moved = base.moved,

    removed = function(place)
        local row = type(place.data) == "table" and place.data.biz and rows[tonumber(place.data.wheel)]
        local wheel = row and S.get(row.wheel)

        if row and wheel and not row.gone then row.setup = B.setupOf(wheel) end

        local stand = row and S.stands[place.id]
        local held = stand and stand.spin and stand.spin.held

        if held then
            release(row, held)

            if held.pay == "cash" or held.pay == "bank" then row.cash = math.max(0, row.cash - (held.price or 0)) end

            local spinner = stand.spin.by

            if spinner and functions.Online(spinner) and functions.Identifier(spinner) == stand.spin.identifier then
                B.refund(spinner, { price = held.tickets or held.price, pay = held.pay, item = held.ticket })
            end
        end

        return base.removed(place)
    end,
}

local function loadRows()
    for _, sql in ipairs({ SQL.wheels, SQL.log, SQL.presets, SQL.owed, SQL.cf }) do
        local ok, err = pcall(MySQL.query.await, sql)

        if not ok then gg.print.error(("Business wheels: a table was not made: %s"):format(tostring(err))) end
    end

    pcall(MySQL.update.await, "DELETE FROM gg_studio_casino_bizwheel_log WHERE at < ?", { os.time() - B.LOG_DAYS * 86400 })
    pcall(MySQL.update.await, "DELETE FROM gg_studio_casino_bizwheel_confiscations WHERE at < ?", { os.time() - B.CF_DAYS * 86400 })

    for _, preset in ipairs(MySQL.query.await("SELECT * FROM gg_studio_casino_bizwheel_presets ORDER BY at DESC, id DESC") or {}) do
        local setup = decode(preset.setup)

        if setup and type(preset.owner) == "string" then
            local list = presets[preset.owner] or {}

            list[#list + 1] = { id = tonumber(preset.id), name = preset.name, setup = setup, why = preset.why, at = tonumber(preset.at) or 0 }
            presets[preset.owner] = list
        end
    end

    local today = {}

    for _, entry in ipairs(MySQL.query.await([[
        SELECT wheel, COUNT(*) AS spins,
            SUM(CASE WHEN pay IN ('cash', 'bank') THEN price ELSE 0 END) AS taken,
            SUM(amount) AS paid
        FROM gg_studio_casino_bizwheel_log WHERE what = 'spin' AND at >= ? GROUP BY wheel
    ]], { S.dayStart() }) or {}) do
        today[tonumber(entry.wheel)] = { day = S.dayStart(), spins = tonumber(entry.spins) or 0, taken = tonumber(entry.taken) or 0, paid = tonumber(entry.paid) or 0 }
    end

    local orphans = {}

    for _, data in ipairs(MySQL.query.await("SELECT * FROM gg_studio_casino_bizwheels") or {}) do
        local id = tonumber(data.wheel)
        local stock = {}

        for item, count in pairs(decode(data.stock) or {}) do
            count = math.floor(tonumber(count) or 0)

            if type(item) == "string" and count > 0 then stock[item] = count end
        end

        local helpers = {}

        for _, helper in ipairs(decode(data.helpers) or {}) do
            if type(helper) == "table" and type(helper.id) == "string" then helpers[#helpers + 1] = { id = helper.id, name = tostring(helper.name or "?") } end
        end

        local row = {
            wheel = id, place = tonumber(data.place) or 0, owner = data.owner, owner_name = data.owner_name, name = data.name,
            cash = math.max(0, math.floor(tonumber(data.cash) or 0)), stock = stock, helpers = helpers,
            taken = tonumber(data.taken) or 0, paid = tonumber(data.paid) or 0, items = tonumber(data.items) or 0,
            tickets = tonumber(data.tickets) or 0, spins = tonumber(data.spins) or 0, today = today[id],
        }

        local place = P.get(row.place)

        if place and place.kind == "prize_wheel" and type(place.data) == "table" and tonumber(place.data.wheel) == id and S.get(id) then
            rows[id] = row
        else
            orphans[#orphans + 1] = row
        end
    end

    for _, row in ipairs(orphans) do
        row.gone = true
        payBack(row, "remove")
        MySQL.update.await(SQL.delete, { row.wheel })
        gg.print.log(("Business wheels: wheel %d was gone; its float and stock are kept for %s"):format(row.wheel, row.owner))
    end
end

CreateThread(function()
    functions.WaitForSchema(30000)

    local gives = GetGameTimer() + 60000

    while not P.ready() and GetGameTimer() < gives do Wait(250) end

    Wait(500)

    local ok, err = pcall(loadRows)

    if not ok then gg.print.error(("Business wheels did not load: %s"):format(tostring(err))) end

    loaded = true

    for _, player in ipairs(GetPlayers()) do B.sendMine(tonumber(player)) end
end)

AddEventHandler("gg_casino:chips:want", function()
    local source = source

    if not loaded then return end

    B.sendMine(source)
    B.payOwed(source)
end)

AddEventHandler(GetCurrentResourceName() .. ":server:OnPlayerLoaded", function(playerSource)
    local target = tonumber(playerSource)

    if not target or not loaded then return end

    B.sendMine(target)
    B.payOwed(target)
end)

AddEventHandler("playerDropped", function()
    local source = source

    watching[source], busy[source], lastAsk[source] = nil, nil, nil
    invites[source], invitedAt[source] = nil, nil
end)

RegisterNetEvent("gg_casino:bizwheel:invited", function(token, yes)
    local source = source
    local open = invites[source]

    if not open or open.token ~= tonumber(token) then return end

    invites[source] = nil

    local identifier = functions.Online(source) and functions.Identifier(source)

    if identifier ~= open.identifier then return end

    if yes ~= true then
        turnedDown[open.owner .. "|" .. identifier] = GetGameTimer()

        if functions.Online(open.from) then tell(open.from, "bizwheel_helper_declined", "info") end

        return
    end

    if GetGameTimer() > open.till then return tell(source, "bizwheel_helper_expired", "error") end

    local row = rows[open.row]

    if not row or row.gone or row.owner ~= open.owner then return tell(source, "bizwheel_helper_expired", "error") end
    if B.roleOf(row, identifier) then return end
    if #row.helpers >= B.HELPERS_MOST then return tell(source, "bizwheel_helper_expired", "error") end

    local owner = functions.Online(open.from) and functions.Identifier(open.from) == open.owner and open.from or nil

    addHelper(row, owner and nameOf(owner) or "", source, identifier)
    touch(row)

    if owner then tell(owner, "bizwheel_helper_saved", "success", nameOf(source)) end
end)

RegisterNetEvent("gg_casino:bizwheel:closed", function()
    watching[source] = nil
end)

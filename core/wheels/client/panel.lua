casino = casino or {}

local LK = casino.lucky
local W = casino.wheel
local P = casino.places

local panels = {}
local items = nil

local function vehicleName(model)
    local LW = casino.luckyWheel

    if LW and LW.face and LW.face.vehicleName then return LW.face.vehicleName(model) end

    return model
end

local schemaWords = { code = nil, rows = {} }

local function schemaRows()
    local code = type(lang.code) == 'string' and lang.code or 'en'

    if schemaWords.code == code then return schemaWords.rows end

    local rows = {}

    if code ~= 'en' then
        local body = LoadResourceFile(GetCurrentResourceName(), ('locales/%s.json'):format(code))
        local ok, all = pcall(json.decode, body or '')

        if ok and type(all) == 'table' then
            for key, value in pairs(all) do
                if type(key) == 'string' and key:sub(1, 7) == 'schema.' and type(value) == 'string' and value:match('%S') then rows[key] = value end
            end
        end
    end

    schemaWords.code, schemaWords.rows = code, rows

    return rows
end

local function word(path, text)
    return schemaRows()['schema.' .. path] or text
end

local WORDS = { 'label', 'help', 'placeholder', 'suffix', 'empty_label', 'auto_label', 'add_label' }

local PLAIN = {
    'key', 'type', 'view', 'section', 'span', 'min', 'max', 'step', 'edit_mode', 'max_length', 'nullable', 'allow_empty',
    'allow_unlisted', 'auto', 'min_items', 'max_items', 'weight_key', 'duplicate', 'pack_root', 'pattern',
}

local function copied(value)
    if type(value) ~= 'table' then return value end

    local out = {}

    for key, field in pairs(value) do
        if type(field) ~= 'function' then out[key] = copied(field) end
    end

    return out
end

local columns

local function options(list, path)
    local out = {}

    for index, option in ipairs(type(list) == 'table' and list or {}) do
        local value = option.value

        out[index] = {
            value = value,
            label = word(('%s.options.%s.label'):format(path, tostring(value)), option.label),
            help = option.help and word(('%s.options.%s.help'):format(path, tostring(value)), option.help) or nil,
            image = type(option.image) == 'string' and option.image:gsub('^web/', '') or nil,
            swatch = option.swatch,
            icon = option.icon,
            font = copied(option.font),
        }
    end

    return out
end

local function sections(list, path)
    local out = {}

    for index, section in ipairs(type(list) == 'table' and list or {}) do
        out[index] = {
            id = section.id,
            tab = section.tab,
            label = word(('%s.%s.label'):format(path, section.id), section.label),
            help = section.help and word(('%s.%s.help'):format(path, section.id), section.help) or nil,
            icon = section.icon,
        }
    end

    return out
end

local function column(source, base)
    local path = base .. '.' .. source.key
    local out = {}

    for _, key in ipairs(PLAIN) do out[key] = copied(source[key]) end
    for _, key in ipairs(WORDS) do
        if type(source[key]) == 'string' then out[key] = word(path .. '.' .. key, source[key]) end
    end

    out.when = copied(source.when)
    out.default = copied(source.default)
    out.item_default = copied(source.item_default)
    out.sets = copied(source.sets)

    if source.options then out.options = options(source.options, path) end
    if source.examples then out.examples = options(source.examples, path .. '.examples') end
    if type(source.fields) == 'table' then out.fields = columns(source.fields, path .. '.fields') end

    if type(source.item) == 'table' then
        out.item = columns(source.item, path .. '.item')
        out.sections = sections(source.sections, path .. '.sections')
    end

    return out
end

columns = function(list, base)
    local out = {}

    for _, source in ipairs(list) do
        if type(source) == 'table' and source.hidden ~= true and source.type ~= 'coords' then out[#out + 1] = column(source, base) end
    end

    return out
end

local schemaSent = nil

local function designer()
    local D = LK.DESIGNER

    if schemaSent and schemaSent.code == lang.code then return schemaSent.data end

    local path = D.path
    local tabs, modes, packs = {}, {}, {}

    for index, tab in ipairs(D.tabs) do
        tabs[index] = { id = tab.id, icon = tab.icon, label = word(('%s.tabs.%s.label'):format(path, tab.id), tab.label) }
    end

    for index, mode in ipairs(D.modes) do
        modes[index] = { id = mode.id, needs = mode.needs, label = word(('%s.templates.modes.%s.label'):format(path, mode.id), mode.label) }
    end

    local said = lang and lang.strings or {}
    local format = lang and lang.moneyFormat and lang.moneyFormat() or { pre = '$', post = '' }
    local CHIPS = { chips_10 = 10, chips_50 = 50, chips_100 = 100, chips_500 = 500, chips_1k = 1000, chips_5k = 5000, chips_10k = 10000 }

    local function named(entry)
        local worth = CHIPS[entry.id]

        if worth and said.lucky_pack_chips_value then
            local short = worth >= 1000 and ('%dK'):format(worth // 1000) or tostring(worth)

            return lang:get('lucky_pack_chips_value', format.pre .. short .. format.post)
        end

        return said['lucky_pack_' .. entry.id] or entry.label
    end

    for index, pack in ipairs(LK.PACK) do
        local list = {}

        for at, entry in ipairs(pack.items) do list[at] = { id = entry.id, label = named(entry), file = entry.file, moving = entry.moving } end

        packs[index] = { id = pack.id, label = said['lucky_pack_group_' .. pack.id] or pack.label, icon = pack.icon, items = list }
    end

    local data = {
        columns = columns(D.columns, path .. '.item'),
        tabs = tabs,
        sections = sections(D.sections, path .. '.sections'),
        modes = modes,
        packs = packs,
    }

    schemaSent = { code = lang.code, data = data }

    return data
end

local function isShipped(id)
    for _, own in ipairs(LK.TEMPLATE_IDS or {}) do
        if own == id then return true end
    end

    return false
end

local function templateImage(row)
    if isShipped(row.id) then return ('wheel/templates/%s.webp'):format(row.id) end
    if row.design == 'picture' and type(row.picture) == 'string' and row.picture ~= '' then return row.picture end

    return ('wheel/designs/%s.jpg'):format(type(row.design) == 'string' and row.design or 'classic')
end

local function templates()
    local saved = cfg and cfg.settings and cfg.settings.wheels and cfg.settings.wheels.templates
    local out = {}

    for _, row in ipairs(type(saved) == 'table' and saved or {}) do
        if type(row) == 'table' and type(row.id) == 'string' then
            out[#out + 1] = {
                id = row.id,
                label = type(row.label) == 'string' and row.label ~= '' and row.label or LK.templateName(row.id),
                help = type(row.help) == 'string' and row.help or nil,
                image = templateImage(row),
                slots = type(row.slots) == 'table' and #row.slots > 0,
            }
        end
    end

    return out
end

local function stats(row)
    local slots = type(row) == 'table' and row.slots or nil
    local boost = type(row) == 'table' and row.boost == true
    local pays = LK.slotsReturn(slots, boost)
    local price = row and row.paid == true and row.account ~= 'item' and math.max(0, math.floor(tonumber(row.price) or 0)) or 0
    local inChips = type(row) == 'table' and LK.paysChips(row)
    local dollars = inChips and price * LK.chipValue() or price
    local fair = LK.fairPrice(slots, boost)
    local fairMoney = fair and LK.money and LK.money(fair) or nil

    local fairChips = fairMoney and inChips and LK.chipValue() > 1 and LK.chipPrice and LK.chipPrice(fair)

    if fairChips then
        fairMoney = fairMoney .. ' (' .. lang:get(fairChips == 1 and 'wheelpanel_chip' or 'wheelpanel_chips', LK.grouped(fairChips)) .. ')'
    end

    return {
        pays = pays and math.floor(pays + 0.5) or nil,
        price = dollars,
        back = pays and dollars > 0 and math.floor(pays / dollars * 100 + 0.5) or nil,
        fair = fair,
        money = LK.money and pays and LK.money(math.floor(pays + 0.5)) or nil,
        fairMoney = fairMoney,
    }
end

local function wheelOf(row, was)
    local ok, def = pcall(LK.defOf, row, was, vehicleName)

    if not ok or type(def) ~= 'table' then return nil, 'wheel_bad_prize' end

    local done, clean, why = pcall(W.clean, def, true)

    if not done then return nil, 'wheel_bad_prize' end

    return clean, why
end

local function said(key)
    return type(key) == 'string' and lang:get(key) or nil
end

local WORD_KEYS = {
    'named', 'hand_note', 'loading', 'undo', 'save', 'unsaved', 'saved_now', 'saved', 'failed_open',
    'failed_save', 'templates', 'help', 'search', 'none', 'auto', 'pack', 'lib', 'link', 'loading_icons', 'chips',
    'all_slots', 'slot', 'up', 'down', 'copy', 'remove', 'template_how', 'pays', 'back', 'fair', 'design',
}

local function words()
    local out = {}

    for _, key in ipairs(WORD_KEYS) do out[key] = lang:get('wheelpanel_' .. key) end

    out.colour_shade = lang:get('builder_ui_colour_shade')
    out.colour_hue = lang:get('builder_ui_colour_hue')
    out.colour_hex = lang:get('builder_ui_colour_hex')

    return out
end

local function moneyShape()
    local sample = LK.money(1000)
    local mark = sample:match('1(%D*)000') or ','
    local shape = (sample:gsub('1%D*000', '%%s', 1))

    if not shape:find('%s', 1, true) then return '$%s', ',' end

    return shape, mark
end

RegisterNUICallback('wheelpanel_schema', function(_, cb)
    local money, group = moneyShape()

    cb({ designer = designer(), templates = templates(), words = words(), money = money, group = group })
end)

RegisterNUICallback('wheelpanel_open', function(data, cb)
    data = type(data) == 'table' and data or {}

    local id = tostring(data.id or '')

    if id == '' then return cb({ ok = false }) end

    if data.mode == 'hand' then
        local draft = type(data.draft) == 'table' and data.draft or W.starter()

        panels[id] = { mode = 'hand', was = draft }

        local row = LK.rowOf(draft)

        local named = type(data.casino) == 'string' and data.casino ~= '' and data.casino or nil

        return cb({ ok = true, row = row, stats = stats(row), casino = named })
    end

    local place = tonumber(data.place)

    if not place then return cb({ ok = false, why = lang:get('wheel_gone') }) end

    local ok, answer = pcall(gg.rpc.call, "wheelpanel:open", place)

    if not ok or type(answer) ~= 'table' then return cb({ ok = false, why = lang:get('wheel_gone') }) end
    if not answer.ok then return cb(answer) end

    local real = P.get(place)

    panels[id] = { mode = 'placed', place = place, was = real and real.wheel or nil }
    casino.wheels.ensureFace(place)

    cb({ ok = true, row = answer.row, stats = stats(answer.row), casino = answer.casino, tabs = answer.tabs, locked_kinds = answer.locked_kinds })
end)

RegisterNUICallback('wheelpanel_change', function(data, cb)
    data = type(data) == 'table' and data or {}

    local panel = panels[tostring(data.id or '')]
    local row = type(data.row) == 'table' and data.row or nil

    if not panel or not row then return cb({}) end

    local wheel, why = wheelOf(row, panel.was)

    if panel.mode == 'hand' then
        if wheel then panel.was = wheel end

        return cb({ def = wheel, why = said(why), stats = stats(row) })
    end

    if wheel then
        panel.previewing = true
        casino.wheels.preview(panel.place, W.public(wheel))
    end

    cb({ why = said(why), stats = stats(row) })
end)

RegisterNUICallback('wheelpanel_template', function(data, cb)
    data = type(data) == 'table' and data or {}

    local template = LK.templateFor(data.template)
    local row = type(data.row) == 'table' and data.row or nil

    if not template or not row then return cb({ ok = false }) end

    local made = LK.applyTemplate(row, template, data.mode)

    if not made then return cb({ ok = false }) end

    cb({ ok = true, row = made, stats = stats(made) })
end)

RegisterNUICallback('wheelpanel_save', function(data, cb)
    data = type(data) == 'table' and data or {}

    local panel = panels[tostring(data.id or '')]

    if not panel or panel.mode ~= 'placed' or type(data.row) ~= 'table' then return cb({ ok = false }) end

    local ok, answer = pcall(gg.rpc.call, "wheelpanel:save", panel.place, data.row)

    if not ok or type(answer) ~= 'table' then return cb({ ok = false, why = lang:get('wheel_gone') }) end

    if answer.ok then
        local real = P.get(panel.place)

        panel.was = real and real.wheel or panel.was

        if panel.previewing then
            panel.previewing = false
            casino.wheels.preview(panel.place, nil)
        end

        answer.stats = stats(answer.row)
    end

    cb(answer)
end)

RegisterNUICallback('wheelpanel_close', function(data, cb)
    cb({})

    local id = tostring(type(data) == 'table' and data.id or '')
    local panel = panels[id]

    if not panel then return end

    panels[id] = nil

    if panel.previewing then casino.wheels.preview(panel.place, nil) end
end)

RegisterNUICallback('wheelpanel_items', function(_, cb)
    if not items then
        local ok, list = pcall(gg.rpc.call, "wheelpanel:items")

        items = ok and type(list) == 'table' and list or nil
    end

    cb(items or {})
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end

    for _, panel in pairs(panels) do
        if panel.previewing then pcall(casino.wheels.preview, panel.place, nil) end
    end
end)

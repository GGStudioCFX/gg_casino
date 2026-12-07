casino = casino or {}

casino.owners = casino.owners or {}

local O = casino.owners

O.ITEM = "gg_casino_crate"

O.ITEMS = { machine = "gg_casino_machine", table = "gg_casino_table" }

function O.typeOfItem(name)
    if name == O.ITEMS.machine or name == O.ITEM then return "machine" end
    if name == O.ITEMS.table then return "table" end

    return nil
end

O.COVER = 1000

O.REACH = 4.0
O.APART = 0.7

O.PREFIX = "casino:"

O.ROLES = { "owner", "manager", "attendant" }

function O.crateable(kind)
    return casino.machines ~= nil and casino.machines.isMachine ~= nil and casino.machines.isMachine(kind) == true
end

O.TABLE_CATS = {
    { id = "cards", icon = "cards", kinds = { "blackjack", "baccarat" } },
    { id = "poker", icon = "spade", kinds = { "holdem" } },
    { id = "dice", icon = "dice", kinds = { "roulette" } },
}

local tableCat = nil

local function tableCats()
    if tableCat then return tableCat end

    tableCat = {}

    for _, cat in ipairs(O.TABLE_CATS) do
        for _, kind in ipairs(cat.kinds) do tableCat[kind] = cat.id end
    end

    return tableCat
end

function O.isTable(kind)
    local P = casino.places

    return tableCats()[kind] ~= nil and P ~= nil and P.KINDS[kind] ~= nil
end

function O.typeOf(kind)
    if O.crateable(kind) then return "machine" end
    if O.isTable(kind) then return "table" end

    return nil
end

O.TABLE_FOOT = {
    card     = { l = -1.475, r = 1.475, back = 0.84, front = 0.84, h = 1.10 },
    roulette = { l = -1.47, r = 1.47, back = 1.12, front = 1.12, h = 1.10 },
    poker8   = { l = -1.60, r = 1.60, back = 1.15, front = 1.15, h = 1.10 },
}

local TABLE_SHAPE = {
    vw_prop_casino_roulette_01 = "roulette", vw_prop_casino_roulette_01b = "roulette", gg_pp_tbl_roulette = "roulette",
    gg_cas_table_poker8 = "poker8",
}

function O.footOf(kind, data, model)
    local MS = casino.machines

    if MS and MS.footOf then
        local foot = MS.footOf(kind, data, model)

        if foot then return foot end
    end

    if not O.isTable(kind) then return nil end

    return O.TABLE_FOOT[TABLE_SHAPE[model or casino.places.KINDS[kind].model] or "card"]
end

O.DATA_KEYS = { "house", "by", "family", "trim", "stool", "topper", "off", "spot", "cap", "colors", "strike" }

function O.cleanData(data)
    local out = {}

    if type(data) ~= "table" then return out end

    for _, key in ipairs(O.DATA_KEYS) do
        if data[key] ~= nil then out[key] = data[key] end
    end

    if out.strike ~= false then out.strike = nil end

    return out
end

function O.gameKey(kind)
    return kind == "roulette" and "game_roulette_plain" or "game_" .. tostring(kind)
end

function O.dirtyData(data)
    if type(data) ~= "table" then return false end

    local keep = {}

    for _, key in ipairs(O.DATA_KEYS) do keep[key] = true end

    for key in pairs(data) do
        if not keep[key] then return true end
    end

    return false
end

function O.houseOf(place)
    if type(place) ~= "table" then return nil end
    if place.house then return tonumber(place.house) end

    local data = place.data
    local id = type(data) == "table" and tonumber(data.house) or nil

    if id then return id end

    return type(place.owner) == "string" and tonumber(place.owner:match("^" .. O.PREFIX .. "(%d+)$")) or nil
end

function O.canMove(role)
    return role == "owner" or role == "manager"
end

local function settingsOf()
    return cfg.settings and cfg.settings.owners or {}
end

function O.on()
    return settingsOf().enabled ~= false
end

function O.shopOn()
    return settingsOf().tablet_shop ~= false
end

function O.limit()
    return math.max(1, math.floor(tonumber(settingsOf().machines) or 20))
end

function O.priceOf(what)
    local value = what == "machine" and settingsOf().machine_price or (what == "table" and settingsOf().table_price or nil)

    if what ~= "machine" and what ~= "table" then return nil end

    return math.max(0, math.floor(tonumber(value) or (what == "machine" and 25000 or 50000)))
end

O.UPKEEP_DEFAULT = { machine = 25, table = 75 }

function O.upkeepRates()
    local function rate(value, fallback)
        return math.max(0, math.floor(tonumber(value) or fallback))
    end

    return {
        machine = rate(settingsOf().machine_upkeep, O.UPKEEP_DEFAULT.machine),
        table = rate(settingsOf().table_upkeep, O.UPKEEP_DEFAULT.table),
    }
end

function O.upkeepOf(kind)
    local rates = O.upkeepRates()

    return O.isTable(kind) and rates.table or rates.machine
end

O.BANK_DEFAULT = { machine = 5000, table = 10000 }

function O.bankRates()
    local function rate(value, fallback)
        return math.max(0, math.floor(tonumber(value) or fallback))
    end

    return {
        machine = rate(settingsOf().machine_bank, O.BANK_DEFAULT.machine),
        table = rate(settingsOf().table_bank, O.BANK_DEFAULT.table),
    }
end

function O.bankNeedOf(kind)
    local rates = O.bankRates()

    return O.isTable(kind) and rates.table or rates.machine
end

O.REPAINT_DEFAULT = 2500

function O.repaintPrice()
    return math.max(0, math.floor(tonumber(settingsOf().table_repaint) or O.REPAINT_DEFAULT))
end

function O.paintable(kind, model)
    local LK = casino.looks

    if not LK or not O.isTable(kind) then return false end
    if model ~= nil then return LK.of(model) ~= nil end

    return LK.kindHas(kind)
end

function O.recoloured(model, before, after, beforeModel)
    local LK = casino.looks

    if not LK or not LK.of(model) then return false end

    local was = beforeModel ~= nil and LK.of(beforeModel) and beforeModel or model

    return LK.key(LK.colours(was, before)) ~= LK.key(LK.colours(model, after))
end

O.SHARED_CABINETS = { halo = true, twin = true, pillar = true, grand = true, hz = true }

O.CABINET_NAMES = {
    halo = "Halo", twin = "Twin", pillar = "Pillar", grand = "Grand", crest = "Crest", hz = "Horizon", vault = "Vault",
    drop = "Tower", f7 = "Furnace", s3k = "Stepper", fall = "Peg Board",
}

local TABLE_OFF = { holdem = true }

local MACHINE_PRICE = { video = 10000, poker = 7500, horizon = 15000, show = 25000 }
local TABLE_PRICE = { cards = 15000, roulette = 20000, poker = 25000 }

local catOfMachine

function O.cabinetOf(game)
    local MS = casino.machines
    local base = MS and MS.LOOKS and MS.LOOKS[game]

    if base then return base.family end

    local def = MS and MS.GAMES and MS.GAMES[game]

    return def and def.cabinet or nil
end

O.PLAYER_MOST = { seats = 1, wide = 1.2, tall = 3.1 }

function O.forPlayers(game)
    if type(game) ~= "string" then return false end

    local def = casino.games and casino.games.get and casino.games.get(game)

    if def and def.ready == false then return false end
    if O.isTable(game) then return true end

    local P, MS = casino.places, casino.machines
    local def = P and P.KINDS[game]

    if not O.crateable(game) or not def then return false end

    local most = O.PLAYER_MOST
    local foot = MS.LOOKS and MS.LOOKS[game] and MS.footOf(game, { family = O.cabinetOf(game) }, nil) or MS.footOf(game, nil, def.model)

    return (def.seats or 1) <= most.seats and foot ~= nil and foot.r - foot.l <= most.wide and foot.h <= most.tall
end

function O.placeableAtFirst(game)
    if not O.forPlayers(game) then return false end
    if O.isTable(game) then return not TABLE_OFF[game] end
    if not O.crateable(game) then return false end

    return O.SHARED_CABINETS[O.cabinetOf(game) or ""] == true
end

function O.priceAtFirst(game)
    if O.isTable(game) then
        return TABLE_PRICE[game] or TABLE_PRICE[tableCats()[game]] or TABLE_PRICE.cards
    end

    if not O.crateable(game) then return 0 end

    local def = casino.machines and casino.machines.GAMES and casino.machines.GAMES[game]

    if O.cabinetOf(game) == "hz" or (def and def.cabinet == "hz") then return MACHINE_PRICE.horizon end

    return MACHINE_PRICE[catOfMachine(game)] or MACHINE_PRICE.show
end

function O.allGames()
    local out = {}
    local MS = casino.machines

    for _, game in ipairs(MS and MS.ORDER or {}) do
        if O.typeOf(game) == "machine" and O.forPlayers(game) then out[#out + 1] = { id = game, type = "machine" } end
    end

    for _, cat in ipairs(O.TABLE_CATS) do
        for _, game in ipairs(cat.kinds) do
            if O.isTable(game) then out[#out + 1] = { id = game, type = "table" } end
        end
    end

    return out
end

local rowsSeen, rowsById = nil, {}

local function gameRow(game)
    local rows = settingsOf().games

    if type(rows) ~= "table" then return nil end

    if rows ~= rowsSeen then
        rowsSeen, rowsById = rows, {}

        for _, row in ipairs(rows) do
            if type(row) == "table" and type(row.id) == "string" then rowsById[row.id] = row end
        end
    end

    return rowsById[game]
end

function O.hardCap(kind)
    local s = cfg and cfg.settings and cfg.settings.owners or {}
    local isTable = kind == "table" or (kind ~= "machine" and O.isTable(kind))
    local value = tonumber(isTable and s.table_max_bet or s.machine_max_bet)

    return value and value >= 1 and math.floor(value) or nil
end

function O.leastDollars(game)
    local def = casino.games and casino.games.get and casino.games.get(game)
    local row = cfg and cfg.games and cfg.games[game]
    local limits = def and def.limits or {}
    local least = tonumber(row and row.minBet) or tonumber(limits.min) or 1

    if O.isTable(game) then
        local value = casino.slips and casino.slips.chipValue and tonumber(casino.slips.chipValue()) or 1

        least = least * math.max(1, value)
    else
        local low, floor = tonumber(limits.least), tonumber(limits.min)

        if low and floor and least <= floor then least = math.min(least, low) end

        least = least * math.max(1, math.floor(tonumber(def and def.units) or 1))
    end

    return math.max(1, math.floor(least))
end

function O.fitsCap(game)
    local hard = O.hardCap(game)

    return hard == nil or O.leastDollars(game) <= hard
end

local function openToPlayers(game)
    if O.typeOf(game) == nil or not O.forPlayers(game) then return false end

    local row = gameRow(game)

    if row and row.placeable ~= nil then return row.placeable == true end

    return O.placeableAtFirst(game)
end

function O.placeable(game)
    return O.fitsCap(game) and openToPlayers(game)
end

function O.overCap(game)
    return not O.fitsCap(game) and openToPlayers(game)
end

function O.softwarePrice(game)
    local row = gameRow(game)
    local price = row and tonumber(row.price)

    if price == nil then price = O.priceAtFirst(game) end

    return math.max(0, math.floor(price))
end

function O.costOf(game, installed)
    if installed ~= nil and installed == game then return 0 end

    return O.softwarePrice(game)
end

function O.tableCover()
    return casino.business and tonumber(casino.business.TABLE_COVER) or 100
end

function O.seizes(job)
    if type(job) ~= "string" or job == "" then return false end

    for _, name in ipairs(settingsOf().seize_jobs or { "police" }) do
        if type(name) == "string" and name:lower() == job:lower() then return true end
    end

    return false
end

function O.modelOf(game, look)
    local P = casino.places
    local MS = casino.machines
    local model = look and look.vegas and MS.bodiesOf(look)[1] or (MS.GAMES[game] and MS.GAMES[game].body)

    return model and P.fits(game, model) and model or nil
end

O.MACHINE_CATS = {
    { id = "video", icon = "slot" },
    { id = "poker", icon = "cards", kinds = { "video_poker", "multi_poker", "video_keno" } },
    { id = "show", icon = "star" },
}

local machineCat = nil

function catOfMachine(kind)
    if not machineCat then
        machineCat = {}

        for _, cat in ipairs(O.MACHINE_CATS) do
            for _, name in ipairs(cat.kinds or {}) do machineCat[name] = cat.id end
        end
    end

    if machineCat[kind] then return machineCat[kind] end

    return casino.machines.LOOKS[kind] and "video" or "show"
end

local function said(key)
    local text = lang and lang.strings and lang.strings[key]

    return type(text) == "string" and text ~= "" and text or nil
end

local function nameOfGame(kind)
    return said(O.gameKey(kind)) or (tostring(kind):gsub("_", " "):gsub("^%l", string.upper))
end

O.gameName = nameOfGame

local SEARCH_ALSO = { holdem = "owners_search_holdem" }

local function productName(list, id)
    local names = casino.builder and casino.builder[list]

    return names and names[id] or (tostring(id):gsub("^%l", string.upper))
end

local function sizeOf(foot)
    if not foot then return nil end

    local function cm(value) return math.floor(value * 100 + 0.5) / 100 end

    return { w = cm(foot.r - foot.l), d = cm(foot.back + foot.front), h = cm(foot.h) }
end

function O.palette()
    local LK = casino.looks

    if not LK then return nil end

    local out = {}

    for _, part in ipairs(LK.PARTS) do
        local colours = {}

        for _, colour in ipairs(LK.COLOURS[part]) do
            colours[#colours + 1] = { id = colour.id, hex = colour.hex, label = said("builder_ui_colour_" .. colour.id) or colour.id }
        end

        out[#out + 1] = { id = part, label = said("builder_ui_look_" .. part) or part, colours = colours }
    end

    return out
end

function O.cabinetName(cabinet)
    if cabinet == nil then return nil end

    return O.CABINET_NAMES[cabinet] or productName("CABINET_NAMES", cabinet)
end

function O.choices(kind, installed)
    local P, MS = casino.places, casino.machines
    local out = { type = kind, cats = {}, list = {} }
    local used = {}

    local function offered(game)
        return O.placeable(game) or (installed ~= nil and game == installed and O.forPlayers(game))
    end

    local over = 0

    local function overCap(count)
        local cap = O.hardCap(kind)

        return count > 0 and cap and { count = count, cap = cap } or nil
    end

    local function add(entry)
        entry.price = O.softwarePrice(entry.kind)
        entry.installed = installed ~= nil and entry.kind == installed or nil
        used[entry.cat] = true
        out.list[#out.list + 1] = entry
    end

    if kind == "machine" then
        local trims = {}

        for _, trim in ipairs(MS.TRIMS) do trims[#trims + 1] = { id = trim, label = productName("TRIM_NAMES", trim), hex = MS.TRIM_HEX[trim] } end

        for _, game in ipairs(MS.ORDER) do
            if O.crateable(game) and P.KINDS[game] and offered(game) then
                local base = MS.LOOKS[game]
                local cabinet = O.cabinetOf(game)
                local entry = {
                    id = game, kind = game, cat = catOfMachine(game), name = nameOfGame(game), image = ("slots/cards/%s.webp"):format(game),
                    seats = P.KINDS[game].seats or 1, cabinet = { id = cabinet, label = O.cabinetName(cabinet) },
                }

                if base then
                    entry.size = sizeOf(MS.footOf(game, { family = cabinet }, nil))
                    entry.trims = trims
                    entry.default = { trim = base.trim, color = MS.trimHex(base.trim) }
                else
                    entry.size = sizeOf(MS.footOf(game, nil, P.KINDS[game].model))
                end

                add(entry)
            elseif O.crateable(game) and P.KINDS[game] and O.overCap(game) then
                over = over + 1
            end
        end

        out.overCap = overCap(over)

        for _, cat in ipairs(O.MACHINE_CATS) do
            if used[cat.id] then out.cats[#out.cats + 1] = { id = cat.id, icon = cat.icon, label = lang:get("owners_cat_" .. cat.id) } end
        end

        return out
    end

    if kind ~= "table" then return out end

    out.palette = O.palette()

    for _, cat in ipairs(O.TABLE_CATS) do
        for _, game in ipairs(cat.kinds) do
            local def = O.typeOf(game) == "table" and P.KINDS[game] or nil

            if def and offered(game) then
                local model = def.models and def.models[1] or def.model
                local entry = {
                    id = game, kind = game, cat = cat.id, name = nameOfGame(game), image = ("shared/cards/%s.webp"):format(game),
                    seats = def.seats or 1, size = sizeOf(O.footOf(game, nil, model)),
                }

                if O.paintable(game, model) then entry.paint = casino.looks.colours(model, nil) end
                if SEARCH_ALSO[game] then entry.also = said(SEARCH_ALSO[game]) end

                add(entry)
            elseif def and O.overCap(game) then
                over = over + 1
            end
        end

        if used[cat.id] then out.cats[#out.cats + 1] = { id = cat.id, icon = cat.icon, label = lang:get("builder_cat_" .. cat.id) } end
    end

    out.overCap = overCap(over)

    return out
end

function O.choiceOf(kind, want, installed)
    local P, MS = casino.places, casino.machines

    if type(want) ~= "table" or type(want.kind) ~= "string" or O.typeOf(want.kind) ~= kind then return nil, "owners_pick_none" end

    local game = want.kind

    if not O.forPlayers(game) then return nil, "owners_pick_locked" end
    if game ~= installed and not O.placeable(game) then return nil, "owners_pick_locked" end

    if kind == "machine" then
        if not MS.LOOKS[game] then return { kind = game, model = O.modelOf(game, MS.lookOf(game, {})) or P.KINDS[game].model, data = {} } end

        local trim = want.trim

        if trim ~= nil then
            trim = MS.trimOf(trim)

            if not trim then return nil, "owners_pick_none" end
        end

        local look = MS.lookOf(game, { family = O.cabinetOf(game), trim = trim })
        local model = O.modelOf(game, look)

        if not model then return nil, "owners_pick_none" end

        return { kind = game, model = model, data = { family = look.family, trim = look.trim, stool = look.stool, topper = look.topper } }
    end

    local def = P.KINDS[game]
    local model = def.models and def.models[1] or def.model

    if not model or not P.fits(game, model) then return nil, "owners_pick_none" end

    local colors = O.paintable(game, model) and casino.looks.clean(want.colors) or nil

    local data = { colors = colors }

    if game == "roulette" then data.strike = false end

    return { kind = game, model = model, data = data }
end

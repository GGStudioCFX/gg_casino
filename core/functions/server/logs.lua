casino = casino or {}

casino.log = casino.log or {}

local LOG = casino.log

local FLAG_AGAIN_S = 60
local FLAGS_KEPT = 2000

local flagged = {}
local flagCount = 0

local function whole(value)
    return math.floor(tonumber(value) or 0)
end

local function free()
    return casino.chips ~= nil and casino.chips.free ~= nil and casino.chips.free() == true
end

local function clip(text, most)
    if text == nil then return nil end

    text = tostring(text)

    return #text > most and text:sub(1, most) or text
end

local function commas(value)
    value = whole(value)

    local digits = tostring(math.abs(value)):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")

    return (value < 0 and "-" or "") .. digits
end

function LOG.dollars(value)
    local ok, text = pcall(gg.util.formatMoney, whole(value))

    if ok and type(text) == "string" then return text end

    return (whole(value) < 0 and "-$" or "$") .. commas(math.abs(whole(value)))
end

function LOG.change(before, after, plain)
    if before == nil or after == nil then return nil end

    local show = plain and commas or LOG.dollars

    return ("%s -> %s"):format(show(before), show(after))
end

function LOG.casinoOf(place)
    local id = type(place) == "table" and place.id or place

    if casino.business and casino.business.rowOf and type(place) == "table" then
        local ok, row = pcall(casino.business.rowOf, place)

        if ok and type(row) == "table" and row.name then return row.name end
    end

    if casino.slips and casino.slips.casinoName and id then
        local ok, name = pcall(casino.slips.casinoName, id)

        if ok and type(name) == "string" and name ~= "" then return name end
    end

    return nil
end

function LOG.casinoAt(source)
    local BZ = casino.business

    if not (BZ and BZ.rowAt and functions.PedCoords) or not functions.Online(source) then return nil end

    local at = functions.PedCoords(source)

    if not at then return nil end

    local ok, row = pcall(BZ.rowAt, at.x, at.y, at.z, GetPlayerRoutingBucket(source) or 0)

    return ok and type(row) == "table" and row.name or nil
end

function LOG.chipsOf(source)
    if not (casino.chips and casino.chips.balance) then return nil end

    local ok, units = pcall(casino.chips.balance, source)

    if not ok then return nil end

    local value = casino.slips and casino.slips.chipValue and casino.slips.chipValue() or 1

    return whole(units) * whole(value)
end

function LOG.add(action, source, data)
    data = type(data) == "table" and data or {}
    source = tonumber(source)

    if source and source > 0 then
        data.source = source

        if data.name == nil and functions.Online(source) then data.name = functions.PlayerName(source) end
        if data.identifier == nil then data.identifier = functions.Identifier(source) end
    end

    data.name = clip(data.name, 80)
    data.casino = clip(data.casino, 80)

    local ok, err = pcall(function() return exports.gg_lib:ggAction(action, data) end)
    if not ok then gg.print.error(("Log %s not written: %s"):format(action, tostring(err))) end

    return ok
end

function LOG.money(action, source, data)
    if free() then return false end

    return LOG.add(action, source, data)
end

local PAYOUT_METHOD = {
    ["casino-machine"] = "machine",
    ["casino-phone"]   = "phone",
    ["casino-slip"]    = "slip",
    ["casino-admin"]   = "admin",
}

function LOG.payout(source, identifier, dollars, now, kept, account, reason)
    local method = PAYOUT_METHOD[reason]

    if not method then return end

    LOG.money("casino.cashout", source, {
        identifier = identifier,
        amount     = whole(now),
        held       = whole(kept) > 0 and whole(kept) or nil,
        method     = ("%s-%s"):format(method, tostring(account or "cash")),
        casino     = LOG.casinoAt(source),
    })
end

function LOG.bigWin()
    return whole(((cfg and cfg.settings and cfg.settings.cage) or {}).big_win)
end

function LOG.prize(source, identifier, place, wheel, label, kind, worth, owner)
    local line = LOG.bigWin()

    if kind ~= "vehicle" and (line <= 0 or whole(worth) < line) then return end

    LOG.money("casino.prize", source, {
        identifier = identifier, casino = LOG.casinoOf(place), wheel = clip(wheel, 80), prize = clip(label, 120),
        kind = kind, worth = whole(worth), owner = owner,
    })
end

local FLOOR_KIND = { add = "placed", change = "changed", remove = "removed", restore = "put back" }
local FLOOR_NAMED = 10

function LOG.floor(source, casinoName, call, pieces)
    local kind = FLOOR_KIND[tostring(call):match("([%w_]+)$") or ""]

    if not kind or type(pieces) ~= "table" or #pieces == 0 then return end

    local B = casino.builder
    local names, counts, ids = {}, {}, {}

    for _, piece in ipairs(pieces) do
        local name = B and B.nameOf and B.nameOf(piece.kind) or tostring(piece.kind)

        if not counts[name] then names[#names + 1] = name end

        counts[name] = (counts[name] or 0) + 1
        ids[#ids + 1] = ("#%s"):format(tostring(piece.id))
    end

    local what = {}

    for i, name in ipairs(names) do
        if i > FLOOR_NAMED then
            what[#what + 1] = ("+%d more"):format(#names - FLOOR_NAMED)
            break
        end

        what[#what + 1] = counts[name] > 1 and ("%s x%d"):format(name, counts[name]) or name
    end

    LOG.add("casino.floor", source, {
        kind = kind, casino = casinoName, what = clip(table.concat(what, ", "), 300), place = clip(table.concat(ids, ", "), 200),
    })
end

local ADMIN_KIND = {
    admin_give_chips    = "gave chips",
    admin_take_chips    = "took chips",
    admin_pay_held      = "paid held winnings",
    admin_clear_held    = "cleared held winnings",
    admin_clear_washing = "cleared a washing tab",
    admin_reset_day     = "reset the day's limits",
}

function LOG.admin(source, path, action, old, new)
    local kind = ADMIN_KIND[action]
    local target = type(path) == "string" and path:match("^admin%.money%.(.+)$")

    if not kind or not target then return end

    old, new = type(old) == "table" and old or {}, type(new) == "table" and new or {}

    local keys, seen = {}, { player = true }

    for _, side in ipairs({ old, new }) do
        for key in pairs(side) do
            if not seen[key] then
                seen[key] = true
                keys[#keys + 1] = key
            end
        end
    end

    table.sort(keys)

    local parts = {}

    for _, key in ipairs(keys) do
        local was, now = old[key], new[key]

        if was ~= nil and now ~= nil then
            parts[#parts + 1] = ("%s %s -> %s"):format(key, commas(was), commas(now))
        else
            parts[#parts + 1] = ("%s %s"):format(key, commas(now ~= nil and now or was))
        end
    end

    LOG.add("casino.admin", source, {
        kind = kind, target = clip(new.player or old.player, 80), target_id = clip(target, 100), change = clip(table.concat(parts, ", "), 300),
    })
end

function LOG.flag(source, kind, detail, extra)
    kind = clip(kind, 40) or "flag"

    local identifier = (type(extra) == "table" and extra.identifier) or functions.Identifier(tonumber(source))
    local key = tostring(identifier or source or "?") .. ":" .. kind
    local now = os.time()

    if flagged[key] and now - flagged[key] < FLAG_AGAIN_S then return false end

    if not flagged[key] then
        flagCount = flagCount + 1

        if flagCount > FLAGS_KEPT then
            for k, at in pairs(flagged) do
                if now - at >= FLAG_AGAIN_S then
                    flagged[k] = nil
                    flagCount = flagCount - 1
                end
            end
        end
    end

    flagged[key] = now

    local data = { kind = kind, detail = clip(detail, 300), identifier = identifier }

    if type(extra) == "table" then
        for k, v in pairs(extra) do
            if data[k] == nil then data[k] = v end
        end
    end

    if data.casino == nil and source then data.casino = LOG.casinoAt(tonumber(source)) end

    return LOG.add("casino.flag", source, data)
end

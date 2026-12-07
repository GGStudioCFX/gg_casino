casino = casino or {}
casino.owners = casino.owners or {}

local O = casino.owners

O.activity = O.activity or {}

local A = O.activity

A.GROUPS = {
    deposit = "money", withdraw = "money", wash = "money", iou = "money", iou_paid = "money", limit = "money",
    order_bank = "money", order_casino = "money",
    placed = "floor", pickup = "floor", seized = "floor", confiscated = "floor", removed = "floor", changed = "floor", repainted = "floor",
    setup_saved = "floor", setup_renamed = "floor", setup_deleted = "floor", cap = "floor",
    hired = "people", role = "people", fired = "people", barred = "people", unbarred = "people",
    guest_add = "people", guest_remove = "people", door = "people",
    power_on = "power", power_off = "power", power_all_on = "power", power_all_off = "power",
    power_cut = "power", power_back = "power",
}

A.MOST = 300

local function clip(text, most)
    return tostring(text or ""):gsub("[%c]", " "):gsub("[<>]", ""):sub(1, most)
end

function A.note(house, source, kind, amount, detail)
    house = math.tointeger(tonumber(house))

    if not house or house < 1 or not A.GROUPS[kind] then return end

    local byId, byName = "", ""

    if source then
        byId = functions.Identifier(source) or ""
        byName = functions.PlayerName(source) or ""
    end

    local ok, err = pcall(MySQL.insert, "INSERT INTO gg_studio_casino_owned_log (house, at, kind, by_id, by_name, amount, detail) VALUES (?, ?, ?, ?, ?, ?, ?)", {
        house, os.time(), kind, clip(byId, 100), clip(byName, 64), math.floor(tonumber(amount) or 0), clip(detail, 128),
    })

    if not ok then gg.print.error(("Player casinos: could not log %s for casino %d: %s"):format(kind, house, tostring(err))) end
end

function A.list(house)
    house = math.tointeger(tonumber(house))

    local lines, people, keys = {}, {}, {}

    if not house then return { lines = lines, people = people } end

    local rows = MySQL.query.await(
        ("SELECT id, at, kind, by_id, by_name, amount, detail FROM gg_studio_casino_owned_log WHERE house = ? ORDER BY id DESC LIMIT %d"):format(A.MOST),
        { house }
    ) or {}

    for _, row in ipairs(rows) do
        local byId = tostring(row.by_id or "")
        local who = nil

        if byId ~= "" then
            who = keys[byId]

            if not who then
                who = ("p%d"):format(#people + 1)
                keys[byId] = who
                people[#people + 1] = { who = who, name = tostring(row.by_name or "") }
            end
        end

        lines[#lines + 1] = {
            id = tonumber(row.id) or 0, at = tonumber(row.at) or 0, kind = row.kind, group = A.GROUPS[row.kind] or "floor",
            by = tostring(row.by_name or ""), who = who, amount = tonumber(row.amount) or 0, detail = tostring(row.detail or ""),
        }
    end

    table.sort(people, function(a, b) return a.name:lower() < b.name:lower() end)
    return { lines = lines, people = people }
end

functions.prunes = functions.prunes or {}

table.insert(functions.prunes, function(before)
    return functions.PruneTable("gg_studio_casino_owned_log", before, "at")
end)

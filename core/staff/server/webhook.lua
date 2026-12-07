casino = casino or {}

casino.webhook = casino.webhook or {}

local WH = casino.webhook

local KEEP_S = 365 * 86400
local HISTORY_SHOWN = 30

local function clip(text, most)
    text = tostring(text or "")

    return #text > most and text:sub(1, most) or text
end

function WH.lengthOf(minutes)
    minutes = tonumber(minutes)

    if not minutes then return "-" end
    if minutes <= 0 then return lang:get("staff_hook_for_good") end
    if minutes == 1440 then return lang:get("staff_hook_day") end
    if minutes % 1440 == 0 then return lang:get("staff_hook_days", math.floor(minutes / 1440)) end
    if minutes % 60 == 0 then return lang:get("staff_hook_hours", math.floor(minutes / 60)) end

    return lang:get("staff_hook_minutes", math.floor(minutes))
end

function WH.post(kind, by, whom, where, reason, minutes, identifier)
    WH.keep(kind, by, where, reason, minutes, identifier)

    local entry = {
        what   = lang:get("staff_hook_" .. tostring(kind)),
        player = whom or "-",
        casino = where or lang:get("staff_hook_everywhere"),
        reason = reason ~= nil and reason ~= "" and clip(reason, 200) or "-",
        length = WH.lengthOf(minutes),
    }
    local actor = by ~= nil and by ~= "" and clip(by, 100) or lang:get("staff_hook_server")

    pcall(function()
        exports.gg_lib:ggLogChange({ { path = ("staff.%s"):format(clip(identifier or "-", 100)), action = "staff_" .. tostring(kind), new = entry } }, actor)
    end)

    if casino.log then
        casino.log.add("casino.staff", nil, {
            identifier = identifier, name = entry.player, by = actor, casino = entry.casino, kind = entry.what,
            reason = entry.reason, length = entry.length,
        })
    end
end

function WH.keep(kind, by, where, reason, minutes, identifier)
    if type(identifier) ~= "string" or identifier == "" then return end

    pcall(MySQL.insert, "INSERT INTO gg_studio_casino_staff_log (identifier, kind, by_name, place, reason, minutes, created_at) VALUES (?, ?, ?, ?, ?, ?, ?)", {
        clip(identifier, 100), kind, clip(by, 100), clip(where, 100), clip(reason, 200), tonumber(minutes) and math.max(0, math.floor(tonumber(minutes))) or -1, os.time(),
    })
end

function WH.history(identifier)
    if type(identifier) ~= "string" or identifier == "" then return {} end

    local ok, rows = pcall(MySQL.query.await,
        "SELECT kind, by_name, place, reason, minutes, created_at FROM gg_studio_casino_staff_log WHERE identifier = ? ORDER BY id DESC LIMIT ?",
        { identifier, HISTORY_SHOWN })
    local out = {}

    for _, row in ipairs(ok and rows or {}) do
        local minutes = tonumber(row.minutes)

        out[#out + 1] = {
            kind = tostring(row.kind or ""), by = row.by_name or "", where = row.place or "", reason = row.reason or "",
            minutes = minutes and minutes >= 0 and minutes or nil, at = tonumber(row.created_at) or 0,
        }
    end

    return out
end

CreateThread(function()
    if functions.WaitForSchema then functions.WaitForSchema() end

    pcall(MySQL.update, "DELETE FROM gg_studio_casino_staff_log WHERE created_at < ?", { os.time() - KEEP_S })
end)

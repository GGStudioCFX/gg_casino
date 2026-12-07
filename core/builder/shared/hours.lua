casino = casino or {}

local H = {}

casino.hours = H

H.DAY = 1440

function H.clock(text)
    if type(text) ~= "string" then return nil end

    local h, m = text:match("^(%d%d?)[:%.](%d%d)$")

    if not h then h, m = text:match("^(%d%d)(%d%d)$") end
    if not h then h, m = text:match("^(%d%d?)$"), "0" end
    if not h then return nil end

    h, m = tonumber(h), tonumber(m)

    if h == 24 and m == 0 then return 0 end
    if h > 23 or m > 59 then return nil end

    return h * 60 + m
end

function H.parse(text)
    if text == nil then return nil end
    if type(text) ~= "string" then return false end

    local s = text:lower():gsub("%s+", "")

    if s == "" then return nil end

    local a, b = s:match("^([%d:%.]+)%-([%d:%.]+)$")

    if not a then a, b = s:match("^([%d:%.]+)to([%d:%.]+)$") end
    if not a then return false end

    local from, to = H.clock(a), H.clock(b)

    if not from or not to then return false end
    if from == to then return nil end

    return { from = from, to = to }
end

function H.inside(range, m)
    if not range then return true end
    if range.from < range.to then return m >= range.from and m < range.to end

    return m >= range.from or m < range.to
end

function H.text(m)
    m = math.floor(tonumber(m) or 0) % H.DAY

    return ("%02d:%02d"):format(m // 60, m % 60)
end

local ZONES = {
    { "-12:00" }, { "-11:00" }, { "-10:00", "Hawaii" }, { "-09:30" }, { "-09:00", "Alaska" },
    { "-08:00", "Los Angeles, Vancouver" }, { "-07:00", "Denver, Phoenix" }, { "-06:00", "Chicago, Mexico City" },
    { "-05:00", "New York, Toronto" }, { "-04:00", "Halifax, Caracas" }, { "-03:30", "Newfoundland" },
    { "-03:00", "Sao Paulo, Buenos Aires" }, { "-02:00" }, { "-01:00", "Azores" }, { "+00:00", "London, Lisbon" },
    { "+01:00", "Paris, Berlin, Lagos" }, { "+02:00", "Athens, Cairo, Johannesburg" }, { "+03:00", "Moscow, Istanbul" },
    { "+03:30", "Tehran" }, { "+04:00", "Dubai" }, { "+04:30", "Kabul" }, { "+05:00", "Karachi" },
    { "+05:30", "India" }, { "+05:45", "Nepal" }, { "+06:00", "Dhaka" }, { "+06:30", "Yangon" },
    { "+07:00", "Bangkok, Jakarta" }, { "+08:00", "Singapore, Perth, Beijing" }, { "+08:45" },
    { "+09:00", "Tokyo, Seoul" }, { "+09:30", "Adelaide" }, { "+10:00", "Sydney, Brisbane" }, { "+10:30" },
    { "+11:00" }, { "+12:00", "Auckland" }, { "+12:45" }, { "+13:00" }, { "+14:00" },
}

H.SERVER = "server"

function H.zoneOptions()
    local out = { { value = H.SERVER, label = "Server's Clock" } }

    for _, z in ipairs(ZONES) do
        out[#out + 1] = { value = z[1], label = z[2] and ("UTC%s (%s)"):format(z[1], z[2]) or ("UTC" .. z[1]) }
    end

    return out
end

function H.offsetOf(zone)
    if type(zone) ~= "string" then return nil end

    local sign, h, m = zone:match("^([%+%-])(%d%d):(%d%d)$")

    if not sign then return nil end

    local off = tonumber(h) * 60 + tonumber(m)

    return sign == "-" and -off or off
end

function H.minuteOf(zone, now)
    now = now or os.time()

    local off = H.offsetOf(zone)
    local t = off and os.date("!*t", now + off * 60) or os.date("*t", now)

    return t.hour * 60 + t.min
end

function H.gameMinute()
    local ok, state = pcall(function() return GlobalState["gg_weathersystem:clock"] end)
    if ok and type(state) == "table" and tonumber(state.minute) then
        local m = tonumber(state.minute)
        local at, rate = tonumber(state.at), tonumber(state.rate)

        if not state.frozen and at and rate and rate > 0 then
            local elapsed = math.max(0, GetGameTimer() - at)
            local blend = tonumber(state.blend) or 0

            m = m + elapsed / rate

            if blend > 0 and tonumber(state.from) and elapsed < blend then
                local t = elapsed / blend

                t = t * t * (3 - 2 * t)
                m = tonumber(state.from) + (m - tonumber(state.from)) * t
            end
        end

        return math.floor(m) % H.DAY
    end

    local okR, t = pcall(function() return GlobalState.currentTime end)
    if okR and type(t) == "table" and tonumber(t.hour) then
        return (math.floor(tonumber(t.hour)) * 60 + math.floor(tonumber(t.minute) or 0)) % H.DAY
    end

    return nil
end

function H.why(enabled, range, zone, now, clock)
    if enabled == false then return "off" end
    if not range then return nil end

    local m = clock == "game" and H.gameMinute() or nil

    if H.inside(range, m or H.minuteOf(zone, now)) then return nil end

    return "hours", H.text(range.from)
end

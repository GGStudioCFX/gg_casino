lang = {}

local FALLBACK = "en"

local cache = {}
local absent = {}

local function readLocale(code)
    if cache[code] then return cache[code] end
    if absent[code] then return nil end

    local body = LoadResourceFile(GetCurrentResourceName(), ("locales/%s.json"):format(code))
    local ok, rows = pcall(json.decode, body or "")

    if not ok or type(rows) ~= "table" then
        absent[code] = true

        return nil
    end

    cache[code] = rows

    return rows
end

lang.strings = {}

local function chosenCode()
    local generic = settings and settings.generic

    local code = generic and generic.get and generic.get("general.language")

    if type(code) ~= "string" or code == "" then return FALLBACK end

    return code
end

local applied = nil

function lang.apply()
    local code = chosenCode()

    if code == applied then return end

    local english = readLocale(FALLBACK)

    if not english then
        gg.print.error("locales/en.json is missing or broken, so no text can show")

        return
    end

    applied = code
    lang.code = code

    for key in pairs(lang.strings) do lang.strings[key] = nil end
    for key, value in pairs(english) do lang.strings[key] = value end

    if code == FALLBACK then return end

    local rows = readLocale(code)

    if not rows then return end

    local covered = 0

    for key, value in pairs(rows) do
        if type(value) == "string" and value ~= "" and english[key] ~= nil then
            lang.strings[key] = value
            covered = covered + 1
        end
    end
end

local CHIP_WORDS = {
    en = { { many = "chips", one = "chip" }, { many = "Chips", one = "Chip" } },
    de = { { many = "Chips", one = "Chip" } },
    es = { { many = "fichas", one = "ficha", agree = "[ad][ao]" } },
    fr = { { many = "jetons", one = "jeton", agree = "\195\169" } },
    nl = { { many = "fiches", one = "fiche" } },
    ["pt-br"] = { { many = "fichas", one = "ficha", agree = "[ad][ao]" } },
    ru = { { many = "фишек", one = "фишка", few = "фишки" } },
    lv = { { many = "žetoni", one = "žetons", few = "žetoni" } },
    -- Polish says one only for 1 itself: 21 żetonów, 22 żetony.
    pl = { { many = "żetonów", one = "żeton", few = "żetony", exact = true } },
}

local function countOf(word)
    if not word:match("^%d") or word:gsub("[%d,%.'\194\160\226\128\175]", "") ~= "" then return nil end

    return word:gsub("%D", "")
end

local function chipWords(text)
    for _, words in ipairs(CHIP_WORDS[lang.code] or {}) do
        if text:find(words.many, 1, true) then
            text = text:gsub("(%S+) " .. words.many .. "( ?)(%S*)", function(word, gap, after)
                local digits = countOf(word)

                if not digits or (gap == "" and after:match("^[%w\128-\255]")) then return nil end

                local last = tonumber(digits:sub(-2)) or 0
                local one = digits == "1" or (words.few and not words.exact and last % 10 == 1 and last ~= 11)

                if one then
                    if words.agree and gap == " " then after = after:gsub("^(.+" .. words.agree .. ")s$", "%1") end

                    return word .. " " .. words.one .. gap .. after
                end

                if words.few and last % 10 >= 2 and last % 10 <= 4 and (last < 12 or last > 14) then
                    return word .. " " .. words.few .. gap .. after
                end

                return nil
            end)
        end
    end

    return text
end

function lang:get(key, ...)
    local translation = self.strings[key]

    if not translation then return tostring(key) end

    if select("#", ...) == 0 then return translation end

    local ok, formatted = pcall(string.format, translation, ...)

    if not ok then
        gg.print.error(("Translation '%s' does not take those arguments"):format(tostring(key)), formatted)

        return translation
    end

    return chipWords(formatted)
end

function lang.money(value)
    value = math.floor(tonumber(value) or 0)

    return gg.util.formatMoney(value)
end

function lang.moneyFormat()
    local sample = lang.money(1234567)
    local half = gg.util.formatNumber(1.5, 1)

    return {
        pre = sample:match("^(%D*)1") or "$",
        group = sample:match("^%D*1(%D*)234") or ",",
        post = sample:match("567(%D*)$") or "",
        dec = half:match("^1(%D+)5$") or ".",
    }
end

lang.apply()

if settings and settings.generic and settings.generic.onChange then
    settings.generic.onChange(function() lang.apply() end)
end

if not IsDuplicityVersion() then
    local function pageFormat()
        local f = lang.moneyFormat()

        f.lang = lang.code

        return f
    end

    RegisterNUICallback("casino_money_format", function(_, cb) cb(pageFormat()) end)
    if settings and settings.generic and settings.generic.onChange then
        settings.generic.onChange(function() SendNUIMessage({ action = "casino_money_format", data = pageFormat() }) end)
    end
end

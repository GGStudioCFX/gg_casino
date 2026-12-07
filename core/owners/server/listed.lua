casino = casino or {}

local O = casino.owners
local L = {}

O.listed = L

L.PATH = "settings.owners.listed"
L.ACTOR = "gg_casino:listed"

local function settingsOf()
    return cfg.settings and cfg.settings.owners or {}
end

local function trim(value)
    return type(value) == "string" and value:match("^%s*(.-)%s*$") or ""
end

function L.on()
    return settingsOf().listed_only == true
end

function L.rows()
    local rows = settingsOf().listed

    return type(rows) == "table" and rows or {}
end

local function idOfType(source, kind)
    local ok, id = pcall(GetPlayerIdentifierByType, source, kind)

    if ok and type(id) == "string" and id ~= "" then return id end

    for _, each in ipairs(GetPlayerIdentifiers(source) or {}) do
        if type(each) == "string" and each:sub(1, #kind + 1) == kind .. ":" then return each end
    end

    return nil
end

function L.accountsOf(source)
    return idOfType(source, "license"), idOfType(source, "license2")
end

local function account(kind, value)
    value = trim(value):lower()

    if value == "" then return "" end
    if value:sub(1, #kind + 1) ~= kind .. ":" then return "" end

    return value:match("^[%w]+:[%x]+$") and value or ""
end

function L.mayOwn(source)
    if not L.on() then return true end

    source = tonumber(source)

    if not source or source <= 0 then return false, "owners_not_listed" end

    local license, license2 = L.accountsOf(source)
    local character = functions.Identifier(source)

    license, license2 = license and license:lower() or nil, license2 and license2:lower() or nil

    for _, row in ipairs(L.rows()) do
        if type(row) == "table" then
            local a, b = account("license", row.license), account("license2", row.license2)

            if (license and a == license) or (license2 and b == license2) then return true end

            local who = trim(row.who)

            if who ~= "" and a == "" and b == "" then
                local lower = who:lower()

                if (license and lower == license) or (license2 and lower == license2) or (character and who == character) then return true end
            end
        end
    end

    return false, "owners_not_listed"
end

O.mayOwn = L.mayOwn

exports("mayOwnGames", function(source)
    return L.mayOwn(source)
end)

local function single(query, args)
    local ok, row = pcall(MySQL.single.await, query, args)

    return ok and type(row) == "table" and row or nil
end

local function decoded(text)
    if type(text) == "table" then return text end
    if type(text) ~= "string" or text == "" then return {} end

    local ok, value = pcall(json.decode, text)

    return ok and type(value) == "table" and value or {}
end

local function online(test)
    for _, id in ipairs(GetPlayers()) do
        local source = tonumber(id)

        if source and functions.Online(source) and test(source) then return source end
    end

    return nil
end

local function nameOf(character, player)
    character, player = trim(character), trim(player)

    if character ~= "" and player ~= "" and character ~= player then return ("%s (%s)"):format(character, player) end

    return character ~= "" and character or player
end

local function fromSource(source, who)
    local license, license2 = L.accountsOf(source)

    return {
        who = who, license = license or "", license2 = license2 or "",
        name = nameOf(functions.PlayerName(source, ""), GetPlayerName(source)),
    }
end

local function fromProfile(out, row)
    if not row then return false end

    local ids = decoded(row.ids)

    if out.license == "" then out.license = account("license", row.license) end
    if out.license == "" and ids.license then out.license = account("license", "license:" .. tostring(ids.license)) end
    if out.license2 == "" and ids.license2 then out.license2 = account("license2", "license2:" .. tostring(ids.license2)) end
    if out.name == "" then out.name = trim(row.name) end

    return true
end

local function fromPlayers(out, row)
    if not row then return false end

    local held = trim(row.license):lower()

    if out.license == "" then out.license = account("license", held) end
    if out.license2 == "" then out.license2 = account("license2", held) end

    if out.name == "" then
        local info = decoded(row.charinfo)
        local character = trim(("%s %s"):format(trim(info.firstname), trim(info.lastname)))

        out.name = nameOf(character, row.name)
    end

    return true
end

local function complete(out)
    if out.license ~= "" and out.license2 ~= "" then return out end

    local source = online(function(src)
        local license, license2 = L.accountsOf(src)

        return (out.license ~= "" and license and license:lower() == out.license) or (out.license2 ~= "" and license2 and license2:lower() == out.license2)
    end)

    if source then
        local found = fromSource(source, out.who)

        if out.license == "" then out.license = account("license", found.license) end
        if out.license2 == "" then out.license2 = account("license2", found.license2) end
        if out.name == "" then out.name = found.name end

        return out
    end

    if out.license ~= "" then
        fromProfile(out, single("SELECT name, license, ids FROM gg_studio_casino WHERE license = ? LIMIT 1", { out.license }))
    elseif out.license2 ~= "" then
        fromProfile(out, single("SELECT name, license, ids FROM gg_studio_casino WHERE JSON_UNQUOTE(JSON_EXTRACT(ids, '$.license2')) = ? LIMIT 1", { out.license2:sub(10) }))
    end

    for _, held in ipairs({ out.license, out.license2 }) do
        local row = held ~= "" and single("SELECT citizenid, license, name, charinfo FROM players WHERE license = ? LIMIT 1", { held }) or nil

        if row then
            local keep = out.name

            out.name = ""
            fromPlayers(out, row)

            if out.name == "" then out.name = keep end

            break
        end
    end

    return out
end

function L.find(text)
    local who = trim(text)

    if who == "" or #who > 100 then return nil, "owners_listed_empty" end

    if who:match("^%d+$") then
        local source = tonumber(who)

        if not source or not functions.Online(source) then return nil, "owners_listed_not_on", who end

        local out = fromSource(source, who)

        if out.license == "" and out.license2 == "" then return nil, "owners_listed_not_found", who end

        return out
    end

    local lower = who:lower()
    local license, license2 = account("license", lower), account("license2", lower)

    if license ~= "" or license2 ~= "" then
        return complete({ who = who, name = "", license = license, license2 = license2 })
    end

    if lower:match("^license2?:") then return nil, "owners_listed_not_found", who end

    if not who:match("^[%w:_%-%.]+$") then return nil, "owners_listed_not_found", who end

    local source = online(function(src) return functions.Identifier(src) == who end)
    if source then return fromSource(source, who) end

    local out = { who = who, name = "", license = "", license2 = "" }

    fromProfile(out, single("SELECT name, license, ids FROM gg_studio_casino WHERE identifier = ?", { who }))

    local named = single("SELECT citizenid, license, name, charinfo FROM players WHERE citizenid = ?", { who })

    if named then
        local keep = out.name

        out.name = ""
        fromPlayers(out, named)

        if out.name == "" then out.name = keep end
    end

    local hash = out.license == "" and out.license2 == "" and who:match("^char%d+:(%x+)$") or nil

    if hash then out.license = "license:" .. hash:lower() end

    if out.license == "" and out.license2 == "" then return nil, "owners_listed_not_found", who end

    if out.name == "" then
        local ok, name = pcall(gg.framework.GetNameByIdentifier, who)

        if ok and type(name) == "string" then out.name = trim(name) end
    end

    return complete(out)
end

local function canEdit(source)
    if source == 0 then return true end

    local ok, allowed = pcall(function() return exports.gg_lib:ggCanEdit(source, GetCurrentResourceName()) end)
    if ok and allowed == true then return true end

    return IsPlayerAceAllowed(source, "command") == true
end

gg.rpc.handle("owners:listed_find", function(source, who)
    if not canEdit(source) then return nil, "owners_listed_no_access" end

    local ok, row, why, arg = pcall(L.find, who)

    if not ok then
        gg.print.error(("Finding a listed player: %s"):format(tostring(row)))

        return nil, "owners_listed_failed"
    end

    return row, why, arg
end)

function L.resolveAll(rows)
    local out, changed = {}, false

    for index, row in ipairs(type(rows) == "table" and rows or {}) do
        local copy = {}

        for key, value in pairs(type(row) == "table" and row or {}) do copy[key] = value end

        if account("license", copy.license) == "" and account("license2", copy.license2) == "" and trim(copy.who) ~= "" then
            local found = L.find(copy.who)

            if found then
                copy.license, copy.license2 = found.license, found.license2
                if trim(copy.name) == "" then copy.name = found.name end
                changed = true
            end
        end

        out[index] = copy
    end

    return changed and out or nil
end

settings.onChange(function(changed)
    for _, path in ipairs(type(changed) == "table" and changed or {}) do
        if path == L.PATH then
            CreateThread(function()
                local rows = L.resolveAll(L.rows())

                if not rows or not settings.store or not settings.store.save then return end

                local ok, result = pcall(settings.store.save, { [L.PATH] = rows }, L.ACTOR)

                if not ok or result == false then gg.print.warn(("Listed Players: could not save the licenses found: %s"):format(tostring(result))) end
            end)

            return
        end
    end
end)

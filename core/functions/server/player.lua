functions = functions or {}

local function ready()
    if functions.SchemaReady and not functions.SchemaReady() then functions.WaitForSchema(10000) end
end

functions.Profile = function(identifier, name)
    if type(identifier) ~= "string" then return nil end

    ready()

    local row = MySQL.single.await("SELECT * FROM gg_studio_casino WHERE identifier = ?", { identifier })

    if row then
        if type(name) == "string" and name ~= "" and row.name ~= name then
            MySQL.update("UPDATE gg_studio_casino SET name = ? WHERE identifier = ?", { name, identifier })
            row.name = name
        end

        return row
    end

    MySQL.insert.await("INSERT IGNORE INTO gg_studio_casino (identifier, name) VALUES (?, ?)", { identifier, name })

    return MySQL.single.await("SELECT * FROM gg_studio_casino WHERE identifier = ?", { identifier })
end

functions.ProfileOf = function(source)
    return functions.Profile(functions.Identifier(source), functions.PlayerName(source))
end

local settleWarnedAt = nil

functions.Settle = function(identifier, entry)
    if type(identifier) ~= "string" then return false end
    if type(entry.round) ~= "string" or entry.round == "" then return false end

    if casino.chips and casino.chips.free and casino.chips.free() then return true end

    ready()

    local blocked = functions.SettleBlocked and functions.SettleBlocked()

    if blocked then
        local now = GetGameTimer()

        if not settleWarnedAt or now - settleWarnedAt > 60000 then
            settleWarnedAt = now
            gg.print.error(("Casino round %s not settled: %s (see the Schema line at start)."):format(entry.round, blocked))
        end

        return false
    end

    local stake = math.max(0, math.floor(tonumber(entry.stake) or 0))
    local payout = math.max(0, math.floor(tonumber(entry.payout) or 0))
    local net = entry.net ~= nil and math.max(0, math.min(stake, math.floor(tonumber(entry.net) or 0))) or stake
    local points = entry.noPoints and 0 or math.floor(net / math.max(1, cfg.settings.membership.points_per or 100))

    local logged = MySQL.update.await("INSERT IGNORE INTO gg_studio_casino_log (identifier, game, place, round, stake, payout, detail, created_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?)", {
        identifier, entry.game or "", math.floor(tonumber(entry.place) or 0), entry.round, stake, payout,
        entry.detail and json.encode(entry.detail) or nil, os.time(),
    })

    if (tonumber(logged) or 0) < 1 then return false end

    MySQL.update.await([[
        UPDATE gg_studio_casino
        SET wagered = wagered + ?, won = won + ?, rounds = rounds + 1, points = points + ?,
            best_win = GREATEST(best_win, ?), last_at = ?
        WHERE identifier = ?
    ]], { stake, payout, points, payout - stake, os.time(), identifier })

    if casino.business and casino.business.settled then
        local ok, err = pcall(casino.business.settled, identifier, { place = entry.place, game = entry.game, stake = stake, payout = payout, banked = entry.banked })

        if not ok then gg.print.error(("Casino account: %s"):format(tostring(err))) end
    end

    if casino.washing and casino.washing.settled then
        local dollars = entry.dollars

        if dollars ~= nil and net < stake then dollars = stake > 0 and math.floor((tonumber(dollars) or 0) * net / stake) or 0 end

        local ok, err = pcall(casino.washing.settled, identifier, { place = entry.place, game = entry.game, stake = net, dollars = dollars })

        if not ok then gg.print.error(("Dirty money: %s"):format(tostring(err))) end
    end

    if casino.gamblers and casino.gamblers.round then
        local ok, err = pcall(casino.gamblers.round, identifier, entry.place, stake, payout)

        if not ok then gg.print.error(("Gamblers: %s"):format(tostring(err))) end
    end

    return true
end

cfg = cfg or {}

settings.derive(function()
    local s = cfg.settings

    local games = {}

    for _, row in ipairs(s.games and s.games.list or {}) do
        local def = casino.games.get(row.id)

        if def then
            local least = math.max(1, math.floor(tonumber(row.min_bet) or def.limits.min))
            local own = math.floor(tonumber(row.most) or tonumber(row.max_bet) or 0)
            local generic = casino.games.genericOf and casino.games.genericOf(def)
            local most = own

            if most < 1 then
                if generic == "machine" then
                    most = tonumber(s.machines and s.machines.max_bet) or def.limits.max
                elseif generic == "table" then
                    most = tonumber(s.tables and s.tables.max_bet) or def.limits.max
                else
                    most = def.limits.max
                end
            end

            games[row.id] = {
                id      = row.id,
                kind    = def.kind,
                ready   = def.ready,
                enabled = def.ready and row.enabled == true,
                minBet  = least,
                maxBet  = math.max(least, math.floor(most)),
                ownMax  = own >= 1,
            }
        end
    end

    cfg.games = games

    local tiers = {}

    for _, row in ipairs(s.membership and s.membership.tiers or {}) do
        tiers[#tiers + 1] = {
            id     = row.id,
            label  = row.label,
            points = math.max(0, math.floor(tonumber(row.points) or 0)),
        }
    end

    table.sort(tiers, function(a, b) return a.points < b.points end)
    cfg.tiers = tiers

    local slipsIn = {}
    local all = not (s.casinos and s.casinos.slip_on_sit == false)

    for _, row in ipairs(s.casinos and s.casinos.list or {}) do
        if type(row) == "table" and row.id ~= nil then slipsIn[tostring(row.id):sub(1, 32)] = all end
    end

    cfg.slipsIn = slipsIn
end)

function casino.tierOf(points)
    local reached = nil

    for _, tier in ipairs(cfg.tiers or {}) do
        if (points or 0) >= tier.points then reached = tier end
    end

    return reached
end

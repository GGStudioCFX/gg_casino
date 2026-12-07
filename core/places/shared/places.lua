casino = casino or {}

casino.places = casino.places or {}

local P = casino.places

P.KINDS = {
    prize_wheel = {
        game  = "prize_wheel",
        model = "gg_lw_stand_00",
        front = 3.2,
    },
    blackjack = {
        game   = "blackjack",
        model  = "vw_prop_casino_blckjack_01",
        models = { "vw_prop_casino_blckjack_01", "vw_prop_casino_blckjack_01b", "gg_cas_table_blackjack_plus" },
        venue  = { "gg_pp_tbl_blackjack" },
        seats  = 4,
        seat   = "Chair_Base_%02d",
        front  = 2.6,
    },
    holdem = {
        game   = "holdem",
        model  = "gg_cas_table_poker8",
        models = { "gg_cas_table_poker8", "vw_prop_casino_3cardpoker_01", "vw_prop_casino_3cardpoker_01b" },
        seats  = 8,
        seat   = "Chair_Base_%02d",
        front  = 3.0,
    },
    baccarat = {
        game   = "baccarat",
        model  = "gg_cas_table_baccarat",
        models = { "gg_cas_table_baccarat" },
        seats  = 4,
        seat   = "Chair_Base_%02d",
        front  = 2.6,
    },
    roulette = {
        game   = "roulette",
        model  = "vw_prop_casino_roulette_01",
        models = { "vw_prop_casino_roulette_01", "vw_prop_casino_roulette_01b" },
        venue  = { "gg_pp_tbl_roulette" },
        seats  = 4,
        seat   = "Chair_Base_%02d",
        front  = 2.8,
    },
    table_spin = {
        model = "gg_cas_tablespin",
        front = 3.0,
    },
}

P.NEAR = 60.0
P.FAR = 75.0

function P.modelOf(kind, pick)
    local def = P.KINDS[kind]

    if not def then return nil end
    if def.models then return def.models[math.floor(tonumber(pick) or 1)] or def.models[1] end

    return def.model
end

function P.fits(kind, model)
    local def = P.KINDS[kind]

    if not def then return false end
    if def.model == model then return true end

    for _, list in ipairs({ def.models or {}, def.venue or {} }) do
        for _, name in ipairs(list) do
            if name == model then return true end
        end
    end

    return false
end

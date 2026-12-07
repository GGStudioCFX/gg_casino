casino = casino or {}

casino.bouncer = casino.bouncer or {}

local BN = casino.bouncer
local P = casino.places

BN.ROPE = "vw_prop_vw_barrier_rope_01a"
BN.POST = "vw_prop_vw_barrier_rope_01c"

P.KINDS.bouncer = {
    model  = BN.ROPE,
    models = { BN.ROPE, BN.POST },
    front  = 1.0,
}

BN.LAYOUT = {
    [BN.ROPE] = { from = -0.85, to = 2.05, guard = { x = 2.25, y = 0.25 } },
    [BN.POST] = { from = -0.25, to = 1.45, guard = { x = 1.65, y = 0.25 } },
}

BN.BAND = 0.45
BN.REACH = 12.0
BN.NEAR = 6.0

BN.CLIPS = {
    dict  = "anim@amb@casino@peds@",
    stand = "amb_world_human_stand_guard_male_base",
    stop  = "mini_strip_club_idles_bouncer_stop_stop",
    away  = "mini_strip_club_idles_bouncer_go_away_go_away",
}

BN.STOCK = "s_m_m_highsec_01"
BN.VOICE = { male = "S_M_M_BOUNCER_01_BLACK_FULL_01", female = "A_F_M_BODYBUILD_01_BLACK_FULL_01" }

BN.PRESET = {
    belladonna = { "s_m_m_highsec_01", "s_m_m_highsec_02" },
    gabzdiamond = { "s_m_y_westsec_02" },
    molocasino = { "s_m_m_highsec_03" },
    pearls = { "s_m_y_doorman_01" },
    jurassicjackpot = { "s_m_y_ranger_01" },
    patoche = { "s_m_m_highsec_05" },
    baylight = { "s_m_m_bouncer_01", "s_m_m_bouncer_02" },
    fourdragons = { "g_m_m_chigoon_02", "g_m_m_chigoon_01" },
    pricklypair = {
        { model = "s_m_m_cntrybar_01", look = { [0] = { 0, 0 } }, props = { [0] = { 0, 0 } } },
        { model = "s_m_m_cntrybar_01", look = { [0] = { 1, 0 } }, props = { [0] = { 0, 0 }, [1] = { 0, 0 } } },
    },
}

function BN.layoutOf(model)
    return BN.LAYOUT[model] or BN.LAYOUT[BN.ROPE]
end

function BN.cleanLeast(value)
    value = type(value) == "string" and value or ""

    if value == "" then return "" end

    for _, tier in ipairs(cfg.tiers or {}) do
        if tier.id == value then return value end
    end

    return ""
end

function BN.tierOf(least)
    for _, tier in ipairs(cfg.tiers or {}) do
        if least ~= "" and tier.id == least then return tier end
    end

    return nil
end

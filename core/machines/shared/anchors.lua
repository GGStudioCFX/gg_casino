casino = casino or {}

casino.machines = casino.machines or {}

local MS = casino.machines

MS.PARTS = {
    f7 = {
        reels   = { vector3(-0.185, 0.040, 1.190), vector3(-0.080, 0.040, 1.190), vector3(0.025, 0.040, 1.190) },
        reel    = { model = "gg_cas_f7_reel", blur = "gg_cas_f7_reel_blur", hot = "gg_cas_f7_reel_hot", stops = 16 },
        furnace = { at = vector3(0.180, 0.0, 1.190), model = "gg_cas_f7_furnace", blur = "gg_cas_f7_furnace_blur", stops = 6 },
        needle  = { at = vector3(0.180, -0.1105, 1.405), model = "gg_cas_f7_needle", axis = "y", from = 0.0, to = 120.0 },
    },

    s3k = {
        reels = { vector3(-0.172, 0.076, 1.358), vector3(0.0, 0.076, 1.358), vector3(0.172, 0.076, 1.358) },
        reel  = { model = "gg_cas_s3k_reel", blur = "gg_cas_s3k_reel_blur", stops = 24 },
        games = { ice_carat = { model = "gg_cas_s3k_ice_reel", blur = "gg_cas_s3k_ice_reel_blur", stops = 22 } },
    },

    vault = {
        doors  = {
            bronze = { at = vector3(-0.309, -0.064, 2.205), model = "gg_cas_vault_door_bronze" },
            silver = { at = vector3(-0.094, -0.064, 2.205), model = "gg_cas_vault_door_silver" },
            gold   = { at = vector3(0.121, -0.064, 2.205), model = "gg_cas_vault_door_gold" },
        },
        dial   = { model = "gg_cas_vault_dial", offset = vector3(0.094, -0.019, 0.0), click = 9.0 },
        open   = -100.0,
        beacon = { at = vector3(0.0, 0.050, 2.450), model = "gg_cas_vault_beacon" },
        order  = { "bronze", "silver", "gold" },
    },

    drop = {
        ball = { model = "gg_cas_dz_ball", gate = vector3(0.0, -0.060, 2.970) },
        pin  = { model = "gg_cas_dz_gate", at = vector3(0.0, -0.037, 2.948), open = 0.05 },
    },

    fall = {
        ball = { model = "gg_cas_sf_ball", gold = "gg_cas_sf_ball_gold", gate = vector3(0.0, 0.020, 1.845) },
        gate = { model = "gg_cas_sf_gate", at = vector3(0.0, 0.040, 1.833), open = 0.030 },
    },
}

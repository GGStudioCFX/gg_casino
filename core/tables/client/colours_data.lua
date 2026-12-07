GGCasinoColourData = {
    maps = {
        felt = { w = 512, h = 512, mean = 134.5, file = "data/table_rgb/felt.grey" },
        chair = { w = 512, h = 512, mean = 138.6, file = "data/table_rgb/chair.grey" },
        bj_leather = { w = 512, h = 256, mean = 115.7, file = "data/table_rgb/bj_leather.grey" },
        rl_leather = { w = 512, h = 256, mean = 115.9, file = "data/table_rgb/rl_leather.grey" },
        pk_leather = { w = 512, h = 256, mean = 115.8, file = "data/table_rgb/pk_leather.grey" },
        wood = { w = 256, h = 256, mean = 141.4, file = "data/table_rgb/wood.grey" },
        pocket = { w = 256, h = 128, mean = 77.0, file = "data/table_rgb/pocket.grey" },
        solid = { w = 8, h = 8, solid = true },
        lacq = { w = 512, h = 512, mean = 164.0, file = "data/table_rgb/lacq.grey" },
    },
    pools = {
        felt = { slots = 8, textures = {
            { name = "gg_cas_tcs_f_fe_a_%d", map = "felt", role = "x", mul = 1.46, norm = true, txds = { "gg_cas_tcs_bj", "gg_cas_tcs_rl", "gg_cas_tcs_pk" } },
        } },
        chairs = { slots = 8, textures = {
            { name = "gg_cas_tcs_c_ch_a_%d", map = "chair", role = "x", mul = 1, txds = { "gg_cas_tcs_bj", "gg_cas_tcs_rl", "gg_cas_tcs_pk" } },
        } },
        body_bj = { slots = 6, textures = {
            { name = "gg_cas_tcs_bj_le_a_%d", map = "bj_leather", role = "x", mul = 1, txds = { "gg_cas_tcs_bj" } },
            { name = "gg_cas_tcs_bj_wd_b_%d", map = "wood", role = "base", mul = 1, txds = { "gg_cas_tcs_bj" } },
            { name = "gg_cas_tcs_bj_le_b_%d", map = "bj_leather", role = "base", mul = 1, txds = { "gg_cas_tcs_bj" } },
        } },
        body_rl = { slots = 6, textures = {
            { name = "gg_cas_tcs_rl_le_a_%d", map = "rl_leather", role = "x", mul = 1, txds = { "gg_cas_tcs_rl" } },
            { name = "gg_cas_tcs_rl_wd_b_%d", map = "wood", role = "base", mul = 1, txds = { "gg_cas_tcs_rl" } },
        } },
        body_pk = { slots = 6, textures = {
            { name = "gg_cas_tcs_pk_le_a_%d", map = "pk_leather", role = "x", mul = 1, txds = { "gg_cas_tcs_pk" } },
            { name = "gg_cas_tcs_pk_le_b_%d", map = "pk_leather", role = "base", mul = 1, txds = { "gg_cas_tcs_pk" } },
            { name = "gg_cas_tcs_pk_wd_b_%d", map = "wood", role = "base", mul = 1, txds = { "gg_cas_tcs_pk" } },
        } },
        pocket = { slots = 6, textures = {
            { name = "gg_cas_tcs_p_pw_w_%d", map = "pocket", role = "wheel", mul = 1.2, txds = { "gg_cas_tcs_rl" } },
            { name = "gg_cas_tcs_p_so_a_%d", map = "solid", role = "x", mul = 1, txds = { "gg_cas_tcs_rl" } },
        } },
        lacquer = { slots = 4, textures = {
            { name = "gg_cas_tcs_q_lq_a_%d", map = "lacq", role = "x", mul = 1.2195, txds = { "gg_cas_tcs_rl" } },
        } },
    },
    models = {
        gg_cas_tl_bj_felt = "felt",
        gg_cas_tl_bjp_felt = "felt",
        gg_cas_tl_bac_felt = "felt",
        gg_cas_tl_rl_felt = "felt",
        gg_cas_tl_pk_felt = "felt",
        gg_cas_tl_bj_chairs = "chairs",
        gg_cas_tl_rl_chairs = "chairs",
        gg_cas_tl_pk_chairs = "chairs",
        gg_cas_tl_bj = "body_bj",
        gg_cas_tl_rl = "body_rl",
        gg_cas_tl_pk = "body_pk",
        gg_cas_tl_rl_wheel_reds = "pocket",
        gg_cas_tl_rl_felt_reds = "pocket",
        gg_cas_tl_rl_wheel_blacks = "pocket",
        gg_cas_tl_rl_felt_blacks = "pocket",
        gg_cas_tl_rl_wheel_zeros = "pocket",
        gg_cas_tl_rl_felt_zeros = "pocket",
        gg_cas_tl_rl_wheel_lq = "lacquer",
        gg_cas_tl_rl_bowl_lq = "lacquer",
    },
}

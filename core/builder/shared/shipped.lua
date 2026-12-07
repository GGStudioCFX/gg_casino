casino = casino or {}
casino.builder = casino.builder or {}

local B = casino.builder

B.SHIPPED = {
    {
        id = "belladonna", name = "The Belladonna Casino & Resort", was = "Belladonna", building = "gg_mlo_belladonna",
        centre = { x = -1253.102, y = 352.253, z = 63.01, heading = 330.16 }, reach = 65,
        screens = { { txd = "gg_cr_glow_txd", texture = "gg_cr_media_wall_d", aspect = 4.8 } },
        wall = "name",
        lights = "#9a3cff",
        wheel = { template = "royal_velvet", hub_text = "Belladonna" },
    },
    {
        id = "pricklypair", name = "The Prickly Pair Casino & Saloon", was = "The Prickly Pair", building = "gg_mlo_pricklypair",
        centre = { x = 909.261, y = 2666.103, z = 43.2, heading = 358.1 }, reach = 45,
        lights = "#ff8a2a",
        wheel = { template = "desert_bloom", daily = false, paid = true, price = 195, account = "cash" },
    },
    {
        id = "baylight", name = "The Baylight Casino", was = "Baylight", building = "gg_mlo_baylight",
        centre = { x = -76.65, y = 6512.171, z = 33.56, heading = 45.0 }, reach = 40,
        lights = "#2f9bff",
        wheel = { template = "golden_coast", hub_text = "Baylight" },
    },
    {
        id = "fourdragons", name = "4 Dragons Casino", was = "Four Dragons", building = "prompt_chinese_casino",
        centre = { x = 321.5, y = 262.0, z = 89.76, heading = 339.4 }, reach = 50,
        takeover = {
            interior = { x = 311.8349, y = 247.7634, z = 94.79919 },
            sets_off = { "slots", "tables", "roulette", "rcore_tables", "rcore_roulette" },
            hide = {
                { model = "prompt_china_casino_vw_prop_vw_luckywheel_01a", x = 300.3, y = 289.087, z = 89.75, r = 1.0 },
                { model = "vw_prop_vw_luckywheel_02a", x = 300.279, y = 289.115, z = 91.253, r = 1.0 },
                { model = "4dragons_rem_dragonjade_lucky_wheel", x = 300.218, y = 289.069, z = 91.785, r = 1.0 },
                { model = "prompt_china_casino_vw_prop_vw_luckywheel_01a", x = 295.222, y = 275.957, z = 89.75, r = 1.0 },
                { model = "vw_prop_vw_luckywheel_02a", x = 295.192, y = 275.938, z = 91.253, r = 1.0 },
                { model = "4dragons_rem_dragonjade_lucky_wheel", x = 295.178, y = 275.954, z = 91.785, r = 1.0 },
                { model = "i45pt_ch_casino_prop_tillpay_01", x = 302.789, y = 233.424, z = 93.495, r = 0.4 },
                { model = "i45pt_ch_casino_prop_tillpay_01", x = 320.224, y = 226.296, z = 93.395, r = 0.4 },
            },
            bags = { "chcasino_entitysets", "chcasino_rcore" },
        },
        lights = "#ff2a36",
        wheel = "fortune",
    },
    {
        id = "gabzdiamond", name = "The Diamond Casino & Resort", was = "The Diamond", building = "cfx-gabz-casino",
        centre = { x = 992.0, y = 40.5, z = 70.06, heading = 328.16 }, reach = 58,
        takeover = {
            interior = { x = 988.5, y = 41.0, z = 71.2 },
            hide = {
                { model = "vw_prop_casino_slot_01a" }, { model = "vw_prop_casino_slot_02a" },
                { model = "vw_prop_casino_slot_03a" }, { model = "vw_prop_casino_slot_04a" },
                { model = "vw_prop_casino_slot_05a" }, { model = "vw_prop_casino_slot_06a" },
                { model = "vw_prop_casino_slot_07a" }, { model = "vw_prop_casino_slot_08a" },
                { model = "vw_prop_casino_blckjack_01" }, { model = "vw_prop_casino_blckjack_01b" },
                { model = "vw_prop_casino_roulette_01b" },
                { model = "vw_prop_casino_blckjack_01b", x = 1023.018, y = 60.774, z = 68.86, r = 1.0 },
                { model = "vw_prop_casino_blckjack_01b", x = 1027.855, y = 40.087, z = 68.86, r = 1.0 },
                { model = "vw_prop_casino_blckjack_01b", x = 1033.817, y = 41.516, z = 68.86, r = 1.0 },
                { model = "vw_prop_casino_blckjack_01b", x = 1028.988, y = 62.172, z = 68.86, r = 1.0 },
                { model = "vw_prop_casino_blckjack_01", x = 1043.423, y = 56.801, z = 68.06, r = 1.0 },
                { model = "vw_prop_casino_blckjack_01", x = 1044.392, y = 52.668, z = 68.06, r = 1.0 },
                { model = "vw_prop_casino_blckjack_01", x = 1036.812, y = 50.909, z = 68.06, r = 1.0 },
                { model = "vw_prop_casino_blckjack_01", x = 1035.849, y = 55.028, z = 68.06, r = 1.0 },
                { model = "vw_prop_casino_roulette_01b", x = 1025.802, y = 47.744, z = 68.86, r = 1.0 },
                { model = "vw_prop_casino_roulette_01b", x = 1024.628, y = 52.760, z = 68.86, r = 1.0 },
                { model = "vw_prop_vw_luckywheel_01a" },
                { model = "vw_prop_vw_jackpot_on" }, { model = "vw_prop_vw_jackpot_off" },
                { model = "vw_prop_vw_luckylight_on" }, { model = "vw_prop_vw_luckylight_off" },
            },
        },
        lights = "#22e0a8",
        wheel = "jade_marble",
    },
    {
        id = "pearls", name = "Pearls Resort", was = "Pearls", building = "tstudio_pearls_resort",
        centre = { x = -1930.322, y = -1341.268, z = -3.659, heading = 320.0 }, reach = 25,
        takeover = {
            interior = { x = -1930.322, y = -1341.268, z = -2.159 },
            sets_off = { "casino_table_slots_wheel_yes", "casino_wheel_yes" },
        },
        lights = "#38d8ff",
        wheel = "pearl_lagoon",
    },
    {
        id = "molocasino", name = "Molo Casino", building = "molo_casino",
        centre = { x = 957.1, y = 33.1, z = 74.65, heading = 328.0 }, reach = 54,
        takeover = {
            interior = { x = 951.236, y = 37.233, z = 75.86 },
            hide = {
                { model = "vw_prop_casino_slot_01a" }, { model = "vw_prop_casino_slot_03a" },
                { model = "vw_prop_casino_slot_04a" }, { model = "vw_prop_casino_slot_05a" },
                { model = "vw_prop_casino_slot_06a" }, { model = "vw_prop_casino_slot_07a" },
                { model = "vw_prop_casino_slot_08a" }, { model = "ch_prop_casino_slot_02a" },
                { model = "ch_prop_casino_blackjack_01b" }, { model = "ch_prop_casino_poker_01a" },
                { model = "ch_prop_casino_poker_01b" }, { model = "ch_prop_casino_roulette_01a" },
                { model = "vw_prop_vw_luckywheel_01a" },
                { model = "vw_prop_vw_luckywheel_02a", x = 915.991, y = 20.297, z = 81.39, r = 1.0 },
            },
        },
        lights = "#1fae74",
        wheel = "panther_neon",
    },
    {
        id = "jurassicjackpot", name = "Jurassic Jackpot Casino", was = "Jurassic Jackpot", building = "tstudio_jurassic_jackpot",
        centre = { x = -255.012, y = -912.901, z = 31.314, heading = 250.0 }, reach = 30,
        takeover = {
            interior = { x = -255.012, y = -912.901, z = 32.314 },
            hide = {
                { model = "vw_prop_casino_slot_01a" }, { model = "vw_prop_casino_slot_02a" },
                { model = "vw_prop_casino_slot_03a" }, { model = "vw_prop_casino_slot_05a" },
                { model = "vw_prop_casino_slot_08a" },
                { model = "vw_prop_casino_roulette_01b" },
                { model = "johanni_jurassic_asset_lucky_wheel" },
                { model = "johanni_jurassic_asset_blckjack_01b", x = -237.657, y = -912.996, z = 31.314, r = 1.0 },
                { model = "johanni_jurassic_asset_blckjack_01b", x = -242.841, y = -909.234, z = 31.314, r = 1.0 },
                { model = "johanni_jurassic_asset_blckjack_01b", x = -261.538, y = -917.015, z = 31.314, r = 1.0 },
                { model = "johanni_jurassic_asset_blckjack_01b", x = -257.038, y = -905.639, z = 31.314, r = 1.0 },
                { model = "johanni_jurassic_asset_blckjack_01b", x = -241.898, y = -924.301, z = 31.314, r = 1.0 },
                { model = "johanni_jurassic_asset_blckjack_01b", x = -252.005, y = -905.900, z = 31.314, r = 1.0 },
                { model = "johanni_jurassic_asset_blckjack_01b", x = -258.069, y = -916.199, z = 31.314, r = 1.0 },
            },
        },
        lights = "#4bd12a",
        wheel = "jungle_amber",
    },
    {
        id = "patoche", name = "Patoche Casino", was = "Patoche", building = "patoche_casino",
        centre = { x = 1092.0, y = -2322.25, z = 23.454, heading = 266.0 }, reach = 25,
        takeover = {
            interior = { x = 1081.6, y = -2318.3, z = 24.5 },
            hide = {
                { model = "vw_prop_casino_slot_01a" }, { model = "vw_prop_casino_slot_02a" },
                { model = "vw_prop_casino_slot_03a" }, { model = "vw_prop_casino_slot_04a" },
                { model = "vw_prop_casino_slot_05a" }, { model = "vw_prop_casino_slot_06a" },
                { model = "vw_prop_casino_slot_07a" }, { model = "vw_prop_casino_slot_08a" },
                { model = "vw_prop_casino_blckjack_01" }, { model = "vw_prop_casino_blckjack_01b" },
                { model = "h4_prop_casino_3cardpoker_01a" }, { model = "h4_prop_casino_3cardpoker_01b" },
                { model = "vw_prop_vw_luckywheel_01a" },
                { model = "v_ilev_out_serv_sign" }, { model = "vw_prop_roulette_rake" },
                { model = "vw_prop_casino_cards_single" }, { model = "vw_prop_casino_chair_01a" },
                { model = "vw_prop_casino_roulette_01", x = 1095.457, y = -2315.659, z = 23.459, r = 0.5 },
                { model = "vw_prop_casino_roulette_01b", x = 1085.867, y = -2323.123, z = 23.445, r = 0.5 },
                { model = "vw_prop_casino_roulette_01b", x = 1106.301, y = -2319.073, z = 23.457, r = 0.5 },
                { model = "v_corp_bk_lamp2", x = 1090.607, y = -2314.577, z = 24.614, r = 0.3 },
                { model = "v_corp_bk_lamp2", x = 1100.094, y = -2319.168, z = 24.609, r = 0.3 },
                { model = "v_corp_bk_lamp2", x = 1095.174, y = -2315.979, z = 24.607, r = 0.3 },
                { model = "v_corp_bk_lamp2", x = 1103.297, y = -2316.762, z = 24.616, r = 0.3 },
                { model = "v_corp_bk_lamp2", x = 1106.586, y = -2318.780, z = 24.623, r = 0.3 },
                { model = "v_corp_bk_lamp2", x = 1086.167, y = -2323.401, z = 24.606, r = 0.3 },
                { model = "v_corp_bk_lamp2", x = 1090.208, y = -2325.038, z = 24.606, r = 0.3 },
                { model = "vw_prop_vw_casino_cards_01", x = 1090.580, y = -2315.508, z = 24.408, r = 0.3 },
                { model = "prop_ashtray_01", x = 1090.607, y = -2314.309, z = 24.420, r = 0.3 },
                { model = "prop_ashtray_01", x = 1084.732, y = -2316.376, z = 24.409, r = 0.3 },
                { model = "prop_drink_whisky", x = 1090.462, y = -2314.385, z = 24.420, r = 0.3 },
                { model = "prop_drink_whisky", x = 1105.752, y = -2319.846, z = 24.405, r = 0.3 },
                { model = "prop_drink_champ", x = 1105.855, y = -2318.861, z = 24.405, r = 0.3 },
                { model = "prop_drink_champ", x = 1106.383, y = -2320.105, z = 24.405, r = 0.3 },
                { model = "prop_daiquiri", x = 1102.185, y = -2316.138, z = 24.404, r = 0.3 },
                { model = "p_sunglass_m_s", x = 1103.375, y = -2316.553, z = 24.437, r = 0.3 },
                { model = "prop_ld_case_01", x = 1100.196, y = -2320.295, z = 23.804, r = 0.3 },
                { model = "ng_proc_cigpak01b", x = 1089.393, y = -2325.633, z = 24.417, r = 0.3 },
                { model = "p_w_grass_gls_s", x = 1089.318, y = -2325.677, z = 24.416, r = 0.3 },
                { model = "p_wine_glass_s", x = 1090.119, y = -2324.881, z = 24.416, r = 0.3 },
                { model = "prop_safety_glasses", x = 1090.045, y = -2326.408, z = 24.420, r = 0.3 },
                { model = "prop_pinacolada", x = 1084.224, y = -2310.176, z = 24.400, r = 0.3 },
            },
        },
        lights = "#dce6ff",
        wheel = "cognac_lounge",
    },
}

B.SHIPPED_BY_ID = {}

for index, row in ipairs(B.SHIPPED) do
    row.order = index
    B.SHIPPED_BY_ID[row.id] = row
end

function B.wheelOf(row)
    if type(row) ~= "table" then return nil end

    local wheel = row.wheel

    if wheel == false then return false end
    if type(wheel) == "string" and wheel ~= "" then return { template = wheel } end
    if type(wheel) == "table" and type(wheel.template) == "string" and wheel.template ~= "" then return wheel end

    return nil
end

function B.wheelFor(id, spot)
    local named = type(spot) == "table" and type(spot.template) == "string" and spot.template or nil
    local own = B.wheelOf(B.SHIPPED_BY_ID[tostring(id)])

    if own == false then return named or false, nil end
    if own and (named == nil or named == own.template) then return own.template, own end

    return named, nil
end

function B.shippedRows()
    local out = {}

    for _, s in ipairs(B.SHIPPED) do
        out[#out + 1] = {
            id = s.id, name = s.name, reach = s.reach, bucket = 0, enabled = true, lights = s.lights,
            present = "auto", building = "",
            centre = { x = s.centre.x, y = s.centre.y, z = s.centre.z, heading = s.centre.heading },
        }

        if s.takeover then out[#out].sets_off, out[#out].hide = B.takeoverLists(s) end

        if B.fillRow then B.fillRow(out[#out]) end
    end

    return out
end

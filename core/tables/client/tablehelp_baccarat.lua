casino = casino or {}

casino.tableHelp = casino.tableHelp or {}

local TH = casino.tableHelp

TH.GAMES = TH.GAMES or {}

local LEARNED_KVP = "gg_casino_learned_%s_%s"
local DONE_MS = 10000
local STEPS = 5

local function head(step, of, title, foot)
    return {
        kick = step and lang:get("coach_kick", step, of) or lang:get("coach_kick_first"),
        title = title, foot = foot,
    }
end

local function learned()
    local function mark(id) SetResourceKvp(LEARNED_KVP:format("baccarat", tostring(id or "all")), "1") end

    gg.rpc.callAsync("tables:who", mark)
end

local function pages(ctx)
    local r = ctx.rules or {}
    local player, banker = lang:get("felt_spot_player"), lang:get("felt_spot_banker")
    local commission = tonumber(r.banker_commission) or 0.05
    local percent = ("%s%%"):format(math.floor(commission * 100 + 0.5))
    local min, twice = ctx.min or "$100", ctx.twice or "$200"
    local out = {}

    out[#out + 1] = { title = lang:get("thelp_title_play"), blocks = {
        { text = lang:get("thelp_bac_goal"), tone = "win" },
        { lead = "1", text = lang:get("thelp_bac_step1") },
        { lead = "2", text = lang:get("thelp_bac_step2", lang:get("deck_bet_none")) },
        { lead = "3", text = lang:get("thelp_bac_step3") },
        { lead = "4", text = lang:get("thelp_bac_step4") },
    } }

    out[#out + 1] = { title = lang:get("thelp_title_count"), blocks = {
        { lead = "A", cards = { "A" }, text = lang:get("thelp_bac_count_ace") },
        { lead = "2 - 9", cards = { "2", "9" }, text = lang:get("thelp_bac_count_num") },
        { lead = "10 J Q K", cards = { "10", "J", "Q", "K" }, text = lang:get("thelp_bac_count_zero") },
        { text = lang:get("thelp_bac_count_digit") },
        { text = lang:get("thelp_bac_natural"), tone = "win" },
    } }

    out[#out + 1] = { title = lang:get("thelp_title_draw"), blocks = {
        { lead = player, text = lang:get("thelp_bac_draw_player") },
        { lead = banker, text = lang:get("thelp_bac_draw_banker_stood") },
        { lead = banker, text = lang:get("thelp_bac_draw_banker_drew") },
        { text = lang:get("thelp_bac_draw_note"), tone = "dim" },
    } }

    out[#out + 1] = { title = lang:get("thelp_title_banker"), blocks = {
        { text = lang:get("thelp_bac_banker_head"), tone = "dim" },
        { lead = "0 - 2", text = lang:get("thelp_bac_banker_02") },
        { lead = "3", text = lang:get("thelp_bac_banker_3") },
        { lead = "4", text = lang:get("thelp_bac_banker_4") },
        { lead = "5", text = lang:get("thelp_bac_banker_5") },
        { lead = "6", text = lang:get("thelp_bac_banker_6") },
        { lead = "7", text = lang:get("thelp_bac_banker_7") },
    } }

    out[#out + 1] = { title = lang:get("thelp_title_pays"), blocks = {
        { text = lang:get("thelp_bac_pay_player"), value = TH.ratio(1) },
        { text = lang:get("thelp_bac_pay_banker", percent), value = TH.ratio(1 - commission) },
        { text = lang:get("thelp_bac_pay_tie"), value = TH.ratio(tonumber(r.tie) or 8) },
        { text = lang:get("thelp_bac_pay_push"), value = lang:get("thelp_bj_back") },
        { text = lang:get("thelp_bac_pay_lose"), value = lang:get("thelp_bj_lost"), tone = "dim" },
        { text = lang:get("thelp_bac_ex_tip", percent), tone = "dim" },
    } }

    local on = false

    for _, spot in ipairs(ctx.spots or {}) do on = on or spot == "pairs" end

    if on then
        local bac = casino.cards and casino.cards.baccarat

        out[#out + 1] = { title = lang:get("thelp_title_sides"), blocks = {
            { lead = lang:get("felt_spot_pairs"), text = lang:get("thelp_bac_pairs"), value = TH.ratio(bac and bac.PAIRS or 11) },
            { cards = { "K", "K" }, text = lang:get("thelp_bac_pairs_yes"), tone = "win" },
            { cards = { "K", "Q" }, text = lang:get("thelp_bac_pairs_no"), tone = "dim" },
            { text = lang:get("thelp_bac_pairs_own"), tone = "dim" },
        } }
    end

    out[#out + 1] = { title = lang:get("thelp_title_example"), blocks = {
        { lead = "1", text = lang:get("thelp_bac_ex1", min) },
        { cards = { "K", "5" }, text = lang:get("thelp_bac_ex2") },
        { cards = { "4", "3" }, text = lang:get("thelp_bac_ex3") },
        { cards = { "4" }, text = lang:get("thelp_bac_ex4") },
        { text = lang:get("thelp_bac_ex5", twice, min), tone = "win" },
    } }

    return out
end

local function coach(pick, view, ctx)
    local cs = ctx.cs
    local now = GetGameTimer()
    local round = cs.round or true

    if pick.coachDone then
        if now < pick.coachDone then return head(STEPS, STEPS, lang:get("coach_bj_done"), lang:get("coach_bj_done_foot")) end

        pick.coachOn = false

        return nil
    end

    if cs.phase == "betting" then
        local down = 0

        for _, amount in pairs(casino.cardBets and casino.cardBets.mine(cs) or {}) do down = down + (tonumber(amount) or 0) end

        if down > 0 then
            pick.coachRound = round

            return head(3, STEPS, lang:get("coach_bj_deal"), lang:get("coach_bac_deal_foot"))
        end

        if view.mode ~= "bet" then return nil end

        local cash = view.step ~= nil

        if next(cs.staked or {}) then
            local line = cash and "coach_cash_bet" or "coach_bj_bet"

            return head(2, STEPS, lang:get(line, lang:get("deck_bet_none")), lang:get(line .. "_foot", lang:get("deck_clear")))
        end

        if cash then
            return head(1, STEPS, lang:get("coach_bac_pick"), lang:get("coach_bac_pick_foot_cash", lang:get("deck_bet_none")))
        end

        return head(1, STEPS, lang:get("coach_bac_pick"), lang:get("coach_bac_pick_foot"))
    end

    if pick.coachRound ~= round then return head(nil, nil, lang:get("coach_wait"), lang:get("coach_wait_foot")) end

    local board = cs.board or {}

    if board.paid or (board.settled and board.settled[ctx.seat]) then
        pick.coachDone = now + DONE_MS
        learned()

        return head(STEPS, STEPS, lang:get("coach_bj_done"), lang:get("coach_bj_done_foot"))
    end

    local squeeze = board.squeeze

    if squeeze then
        local Squeeze = casino.cardSqueeze

        if Squeeze and Squeeze.mine and Squeeze.mine(cs, ctx.seat) then
            return head(4, STEPS, lang:get("coach_bac_squeeze"), lang:get("coach_bac_squeeze_foot"))
        end

        return head(4, STEPS, lang:get("coach_bac_other", lang:get("felt_spot_" .. tostring(squeeze.side))), lang:get("coach_bac_other_foot"))
    end

    return head(4, STEPS, lang:get("coach_bac_watch"), lang:get("coach_bac_watch_foot"))
end

TH.GAMES.baccarat = { pages = pages, coach = coach }

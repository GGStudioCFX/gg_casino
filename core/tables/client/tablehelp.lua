casino = casino or {}

casino.tableHelp = casino.tableHelp or {}

local TH = casino.tableHelp

TH.GAMES = TH.GAMES or {}

local LEARNED_KVP = "gg_casino_learned_%s_%s"
local WHO_WAIT = 3000
local DONE_MS = 10000
local STALE_MS = 1500

local who = { id = nil }

local function ask(pick)
    if pick.thAskedAt then
        if not who.id and GetGameTimer() - pick.thAskedAt > WHO_WAIT then who.id = "all" end

        return
    end

    pick.thAskedAt = GetGameTimer()
    who.id = nil

    gg.rpc.callAsync("tables:who", function(id) who.id = tostring(id or "all") end)
end

local function kvp(game)
    return LEARNED_KVP:format(game, who.id or "all")
end

function TH.learned(game)
    return GetResourceKvpString(kvp(game)) == "1"
end

local function coaching(pick, game)
    ask(pick)

    if pick.coachOn == nil and who.id then pick.coachOn = not TH.learned(game) end

    return pick.coachOn == true
end

function TH.ratio(rate)
    rate = tonumber(rate) or 1.0

    for d = 1, 10 do
        local n = rate * d

        if math.abs(n - math.floor(n + 0.5)) < 1e-6 then return lang:get("thelp_to", math.floor(n + 0.5), d) end
    end

    return lang:get("thelp_to", rate, 1)
end

function TH.money(n)
    local K = casino.chipKinds

    return K and K.dollars and K.dollars(n) or lang.money(n)
end

local function head(step, of, title, foot)
    return {
        kick = step and lang:get("coach_kick", step, of) or lang:get("coach_kick_first"),
        title = title, foot = foot,
    }
end

local function waiting()
    return head(nil, nil, lang:get("coach_wait"), lang:get("coach_wait_foot"))
end

local function bjPages(ctx)
    local r = ctx.rules or {}
    local hit, stand = lang:get("table_choice_hit"), lang:get("table_choice_stand")
    local pages = {}

    pages[#pages + 1] = { title = lang:get("thelp_title_play"), blocks = {
        { text = lang:get("thelp_bj_goal"), tone = "win" },
        { lead = "1", text = lang:get("thelp_bj_step1", lang:get("deck_bet_none")) },
        { lead = "2", text = lang:get("thelp_bj_step2") },
        { lead = "3", text = lang:get("thelp_bj_step3", hit, stand) },
        { lead = "4", text = lang:get("thelp_bj_step4") },
    } }

    pages[#pages + 1] = { title = lang:get("thelp_title_cards"), blocks = {
        { lead = "2 - 10", cards = { "2", "10" }, text = lang:get("thelp_bj_count_num") },
        { lead = "J Q K", cards = { "J", "Q", "K" }, text = lang:get("thelp_bj_count_face") },
        { lead = "A", cards = { "A" }, text = lang:get("thelp_bj_count_ace") },
        { lead = lang:get("table_choice_double"), text = lang:get(r.double == "any" and "thelp_bj_double_any" or "thelp_bj_double_9") },
        { lead = lang:get("table_choice_split"), text = lang:get("thelp_bj_split") },
    } }

    local pays = {
        { text = lang:get("thelp_bj_pay_win"), value = TH.ratio(1) },
        { text = lang:get("thelp_bj_pay_natural"), value = TH.ratio(r.blackjack or 1.5) },
        { text = lang:get("thelp_bj_pay_push"), value = lang:get("thelp_bj_back") },
    }

    if r.insurance == true then pays[#pays + 1] = { text = lang:get("thelp_bj_pay_insure"), value = TH.ratio(2) } end

    pays[#pays + 1] = { text = lang:get("thelp_bj_pay_lose"), value = lang:get("thelp_bj_lost"), tone = "dim" }
    pages[#pages + 1] = { title = lang:get("thelp_title_pays"), blocks = pays }

    local sides = {}

    for _, spot in ipairs(ctx.spots or {}) do
        if spot ~= "main" then sides[#sides + 1] = { lead = lang:get("felt_spot_" .. spot), text = lang:get("deck_help_spot_" .. spot) } end
    end

    for i = 1, #sides, 2 do
        pages[#pages + 1] = { title = lang:get("thelp_title_sides"), blocks = { sides[i], sides[i + 1] } }
    end

    pages[#pages + 1] = { title = lang:get("thelp_title_example"), blocks = {
        { lead = "1", cards = { "K", "7" }, text = lang:get("thelp_bj_ex1", ctx.min or "$100") },
        { lead = "2", cards = { "6" }, text = lang:get("thelp_bj_ex2", stand) },
        { lead = "3", cards = { "6", "10", "9" }, text = lang:get("thelp_bj_ex3") },
        { text = lang:get("thelp_bj_ex4", ctx.twice or "$200", ctx.min or "$100"), tone = "win" },
        { text = lang:get("thelp_bj_ex_tip", lang:get("table_choice_double")), tone = "dim" },
    } }

    return pages
end

local BJ_STEPS = 5

local function bjCoach(pick, view, ctx)
    local cs, turn = ctx.cs, ctx.turn
    local now = GetGameTimer()
    local round = cs.round or true

    if pick.coachDone then
        if now < pick.coachDone then return head(BJ_STEPS, BJ_STEPS, lang:get("coach_bj_done"), lang:get("coach_bj_done_foot")) end

        pick.coachOn = false

        return nil
    end

    if cs.phase == "betting" then
        local down = 0

        for _, amount in pairs(casino.cardBets and casino.cardBets.mine(cs) or {}) do down = down + (tonumber(amount) or 0) end

        if down > 0 then
            pick.coachRound, pick.coachTurned = round, nil

            return head(3, BJ_STEPS, lang:get("coach_bj_deal"), lang:get("coach_bj_deal_foot"))
        end

        if view.mode ~= "bet" then return nil end

        if view.step then
            if next(cs.staked or {}) then
                return head(2, BJ_STEPS, lang:get("coach_cash_bet", lang:get("deck_bet_none")), lang:get("coach_cash_bet_foot", lang:get("deck_clear")))
            end

            return head(1, BJ_STEPS, lang:get("coach_cash_amount", lang:get("deck_bet_none")), lang:get("coach_cash_amount_foot", lang:get("deck_max")))
        end

        if next(cs.staked or {}) then
            return head(2, BJ_STEPS, lang:get("coach_bj_bet", lang:get("deck_bet_none")), lang:get("coach_bj_bet_foot", lang:get("deck_clear")))
        end

        return head(1, BJ_STEPS, lang:get("coach_bj_chip"), lang:get("coach_bj_chip_foot"))
    end

    if pick.coachRound ~= round then return waiting() end

    local board = cs.board or {}

    if board.paid or (board.settled and board.settled[ctx.seat]) then
        pick.coachDone = now + DONE_MS
        SetResourceKvp(kvp(cs.kind), "1")

        return head(BJ_STEPS, BJ_STEPS, lang:get("coach_bj_done"), lang:get("coach_bj_done_foot"))
    end

    if turn then
        pick.coachTurned = true

        if turn.insurance then
            return head(4, BJ_STEPS, lang:get("coach_bj_insure", lang:get("table_choice_no_insurance")), lang:get("coach_bj_insure_foot"))
        end

        local foot = view.you and lang:get("coach_bj_turn_foot", view.you) or lang:get("coach_bj_turn_foot_none")

        return head(4, BJ_STEPS, lang:get("coach_bj_turn", lang:get("table_choice_hit"), lang:get("table_choice_stand")), foot)
    end

    if pick.coachTurned then return head(BJ_STEPS, BJ_STEPS, lang:get("coach_bj_dealer"), lang:get("coach_bj_dealer_foot")) end

    return head(3, BJ_STEPS, lang:get("coach_bj_watch"), lang:get("coach_bj_deal_foot"))
end

TH.GAMES.blackjack = { pages = bjPages, coach = bjCoach }

local function pocket(n)
    local R = casino.roulette

    return { n = R and R.label(n) or tostring(n), c = R and R.colour(n) or "green" }
end

local function rouPages(ctx)
    local R = casino.roulette or {}
    local plain = ctx.plain == true
    local PAYS = setmetatable({ straight = plain and (R.PLAIN_STRAIGHT or 35) or nil }, { __index = R.PAYS or {} })
    local pages = {}
    local low, high = math.huge, 0

    for _, entry in ipairs(R.STRIKE_MULT or {}) do low, high = math.min(low, entry.m), math.max(high, entry.m) end

    if high == 0 then low, high = 50, 500 end

    local struck = lang:get("thelp_to", ("%d - %d"):format(low, high), 1)

    pages[#pages + 1] = { title = lang:get("thelp_title_play"), blocks = {
        { text = lang:get("thelp_rou_goal"), tone = "win" },
        { lead = "1", text = lang:get("thelp_rou_step1") },
        { lead = "2", text = lang:get("thelp_rou_step2") },
        { lead = "3", text = lang:get("thelp_rou_step3", lang:get("rack_again")) },
        { lead = "4", text = lang:get("thelp_rou_step4") },
    } }

    if not plain then
        pages[#pages + 1] = { title = lang:get("thelp_title_strike"), blocks = {
            { text = lang:get("thelp_rou_strike1"), tone = "win" },
            { pockets = { pocket(19) }, text = lang:get("thelp_rou_strike2"), value = struck },
            { pockets = { pocket(8) }, text = lang:get("thelp_rou_strike3"), value = TH.ratio(PAYS.straight or 29) },
            { text = lang:get("thelp_rou_strike4"), tone = "dim" },
        } }
    end

    local function bet(name, kind)
        return { text = lang:get("thelp_rou_" .. name), value = TH.ratio(PAYS[kind] or 1) }
    end

    pages[#pages + 1] = { title = lang:get("thelp_title_inside"), blocks = {
        bet("straight", "straight"), bet("split", "split"), bet("street", "street"),
        bet("corner", "corner"), bet("line", "line"),
    } }

    local outside = { bet("dozen", "dozen"), bet("column", "column"), bet("colour", "red"), bet("odd", "odd"), bet("half", "low") }

    if R.surrender and R.surrender() then
        outside[#outside + 1] = { text = lang:get("thelp_rou_zeros_dozens"), tone = "dim" }
        outside[#outside + 1] = { text = lang:get("thelp_rou_surrender"), tone = "win" }
    else
        outside[#outside + 1] = { text = lang:get("thelp_rou_zeros"), tone = "dim" }
    end

    pages[#pages + 1] = { title = lang:get("thelp_title_outside"), blocks = outside }

    if ctx.linked and not plain then
        pages[#pages + 1] = { title = lang:get("thelp_title_strike_spin"), blocks = {
            { text = lang:get("thelp_rou_spin1") },
            { pockets = { pocket(19) }, text = lang:get("thelp_rou_spin2") },
            { text = lang:get("thelp_rou_spin3"), tone = "dim" },
        } }
    end

    local least = math.max(1, math.floor(ctx.least or 1))

    local straight = PAYS.straight or 35
    local example = { { pockets = { pocket(19) }, text = lang:get("thelp_rou_ex1", TH.money(least), TH.money(least)) } }

    if not plain then example[#example + 1] = { lead = "x100", text = lang:get("thelp_rou_ex2") } end

    local hit = plain and straight or 100

    example[#example + 1] = { pockets = { pocket(19) }, text = lang:get("thelp_rou_ex3") }
    example[#example + 1] = { text = lang:get("thelp_rou_ex4", TH.money(least * hit), TH.money(least), TH.money(least * (hit + 3))), tone = "win" }
    example[#example + 1] = { text = lang:get("thelp_rou_ex_tip"), tone = "dim" }
    pages[#pages + 1] = { title = lang:get("thelp_title_example"), blocks = example }

    return pages
end

local ROU_STEPS = 4

local function rouCoach(pick, view, ctx)
    local rs = ctx.rs
    local now = GetGameTimer()

    if pick.coachDone then
        if now < pick.coachDone then return head(ROU_STEPS, ROU_STEPS, nil, lang:get(ctx.bar and "coach_rou_done_bar" or "coach_rou_done_foot")) end

        pick.coachOn = false

        return nil
    end

    if rs.phase == "betting" or rs.phase == "idle" then
        if (ctx.down or 0) > 0 then
            pick.coachRound = rs.round

            return head(2, ROU_STEPS, lang:get("coach_rou_more"), lang:get("coach_rou_more_foot"))
        end

        pick.coachRound = nil

        if (ctx.free or 0) <= 0 or not ctx.open then return nil end

        return head(1, ROU_STEPS, lang:get("coach_rou_chip"), lang:get("coach_rou_chip_foot"))
    end

    if pick.coachRound == nil or pick.coachRound ~= rs.round then return waiting() end

    if rs.outcome then
        pick.coachDone = now + DONE_MS
        SetResourceKvp(kvp("roulette"), "1")

        return head(ROU_STEPS, ROU_STEPS, nil, lang:get(ctx.bar and "coach_rou_done_bar" or "coach_rou_done_foot"))
    end

    return head(3, ROU_STEPS, lang:get("coach_rou_spin"), lang:get("coach_rou_spin_foot"))
end

TH.GAMES.roulette = { pages = rouPages, coach = rouCoach }

function TH.over(kind, pick, view, ctx)
    local game = TH.GAMES[kind]

    if not game or not view then return view end

    local open = pick.help
    local now = GetGameTimer()

    if open and (view.mode ~= open.mode or (open.seen and now - open.seen > STALE_MS)) then pick.help, open = nil, nil end

    if open then open.seen = now end

    if not open then
        pick.helpMode = view.mode
        view.helpBtn = { help = lang:get("thelp_help_open") }

        return view
    end

    local pages = game.pages(ctx)
    local at = math.max(1, math.min(open.page or 1, #pages))
    local page = pages[at]

    open.page = at

    return {
        mode = "help", wide = view.wide, clock = view.clock,
        help = {
            title = page.title, count = ("%d / %d"):format(at, #pages), blocks = page.blocks, first = at == 1, last = at == #pages,
            coach = lang:get("thelp_coach"), coachHelp = lang:get("thelp_help_coach"),
            backHelp = lang:get("thelp_back"), nextHelp = lang:get("thelp_next"), closeHelp = lang:get("thelp_close"),
        },
    }
end

function TH.coach(kind, pick, view, ctx)
    local game = TH.GAMES[kind]

    if not game or not game.coach or not view or not coaching(pick, kind) then return nil end

    return game.coach(pick, view, ctx)
end

function TH.press(kind, pick, what)
    if not TH.GAMES[kind] then return false end

    if what == "open" then
        pick.help = { page = 1, mode = pick.helpMode }
    elseif what == "close" then
        pick.help = nil
    elseif what == "back" and pick.help then
        pick.help.page = math.max(1, (pick.help.page or 1) - 1)
    elseif what == "next" and pick.help then
        pick.help.page = (pick.help.page or 1) + 1
    elseif what == "coach" then
        ask(pick)
        DeleteResourceKvp(kvp(kind))
        pick.help, pick.coachOn, pick.coachDone, pick.coachRound, pick.coachTurned = nil, true, nil, nil, nil
    else
        return false
    end

    return true
end

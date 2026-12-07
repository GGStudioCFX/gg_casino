casino = casino or {}

local BZ = casino.business
local O = casino.owners
local P = casino.places
local MS = casino.machines

local HOURS, DAYS = 24, 30
local HOUR = 3600
local SAVE_MS = 5000
local ROWS_MS = 10000
local POWER_MS = 3000
local MOVES_SHOWN = 20
local NEAR_REACH = 10.0
local UNJOB_MS = 15000
local UNEMPLOYED = "unemployed"
local UNJOB = "unjob"

local accounts = {}
local numbers = {}
local pending = {}
local shortOf = {}
local powerAt = {}
local listed = {}
local unjob = {}
local loaded = false

local memo = { at = -ROWS_MS, dirty = true, rows = {}, houses = {}, byId = {}, of = {}, houseOf = {} }

local function whole(value)
    value = tonumber(value)

    if not value or value ~= value or value == math.huge or value == -math.huge then return 0 end

    return math.max(0, math.floor(value))
end

local function chipValue()
    return casino.slips and casino.slips.chipValue and casino.slips.chipValue() or 1
end

local function free()
    return casino.chips and casino.chips.free and casino.chips.free() == true
end

local function ledger()
    return O.ledger
end

local function rows()
    local now = GetGameTimer()

    if memo.dirty or now - memo.at >= ROWS_MS then
        local B = casino.builder
        local list, byId = {}, {}

        if B and B.casinos then list, byId = B.casinos() end

        local work, houses = {}, {}

        for _, c in ipairs(list) do
            if c.work then work[#work + 1] = c else houses[#houses + 1] = c end
        end

        memo.rows, memo.houses, memo.byId, memo.at, memo.dirty = work, houses, byId, now, false
        memo.of, memo.houseOf = {}, {}
    end

    return memo.rows, memo.byId
end

function BZ.of(place)
    if type(place) ~= "table" then place = P.get(place) end
    if not place or O.houseOf(place) then return nil end

    local list, byId = rows()

    if #list == 0 then return nil end

    local hit = memo.of[place.id]

    if hit == nil then
        hit = false

        for _, c in ipairs(list) do
            if casino.builder.member(place, c, byId) then hit = c break end
        end

        memo.of[place.id] = hit
    end

    return hit or nil
end

function BZ.runs(place)
    return BZ.of(place) ~= nil
end

function BZ.houseRowOf(place)
    if type(place) ~= "table" then place = P.get(place) end
    if not place or O.houseOf(place) or BZ.of(place) then return nil end

    local _, byId = rows()
    local hit = memo.houseOf[place.id]

    if hit == nil then
        hit = false

        for _, c in ipairs(memo.houses) do
            if casino.builder.member(place, c, byId) then hit = c break end
        end

        memo.houseOf[place.id] = hit
    end

    return hit or nil
end

function BZ.rowOf(place)
    return BZ.of(place) or BZ.houseRowOf(place)
end

function BZ.rowAt(x, y, z, bucket)
    local list, byId = rows()
    local spot = { id = 0, x = x, y = y, z = z, bucket = bucket or 0, data = {} }

    for _, c in ipairs(list) do
        if casino.builder.member(spot, c, byId) then return c end
    end

    for _, c in ipairs(memo.houses) do
        if casino.builder.member(spot, c, byId) then return c end
    end

    return nil
end

function BZ.placesOf(c)
    local out = {}

    for _, place in pairs(P.all()) do
        local def = P.KINDS[place.kind]
        local mine = def and def.game and BZ.rowOf(place)

        if mine and mine.id == c.id then out[#out + 1] = place end
    end

    table.sort(out, function(a, b) return a.id < b.id end)
    return out
end

local function casinoOfAccount(number)
    local account = numbers[tonumber(number)]

    if not account then return nil end

    for _, c in ipairs((rows())) do
        if c.id == account.casino then return c, account end
    end

    return nil
end

function BZ.rowById(id)
    for _, c in ipairs((rows())) do
        if tostring(c.id) == tostring(id) then return c end
    end

    return nil
end

local function cashout()
    return O.cashout
end

local CREATE = {
    [[CREATE TABLE IF NOT EXISTS `gg_studio_casino_business` (
        `id` INT(11) NOT NULL AUTO_INCREMENT,
        `casino` VARCHAR(32) NOT NULL,
        `money` BIGINT NOT NULL DEFAULT 0,
        `taken` BIGINT NOT NULL DEFAULT 0,
        `paid` BIGINT NOT NULL DEFAULT 0,
        `fees` BIGINT NOT NULL DEFAULT 0,
        `created_at` INT NOT NULL DEFAULT 0,
        `updated_at` INT NOT NULL DEFAULT 0,
        PRIMARY KEY (`id`) USING BTREE,
        UNIQUE KEY `unique_casino` (`casino`)
    ) COLLATE='utf8mb4_general_ci' ENGINE=InnoDB]],
    [[CREATE TABLE IF NOT EXISTS `gg_studio_casino_business_moves` (
        `id` INT(11) NOT NULL AUTO_INCREMENT,
        `account` INT(11) NOT NULL,
        `identifier` VARCHAR(100) NULL DEFAULT NULL,
        `name` VARCHAR(64) NULL DEFAULT NULL,
        `kind` VARCHAR(16) NOT NULL,
        `amount` BIGINT NOT NULL DEFAULT 0,
        `detail` VARCHAR(64) NULL DEFAULT NULL,
        `at` INT NOT NULL DEFAULT 0,
        PRIMARY KEY (`id`) USING BTREE,
        KEY `idx_account_at` (`account`, `at`)
    ) COLLATE='utf8mb4_general_ci' ENGINE=InnoDB]],
    [[CREATE TABLE IF NOT EXISTS `gg_studio_casino_business_staff` (
        `account` INT(11) NOT NULL,
        `identifier` VARCHAR(100) NOT NULL,
        `name` VARCHAR(64) NULL DEFAULT NULL,
        `grade` INT(11) NOT NULL DEFAULT 0,
        `seen_at` INT NOT NULL DEFAULT 0,
        PRIMARY KEY (`account`, `identifier`) USING BTREE
    ) COLLATE='utf8mb4_general_ci' ENGINE=InnoDB]],
    [[CREATE TABLE IF NOT EXISTS `gg_studio_casino_business_roles` (
        `account` INT(11) NOT NULL,
        `identifier` VARCHAR(100) NOT NULL,
        `name` VARCHAR(64) NULL DEFAULT NULL,
        `role` VARCHAR(16) NOT NULL,
        `by_name` VARCHAR(64) NULL DEFAULT NULL,
        `at` INT NOT NULL DEFAULT 0,
        PRIMARY KEY (`account`, `identifier`) USING BTREE
    ) COLLATE='utf8mb4_general_ci' ENGINE=InnoDB]],
}

local function keep(row)
    local account = {
        id = tonumber(row.id), casino = tostring(row.casino), money = tonumber(row.money) or 0,
        taken = tonumber(row.taken) or 0, paid = tonumber(row.paid) or 0, fees = tonumber(row.fees) or 0,
    }

    accounts[account.casino], numbers[account.id] = account, account

    return account
end

function BZ.accountOf(c, make)
    if not c or not loaded then return nil end

    local account = accounts[c.id]

    if account or not make then return account end

    local now = os.time()
    local ok = pcall(MySQL.insert.await, "INSERT IGNORE INTO gg_studio_casino_business (casino, money, taken, paid, fees, created_at, updated_at) VALUES (?, 0, 0, 0, 0, ?, ?)", { c.id, now, now })
    local row = ok and MySQL.single.await("SELECT * FROM gg_studio_casino_business WHERE casino = ?", { c.id }) or nil

    if not row then return nil end

    return accounts[c.id] or keep(row)
end

local function save(number, now)
    local due = pending[number]

    if not due then return end

    pending[number] = nil

    local query = "UPDATE gg_studio_casino_business SET money = money + ?, taken = taken + ?, paid = paid + ?, fees = fees + ?, updated_at = ? WHERE id = ?"
    local args = { due.money, due.taken, due.paid, due.fees, os.time(), number }

    if now then return MySQL.update(query, args) end

    local ok, changed = pcall(MySQL.update.await, query, args)

    if not ok or changed == nil then
        local again = pending[number] or { money = 0, taken = 0, paid = 0, fees = 0 }

        again.money, again.taken, again.paid, again.fees = again.money + due.money, again.taken + due.taken, again.paid + due.paid, again.fees + due.fees
        pending[number] = again
    end
end

local checkSoon

local function move(account, money, taken, paid, fees)
    account.money = account.money + money
    account.taken = account.taken + taken
    account.paid = account.paid + paid
    account.fees = account.fees + fees

    local due = pending[account.id] or { money = 0, taken = 0, paid = 0, fees = 0 }

    due.money, due.taken, due.paid, due.fees = due.money + money, due.taken + taken, due.paid + paid, due.fees + fees
    pending[account.id] = due

    if GetResourceState(GetCurrentResourceName()) == "stopping" then save(account.id, true) end

    checkSoon(account)
end

functions.prunes = functions.prunes or {}
table.insert(functions.prunes, function(before)
    return functions.PruneTable and functions.PruneTable("gg_studio_casino_business_moves", before, "at") or 0
end)

local function log(account, source, kind, amount, detail)
    MySQL.insert(
        "INSERT INTO gg_studio_casino_business_moves (account, identifier, name, kind, amount, detail, at) VALUES (?, ?, ?, ?, ?, ?, ?)",
        { account.id, source and functions.Identifier(source) or nil, source and functions.PlayerName(source) or nil, kind, math.floor(amount or 0), detail, os.time() }
    )

    local sign = (kind == "deposit" or kind == "wash") and 1 or kind == "withdraw" and -1 or nil

    if sign and casino.log then
        local c = casinoOfAccount(account.id)
        local after = whole(account.money)

        casino.log.add("casino.owner", source, {
            kind = detail == "admin" and ("admin " .. kind) or kind, amount = whole(amount), casino = c and c.name or nil,
            float = casino.log.change(after - sign * whole(amount), after), account = detail ~= "admin" and detail or nil,
        })
    end
end

local function sourceOf(identifier)
    for _, id in ipairs(GetPlayers()) do
        local source = tonumber(id)

        if source and functions.Identifier(source) == identifier then return source end
    end

    return nil
end

local function bigWin(bet, pay)
    local L = ledger()
    local big = L and L.BIG

    return big ~= nil and pay > bet and (pay >= big.any or (bet > 0 and pay >= bet * big.times and pay >= big.least))
end

local GONE_KEEP = 600
local gone = {}

P.watch(function(place, what)
    if what ~= "removed" or type(place) ~= "table" or not place.id then return end

    local now = os.time()

    for id, kept in pairs(gone) do
        if now - kept.at > GONE_KEEP then gone[id] = nil end
    end

    gone[place.id] = { place = place, at = now }
end)

function BZ.placeOrGone(placeId)
    local place = P.get(placeId)

    if place then return place end

    local kept = gone[placeId]

    return kept and os.time() - kept.at <= GONE_KEEP and kept.place or nil
end

function BZ.settled(identifier, entry)
    if type(entry) ~= "table" then return end

    local placeId = tonumber(entry.place)

    if not placeId or placeId < 1 then return end

    local place = BZ.placeOrGone(placeId)

    if not place then return end

    local CO = cashout()

    if CO and CO.settled then
        local ok, err = pcall(CO.settled, identifier, place, entry.stake, entry.payout)

        if not ok then gg.print.error(("Casino cash-out room: %s"):format(tostring(err))) end
    end

    local house = O.houseOf(place)

    if house then
        if O.isTable(place.kind) and O.settleTable and not entry.banked then
            local value = chipValue()

            O.settleTable(house, place, sourceOf(identifier), whole(entry.stake) * value, whole(entry.payout) * value)
        end

        return
    end

    if not loaded or entry.banked then return end

    local c = BZ.rowOf(place)

    if not c then return end

    local account = BZ.accountOf(c, true)

    if not account then return end

    local value = chipValue()
    local stake, payout = whole(entry.stake) * value, whole(entry.payout) * value

    if stake == 0 and payout == 0 then return end

    if c.work then move(account, stake - payout, stake, payout, 0) end

    local L = ledger()

    if not L then return end

    L.note(placeId, -account.id, stake, payout)

    if payout > 0 and bigWin(stake, payout) then
        local source = sourceOf(identifier)

        if source then L.win(source, place, stake, payout, -account.id) end
    end
end

function BZ.rake(place, units)
    units = whole(units)

    if type(place) ~= "table" or units < 1 or free() then return end

    local dollars = units * chipValue()
    local house = O.houseOf(place)

    if house then
        if O.settleTable then O.settleTable(house, place, nil, dollars, 0) end

        return
    end

    if not loaded then return end

    local c = BZ.rowOf(place)
    local account = c and BZ.accountOf(c, true)

    if not account then return end

    if c.work then move(account, dollars, dollars, 0, 0) end

    local L = ledger()

    if L then L.note(place.id, -account.id, dollars, 0) end
end

function BZ.fee(place, fee)
    local c = BZ.of(place)
    local account = c and BZ.accountOf(c, true)

    fee = whole(fee)

    if not account or fee < 1 then return end

    move(account, fee, 0, 0, fee)
end

function BZ.takeIn(c, dollars)
    dollars = whole(dollars)

    if not (type(c) == "table" and c.work) or dollars < 1 or not loaded then return end

    local account = BZ.accountOf(c, true)

    if account then move(account, dollars, 0, 0, dollars) end
end

local function leastDollars(kind)
    local bets = MS.betsOf and MS.betsOf(kind, 1, nil, nil, true) or {}

    return (bets[1] and bets[1].bet or 1) * chipValue()
end

function BZ.reasonOf(place)
    local c = BZ.of(place)

    if not c then return BZ.houseRowOf(place) and O.closed(place) and "off" or nil end
    if O.closed(place) then return "off" end

    return nil
end

local function casinoClosed(place)
    local B = casino.builder

    return place ~= nil and B ~= nil and B.closedOf ~= nil and B.closedOf(place) ~= nil
end

function BZ.machineShort(placeId, _credits)
    local place = P.get(placeId)

    if casinoClosed(place) then return true end

    local c = place and BZ.of(place)

    if not c then return place ~= nil and O.closed(place) and BZ.houseRowOf(place) ~= nil end

    return O.closed(place)
end

function BZ.refuse(place, stake)
    if type(place) ~= "table" then place = P.get(place) end
    if not place then return nil end
    if casinoClosed(place) then return "casino_closed" end
    if O.houseOf(place) then return O.refuseTable and O.refuseTable(place, stake) or nil end

    local c = BZ.of(place)

    if not c then return BZ.houseRowOf(place) and O.closed(place) and "business_place_off" or nil end
    if O.closed(place) then return "business_place_off" end
    if free() then return nil end

    local money = O.moneyOf and O.moneyOf(place) or (accounts[c.id] and accounts[c.id].money) or 0

    if money < BZ.TABLE_COVER * math.max(1, whole(stake) * chipValue()) then return "business_short" end

    return nil
end

function BZ.coverOf(place)
    local R = casino.roulette
    local times = BZ.TABLE_COVER

    if type(place) == "table" and place.kind == "roulette" and R and R.plainAt and not R.plainAt(place) then
        for _, strike in ipairs(R.STRIKE_MULT or {}) do
            times = math.max(times, (tonumber(strike.m) or 0) + 1)
        end
    end

    return times
end

function BZ.check(c)
    for _, place in ipairs(BZ.placesOf(c)) do
        if MS.isMachine(place.kind) then
            local was = shortOf[place.id]

            O.short(place)

            local now = O.reasonOf(place)

            shortOf[place.id] = now

            if now ~= was then
                for seat = 1, (P.KINDS[place.kind].seats or 1) do MS.page(place.id, seat, O.oosPage(now ~= nil, place)) end
            end
        end
    end
end

local checking = {}

checkSoon = function(account)
    if checking[account.id] then return end

    checking[account.id] = true

    SetTimeout(500, function()
        checking[account.id] = nil

        local c = casinoOfAccount(account.id)

        if c then pcall(BZ.check, c) end
    end)
end

casino.seats.guards = casino.seats.guards or {}

table.insert(casino.seats.guards, function(_, place)
    if not BZ.rowOf(place) then return nil end
    if O.closed(place) then return "business_place_off" end
    if BZ.runs(place) and not MS.isMachine(place.kind) and BZ.reasonOf(place) == "short" then return "business_short" end

    return nil
end)

local function jobOf(source)
    local ok, info = pcall(gg.framework.GetPlayerJobInfo, source)

    if not ok or type(info) ~= "table" or type(info.name) ~= "string" then return nil end

    return info
end

local function started(name)
    return GetResourceState(name) == "started"
end

local function frameworkJob(source)
    if started("qbx_core") then
        local player = exports.qbx_core:GetPlayer(source)

        return player and player.PlayerData and player.PlayerData.job or nil
    end

    if started("qb-core") then
        local core = exports["qb-core"]:GetCoreObject()
        local player = core and core.Functions.GetPlayer(source)

        return player and player.PlayerData and player.PlayerData.job or nil
    end

    if started("es_extended") then
        local shared = exports.es_extended:getSharedObject()
        local player = shared and shared.GetPlayerFromId(source)

        return player and (player.getJob and player.getJob() or player.job) or nil
    end

    return nil
end

local function markedBoss(source, info)
    if info.isboss ~= nil then return info.isboss == true end

    local ok, job = pcall(frameworkJob, source)

    if not ok or type(job) ~= "table" then return nil end
    if job.isboss ~= nil then return job.isboss == true end
    if type(job.grade_name) == "string" then return job.grade_name == "boss" end

    return nil
end

local function gradesOf(job)
    if started("qbx_core") then
        local found = exports.qbx_core:GetJob(job)

        return found and found.grades or nil
    end

    if started("qb-core") then
        local core = exports["qb-core"]:GetCoreObject()
        local found = core and core.Shared and core.Shared.Jobs and core.Shared.Jobs[job]

        return found and found.grades or nil
    end

    if started("es_extended") then
        local shared = exports.es_extended:getSharedObject()
        local jobs = shared and shared.GetJobs and shared.GetJobs()
        local found = jobs and jobs[job]

        return found and found.grades or nil
    end

    return nil
end

function BZ.bossGradeOf(c)
    local ok, grades = pcall(gradesOf, c.job)
    local least = nil

    for key, grade in pairs(ok and type(grades) == "table" and grades or {}) do
        local level = tonumber(key) or (type(grade) == "table" and tonumber(grade.grade)) or nil
        local boss = type(grade) == "table" and (grade.isboss == true or grade.name == "boss")

        if level and boss and (not least or level < least) then least = math.floor(level) end
    end

    return least or c.boss
end

BZ.JOB_GRADES = { "Dealer", "Floor Staff", "Pit Boss", "Manager" }
BZ.JOB_PAY = { 60, 80, 100, 125 }
BZ.JOB_BOSS = { name = "Owner", payment = 150 }

local madeJob = {}

function BZ.ensureJob(c)
    if not c or not c.job then return false end
    if madeJob[c.job] ~= nil then return madeJob[c.job] end

    local ok, grades = pcall(gradesOf, c.job)

    if ok and type(grades) == "table" and next(grades) ~= nil then
        madeJob[c.job] = true

        return true
    end

    local create = gg.framework and gg.framework.CreateJob

    if type(create) ~= "function" then
        madeJob[c.job] = false
        gg.print.warn(("Casino %s runs on the job %s, which this server does not have, and gg_lib cannot make jobs: add it to the framework."):format(c.name, c.job))

        return false
    end

    local top = math.max(1, c.boss or BZ.BOSS_GRADE)
    local list = {}

    for grade = 0, top - 1 do
        local index = math.min(grade + 1, #BZ.JOB_GRADES)

        list[grade] = { name = BZ.JOB_GRADES[index], payment = BZ.JOB_PAY[index] or BZ.JOB_PAY[#BZ.JOB_PAY] }
    end

    list[top] = { name = BZ.JOB_BOSS.name, payment = BZ.JOB_BOSS.payment, isboss = true }

    local done, made, why = pcall(create, c.job, { label = c.name, type = "casino", defaultDuty = true, grades = list })

    madeJob[c.job] = done and made ~= false

    if madeJob[c.job] then
        gg.print.log(("Casino %s: made the job %s (grades 0-%d, %d the boss)."):format(c.name, c.job, top, top))
    else
        gg.print.warn(("Casino %s: could not make the job %s: %s"):format(c.name, c.job, tostring(done and why or made)))
    end

    return madeJob[c.job]
end

local RANK = { member = 1, owner = 2 }

BZ.LISTED = { owner = true, member = true }

local OLD_ROLES = { manager = "member", staff = "member" }

local function jobRole(source, c)
    if not c.job then return nil end

    local info = jobOf(source)

    if not info or info.name:lower() ~= c.job then return nil end

    local grade = BZ.gradeOf(info.grade)
    local boss = markedBoss(source, info)

    if boss == nil then boss = grade >= c.boss end

    return boss and "owner" or "member", grade
end

function BZ.roleIn(source, c)
    local identifier = functions.Identifier(source) or ""
    local account = accounts[c.id]
    local leaving = account and unjob[account.id] and unjob[account.id][identifier]

    if leaving then return nil, -1 end

    local role, grade = jobRole(source, c)

    return role, role and grade or -1
end

BZ.MONEY = { owner = true, admin = true }
BZ.DEPOSIT = { owner = true }
BZ.WITHDRAW = { owner = true }
BZ.STAFF = { owner = true, admin = true }
BZ.SWITCH = { owner = true, member = true, admin = true }
BZ.DOOR = { owner = true, member = true, admin = true }
BZ.CAP = { owner = true }
BZ.BAR = { owner = true }
BZ.CASHOUT = { owner = true }
BZ.WHEELS = { owner = true }

function BZ.housesOf(source)
    local out = {}

    if not loaded then return out end

    for _, c in ipairs((rows())) do
        local role = BZ.roleIn(source, c)
        local account = role and BZ.accountOf(c, true)

        if account then out[#out + 1] = { id = -account.id, name = c.name, role = role, work = true } end
    end

    return out
end

local function pick(source, wanted, admin)
    local list = BZ.housesOf(source)
    local chosen = nil

    for _, entry in ipairs(list) do
        if entry.id == tonumber(wanted) then chosen = entry break end
    end

    chosen = chosen or (wanted == nil and list[1]) or nil

    if not chosen then
        local number = admin and tonumber(wanted)

        if not number or number >= 0 then return nil end

        local c, account = casinoOfAccount(-number)

        if not c then return nil end

        list[#list + 1] = { id = number, name = c.name, role = "admin", work = true }

        return c, account, "admin", list
    end

    local c, account = casinoOfAccount(-chosen.id)

    return c, account, chosen.role, list
end

function BZ.pick(source, wanted, admin)
    local c, account, role = pick(source, wanted, admin)

    return c, account, role
end

local function seatedAt(place)
    local count = 0

    for _ in pairs(casino.seats.at(place.id)) do count = count + 1 end

    return count
end

local function nameOf(kind)
    local B = casino.builder

    if kind == "roulette" then return lang:get(O.gameKey(kind)) end

    return B and B.nameOf and B.nameOf(kind) or lang:get("game_" .. tostring(kind))
end

local function placeRow(place, money)
    local seated = seatedAt(place)
    local machine = MS.isMachine(place.kind)
    local off = O.closed(place) and place.data.off or nil
    local reason = BZ.reasonOf(place)
    local least = machine and leastDollars(place.kind) or nil
    local row = {
        id = place.id, game = place.kind, name = nameOf(place.kind), machine = machine,
        state = reason or (seated > 0 and "playing" or "open"),
        x = place.x, y = place.y, z = place.z, bucket = place.bucket or 0, seats = (P.KINDS[place.kind] or {}).seats or 1,
        seated = seated, least = least, needs = least and least * BZ.COVER or nil,
        off = off and { at = tonumber(off.at) or 0, name = type(off.name) == "string" and off.name or nil } or nil,
    }

    local limits = BZ.runs(place) and O.capSteps(place) or nil

    if limits then
        local cap = O.capOf(place)

        row.bet = { least = limits.least, most = limits.most, steps = limits.steps, cap = cap and cap < limits.most and math.max(cap, limits.least) or nil }

        local CO = cashout()

        if CO then row.bet.limit = CO.betInfo(place, limits.most) end
    end

    if money then
        local L = ledger()
        local hour = os.time() // HOUR
        local today = L.since(L.dayStart(), nil, place.id)

        row.life = L.life(place.id)
        row.today = { i = today.i, o = today.o, n = today.n }
        row.week = L.since(hour - 7 * 24 + 1, nil, place.id)
        row.month = L.since(hour - 30 * 24 + 1, nil, place.id)
    end

    return row
end

local function winsOf(house, placeId)
    local out = {}

    for index, win in ipairs(ledger().wins(house, placeId)) do
        out[index] = {
            place = win.place, game = win.game, title = nameOf(win.game), name = win.name, bet = win.bet, pay = win.pay, at = win.at,
            known = win.identifier ~= nil or nil,
        }
    end

    return out
end

local function movesOf(account)
    local ok, list = pcall(MySQL.query.await,
        "SELECT identifier, name, kind, amount, detail, at FROM gg_studio_casino_business_moves WHERE account = ? ORDER BY id DESC LIMIT ?",
        { account.id, MOVES_SHOWN }
    )
    local out = {}

    for _, row in ipairs(ok and list or {}) do
        out[#out + 1] = { name = row.name, kind = row.kind, amount = tonumber(row.amount) or 0, detail = row.detail, at = tonumber(row.at) or 0 }
    end

    return out
end

local function canOf(role, admin)
    return {
        power = BZ.SWITCH[role] == true, money = BZ.MONEY[role] == true, deposit = BZ.DEPOSIT[role] == true,
        door = BZ.DOOR[role] == true or admin == true,
        withdraw = BZ.WITHDRAW[role] == true, staff = BZ.STAFF[role] == true or admin == true, roster = BZ.MONEY[role] == true,
        cap = BZ.CAP[role] == true, bar = BZ.BAR[role] == true, cashout = BZ.CASHOUT[role] == true,
        wheels = BZ.WHEELS[role] == true,
    }
end

local function barOf(c)
    local BR = casino.bar

    return BR ~= nil and BR.hasBar ~= nil and BR.hasBar(c) == true
end

function BZ.view(source, wanted, houses, admin)
    if not loaded then return nil, "phone_err_refused" end

    local c, account, role, list = pick(source, wanted, admin)

    if not c then return nil, wanted ~= nil and "phone_owner_not_yours" or "phone_owner_none" end

    local money = BZ.MONEY[role] == true
    local can = canOf(role, admin)
    local places = {}

    for _, place in ipairs(BZ.placesOf(c)) do places[#places + 1] = placeRow(place, money) end

    local merged = {}

    for _, entry in ipairs(houses or {}) do merged[#merged + 1] = entry end
    for _, entry in ipairs(list) do merged[#merged + 1] = entry end

    local W = casino.phone and casino.phone.wallet
    local out = {
        ok = true, house = -account.id, name = c.name, role = role, work = true, job = c.job, houses = merged,
        machines = places, here = GetPlayerRoutingBucket(source) or 0, cover = BZ.COVER, now = os.time(), can = can,
        bank = W and W.moneyOf(source, "bank") or nil, cash = W and W.moneyOf(source, "cash") or nil,
        bar = can.bar and barOf(c) or nil,
        wheels = can.wheels and casino.wheelPanel and casino.wheelPanel.listOf(c) or nil,
    }

    if money then
        local L = ledger()
        local hour = os.time() // HOUR
        local today = L.since(L.dayStart(), -account.id)

        out.float = account.money
        out.life = { i = account.taken, o = account.paid, n = L.lifeOf(-account.id).n }
        out.fees = account.fees
        out.today = { i = today.i, o = today.o, n = today.n }
        out.week = L.since(hour - 7 * 24 + 1, -account.id)
        out.month = L.since(hour - 30 * 24 + 1, -account.id)
        out.hours = L.byHour(HOURS, -account.id)
        out.days = L.byDay(DAYS, -account.id)
        out.wins = winsOf(-account.id)
        out.moves = movesOf(account)
    end

    if can.deposit and casino.washing then out.wash = casino.washing.frontView(source, "w:" .. tostring(c.id)) end

    local CO = cashout()

    if money and CO then
        local key = "w:" .. tostring(c.id)
        local placesList = BZ.placesOf(c)
        local runs = {}

        for _, place in ipairs(placesList) do
            if BZ.runs(place) then runs[#runs + 1] = place end
        end

        out.cashout = CO.view(key, runs, BZ.CASHOUT[role] == true)
        out.cashout.left = can.withdraw and CO.withdrawLeft(source, key, false) or nil
    end

    return out
end

function BZ.place(source, place, role)
    local c = role and BZ.rowOf(place) or BZ.of(place)
    local account = c and BZ.accountOf(c, true)

    if not account then return nil, "phone_owner_gone" end

    role = role or BZ.roleIn(source, c)

    if not role then return nil, "phone_owner_not_yours" end

    local money = BZ.MONEY[role] == true
    local out = {
        ok = true, house = -account.id, role = role, work = c.work == true, machine = placeRow(place, money),
        here = GetPlayerRoutingBucket(source) or 0, can = canOf(role), now = os.time(),
    }

    if money then
        local L = ledger()

        out.float = c.work and account.money or nil
        out.hours = L.byHour(HOURS, nil, place.id)
        out.days = L.byDay(DAYS, nil, place.id)
        out.wins = winsOf(nil, place.id)
    end

    return out
end

local function write(place)
    local ok, changed = pcall(MySQL.update.await, "UPDATE gg_studio_casino_places SET data = ? WHERE id = ?", { json.encode(place.data), place.id })

    return ok and (tonumber(changed) or 0) > 0
end

function BZ.power(source, place, on, role)
    local c = role and BZ.rowOf(place) or BZ.of(place)

    if not c then return nil, "phone_owner_gone" end
    if not BZ.SWITCH[role or BZ.roleIn(source, c)] then return nil, "phone_owner_not_yours" end
    if O.closed(place) == (on == false) then return BZ.place(source, place, role) end

    local now = GetGameTimer()

    if powerAt[place.id] and now - powerAt[place.id] < POWER_MS then return nil, "phone_err_slow" end

    powerAt[place.id] = now

    if type(place.data) ~= "table" then place.data = {} end

    local was = place.data.off

    place.data.off = on == false and { by = functions.Identifier(source), name = functions.PlayerName(source), at = os.time() } or nil

    if not write(place) then
        place.data.off = was

        return nil, "phone_owner_failed"
    end

    BZ.check(c)

    return BZ.place(source, place, role)
end

function BZ.cap(source, place, cap, role)
    local c = BZ.of(place)

    if not c then return nil, "phone_owner_gone" end

    role = role or BZ.roleIn(source, c)

    if not BZ.CAP[role] then return nil, "phone_owner_not_yours" end

    local was = type(place.data) == "table" and place.data.cap or nil
    local ok, value = O.setCap(place, cap)

    if not ok then return nil, value end

    return BZ.place(source, place, role)
end

local function barOver(source, wanted)
    local c, account, role = pick(source, wanted)

    if not c or not BZ.BAR[role] then return nil, "phone_owner_not_yours" end
    if not barOf(c) then return nil, "business_bar_none" end

    return c, account
end

function BZ.bar(source, wanted)
    local c, account = barOver(source, wanted)

    if not c then return nil, account end

    local menu = casino.bar.casinoMenu(c)
    local items = {}

    for index, item in ipairs(menu.items or {}) do
        items[index] = {
            id = item.id, name = lang:get("bar_item_" .. tostring(item.id)), kind = item.kind,
            price = item.price, on = item.on, base = item.base, food = item.food, water = item.water,
        }
    end

    return { ok = true, house = -account.id, items = items, own = menu.own == true, most = casino.bar.MOST_PRICE }
end

function BZ.barSet(source, wanted, id, price, on)
    local c, account = barOver(source, wanted)

    if not c then return nil, account end

    local BR = casino.bar
    local menu = nil

    if id ~= nil then
        local found = false

        menu = {}

        for _, item in ipairs(BR.casinoMenu(c).items or {}) do
            local row = { id = item.id, price = item.price, on = item.on }

            if item.id == id then
                found = true

                if price ~= nil then row.price = price end
                if on ~= nil then row.on = on end
            end

            menu[#menu + 1] = row
        end

        if not found then return nil, "bar_menu_bad" end
    end

    local ok, why = BR.setCasinoMenu(c, menu, source)

    if not ok then return nil, why or "phone_owner_failed" end

    return BZ.bar(source, -account.id)
end

function BZ.office(source, c, role)
    if not loaded then return nil, "phone_err_refused" end

    local account = BZ.accountOf(c, true)

    if not account then return nil, "phone_err_refused" end

    local money = BZ.MONEY[role] == true
    local places = {}

    for _, place in ipairs(BZ.placesOf(c)) do places[#places + 1] = placeRow(place, money) end

    local out = {
        ok = true, house = -account.id, name = c.name, role = role, work = c.work == true, machines = places,
        cover = BZ.COVER, now = os.time(), can = canOf(role),
    }

    if money then
        local L = ledger()
        local key = -account.id
        local today = L.since(L.dayStart(), key)
        local life = L.lifeOf(key)

        out.today = { i = today.i, o = today.o, n = today.n }
        out.life = c.work and { i = account.taken, o = account.paid, n = life.n } or life
        out.hours = L.byHour(HOURS, key)
        out.days = L.byDay(DAYS, key)
        out.wins = winsOf(key)

        if c.work then
            out.float, out.fees, out.moves = account.money, account.fees, movesOf(account)
        end
    end

    return out
end

function BZ.money(source, wanted, kind, purseAccount, dollars, purse, houses)
    if not loaded then return nil, "phone_err_refused" end

    local c, account, role = pick(source, wanted)

    if not c then return nil, "phone_owner_not_yours" end
    if not BZ.MONEY[role] then return nil, "phone_owner_not_yours" end

    if kind == "wash" then
        if not BZ.DEPOSIT[role] or not casino.washing then return nil, "phone_owner_not_yours" end

        local gross, net = casino.washing.front(source, "w:" .. tostring(c.id), dollars, function(clean)
            move(account, clean, 0, 0, 0)

            return true
        end)

        if not gross then return nil, net end

        log(account, source, "wash", net, "dirty")

        local out, why = BZ.view(source, -account.id, houses)

        if out then out.washed = { took = gross, net = net } end

        return out, why
    end

    if kind == "deposit" then
        if not BZ.DEPOSIT[role] then return nil, "phone_owner_not_yours" end
        if purse.moneyOf(source, purseAccount) < dollars then return nil, purseAccount == "cash" and "phone_err_cash_funds" or "phone_err_bank_funds" end
        if not purse.fromAccount(source, purseAccount, dollars) then return nil, purseAccount == "cash" and "phone_err_cash" or "phone_err_bank" end

        move(account, dollars, 0, 0, 0)
    elseif kind == "withdraw" then
        if not BZ.WITHDRAW[role] then return nil, "business_owner_only" end
        local held = casino.tableCover and casino.tableCover.held and casino.tableCover.held("w" .. tostring(c.id)) or 0

        if account.money - held < dollars then return nil, "phone_owner_account_low" end

        local CO = cashout()
        local key = "w:" .. tostring(c.id)

        if CO then
            local why = CO.mayWithdraw(source, key, dollars, false)

            if why then return nil, why end
        end

        move(account, -dollars, 0, 0, 0)

        if not purse.toAccount(source, purseAccount, dollars) then
            move(account, dollars, 0, 0, 0)

            return nil, purseAccount == "cash" and "phone_err_cash" or "phone_err_bank"
        end

        if CO then CO.withdrew(source, key, dollars, purseAccount) end
    else
        return nil, "phone_err_choice"
    end

    log(account, source, kind, dollars, purseAccount)

    return BZ.view(source, -account.id, houses)
end

function BZ.cashout(source, wanted, dollars, houses)
    if not loaded then return nil, "phone_err_refused" end

    local c, account, role = pick(source, wanted)
    local CO = cashout()

    if not c or not CO then return nil, "phone_owner_not_yours" end
    if not BZ.CASHOUT[role] then return nil, "business_owner_only" end

    local ok, why = CO.set(source, "w:" .. tostring(c.id), dollars)

    if not ok then return nil, why end

    log(account, source, "limit", dollars, "cash-out")

    return BZ.view(source, -account.id, houses)
end

function BZ.adminList()
    local out = {}

    if not loaded then return out end

    for _, c in ipairs((rows())) do
        local account = BZ.accountOf(c, true)

        if account then out[#out + 1] = { id = account.id, name = c.name, money = account.money } end
    end

    return out
end

function BZ.adminMove(source, number, dollars)
    local account = numbers[tonumber(number) or 0]
    local _, byId = rows()
    local c = account and byId[account.casino]

    if not loaded or not c or not c.work then return nil, "admin_money_no_casino" end
    if dollars < 0 and account.money < -dollars then return nil, "admin_money_casino_low", account.money end

    local before = account.money

    move(account, dollars, 0, 0, 0)
    log(account, source, dollars > 0 and "deposit" or "withdraw", math.abs(dollars), "admin")

    return c.name, before, account.money
end

local function seen(account, source, grade)
    local identifier = functions.Identifier(source)

    if not identifier then return end

    MySQL.update(
        "INSERT INTO gg_studio_casino_business_staff (account, identifier, name, grade, seen_at) VALUES (?, ?, ?, ?, ?) ON DUPLICATE KEY UPDATE name = VALUES(name), grade = VALUES(grade), seen_at = VALUES(seen_at)",
        { account.id, identifier, functions.PlayerName(source), grade, os.time() }
    )
end

local function online(c)
    local out = {}

    if not c.job then return out end

    for _, id in ipairs(GetPlayers()) do
        local source = tonumber(id)
        local role, grade = nil, nil

        if source then role, grade = jobRole(source, c) end

        if role then
            local identifier = functions.Identifier(source)

            if identifier then out[identifier] = { source = source, name = functions.PlayerName(source), grade = grade, role = role } end
        end
    end

    return out
end

local function onNow()
    local out = {}

    for _, id in ipairs(GetPlayers()) do
        local source = tonumber(id)
        local identifier = source and functions.Identifier(source)

        if identifier then out[identifier] = source end
    end

    return out
end

local function people(c)
    local out = {}

    for identifier, who in pairs(online(c)) do out[identifier] = who.source end

    local account = accounts[c.id]
    local list = account and listed[account.id]

    if list and next(list) then
        for identifier, source in pairs(onNow()) do
            if list[identifier] then out[identifier] = source end
        end
    end

    return out
end

local FLOOR_MS = 1000
local floorDue = {}

P.watch(function(place)
    if not loaded or O.houseOf(place) then return end

    local c = BZ.of(place)
    local account = c and accounts[c.id]

    if not account or floorDue[c.id] then return end

    floorDue[c.id] = true

    SetTimeout(FLOOR_MS, function()
        floorDue[c.id] = nil

        local push = casino.phone and casino.phone.push

        if not push then return end

        for _, source in pairs(people(c)) do push(source, "owner_floor", { house = -account.id }) end
    end)
end)

local function listOf(account, here, mine)
    local out = {}
    local now = onNow()

    for identifier, entry in pairs(listed[account.id] or {}) do
        local source = now[identifier]

        out[#out + 1] = {
            id = identifier, name = entry.name, role = entry.role, on = source ~= nil, server = source, at = entry.at,
            by = entry.by, job = here[identifier] ~= nil, me = identifier == mine,
        }
    end

    table.sort(out, function(a, b)
        if a.on ~= b.on then return a.on end
        if a.role ~= b.role then return RANK[a.role] > RANK[b.role] end

        return tostring(a.name) < tostring(b.name)
    end)

    return out
end

local function hideIds(lists)
    local keys, n = {}, 0

    for _, rows in ipairs(lists) do
        for _, row in ipairs(rows) do
            if row.id ~= nil then
                local key = keys[row.id]

                if not key then
                    n = n + 1
                    key = ("p%d"):format(n)
                    keys[row.id] = key
                end

                row.id = key
            end
        end
    end
end

local function nearOf(source, account, self)
    local out = {}
    local list = listed[account.id] or {}
    local bucket = GetPlayerRoutingBucket(source) or 0
    local at = functions.PedCoords(source)

    local reach = O.invites and O.invites.REACH or NEAR_REACH

    for identifier, other in pairs(onNow()) do
        local near = other == source and self or other ~= source and (GetPlayerRoutingBucket(other) or 0) == bucket and functions.Near(other, at, reach)

        if near and not list[identifier] then
            out[#out + 1] = { server = other, name = functions.PlayerName(other), me = other == source or nil }
        end
    end

    table.sort(out, function(a, b) return a.server < b.server end)
    return out
end

local function staffRole(role, admin)
    if admin and not BZ.STAFF[role] then return "admin" end

    return role
end

function BZ.staff(source, wanted, admin)
    local c, account, role = pick(source, wanted, admin)

    if not c then return nil, "phone_owner_not_yours" end
    if not BZ.MONEY[role] then return nil, "phone_owner_not_yours" end

    role = staffRole(role, admin)

    local here = online(c)
    local mine = functions.Identifier(source)
    local out = {}

    for identifier, who in pairs(here) do
        seen(account, who.source, who.grade)

        out[#out + 1] = {
            id = identifier, name = who.name, grade = who.grade, role = who.role, on = true, me = identifier == mine, server = who.source,
        }
    end

    if c.job then
        local boss = BZ.bossGradeOf(c)
        local ok, kept = pcall(MySQL.query.await, "SELECT identifier, name, grade, seen_at FROM gg_studio_casino_business_staff WHERE account = ? ORDER BY grade DESC, seen_at DESC LIMIT 100", { account.id })

        for _, row in ipairs(ok and kept or {}) do
            if not here[row.identifier] then
                local grade = tonumber(row.grade) or 0

                out[#out + 1] = { id = row.identifier, name = row.name, grade = grade, role = grade >= boss and "owner" or "member", on = false, seen = tonumber(row.seen_at) or 0 }
            end
        end
    end

    table.sort(out, function(a, b)
        if a.on ~= b.on then return a.on end
        if a.grade ~= b.grade then return a.grade > b.grade end

        return tostring(a.name) < tostring(b.name)
    end)

    local can = canOf(role, admin)
    local rows = listOf(account, here, mine)

    if not can.staff then hideIds({ out, rows }) end

    return {
        ok = true, house = -account.id, name = c.name, job = c.job, role = role, can = can, staff = out,
        list = rows, hireJob = c.hireJob or nil,
        near = (BZ.STAFF[role] or admin) and nearOf(source, account, role == "admin") or {}, now = os.time(),
    }
end

local function setJob(target, job, grade)
    local ok = pcall(gg.framework.SetJob, target, job, grade)

    if not ok then return false end

    local info = jobOf(target)

    return info ~= nil and info.name:lower() == job and BZ.gradeOf(info.grade) == grade
end

local function listOver(source, wanted, admin)
    local c, account, role = pick(source, wanted, admin)

    if not c then return nil, "phone_owner_not_yours" end

    role = staffRole(role, admin)

    if not BZ.STAFF[role] then return nil, "business_owner_only" end

    return c, account, role
end

local function listWrite(account, identifier, entry)
    local ok

    if entry then
        ok = pcall(MySQL.update.await,
            "INSERT INTO gg_studio_casino_business_roles (account, identifier, name, role, by_name, at) VALUES (?, ?, ?, ?, ?, ?) ON DUPLICATE KEY UPDATE name = VALUES(name), role = VALUES(role), by_name = VALUES(by_name), at = VALUES(at)",
            { account.id, identifier, entry.name, entry.role, entry.by, entry.at }
        )
    else
        ok = pcall(MySQL.update.await, "DELETE FROM gg_studio_casino_business_roles WHERE account = ? AND identifier = ?", { account.id, identifier })
    end

    if not ok then return false end

    local pend = entry ~= nil and entry.role == UNJOB

    listed[account.id] = listed[account.id] or {}
    unjob[account.id] = unjob[account.id] or {}
    listed[account.id][identifier] = not pend and entry or nil
    unjob[account.id][identifier] = pend and entry or nil

    return true
end

local function listEntry(account, identifier)
    local list = type(identifier) == "string" and listed[account.id]

    return list and list[identifier] or nil
end

local function gradeFor(c, role)
    return role == "owner" and BZ.bossGradeOf(c) or 0
end

local function withJob(c, target, role, write)
    local before = jobOf(target)

    if not setJob(target, c.job, gradeFor(c, role)) then return false, "business_staff_failed" end
    if write() then return true end

    if before then pcall(gg.framework.SetJob, target, before.name, BZ.gradeOf(before.grade)) end

    return false, "business_list_failed"
end

local function freeForJob(c, target)
    local info = jobOf(target)
    local name = info and info.name:lower()

    return name == nil or name == UNEMPLOYED or name == c.job
end

local function takeJob(c, target)
    local info = jobOf(target)

    if not c.job or not info or info.name:lower() ~= c.job then return true end

    return setJob(target, UNEMPLOYED, 0)
end

local function unjobNow(account, identifier, target)
    local c = casinoOfAccount(account.id)
    local entry = unjob[account.id] and unjob[account.id][identifier]

    if not entry then return end
    if c and not takeJob(c, target) then return end
    if not listWrite(account, identifier, nil) then return end

    if c then functions.Notify(target, "business_unlisted", "error", c.name) end
end

function BZ.listAdd(source, wanted, target, role, admin, dry)
    local c, account, mine = listOver(source, wanted, admin)

    if not c then return nil, account end
    if not BZ.LISTED[role] then return nil, "phone_err_choice" end

    target = tonumber(target)

    if not target or not functions.Online(target) then return nil, "business_staff_offline" end

    local identifier = functions.Identifier(target)

    if not identifier then return nil, "business_staff_offline" end
    if identifier == functions.Identifier(source) and mine ~= "admin" then return nil, "business_staff_self" end
    if listEntry(account, identifier) then return nil, "business_list_already" end

    if target ~= source and ((GetPlayerRoutingBucket(target) or 0) ~= (GetPlayerRoutingBucket(source) or 0) or not functions.Near(target, functions.PedCoords(source), NEAR_REACH)) then
        return nil, "business_staff_far"
    end

    if c.hireJob and not freeForJob(c, target) then return nil, "business_staff_has_job" end
    if dry then return { place = c.name } end

    local name = tostring(functions.PlayerName(target) or "?"):sub(1, 64)
    local by = tostring(functions.PlayerName(source) or "?"):sub(1, 64)
    local function write() return listWrite(account, identifier, { name = name, role = role, by = by, at = os.time() }) end

    if c.hireJob then
        local done, why = withJob(c, target, role, write)

        if not done then return nil, why end
    elseif not write() then
        return nil, "business_list_failed"
    end

    log(account, source, "list_" .. role, 0, name)
    functions.Notify(target, "business_listed", "success", c.name)

    return BZ.staff(source, -account.id, admin)
end

local function overOwner(account, source, entry, admin)
    if not entry or entry.role ~= "owner" or admin then return true end

    local mine = listEntry(account, functions.Identifier(source))

    if not mine then return true end

    return mine.role == "owner" and (tonumber(mine.at) or 0) < (tonumber(entry.at) or 0)
end

function BZ.listRole(source, wanted, identifier, role, admin)
    local c, account = listOver(source, wanted, admin)

    if not c then return nil, account end
    if not BZ.LISTED[role] then return nil, "phone_err_choice" end

    local entry = listEntry(account, identifier)

    if not entry then return nil, "business_list_gone" end
    if identifier == functions.Identifier(source) then return nil, "business_staff_self" end
    if entry.role == role then return BZ.staff(source, -account.id, admin) end
    if not overOwner(account, source, entry, admin) then return nil, "owners_people_rank" end

    local by = tostring(functions.PlayerName(source) or "?"):sub(1, 64)
    local function write() return listWrite(account, identifier, { name = entry.name, role = role, by = by, at = os.time() }) end
    local target = sourceOf(identifier)

    if c.hireJob then
        if not target then return nil, "business_staff_offline" end

        if not freeForJob(c, target) then return nil, "business_staff_has_job" end

        local done, why = withJob(c, target, role, write)

        if not done then return nil, why end
    elseif not write() then
        return nil, "business_list_failed"
    end

    log(account, source, "list_" .. role, 0, entry.name)

    if target then functions.Notify(target, "business_list_changed", "info", c.name) end

    return BZ.staff(source, -account.id, admin)
end

function BZ.listRemove(source, wanted, identifier, admin)
    local c, account = listOver(source, wanted, admin)

    if not c then return nil, account end

    local entry = listEntry(account, identifier)

    if not entry then return nil, "business_list_gone" end
    if identifier == functions.Identifier(source) then return nil, "business_staff_self" end
    if not overOwner(account, source, entry, admin) then return nil, "owners_people_rank" end

    local by = tostring(functions.PlayerName(source) or "?"):sub(1, 64)
    local pend = c.hireJob and c.job and { name = entry.name, role = UNJOB, by = by, at = os.time() } or nil

    if not listWrite(account, identifier, pend) then return nil, "business_list_failed" end

    log(account, source, "list_remove", 0, entry.name)

    local target = sourceOf(identifier)

    if target and pend then
        unjobNow(account, identifier, target)
    elseif target then
        functions.Notify(target, "business_unlisted", "error", c.name)
    end

    return BZ.staff(source, -account.id, admin)
end

CreateThread(function()
    while true do
        Wait(UNJOB_MS)

        if loaded then
            local now = nil

            for number, list in pairs(unjob) do
                local account = numbers[number]

                if account and next(list) then
                    now = now or onNow()

                    for identifier in pairs(list) do
                        if now[identifier] then pcall(unjobNow, account, identifier, now[identifier]) end
                    end
                end
            end
        end
    end
end)

local function openAll()
    for _, c in ipairs((rows())) do
        if not accounts[c.id] then BZ.accountOf(c, true) end

        pcall(BZ.ensureJob, c)
    end

    for _, c in ipairs(memo.houses) do
        if not accounts[c.id] then BZ.accountOf(c, true) end
    end

    for _, c in ipairs((rows())) do pcall(BZ.check, c) end
end

settings.onChange(function(changed)
    for _, path in ipairs(type(changed) == "table" and changed or {}) do
        if path == "settings.casinos.list" then
            memo.dirty = true

            if loaded then CreateThread(openAll) end

            return
        end
    end
end)

CreateThread(function()
    functions.WaitForSchema(30000)

    for _, query in ipairs(CREATE) do
        local ok, err = pcall(MySQL.query.await, query)

        if not ok then
            gg.print.error(("Casino accounts table: %s"):format(tostring(err)))

            return
        end
    end

    for _, row in ipairs(MySQL.query.await("SELECT * FROM gg_studio_casino_business") or {}) do keep(row) end

    for _, row in ipairs(MySQL.query.await("SELECT account, identifier, name, role, by_name, at FROM gg_studio_casino_business_roles") or {}) do
        local number = tonumber(row.account)
        local role = OLD_ROLES[row.role] or row.role
        local entry = { name = row.name, role = role, by = row.by_name, at = tonumber(row.at) or 0 }

        if number and type(row.identifier) == "string" then
            if BZ.LISTED[role] then
                listed[number] = listed[number] or {}
                listed[number][row.identifier] = entry
            elseif role == UNJOB then
                unjob[number] = unjob[number] or {}
                unjob[number][row.identifier] = entry
            end
        end
    end

    loaded = true

    Wait(5000)

    memo.dirty = true

    openAll()

    while true do
        Wait(SAVE_MS)

        for number in pairs(pending) do save(number, false) end
    end
end)

AddEventHandler("onResourceStop", function(resource)
    if resource ~= GetCurrentResourceName() then return end

    for number in pairs(pending) do save(number, true) end
end)

function BZ.ready()
    return loaded
end

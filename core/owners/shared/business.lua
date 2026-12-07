casino = casino or {}

casino.business = casino.business or {}

local BZ = casino.business
local P = casino.places

BZ.COVER = 1000

BZ.TABLE_COVER = 100

BZ.DESK = "casino_office"

P.KINDS[BZ.DESK] = {
    model  = "prop_office_desk_01",
    models = { "prop_office_desk_01" },
    front  = 1.6,
}

BZ.LAYOUT = {
    lift    = 0.359,
    top     = 0.718,
    monitor = { x = 0.0, y = 0.12, z = 0.787, turn = 0.0 },
    chair   = { x = 0.0, y = -0.85, turn = 180.0, model = "vw_prop_vw_offchair_02", seat = 0.475 },
    reach   = 2.5,
}

BZ.OWN = { top = 0.718, chair = 0.85, screen = 0.12, near = 0.9 }

BZ.AUTO = { back = 0.9, reach = 1.2, drop = 0.718, turn = 50.0 }
BZ.CHAIRS = {
    "ex_prop_offchair_exec_03", "ex_prop_offchair_exec_01", "ex_prop_offchair_exec_02", "ex_prop_offchair_exec_04",
    "vw_prop_vw_offchair_02", "vw_prop_vw_offchair_01", "prop_off_chair_01", "prop_off_chair_03", "prop_off_chair_04",
    "prop_off_chair_05", "v_corp_offchair", "bkr_prop_clubhouse_offchair_01", "imp_prop_impexp_offchair_01a",
    "ba_prop_battle_club_chair_01", "ba_prop_battle_club_chair_02", "ba_prop_battle_club_chair_03",
}

BZ.BOSS_GRADE = 4
BZ.MANAGER_GRADE = 3

function BZ.gradeOf(grade)
    if type(grade) == "table" then return math.floor(tonumber(grade.level or grade.grade) or 0) end

    return math.floor(tonumber(grade) or 0)
end

function BZ.cleanJob(job)
    if type(job) ~= "string" then return nil end

    job = job:match("^%s*(.-)%s*$"):lower():sub(1, 32)

    return job ~= "" and job or nil
end

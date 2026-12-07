casino = casino or {}

casino.suites = casino.suites or {}

local SU = casino.suites

SU.BUILDING = "gg_mlo_belladonna"
SU.FILE = "shared/suites_data.lua"

SU.NUMBER = { suite_east = 1, suite_west = 2 }

SU.GUARD = { side = -0.35, out = 1.35, h = 0.0 }

SU.LEVEL = { u0 = 5.0, u1 = 24.5, v0 = 9.0, v1 = 34.0, z0 = 1.0, z1 = 11.0 }

SU.SPAWN = 45.0
SU.WATCH = 6.0
SU.BAND = 0.35
SU.DEPTH = 1.5
SU.GRACE = 30000
SU.AWAY = 70.0
SU.AWAY_MS = 15 * 60 * 1000
SU.LATE = 5000
SU.LET_IN = 4.5

SU.TURN = "throw"
SU.SHOVED = { dict = "reaction@shove", clip = "shoved_front" }
SU.OUT = 1.8
SU.MAX_MS = 5000
SU.AGAIN_MS = 3000

local data = nil

local function number(value) return type(value) == "number" and value == value end

local function valid(s)
    if type(s) ~= "table" or not (number(s.x) and number(s.y) and number(s.z) and number(s.angle)) then return false end
    if type(s.suites) ~= "table" or #s.suites == 0 then return false end

    for _, suite in ipairs(s.suites) do
        local d = type(suite) == "table" and suite.door

        if type(suite.key) ~= "string" or type(d) ~= "table" then return false end
        if not (number(d.u0) and number(d.u1) and number(d.v) and number(d.z0) and number(d.z1)) then return false end
    end

    return true
end

function SU.world(s, u, v, z)
    return vector3(s.x + u * s.cos - v * s.sin, s.y + u * s.sin + v * s.cos, s.z + (z or 0.0))
end

function SU.plan(s, p)
    local dx, dy = p.x - s.x, p.y - s.y

    return dx * s.cos + dy * s.sin, -dx * s.sin + dy * s.cos, p.z - s.z
end

function SU.heading(s, h)
    return (h + s.angle) % 360.0
end

function SU.onLevel(s, p)
    local u, v, z = SU.plan(s, p)
    local L = SU.LEVEL

    return u >= L.u0 and u <= L.u1 and v >= L.v0 and v <= L.v1 and z >= L.z0 and z <= L.z1
end

SU.REACH = 3.6

SU.ROOMS = {
    suite_west = { v0 = 9.5, z0 = 1.4, z1 = 10.5, lo = 6.2, split = 21.7, near = 11.3, far = 15.4 },
    suite_east = { v0 = 9.5, z0 = 1.4, z1 = 10.5, hi = 23.1, split = 21.7, near = 11.3, far = 15.4 },
}

function SU.within(s, suite, p)
    local room = type(suite) == "table" and SU.ROOMS[suite.key]

    if not s or not room or not p then return false end

    local u, v, z = SU.plan(s, p)

    if v >= suite.door.v or v < room.v0 or z < room.z0 or z > room.z1 then return false end

    local edge = v > room.split and room.near or room.far

    if room.lo then return u > room.lo and u < edge end

    return u > edge and u < room.hi
end

function SU.atDoor(suite, p)
    return type(suite) == "table" and p ~= nil and #(p - suite.centre) <= SU.REACH
end

SU.FALLBACK = {
    x = -1318.332, y = 335.342, z = 64.51, angle = 286.75,
    suites = {
        {
            key = "suite_west",
            rooms = { "gg_cr_suite_west", "gg_cr_suite_w_stair", "gg_cr_suite_w_bed", "gg_cr_suite_w_bath", "gg_cr_suite_w_robe" },
            door = { u0 = 8.945, u1 = 10.96, v = 25.3, z0 = 6.0, z1 = 8.35 },
        },
        {
            key = "suite_east",
            rooms = { "gg_cr_suite_east", "gg_cr_suite_e_stair", "gg_cr_suite_e_bed", "gg_cr_suite_e_bath", "gg_cr_suite_e_robe" },
            door = { u0 = 11.64, u1 = 13.655, v = 25.3, z0 = 6.0, z1 = 8.35 },
        },
    },
    reception = { u = 7.05, v = 28.85, z = 6.0, h = 290.0 },
    lobby = { u = 19.23, v = 34.94, z = 0.0, h = 313.41 },
}

SU.LOBBY_FRONT = { w = 1.6, y0 = 0.3, y1 = 1.6, z0 = 0.7, z1 = 2.4 }

local function sameFrame(s)
    local f = SU.FALLBACK

    return math.abs((tonumber(s.x) or 0) - f.x) < 0.01 and math.abs((tonumber(s.y) or 0) - f.y) < 0.01
        and math.abs((tonumber(s.angle) or 0) - f.angle) < 0.01
end

local function copy(value)
    if type(value) ~= "table" then return value end

    local out = {}

    for k, v in pairs(value) do out[k] = copy(v) end

    return out
end

local function readFile()
    local text = LoadResourceFile(SU.BUILDING, SU.FILE)

    if type(text) ~= "string" or text == "" then return nil, "not in the build" end

    local env = {}
    local chunk = load(text, ("@%s/%s"):format(SU.BUILDING, SU.FILE), "t", env)

    if not chunk then return nil, "not readable (escrowed?)" end
    if not pcall(chunk) or not valid(env.Suites) then return nil, "not understood" end

    return env.Suites
end

local function prepare(s)
    local r = math.rad(s.angle)

    s.cos, s.sin, s.byKey = math.cos(r), math.sin(r), {}

    local mx, my, mz, n = 0.0, 0.0, 0.0, 0

    for index, suite in ipairs(s.suites) do
        local d = suite.door

        suite.number = SU.NUMBER[suite.key] or index
        suite.rooms = type(suite.rooms) == "table" and suite.rooms or {}
        suite.centre = SU.world(s, (d.u0 + d.u1) * 0.5, d.v, d.z0 + 1.0)
        suite.guard = {
            at = SU.world(s, d.u0 + SU.GUARD.side, d.v + SU.GUARD.out, d.z0),
            heading = SU.heading(s, SU.GUARD.h),
        }

        s.byKey[suite.key] = suite
        mx, my, mz, n = mx + suite.centre.x, my + suite.centre.y, mz + suite.centre.z, n + 1
    end

    s.middle = vector3(mx / n, my / n, mz / n)

    return s
end

function SU.data()
    if data then return data end
    if GetResourceState(SU.BUILDING) ~= "started" then return nil end

    local s = readFile()

    if not s then
        s = copy(SU.FALLBACK)
    elseif s.lobby == nil and sameFrame(s) then
        s.lobby = copy(SU.FALLBACK.lobby)
    end

    data = prepare(s)

    return data
end

AddEventHandler("onResourceStart", function(resource)
    if resource == SU.BUILDING then data = nil end
end)

AddEventHandler("onResourceStop", function(resource)
    if resource == SU.BUILDING then data = nil end
end)

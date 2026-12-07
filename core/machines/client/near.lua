casino = casino or {}

local P = casino.places
local H = casino.hands
local MS = casino.machines

local Near = {}

casino.machineNear = Near

local SCAN_MS = 200
local ASK_MS = 5000
local SIT = 38

local current = nil
local held = nil
local wallets = {}
local askedAt = 0

function Near.current()
    return current and { id = current.id, seat = current.seat } or nil
end

function Near.slotFor()
    if current then return { id = current.id, seat = current.seat } end
    if held and GetGameTimer() < held.till then return { id = held.id, seat = held.seat } end

    return nil
end

function Near.wallet(placeId)
    return wallets[tonumber(placeId)] or {}
end

function Near.pressE()
    local s = cfg and cfg.settings and cfg.settings.casino

    return s ~= nil and s.press_e == true
end

Near.pressedAt = nil

local function blocked()
    return casino.engaged()
end

local function apart(ax, ay, bx, by)
    local la, lb = math.sqrt(ax * ax + ay * ay), math.sqrt(bx * bx + by * by)

    if la < 1e-4 or lb < 1e-4 then return 0.0 end

    return math.deg(math.acos(math.max(-1.0, math.min(1.0, (ax * bx + ay * by) / (la * lb)))))
end

local REACH = MS.NEAR.leave + 3.0
local REACH2 = REACH * REACH

-- Away from every machine the scan waits until the player could have run (RUN_SPEED) to the nearest one, up to
-- FAR_SCAN_MS; seated somewhere else it looks every BUSY_SCAN_MS.
local RUN_SPEED = 7.0
local FAR_SCAN_MS = 1000
local BUSY_SCAN_MS = 500
local nearest2 = 0.0
local EMPTY = {}

local function candidates()
    local me = GetEntityCoords(PlayerPedId())
    local out, closest, camX, camY = nil, math.huge, nil, nil

    for id, s in pairs(casino.machineCabinet.all()) do
        local dx, dy = me.x - s.place.x, me.y - s.place.y
        local d2 = dx * dx + dy * dy

        if not s.gone and d2 < closest and math.abs(me.z - s.place.z) < 2.0 then closest = d2 end

        if not s.gone and math.abs(me.z - s.place.z) < 2.0 and d2 <= REACH2 and (not s.body or H.seesEntity(s.body, "near:" .. id)) then
            local who = casino.seats.who(id)
            local _, forward = P.frame(s.place)

            for seat = 1, #s.seats do
                if not who[seat] then
                    local stool = casino.machineCabinet.seatPoint(s, seat, MS.STOOL_AT.x, MS.STOOL_AT.y, MS.STOOL_AT.z)
                    local d = #(vector2(me.x, me.y) - vector2(stool.x, stool.y))

                    if d <= MS.NEAR.leave then
                        out = out or {}

                        local origin = casino.machineCabinet.seatOrigin(s, seat)
                        local toMe = me - origin
                        local toIt = origin - me

                        if not camX then
                            local camH = math.rad(GetGameplayCamRot(2).z)

                            camX, camY = -math.sin(camH), math.cos(camH)
                        end

                        out[#out + 1] = {
                            key = id .. ":" .. seat, id = id, seat = seat, s = s, d = d,
                            front = apart(-forward.x, -forward.y, toMe.x, toMe.y),
                            look = apart(camX, camY, toIt.x, toIt.y),
                        }
                    end
                end
            end
        end
    end

    nearest2 = closest

    return out or EMPTY
end

local function toldOf(s, seat)
    local view = s.seats and s.seats[seat]

    return tostring(view and view.slot) .. (Near.pressE() and ":e" or "")
end

local function card(s, seat, on)
    local wallet = Near.wallet(s.place.id)

    if on and current and current.s == s and current.seat == seat then current.told = toldOf(s, seat) end

    casino.machineCabinet.page(s, seat, { t = "near", on = on, key = Near.pressE(), cash = wallet.cash or 0, slips = wallet.slips or 0, bank = wallet.bank == true })
end

local function ask(id)
    askedAt = GetGameTimer()
    TriggerServerEvent("gg_casino:machines:near", id)
end

local function leave()
    if not current then return end

    local was = current

    current = nil
    held = { id = was.id, seat = was.seat, till = GetGameTimer() + MS.NEAR.free }

    if not was.s.gone then card(was.s, was.seat, false) end
end

local function enter(pick)
    leave()

    current = { key = pick.key, id = pick.id, seat = pick.seat, s = pick.s }
    held = nil

    card(pick.s, pick.seat, true)
    ask(pick.id)

    casino.machineCabinet.wake()
end

local function scan()
    if blocked() then
        nearest2 = math.huge

        return leave()
    end

    local list = candidates()
    local key = MS.nearPick(list, current and current.key)

    if not key then return leave() end

    if current and current.key == key then
        if GetGameTimer() - askedAt > ASK_MS then ask(current.id) end

        if current.told ~= toldOf(current.s, current.seat) then card(current.s, current.seat, true) end

        return
    end

    for _, c in ipairs(list) do
        if c.key == key then return enter(c) end
    end
end

-- Parked (no thread) while no machine is drawn near this player; P.wake starts it again with the first one.
local scanAt = 0

P.loop("Machine near", function()
    if not next(casino.machineCabinet.all()) then
        if current then leave() end

        scanAt = 0

        return nil
    end

    local now = GetGameTimer()

    if now >= scanAt then
        local ok, err = pcall(scan)

        if not ok then gg.print.error(("Machine near: %s"):format(tostring(err))) end

        local away = math.sqrt(nearest2) - REACH
        local every = blocked() and BUSY_SCAN_MS or away > 0 and math.min(FAR_SCAN_MS, math.max(SCAN_MS, math.floor(away / RUN_SPEED * 1000.0))) or SCAN_MS

        scanAt = now + every
    end

    if current then
        if Near.pressE() and IsControlJustPressed(0, SIT) and not blocked() then
            local id, seat = current.id, current.seat

            Near.pressedAt = GetGameTimer()
            leave()
            casino.machinePlay.start(id, seat)
        end

        return Near.pressE() and 0 or 50
    end

    return math.max(0, scanAt - GetGameTimer())
end, true)

RegisterNetEvent("gg_casino:machines:wallet", function(placeId, cash, slips, bank)
    placeId = tonumber(placeId)

    if not placeId then return end

    wallets[placeId] = { cash = math.floor(tonumber(cash) or 0), slips = math.floor(tonumber(slips) or 0), bank = bank == true }

    if current and current.id == placeId and not current.s.gone then card(current.s, current.seat, true) end
end)

casino = casino or {}

local P = casino.phone
local F = casino.fair
local O = casino.originals

local S = {}
P.seeds = S

local SAVE = "phone_seeds"
local SKIP = 100
local KEEP = 6

local held = {}

local function fresh(client)
    local seed = F.seed()

    return { seed = seed, commit = F.commit(seed), client = client or F.seed():sub(1, 16), nonce = 0, shown = {} }
end

function S.of(identifier)
    local pair = held[identifier]

    if pair then return pair end

    local saved = casino.saves.get(identifier, SAVE)

    if held[identifier] then return held[identifier] end

    if type(saved.seed) == "string" and type(saved.commit) == "string" and type(saved.client) == "string" then
        pair = saved
        pair.nonce = math.floor(tonumber(saved.nonce) or 0) + SKIP
        pair.shown = type(saved.shown) == "table" and saved.shown or {}
    else
        pair = fresh()
    end

    held[identifier] = pair

    casino.saves.set(identifier, SAVE, pair)

    return pair
end

function S.draw(identifier)
    local pair = S.of(identifier)

    pair.nonce = pair.nonce + 1

    casino.saves.set(identifier, SAVE, pair)

    return F.stream(pair.seed, pair.client, pair.nonce), pair.nonce, pair.commit, pair.client, S.cents(pair.seed, pair.client, pair.nonce)
end

function S.cents(seed, client, nonce)
    return F.stream(seed, client .. "#cents", nonce)()
end

function S.view(identifier)
    local pair = S.of(identifier)

    return { commit = pair.commit, client = pair.client, nonce = pair.nonce, shown = pair.shown }
end

function S.clean(text)
    if type(text) ~= "string" or #text < 1 or #text > 32 then return nil end
    if text:find("[^%w%-_]") then return nil end

    return text
end

function S.rotate(identifier, client, busy)
    local pair = fresh(client)
    local old = S.of(identifier)

    if busy and busy() then return nil end

    if not client then pair.client = old.client end

    pair.shown = old.shown

    table.insert(pair.shown, 1, { seed = old.seed, commit = old.commit, client = old.client, rounds = old.nonce })

    while #pair.shown > KEEP do table.remove(pair.shown) end

    held[identifier] = pair

    casino.saves.set(identifier, SAVE, pair)

    return pair
end

function S.forget(identifier)
    held[identifier] = nil
end

local REPLAY = {}
S.REPLAY = REPLAY

function REPLAY.crash(next, args)
    return { point = O.crashPoint(next(), args.edge) }
end

REPLAY.limbo = REPLAY.crash

function REPLAY.dice(next)
    return { roll = O.diceRoll(next) }
end

function REPLAY.plinko(next, args)
    local rows = P.oneOf(args.rows, { 8, 12, 16 })

    if not rows then return nil end

    local path, slot = O.plinkoDrop(next, rows)

    return { path = path, slot = slot }
end

function REPLAY.mines(next, args)
    local count = P.oneOf(args.mines, P.MINE_COUNTS)

    if not count then return nil end

    local cells = {}

    for cell in pairs(O.minesLayout(next, count)) do cells[#cells + 1] = cell end

    table.sort(cells)

    return { cells = cells }
end

function REPLAY.towers(next, args)
    if not O.TOWERS[args.level] then return nil end

    local rows = {}

    for row, set in ipairs(O.towerLayout(next, args.level)) do
        local doors = {}

        for door in pairs(set) do doors[#doors + 1] = door end

        table.sort(doors)
        rows[row] = doors
    end

    return { rows = rows }
end

local function ladder(next, chance, top)
    for step = 1, top do
        if not O.stepSafe(next, chance) then return { stops = step } end
    end

    return { stops = 0 }
end

function REPLAY.crosswalk(next, args)
    local def = O.CROSSWALK[args.level]

    return def and ladder(next, def.p, O.CROSSWALK_LANES) or nil
end

function REPLAY.balloon(next, args)
    local def = O.BALLOON[args.level]

    return def and ladder(next, def.p, def.top) or nil
end

function REPLAY.hilo(next)
    local cards = {}

    for i = 1, 24 do cards[i] = O.hiloCard(next) end

    return { cards = cards }
end

function S.replay(game, seed, client, nonce, args)
    if not REPLAY[game] then return nil end
    if type(seed) ~= "string" or #seed ~= 64 or seed:find("%X") then return nil end
    if type(client) ~= "string" or #client < 1 or #client > 32 then return nil end
    if not P.whole(nonce, 0, 2147483647) then return nil end

    args = type(args) == "table" and args or {}

    local edge = tonumber(args.edge)

    args.edge = edge and edge >= 0.01 and edge <= 0.1 and edge or P.edge()

    local result = REPLAY[game](F.stream(seed, client, math.floor(nonce)), args)

    if not result then return nil end

    result.hash = F.commit(seed)
    result.cents = S.cents(seed, client, math.floor(nonce))

    return result
end

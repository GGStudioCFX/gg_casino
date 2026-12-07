casino = casino or {}

local F = {}
casino.fair = F

local pool, drawn, warned = nil, 0, false

local function secureHex(bytes)
    local ok, hex = pcall(function() return exports[GetCurrentResourceName()]:randomHex(bytes) end)
    if ok and type(hex) == "string" and #hex == bytes * 2 then return hex end

    ok, hex = pcall(function() return MySQL.scalar.await("SELECT HEX(RANDOM_BYTES(?))", { bytes }) end)
    if ok and type(hex) == "string" and #hex == bytes * 2 then return hex end
end

function F.seed()
    local fresh = secureHex(32)

    if not fresh then
        if not warned then
            warned = true
            gg.print.log("Casino: no secure random source answered; round seeds use Lua's own generator through the hash pool")
        end

        local out = {}

        for i = 1, 32 do out[i] = string.char(math.random(0, 255)) end

        fresh = table.concat(out)
    end

    drawn = drawn + 1
    pool = casino.sha256.digest((pool or "") .. fresh .. string.pack(">I8dI8", drawn, os.clock(), os.time()))

    return casino.sha256.toHex(casino.sha256.hmac(pool, "seed:" .. drawn))
end

function F.commit(serverSeed)
    return casino.sha256.hex(serverSeed)
end

function F.stream(serverSeed, clientSeed, nonce)
    local block, index, bytes = 0, 32, nil

    return function()
        if index >= 32 then
            bytes = casino.sha256.hmac(serverSeed, ("%s:%d:%d"):format(clientSeed, nonce, block))
            block, index = block + 1, 0
        end

        local b0, b1, b2, b3 = bytes:byte(index + 1, index + 4)
        index = index + 4

        return b0 / 256 + b1 / 65536 + b2 / 16777216 + b3 / 4294967296
    end
end

function F.int(next, lo, hi)
    return lo + math.floor(next() * (hi - lo + 1))
end

function F.shuffle(next, list)
    for i = #list, 2, -1 do
        local j = F.int(next, 1, i)
        list[i], list[j] = list[j], list[i]
    end

    return list
end

function F.weighted(next, list, key)
    key = key or "weight"

    local total = 0

    for _, entry in ipairs(list or {}) do
        total = total + math.max(0, math.floor(tonumber(entry[key]) or 0))
    end

    if total <= 0 then return nil end

    local roll = F.int(next, 1, total)

    for index, entry in ipairs(list) do
        roll = roll - math.max(0, math.floor(tonumber(entry[key]) or 0))

        if roll <= 0 then return entry, index end
    end
end

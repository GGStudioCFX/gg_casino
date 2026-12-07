casino = casino or {}

local K = {
    0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
    0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
    0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
    0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
    0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
    0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
    0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
    0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
}

local M = 0xffffffff

local function rotr(x, n)
    return ((x >> n) | (x << (32 - n))) & M
end

local function blocks(message, h0, h1, h2, h3, h4, h5, h6, h7)
    local w = {}

    for chunk = 1, #message, 64 do
        for i = 0, 15 do
            w[i] = string.unpack(">I4", message, chunk + i * 4)
        end

        for i = 16, 63 do
            local a, b = w[i - 15], w[i - 2]
            local s0 = rotr(a, 7) ~ rotr(a, 18) ~ (a >> 3)
            local s1 = rotr(b, 17) ~ rotr(b, 19) ~ (b >> 10)

            w[i] = (w[i - 16] + s0 + w[i - 7] + s1) & M
        end

        local a, b, c, d, e, f, g, h = h0, h1, h2, h3, h4, h5, h6, h7

        for i = 0, 63 do
            local S1 = rotr(e, 6) ~ rotr(e, 11) ~ rotr(e, 25)
            local ch = (e & f) ~ ((~e) & g)
            local t1 = (h + S1 + ch + K[i + 1] + w[i]) & M
            local S0 = rotr(a, 2) ~ rotr(a, 13) ~ rotr(a, 22)
            local maj = (a & b) ~ (a & c) ~ (b & c)
            local t2 = (S0 + maj) & M

            h, g, f, e = g, f, e, (d + t1) & M
            d, c, b, a = c, b, a, (t1 + t2) & M
        end

        h0, h1, h2, h3 = (h0 + a) & M, (h1 + b) & M, (h2 + c) & M, (h3 + d) & M
        h4, h5, h6, h7 = (h4 + e) & M, (h5 + f) & M, (h6 + g) & M, (h7 + h) & M
    end

    return h0, h1, h2, h3, h4, h5, h6, h7
end

local function padded(message, before)
    local bits = (before + #message) * 8

    return message .. "\128" .. string.rep("\0", (55 - #message) % 64) .. string.pack(">I8", bits)
end

local PACK = ">I4I4I4I4I4I4I4I4"

local function digest(message)
    return string.pack(PACK, blocks(padded(message, 0), 0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19))
end

local function hex(bytes)
    return (bytes:gsub(".", function(c) return ("%02x"):format(c:byte()) end))
end

local PADS_MOST = 256

local pads, padCount = {}, 0

local function padsOf(key)
    local kept = pads[key]

    if kept then return kept end

    local k = key

    if #k > 64 then k = digest(k) end

    k = k .. string.rep("\0", 64 - #k)

    local inner = k:gsub(".", function(c) return string.char(c:byte() ~ 0x36) end)
    local outer = k:gsub(".", function(c) return string.char(c:byte() ~ 0x5c) end)
    local IV = { 0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19 }

    kept = { inner = { blocks(inner, table.unpack(IV)) }, outer = { blocks(outer, table.unpack(IV)) } }

    if padCount >= PADS_MOST then pads, padCount = {}, 0 end

    pads[key], padCount = kept, padCount + 1

    return kept
end

local function hmac(key, message)
    local kept = padsOf(key)
    local i, o = kept.inner, kept.outer
    local inside = string.pack(PACK, blocks(padded(message, 64), i[1], i[2], i[3], i[4], i[5], i[6], i[7], i[8]))

    return string.pack(PACK, blocks(padded(inside, 64), o[1], o[2], o[3], o[4], o[5], o[6], o[7], o[8]))
end

casino.sha256 = {
    digest = digest,
    hex    = function(message) return hex(digest(message)) end,
    hmac   = hmac,
    toHex  = hex,
}

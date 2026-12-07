casino = casino or {}

local P = casino.places
local MS = casino.machines
local B = casino.builder

local KVP_ADOPTED = "gg_casino:casinos:shipped"
local KVP_LAID = "gg_casino:casinos:laid"
local ACTOR = "Casino builder"

local TAKEN = 1.0
local TAKEN_DZ = 2.0

local function kvpList(key)
    local ok, list = pcall(json.decode, GetResourceKvpString(key) or "[]")

    return ok and type(list) == "table" and list or {}
end

local function kvpHas(key, id)
    for _, value in ipairs(kvpList(key)) do
        if value == id then return true end
    end

    return false
end

local function kvpAdd(key, id)
    local list = kvpList(key)

    list[#list + 1] = id
    SetResourceKvp(key, json.encode(list))
end

local function copy(t)
    local out = {}

    for k, v in pairs(type(t) == "table" and t or {}) do out[k] = v end

    return out
end

local function sameCasino(row, s)
    if type(row) ~= "table" or B.SHIPPED_BY_ID[tostring(row.id)] then return false end

    local c = B.clean(row)

    if not c or c.bucket ~= 0 then return false end
    if c.name:lower() == s.name:lower() then return true end

    local dx, dy = c.x - s.centre.x, c.y - s.centre.y

    return dx * dx + dy * dy <= s.reach * s.reach and math.abs(c.z - s.centre.z) <= 80.0
end

function B.adopt()
    local rows = settings.read(B.PATH)

    rows = type(rows) == "table" and rows or {}

    local remap, folded, fresh = {}, {}, {}

    for _, s in ipairs(B.SHIPPED) do
        if not kvpHas(KVP_ADOPTED, s.id) then
            local kept = {}

            for _, row in ipairs(rows) do
                if sameCasino(row, s) then
                    remap[tostring(row.id)] = s.id
                    folded[#folded + 1] = ("%s is now %s"):format(tostring(row.name), s.name)
                else
                    kept[#kept + 1] = row
                end
            end

            rows = kept
            fresh[#fresh + 1] = s.id
        end
    end

    if #fresh == 0 then return end

    if #folded > 0 then
        local first, rest = {}, {}

        for _, row in ipairs(rows) do
            local list = B.SHIPPED_BY_ID[tostring(row.id)] and first or rest

            list[#list + 1] = row
        end

        table.sort(first, function(a, b) return B.SHIPPED_BY_ID[a.id].order < B.SHIPPED_BY_ID[b.id].order end)
        for _, row in ipairs(rest) do first[#first + 1] = row end

        rows = first

        local ok, result = settings.store.save({ [B.PATH] = rows }, ACTOR)

        if not ok then
            gg.print.error(("Casinos: the shipped casinos were not stored: %s"):format(json.encode(result)))

            return
        end

        settings.write(B.PATH, rows)
        gg.print.log(("Casinos: %s"):format(table.concat(folded, ", ")))

        for _, place in pairs(P.all()) do
            local data = type(place.data) == "table" and place.data or nil
            local to = data and data.casino ~= nil and remap[tostring(data.casino)]

            if to then
                data.casino = to
                P.save(place)
            end
        end
    end

    for _, id in ipairs(fresh) do kvpAdd(KVP_ADOPTED, id) end
end

local laying = {}

local function layoutOf(id)
    local text = LoadResourceFile(GetCurrentResourceName(), ("data/casinos/%s.json"):format(id))

    if not text then return nil end

    local ok, doc = pcall(json.decode, text)

    return ok and type(doc) == "table" and doc or nil
end

local function standing(before, c, points, spot)
    for _, p in ipairs(before) do
        if p.bucket == c.bucket then
            if p.casino == c.id and p.spot ~= nil then
                if spot ~= nil and p.spot == spot then return true end
            else
                for _, at in ipairs(points) do
                    local dx, dy = p.x - at[1], p.y - at[2]

                    if dx * dx + dy * dy < TAKEN * TAKEN and math.abs(p.z - at[3]) < TAKEN_DZ then return true end
                end
            end
        end
    end

    return false
end

local function atOf(entry)
    return { x = entry.x, y = entry.y, z = entry.z, heading = entry.heading or 0.0 }
end

local function putOne(entry, c)
    local kind = entry.kind
    local data = copy(entry.data)

    data.casino, data.layoutSpot = c.id, entry.spot

    if not P.KINDS[kind] then return nil, "no such kind" end

    if kind == "prize_wheel" then
        local template, over = B.wheelFor(c.id, entry.wheel)

        if template == false then return nil, "its casino takes no prize wheel" end

        return casino.wheels.place(atOf(entry),
            { data = data, staff = true, bucket = c.bucket, look = entry.wheel, template = template, row = over })
    end

    if MS.LOOKS[kind] then
        local look, model, crest = B.lookFor(kind, entry.look)

        if not crest then data.family, data.trim, data.stool, data.topper = look.family, look.trim, look.stool, look.topper end

        return P.add(kind, atOf(entry), { model = P.fits(kind, model) and model or nil, data = data, bucket = c.bucket })
    end

    local model = entry.model and P.fits(kind, entry.model) and entry.model or nil

    return P.add(kind, atOf(entry), { model = model, data = data, bucket = c.bucket })
end

local function putBank(bank, c)
    local look = B.lookFor(bank.kind, bank.look)
    local _, placed = MS.placeBank(bank.kind, atOf(bank), bank.count or 4, bank.arrange or "pod",
        { family = look.family, trim = look.trim, stool = look.stool, topper = look.topper },
        { data = { casino = c.id, layoutSpot = bank.spot }, bucket = c.bucket, sign = bank.sign, kinds = bank.kinds })

    return placed or {}
end

local function layOne(s, c, doc)
    local before = {}

    for _, p in pairs(P.all()) do
        local data = type(p.data) == "table" and p.data or {}

        before[#before + 1] = { x = p.x, y = p.y, z = p.z, bucket = p.bucket or 0, casino = data.casino, spot = data.layoutSpot }
    end

    local put, stood, failed = 0, 0, {}

    for _, bank in ipairs(doc.banks or {}) do
        local points = { { bank.x, bank.y, bank.z } }

        for _, at in ipairs(bank.at or {}) do points[#points + 1] = at end

        if standing(before, c, points, bank.spot) then
            stood = stood + 1
        else
            local placed = putBank(bank, c)

            if #placed > 0 then put = put + #placed else failed[#failed + 1] = bank.spot end
        end
    end

    for _, entry in ipairs(doc.places or {}) do
        if standing(before, c, { { entry.x, entry.y, entry.z } }, entry.spot) then
            stood = stood + 1
        else
            local ok, place, err = pcall(putOne, entry, c)

            if ok and place then
                put = put + 1
            else
                failed[#failed + 1] = ("%s (%s)"):format(tostring(entry.spot), tostring(ok and err or place))
            end
        end
    end

    gg.print.log(("Casinos: laid out %s: %d put down, %d spots already standing%s"):format(
        c.name, put, stood, #failed > 0 and (", not put down: " .. table.concat(failed, ", ")) or ""))
end

local KVP_TURNED = "gg_casino:casinos:turned"
local TURNED = {
    { casino = "belladonna", spot = "suite_e_baccarat_1", from = "blackjack", to = "baccarat" },
    { casino = "baylight", spot = "sa_bac", from = "blackjack", to = "baccarat" },
    { casino = "fourdragons", spot = "RL8", now = "BAC1", from = "roulette", to = "baccarat" },
    { casino = "gabzdiamond", spot = "BJ2", now = "BAC1", from = "blackjack", to = "baccarat" },
    { casino = "jurassicjackpot", spot = "BJ6", now = "BAC1", from = "blackjack", to = "baccarat" },
    { casino = "molocasino", spot = "BJ2", now = "BAC1", from = "blackjack", to = "baccarat" },
    { casino = "patoche", spot = "RL1", now = "BAC1", from = "roulette", to = "baccarat" },
    { casino = "pearls", spot = "RL2", now = "BAC1", from = "roulette", to = "baccarat" },
}

B.TURNED = TURNED

function B.turnSpots()
    for _, t in ipairs(TURNED) do
        local key = t.casino .. ":" .. t.spot

        if not kvpHas(KVP_TURNED, key) and P.KINDS[t.to] then
            local done = true

            if kvpHas(KVP_LAID, t.casino) then
                for _, place in pairs(P.all()) do
                    local data = type(place.data) == "table" and place.data or {}

                    if place.owner == nil and place.kind == t.from and data.casino == t.casino and data.layoutSpot == t.spot then
                        local kept = copy(data)

                        kept.layoutSpot = t.now or t.spot

                        local after, why = P.retype(place.id, { kind = t.to, data = kept })

                        if after then
                            gg.print.log(("Casinos: %s %s is %s now, to match its layout"):format(t.casino, kept.layoutSpot, t.to))
                        else
                            done = false
                            gg.print.error(("Casinos: %s %s stays %s for now: %s"):format(t.casino, t.spot, t.from, tostring(why)))
                        end
                    end
                end
            end

            if done then kvpAdd(KVP_TURNED, key) end
        end
    end
end

local KVP_PLAIN = "gg_casino:casinos:plain_roulette"

function B.plainSpots()
    for _, s in ipairs(B.SHIPPED) do
        if not kvpHas(KVP_PLAIN, s.id) then
            local done, turned = true, {}

            for _, place in pairs(P.all()) do
                local data = type(place.data) == "table" and place.data or nil

                if data and place.owner == nil and place.kind == "roulette" and data.casino == s.id and data.layoutSpot ~= nil
                    and data.strike == nil then
                    data.strike = false

                    local ok, why = pcall(P.save, place)

                    if ok then
                        turned[#turned + 1] = tostring(data.layoutSpot)
                    else
                        data.strike = nil
                        done = false
                        gg.print.error(("Casinos: %s %s stays Strike for now: %s"):format(s.id, tostring(data.layoutSpot), tostring(why)))
                    end
                end
            end

            if #turned > 0 then
                table.sort(turned)
                gg.print.log(("Casinos: %s, plain roulette now (no Strike): %s"):format(s.id, table.concat(turned, ", ")))
            end

            if done then kvpAdd(KVP_PLAIN, s.id) end
        end
    end
end

local KVP_FILLED = "gg_casino:casinos:filled"
local MOVED = 0.5
local BANK_REACH = 2.0
local FILLED = {
    { casino = "baylight", now = "fl_tcp", was = { { spot = "fl_tcp", from = "three_card_poker", n = 1, at = { -73.094, 6516.576, 30.56 } } } },
    { casino = "baylight", now = "fl_fbj", was = { { spot = "fl_fbj", from = "free_bet_blackjack", n = 1, at = { -70.845, 6518.824, 30.56 } } } },
    { casino = "baylight", now = "sa_craps", was = { { spot = "sa_craps", from = "craps", n = 1, at = { -93.338, 6500.22, 30.56 } } } },
    { casino = "baylight", now = "gh", was = {
        { spot = "gh_01", from = "golden_hour", n = 1, at = { -87.953, 6509.643, 30.56 } },
        { spot = "gh_02", from = "golden_hour", n = 1, at = { -88.484, 6510.173, 30.56 } },
    } },
    { casino = "baylight", now = "fe2", was = { { spot = "fe2", from = "shutter_wheel", n = 2, at = { -67.281, 6522.487, 30.56 } } } },
    { casino = "baylight", now = "be", was = { { spot = "be", from = "vinewood_streak", n = 2, at = { -77.149, 6527.377, 30.56 } } } },
    { casino = "baylight", now = "b3", was = { { spot = "b3", from = "scaffold_climb", n = 4, at = { -78.736, 6518.641, 30.56 } } } },
    { casino = "belladonna", now = "BT2", was = { { spot = "grand_l", from = "starfall_grand", n = 1, at = { -1256.181, 378.209, 63.76 } } } },
    { casino = "belladonna", now = "BT3", was = { { spot = "belllap_r", from = "belllap", n = 1, at = { -1230.058, 362.306, 63.76 } } } },
    { casino = "belladonna", now = "GH001", was = { { spot = "GH001", from = "golden_hour", n = 1, at = { -1242.549, 351.173, 63.01 } } } },
    { casino = "belladonna", now = "GH002", was = { { spot = "GH002", from = "golden_hour", n = 1, at = { -1259.361, 360.816, 63.01 } } } },
    { casino = "pricklypair", now = "table_2", was = { { spot = "table_2", from = "three_card_poker", n = 1, at = { 907.826, 2665.05, 40.2 } } } },
}

B.FILLED = FILLED

local function asLaid(f)
    for _, w in ipairs(f.was) do
        local reach, found = w.n > 1 and BANK_REACH or MOVED, 0

        for _, row in ipairs(P.retiredLeft and P.retiredLeft() or {}) do
            local data = type(row.data) == "table" and row.data or {}

            if row.kind == w.from and not row.house and row.owner == nil and data.casino == f.casino and data.layoutSpot == w.spot then
                local dx, dy = row.x - w.at[1], row.y - w.at[2]

                if dx * dx + dy * dy <= reach * reach and math.abs(row.z - w.at[3]) < TAKEN_DZ then found = found + 1 end
            end
        end

        if found ~= w.n then return false end
    end

    return true
end

local function holds(c, entry, now)
    local points = { { entry.x, entry.y, entry.z } }

    for _, at in ipairs(entry.at or {}) do points[#points + 1] = at end

    for _, p in pairs(P.all()) do
        local data = type(p.data) == "table" and p.data or {}

        if (p.bucket or 0) == c.bucket then
            if data.casino == c.id and data.layoutSpot == now then return true end

            for _, at in ipairs(points) do
                local dx, dy = p.x - at[1], p.y - at[2]

                if dx * dx + dy * dy < TAKEN * TAKEN and math.abs(p.z - at[3]) < TAKEN_DZ then return true end
            end
        end
    end

    return false
end

local function entryOf(doc, spot)
    for _, e in ipairs(doc.places or {}) do
        if e.spot == spot then return e, false end
    end

    for _, b in ipairs(doc.banks or {}) do
        if b.spot == spot then return b, true end
    end

    return nil
end

function B.fillSpots()
    local _, byId = B.casinos()
    local order, of = {}, {}

    for _, f in ipairs(FILLED) do
        if not of[f.casino] then order[#order + 1], of[f.casino] = f.casino, {} end

        of[f.casino][#of[f.casino] + 1] = f
    end

    for _, id in ipairs(order) do
        local c, doc = byId[id], nil
        local put, kept, failed = {}, {}, {}

        for _, f in ipairs(of[id]) do
            local key = id .. ":" .. f.now

            if not kvpHas(KVP_FILLED, key) then
                local done = true

                if c and kvpHas(KVP_LAID, id) then
                    doc = doc or layoutOf(id) or {}

                    local entry, bank = entryOf(doc, f.now)

                    if not entry or not P.KINDS[entry.kind] or not asLaid(f) or holds(c, entry, f.now) then
                        kept[#kept + 1] = f.now
                    else
                        local got, why

                        if bank then
                            local ok, placed = pcall(putBank, entry, c)

                            if ok and #placed > 0 then got = placed else why = ok and "no machine put down" or placed end
                        else
                            local ok, place, err = pcall(putOne, entry, c)

                            if ok and place then got = place else why = ok and err or place end
                        end

                        if got then
                            put[#put + 1] = bank and ("%s (%d %s)"):format(f.now, #got, entry.kind) or ("%s (%s)"):format(f.now, entry.kind)
                        else
                            done = false
                            failed[#failed + 1] = ("%s (%s)"):format(f.now, tostring(why))
                        end
                    end
                end

                if done then kvpAdd(KVP_FILLED, key) end
            end
        end

        if #put + #kept + #failed > 0 then
            local parts = {}

            if #put > 0 then parts[#parts + 1] = "put down the layout's game on " .. table.concat(put, ", ") end
            if #kept > 0 then parts[#parts + 1] = "left as they stand: " .. table.concat(kept, ", ") end
            if #failed > 0 then parts[#parts + 1] = "not put down, tried again next start: " .. table.concat(failed, ", ") end

            local line = ("Casinos: %s, spots of games no longer in the casino: %s"):format(c and c.name or id, table.concat(parts, "; "))

            if #failed > 0 then gg.print.error(line) else gg.print.log(line) end
        end
    end
end

local KVP_ADDED = "gg_casino:casinos:added"
local ADDED = {
    { casino = "baylight", spot = "bar_main" },
    { casino = "belladonna", spot = "bar_main" },
    { casino = "baylight", spot = "money_counter" },
    { casino = "pricklypair", spot = "money_counter" },
}

B.ADDED = ADDED

function B.addSpots()
    local _, byId = B.casinos()

    for _, a in ipairs(ADDED) do
        local key = a.casino .. ":" .. a.spot
        local c = byId[a.casino]

        if not kvpHas(KVP_ADDED, key) and c and kvpHas(KVP_LAID, a.casino) then
            local entry = entryOf(layoutOf(a.casino) or {}, a.spot)
            local done, line = true, nil

            if not entry or not P.KINDS[entry.kind] or holds(c, entry, a.spot) then
                line = ("Casinos: %s, %s left as it stands"):format(c.name or a.casino, a.spot)
            else
                local ok, place, why = pcall(putOne, entry, c)

                if ok and place then
                    line = ("Casinos: %s, put down %s (%s)"):format(c.name or a.casino, a.spot, entry.kind)
                else
                    done = false
                    gg.print.error(("Casinos: %s, %s not put down, tried again next start: %s")
                        :format(c.name or a.casino, a.spot, tostring(ok and why or place)))
                end
            end

            if line then gg.print.log(line) end
            if done then kvpAdd(KVP_ADDED, key) end
        end
    end
end

local SAME = 0.05

function B.sweepDoubles()
    local groups = {}
    local total, spots = 0, {}

    for _, p in pairs(P.all()) do
        local data = type(p.data) == "table" and p.data or nil

        if data and p.owner == nil and data.casino ~= nil and data.layoutSpot ~= nil then
            local key = table.concat({ tostring(p.bucket or 0), tostring(data.casino), tostring(data.layoutSpot), tostring(p.kind), tostring(p.model) }, "|")

            groups[key] = groups[key] or {}
            groups[key][#groups[key] + 1] = p
        end
    end

    for _, list in pairs(groups) do
        if #list > 1 then
            table.sort(list, function(a, b) return a.id < b.id end)
            local kept, gone = {}, {}

            for _, p in ipairs(list) do
                local copy = false

                for _, k in ipairs(kept) do
                    if math.abs(p.x - k.x) <= SAME and math.abs(p.y - k.y) <= SAME and math.abs(p.z - k.z) <= SAME then copy = true break end
                end

                if copy then
                    if P.remove(p.id) then gone[#gone + 1] = tostring(p.id) end
                else
                    kept[#kept + 1] = p
                end
            end

            if #gone > 0 then
                local first = list[1]

                total = total + #gone
                spots[#spots + 1] = ("%s %s %d"):format(tostring(first.data.casino), tostring(first.data.layoutSpot), #gone)
            end
        end
    end

    if total > 0 then
        table.sort(spots)
        gg.print.log(("Casinos: %d copies of shipped places standing on the same point taken away, the first of each kept (%s)")
            :format(total, table.concat(spots, ", ")))
    end

    return total
end

local passing, asked, swept = false, nil, false

function B.layOut(only)
    if passing then
        asked = asked or {}
        asked[only ~= nil and tostring(only) or true] = true

        return
    end

    passing = true

    local ok, err = pcall(B.pass, only)

    if not ok then gg.print.error(("Casinos: %s"):format(tostring(err))) end

    while asked do
        local list = asked

        asked = nil

        if list[true] then
            ok, err = pcall(B.pass, nil)

            if not ok then gg.print.error(("Casinos: %s"):format(tostring(err))) end
        else
            for id in pairs(list) do
                ok, err = pcall(B.pass, id)

                if not ok then gg.print.error(("Casinos: %s"):format(tostring(err))) end
            end
        end
    end

    passing = false
end

function B.pass(only)
    if not (P.ready() and settings.store and settings.store.isReady and settings.store.isReady() == true) then return end

    if not swept then
        swept = true

        local okSweep, whySweep = pcall(B.sweepDoubles)

        if not okSweep then gg.print.error(("Casinos: %s"):format(tostring(whySweep))) end
    end

    local turned, why = pcall(B.turnSpots)

    if not turned then gg.print.error(("Casinos: %s"):format(tostring(why))) end

    local filled, fillWhy = pcall(B.fillSpots)

    if not filled then gg.print.error(("Casinos: %s"):format(tostring(fillWhy))) end

    local plain, plainWhy = pcall(B.plainSpots)

    if not plain then gg.print.error(("Casinos: %s"):format(tostring(plainWhy))) end

    local added, addWhy = pcall(B.addSpots)

    if not added then gg.print.error(("Casinos: %s"):format(tostring(addWhy))) end

    local _, byId = B.casinos()

    for _, s in ipairs(B.SHIPPED) do
        local c = byId[s.id]

        local building = B.buildingOf and B.buildingOf(c) or s.building

        if (not only or only == s.id) and c and not laying[s.id] and not kvpHas(KVP_LAID, s.id)
            and GetResourceState(building or "") == "started" and (not B.presentOf or B.presentOf(c)) then
            local doc = layoutOf(s.id)

            if doc then
                laying[s.id] = true
                kvpAdd(KVP_LAID, s.id)

                for _, a in ipairs(ADDED) do
                    local key = a.casino .. ":" .. a.spot

                    if a.casino == s.id and not kvpHas(KVP_ADDED, key) then kvpAdd(KVP_ADDED, key) end
                end

                local ok, err = pcall(layOne, s, c, doc)

                if not ok then gg.print.error(("Casinos: laying out %s: %s"):format(c.name, tostring(err))) end

                laying[s.id] = nil
            else
                gg.print.error(("Casinos: no layout for %s (data/casinos/%s.json)"):format(c.name, s.id))
            end
        end
    end
end

AddEventHandler("onResourceStart", function(resource)
    local venue = GetResourceMetadata(resource, "gg_casino_venue", 0)

    for _, s in ipairs(B.SHIPPED) do
        if s.building == resource or (venue and venue ~= "") then
            CreateThread(function()
                Wait(2000)
                B.layOut(s.id)
            end)
        end
    end
end)

casino = casino or {}

local P = casino.places
local B = casino.builder

local function listed()
    local ok, rows = pcall(settings.read, B.PATH)

    if not ok or type(rows) ~= "table" then return nil end

    local ids, any = {}, false

    for _, row in ipairs(rows) do
        local id = type(row) == "table" and row.id ~= nil and tostring(row.id):sub(1, 32) or ""

        if id ~= "" then ids[id], any = true, true end
    end

    return ids, any
end

function B.sweepGone(atStart)
    if not P.ready() then return 0 end

    local ids, any = listed()

    if not ids or (atStart and not any) then return 0 end

    local gone = {}

    for id, place in pairs(P.all()) do
        local data = type(place.data) == "table" and place.data or nil

        if data and data.casino ~= nil and not data.house and not place.owner and not ids[tostring(data.casino)] then
            gone[#gone + 1] = id
        end
    end

    for _, id in ipairs(gone) do pcall(P.remove, id) end

    if #gone > 0 then gg.print.log(("Casinos: %d pieces of deleted casinos removed"):format(#gone)) end

    return #gone
end

settings.onChange(function(changed)
    for _, path in ipairs(type(changed) == "table" and changed or {}) do
        if path == B.PATH then
            CreateThread(function() B.sweepGone(false) end)
            return
        end
    end
end)

CreateThread(function()
    while not P.ready() do Wait(500) end

    Wait(2000)
    B.sweepGone(true)
end)

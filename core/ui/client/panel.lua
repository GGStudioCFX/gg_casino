casino = casino or {}

casino.panel = casino.panel or {}

local PN = casino.panel

local pages = {}
local current = nil
local running = false
local generation = 0
local runs = setmetatable({}, { __mode = "k" })
local asks = {}
local lastAsk = 0
local focused = false

local function words()
    return {
        back = lang:get("panel_back"),
        close = lang:get("counter_close"),
        search = lang:get("panel_search"),
        clear = lang:get("panel_clear"),
        ok = lang:get("panel_ok"),
        cancel = lang:get("phone_confirm_cancel"),
        max = lang:get("phone_max"),
        range = lang:get("panel_range"),
        prev = lang:get("panel_prev"),
        next = lang:get("panel_next"),
        page = lang:get("panel_page"),
    }
end

local function focus(on)
    if focused == on and not on then return end

    focused = on
    SetNuiFocus(on, on)

    if on then SetNuiFocusKeepInput(false) end
end

local function up()
    return current ~= nil or next(asks) ~= nil
end

local function settle()
    if not up() then focus(false) end
end

local STYLES = { ["fa-solid"] = true, ["fa-regular"] = true, ["fa-light"] = true, ["fa-thin"] = true, ["fa-duotone"] = true, ["fa-brands"] = true, fas = true, far = true }

local function iconOf(icon)
    if type(icon) ~= "string" or icon == "" then return nil end

    local last = nil

    for word in icon:gmatch("%S+") do
        if not STYLES[word] then last = word end
    end

    return last and (last:gsub("^fa%-", "")) or nil
end

local function text(value, most)
    if value == nil then return nil end

    return tostring(value):sub(1, most or 400)
end

local function rowsOf(options)
    local rows = {}

    for index, o in ipairs(type(options) == "table" and options or {}) do
        local press = type(o.onSelect) == "function" and not o.readOnly

        rows[index] = {
            label = text(o.title, 200) or "",
            desc = text(o.description),
            icon = iconOf(o.icon),
            kind = o.disabled and "off" or press and "go" or "info",
            arrow = o.arrow == true or nil,
            checked = type(o.checked) == "boolean" and o.checked or nil,
            danger = o.danger == true or nil,
            value = text(o.value, 40),
        }
    end

    return rows
end

local function backOf(meta)
    local back = meta.back

    if type(back) == "function" then return true end

    return type(back) == "string" and pages[back] ~= nil
end

local function stillOn()
    local thread = coroutine.running()
    local began = thread and runs[thread]

    return began == nil or began == generation
end

function PN.open(meta, options)
    if type(meta) ~= "table" or type(meta.id) ~= "string" then return false end
    if not stillOn() then return false end

    options = type(options) == "table" and options or {}
    pages[meta.id] = { meta = meta, options = options }
    current = meta.id

    local search = type(meta.search) == "table" and { value = text(meta.search.value, 64) or "", placeholder = text(meta.search.placeholder, 80) } or nil
    local pager = type(meta.pager) == "table" and { page = tonumber(meta.pager.page) or 1, pages = tonumber(meta.pager.pages) or 1 } or nil

    SendNUIMessage({
        action = "panel:page",
        data = {
            id = meta.id,
            title = text(meta.title, 120) or "",
            kick = text(meta.kick, 80),
            icon = iconOf(meta.icon),
            back = backOf(meta),
            search = search,
            pager = pager,
            foot = text(meta.foot),
            rows = rowsOf(options),
            words = words(),
        },
    })
    focus(true)

    return true
end

local function run(fn, ...)
    if running then return end

    running = true

    local args = table.pack(...)

    CreateThread(function()
        local began = generation

        runs[coroutine.running()] = began

        local ok, err = pcall(fn, table.unpack(args, 1, args.n))

        if not ok then gg.print.error(("Panel: %s"):format(tostring(err))) end

        running = false

        if began == generation and current then SendNUIMessage({ action = "panel:idle" }) end
    end)
end

local function ask(kind, data, extra)
    lastAsk = lastAsk + 1

    local id = lastAsk
    local p = promise.new()

    asks[id] = { promise = p, kind = kind, tag = extra and extra.tag, min = extra and extra.min, max = extra and extra.max, number = extra and extra.number, screen = extra and extra.screen, pay = extra and extra.pay }
    data.ask = id
    data.words = words()

    SendNUIMessage({ action = "panel:" .. kind, data = data })
    focus(true)

    return Citizen.Await(p)
end

function PN.input(opts)
    opts = type(opts) == "table" and opts or {}

    if not stillOn() then return nil end

    local number = opts.type == "number"
    local quantity = type(opts.quantity) == "table" and opts.quantity or {}
    local min = math.floor(tonumber(opts.min or quantity.min) or (number and 1 or 0))
    local max = math.floor(tonumber(opts.max or quantity.max) or (number and 1000000000000 or 200))

    if number then min = math.max(1, min) end

    local value = ask("input", {
        title = text(opts.title, 120) or "",
        kick = text(opts.kick, 80),
        label = text(opts.label, 120),
        desc = text(opts.description),
        placeholder = text(opts.placeholder, 80),
        kind = number and "number" or "text",
        min = min,
        max = max,
        value = opts.default,
        required = opts.required == true or nil,
        quick = opts.quick == true or nil,
    }, { min = min, max = max, number = number })

    return value
end

function PN.confirm(opts)
    opts = type(opts) == "table" and opts or {}

    if not stillOn() then return false end

    local thread = coroutine.running()
    local screen = (thread == nil or runs[thread] == nil) or nil
    local pay, ids = nil, nil

    if type(opts.pay) == "table" then
        for _, row in ipairs(opts.pay) do
            local id = type(row) == "table" and text(row.id, 20) or nil

            if id then
                pay, ids = pay or {}, ids or {}
                ids[id] = true
                pay[#pay + 1] = {
                    id = id, label = text(row.label, 60) or id, icon = text(row.icon, 30),
                    have = tonumber(row.have) and math.floor(tonumber(row.have)) or nil,
                }
            end
        end
    end

    local amount = tonumber(opts.amount)

    local got = ask("confirm", {
        title = text(opts.header or opts.title, 160) or "",
        what = text(opts.content or opts.what),
        note = text(opts.note),
        confirm = text(opts.confirm, 60) or lang:get("phone_confirm_go"),
        cancel = text(opts.cancel, 60) or lang:get("phone_confirm_cancel"),
        danger = opts.danger == true or nil,
        amount = amount and math.max(0, math.floor(amount)) or nil,
        pay = pay,
        choose = pay and text(opts.choose, 20) or nil,
        payWord = pay and text(opts.payWord, 60) or nil,
        shortWord = pay and text(opts.shortWord, 60) or nil,
        screen = screen,
    }, { tag = opts.tag, screen = screen, pay = ids })

    if ids then return type(got) == "string" and ids[got] and got or false end

    return got == true
end

local function answer(id, value)
    local entry = asks[id]

    if not entry then return end

    asks[id] = nil
    entry.promise:resolve(value)
end

function PN.dismiss(tag)
    if tag == nil then return end

    for id, entry in pairs(asks) do
        if entry.tag == tag then
            SendNUIMessage({ action = "panel:dismiss", data = { ask = id } })
            answer(id, entry.kind == "confirm" and false or nil)
        end
    end

    settle()
end

local function shut()
    generation = generation + 1
    current = nil
    running = false
    pages = {}

    for id, entry in pairs(asks) do
        if not entry.screen then answer(id, entry.kind == "confirm" and false or nil) end
    end

    settle()
end

function PN.close()
    if not up() and not focused then return end

    SendNUIMessage({ action = "panel:close" })
    shut()
end

function PN.active(prefix)
    if not current then return false end
    if prefix == nil then return true end

    return current:sub(1, #prefix) == prefix
end

function PN.busy()
    return running
end

local function pageOf(data)
    if type(data) ~= "table" or data.page ~= current then return nil end

    return pages[current]
end

RegisterNUICallback("panel_pick", function(data, cb)
    cb({ ok = true })

    local page = pageOf(data)
    local o = page and page.options[math.floor(tonumber(data.row) or 0)]

    if running then return end

    if not (o and type(o.onSelect) == "function" and not o.readOnly and not o.disabled) then
        if current then SendNUIMessage({ action = "panel:idle" }) end

        return
    end

    run(o.onSelect, o.args)
end)

RegisterNUICallback("panel_back", function(data, cb)
    cb({ ok = true })

    local page = pageOf(data)
    local back = page and page.meta.back

    if running then return end

    if type(back) == "function" then return run(back) end

    local before = type(back) == "string" and pages[back]

    if before then return PN.open(before.meta, before.options) end
    if current then SendNUIMessage({ action = "panel:idle" }) end
end)

RegisterNUICallback("panel_search", function(data, cb)
    cb({ ok = true })

    local page = pageOf(data)
    local search = page and type(page.meta.search) == "table" and page.meta.search

    if running then return end
    if not (search and type(search.onSubmit) == "function") then return current and SendNUIMessage({ action = "panel:idle" }) end

    run(search.onSubmit, (tostring(data.text or ""):gsub("[%c]", "")):sub(1, 64):match("^%s*(.-)%s*$"))
end)

RegisterNUICallback("panel_page", function(data, cb)
    cb({ ok = true })

    local page = pageOf(data)
    local pager = page and type(page.meta.pager) == "table" and page.meta.pager
    local to = math.floor(tonumber(data and data.to) or 0)

    if running then return end
    if not (pager and type(pager.onPage) == "function" and to >= 1 and to <= (tonumber(pager.pages) or 1)) then
        return current and SendNUIMessage({ action = "panel:idle" })
    end

    run(pager.onPage, to)
end)

RegisterNUICallback("panel_answer", function(data, cb)
    cb({ ok = true })

    if type(data) ~= "table" then return end

    local id = math.floor(tonumber(data.ask) or 0)
    local entry = asks[id]

    if not entry then return end

    local value = nil

    if entry.kind == "confirm" then
        if entry.pay then
            value = type(data.value) == "string" and entry.pay[data.value] and data.value or false
        else
            value = data.value == true
        end
    elseif data.cancel ~= true then
        if entry.number then
            local n = tonumber(data.value)

            if n and n == n and n >= entry.min and n <= entry.max then value = math.floor(n) end
        elseif type(data.value) == "string" then
            value = (data.value:gsub("[%c]", "")):sub(1, entry.max)
        end
    end

    answer(id, value)

    if not running and current then SendNUIMessage({ action = "panel:idle" }) end

    settle()
end)

RegisterNUICallback("panel_close", function(_, cb)
    cb({ ok = true })
    shut()
end)

AddEventHandler("onResourceStop", function(resource)
    if resource == GetCurrentResourceName() and focused then SetNuiFocus(false, false) end
end)

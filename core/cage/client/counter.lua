casino = casino or {}

casino.counter = casino.counter or {}

local CT = casino.counter

local current = nil

local function words()
    return {
        confirm = lang:get("counter_confirm"),
        sure = lang:get("phone_confirm_sure"),
        go = lang:get("phone_confirm_go"),
        cancel = lang:get("phone_confirm_cancel"),
        busy = lang:get("cage_busy"),
        close = lang:get("counter_close"),
        max = lang:get("phone_max"),
    }
end

function CT.is(key)
    return current ~= nil and (key == nil or current.key == key)
end

function CT.open(view, on)
    if type(view) ~= "table" or type(view.key) ~= "string" then return false end
    if current and current.key ~= view.key then CT.close(current.key) end

    current = { key = view.key, on = on or {} }
    view.words = view.words or words()

    SendNUIMessage({ action = "counter:open", data = view })
    SetNuiFocus(true, true)
    SetNuiFocusKeepInput(false)

    return true
end

function CT.view(view)
    if type(view) ~= "table" or not CT.is(view.key) then return end

    view.words = view.words or words()

    SendNUIMessage({ action = "counter:view", data = view })
end

function CT.result(key, ok, text)
    if not CT.is(key) then return end

    SendNUIMessage({ action = "counter:result", data = { key = key, ok = ok == true, text = tostring(text or "") } })
end

function CT.close(key)
    if not CT.is(key) then return end

    current = nil

    SendNUIMessage({ action = "counter:close" })
    SetNuiFocus(false, false)
end

local function call(c, name, data)
    local fn = c.on[name]

    if not fn then return end

    local ok, err = pcall(fn, data)

    if not ok then gg.print.error(("Counter: %s"):format(tostring(err))) end
end

RegisterNUICallback("counter_act", function(data, cb)
    cb({ ok = true })

    local c = current

    if c and type(data) == "table" and data.key == c.key then call(c, "act", data) end
end)

RegisterNUICallback("counter_pick", function(data, cb)
    cb({ ok = true })

    local c = current

    if c and type(data) == "table" and data.key == c.key then call(c, "pick", data) end
end)

RegisterNUICallback("counter_close", function(_, cb)
    cb({ ok = true })

    local c = current

    if not c then return end

    current = nil
    SetNuiFocus(false, false)
    call(c, "close")
end)

AddEventHandler("onResourceStop", function(resource)
    if resource == GetCurrentResourceName() and current then SetNuiFocus(false, false) end
end)

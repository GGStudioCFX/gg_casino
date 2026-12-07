casino = casino or {}

local TB = casino.tablet
local P = casino.places
local PN = casino.panel

local S = TB.SELLER

local FAR = 5000
local TICK = 500
local STEP_MAX = 2000
local FAR_SPEED = 70.0
local PAGE = "gg_casino_seller"
local OPTION = "gg_casino_seller"

local ped = nil
local at = nil
local blip = nil
local blipAt = nil
local busy = false
local poked = false

local function money(value)
    return lang.money(math.max(0, tonumber(value) or 0))
end

local function tell(answer)
    if type(answer) == "table" and type(answer.text) == "string" and answer.text ~= "" then
        gg.display.notify({ msg = answer.text, status = answer.ok and "success" or "error" })
    end
end

local function failed()
    tell({ ok = false, text = lang:get("seller_failed") })
end

local function same(a, b)
    return a ~= nil and b ~= nil and a.x == b.x and a.y == b.y and a.z == b.z and a.h == b.h
end

local page

local function view()
    local ok, answer = pcall(gg.rpc.call, "seller:view")

    if not ok or type(answer) ~= "table" then return nil end

    return answer
end

local function buy(shown)
    local price = math.max(0, math.floor(tonumber(shown.price) or 0))
    local account = nil

    if price > 0 then
        account = PN.confirm({
            header = lang:get("phone_confirm_buy_title"),
            amount = price,
            content = lang:get("seller_item"),
            payWord = lang:get("phone_confirm_pay_from"),
            shortWord = lang:get("phone_confirm_short"),
            pay = {
                { id = "cash", label = lang:get("seller_pay_cash"), have = shown.cash, icon = "cash" },
                { id = "bank", label = lang:get("phone_confirm_pay_bank"), have = shown.bank, icon = "bank" },
            },
            choose = "cash",
            confirm = lang:get("seller_confirm"),
        })

        if not account then return end
    elseif not PN.confirm({ header = lang:get("seller_free_confirm"), content = lang:get("seller_item"), confirm = lang:get("seller_confirm") }) then
        return
    end

    local ok, reply = pcall(gg.rpc.call, "seller:buy", account)

    if not ok or type(reply) ~= "table" then reply = { ok = false, text = lang:get("seller_failed") } end

    tell(reply)

    if reply.ok then return PN.close() end

    local again = view()

    if again and again.ok then page(again) else PN.close() end
end

page = function(shown)
    local price = math.max(0, math.floor(tonumber(shown.price) or 0))
    local options = {
        {
            title = lang:get("seller_item"), description = lang:get("seller_item_desc"), icon = "fa-solid fa-tablet-screen-button",
            readOnly = true, value = price > 0 and money(price) or lang:get("seller_free"),
        },
    }

    if shown.has then
        options[#options + 1] = {
            title = lang:get("seller_buy"), description = lang:get("seller_has_desc"), icon = "fa-solid fa-cart-shopping", disabled = true,
        }
    else
        options[#options + 1] = {
            title = lang:get("seller_buy"), description = lang:get(price > 0 and "seller_buy_desc" or "seller_buy_free_desc"),
            icon = "fa-solid fa-cart-shopping", arrow = true, onSelect = function() buy(shown) end,
        }
    end

    PN.open({ id = PAGE, title = lang:get("seller_title"), kick = lang:get("seller_kick"), icon = "fa-solid fa-tablet-screen-button" }, options)
end

local function open()
    if busy then return end

    busy = true

    local shown = view()

    busy = false

    if not shown then return failed() end
    if not shown.ok then return tell(shown) end

    page(shown)
end

local function drop()
    if ped and DoesEntityExist(ped) then
        gg.target.removeEntity(ped, OPTION)
        ClearPedTasksImmediately(ped)
        SetEntityAsMissionEntity(ped, false, true)
        DeletePed(ped)
    end

    ped, at = nil, nil
end

local function feetOf(spot)
    local feet = spot.z - 1.03
    local found, ground = GetGroundZFor_3dCoord(spot.x, spot.y, feet + 1.5, false)

    if found and math.abs(ground - feet) <= 0.5 then return ground end

    return feet
end

local function build(spot)
    local hash = nil

    for _, model in ipairs(S.models) do
        hash = P.load(model)

        if hash then break end
    end

    if not hash then return end

    if not TB.sellerOn() or not same(TB.sellerSpot(), spot) then
        SetModelAsNoLongerNeeded(hash)

        return
    end

    local entity = CreatePed(4, hash, spot.x, spot.y, feetOf(spot), spot.h, false, true)

    SetModelAsNoLongerNeeded(hash)

    if not entity or entity == 0 or not DoesEntityExist(entity) then return end

    SetEntityHeading(entity, spot.h)
    FreezeEntityPosition(entity, true)
    SetEntityInvincible(entity, true)
    SetBlockingOfNonTemporaryEvents(entity, true)
    SetPedCanRagdoll(entity, false)
    SetPedCanBeTargetted(entity, false)
    SetPedFleeAttributes(entity, 0, false)
    SetPedDiesWhenInjured(entity, false)
    TaskStartScenarioInPlace(entity, S.scenario, 0, true)

    ped, at = entity, spot

    gg.target.addEntity(entity, {
        distance = S.reach,
        options = {
            {
                name        = OPTION,
                label       = lang:get("seller_target"),
                icon        = "fa-solid fa-tablet-screen-button",
                canInteract = function() return not busy end,
                onSelect    = function() CreateThread(open) end,
            },
        },
    })
end

local function blipFor(spot)
    local want = TB.sellerOn() and TB.sellerBlip()

    if blip and (not want or not same(blipAt, spot)) then
        RemoveBlip(blip)
        blip, blipAt = nil, nil
    end

    if not want or blip then return end

    blip = AddBlipForCoord(spot.x + 0.0, spot.y + 0.0, spot.z + 0.0)
    blipAt = spot

    SetBlipSprite(blip, S.blip.sprite)
    SetBlipColour(blip, S.blip.colour)
    SetBlipScale(blip, S.blip.scale + 0.0)
    SetBlipAsShortRange(blip, true)
    BeginTextCommandSetBlipName("STRING")
    AddTextComponentSubstringPlayerName(lang:get("seller_blip"))
    EndTextCommandSetBlipName(blip)
end

local function look()
    local spot = TB.sellerSpot()

    blipFor(spot)

    if ped and not DoesEntityExist(ped) then ped, at = nil, nil end

    if not TB.sellerOn() then
        drop()

        return math.huge
    end

    if ped and not same(at, spot) then drop() end

    local here = casino.here()
    local away = #(vector2(here.x, here.y) - vector2(spot.x, spot.y))

    if not ped and away <= S.draw then build(spot) end
    if ped and away > S.keep then drop() end

    if ped then return 0 end

    return math.max(0.0, away - S.draw)
end

CreateThread(function()
    while true do
        local ok, gap = pcall(look)

        if not ok then gap = 0 end

        poked = false

        if type(gap) == "number" and gap > 0 then
            local from = casino.here()
            local half = gap / 2
            local untilAt = GetGameTimer() + FAR
            -- Far off it looks again once a fast car (FAR_SPEED) could have covered half the gap, every TICK at the
            -- soonest and STEP_MAX at the latest.
            local step = math.max(TICK, math.min(STEP_MAX, math.floor(half / FAR_SPEED * 1000.0)))

            repeat
                Wait(step)

                local now = casino.here()
                local dx, dy = now.x - from.x, now.y - from.y
            until poked or GetGameTimer() >= untilAt or dx * dx + dy * dy >= half * half
        else
            Wait(TICK * 2)
        end
    end
end)

settings.onChange(function(changed)
    for _, path in ipairs(type(changed) == "table" and changed or {}) do
        if type(path) == "string" and path:find("^settings%.owners%.tablet_") then poked = true end
    end
end)

AddEventHandler("onResourceStop", function(name)
    if name ~= GetCurrentResourceName() then return end

    drop()

    if blip then RemoveBlip(blip) end
end)

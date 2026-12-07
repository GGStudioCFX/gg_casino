casino = casino or {}

RegisterNetEvent("gg_casino:client:notice", function(data)
    if type(data) ~= "table" or type(data.text) ~= "string" then return end

    gg.display.notify({ msg = data.text, status = data.status or "info" })
end)

casino.me = casino.me or { staff = false }

RegisterNetEvent("gg_casino:me", function(me)
    if type(me) ~= "table" then return end

    casino.me = { staff = me.staff == true }
end)

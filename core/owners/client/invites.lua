local PN = casino.panel

local showing = nil

local function plain(text)
    return (tostring(text or ""):gsub("[%c<>%[%]%*_`#|~\\]", ""):sub(1, 64))
end

RegisterNetEvent("gg_casino:owners:invite", function(token, from, place, role, seconds)
    if showing ~= nil then return end

    showing = token

    local ok, yes = pcall(PN.confirm, {
        header = lang:get("owners_invite_title"),
        content = lang:get("owners_invite_ask", plain(from), plain(place), plain(role), tonumber(seconds) or 30),
        confirm = lang:get("owners_invite_accept"),
        cancel = lang:get("owners_invite_decline"),
        tag = token,
    })

    if showing ~= token then return end

    showing = nil
    TriggerServerEvent("gg_casino:owners:invited", token, ok and yes == true)
end)

RegisterNetEvent("gg_casino:owners:invite_gone", function(token)
    if showing ~= token then return end

    showing = nil
    PN.dismiss(token)
end)

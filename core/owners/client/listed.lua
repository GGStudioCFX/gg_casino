settings.rowAction("owners_listed_find", function(row, done)
    local ok, found, why, arg = pcall(gg.rpc.call, "owners:listed_find", type(row) == "table" and row.who or nil)

    if not ok then return done(false, lang:get("owners_listed_failed")) end
    if type(found) ~= "table" then return done(false, lang:get(why or "owners_listed_failed", arg)) end

    done(true, { who = found.who, name = found.name, license = found.license, license2 = found.license2 })
end)

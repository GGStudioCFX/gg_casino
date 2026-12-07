casino = casino or {}

if IsDuplicityVersion() then
    gg.rpc.handle("tables:who", { busy = false }, function(source)
        local id = functions and functions.Identifier and functions.Identifier(source)

        if not id then return "all" end

        return tostring(GetHashKey(id))
    end)
end

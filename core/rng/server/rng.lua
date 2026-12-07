casino = casino or {}

local R = {}
casino.rng = R

math.randomseed(os.time() ~ math.floor(os.clock() * 1000000) ~ (GetGameTimer() << 20))

local counter = 0

function R.roundId()
    counter = (counter + 1) % 0x10000

    return ("%x-%04x-%04x"):format(os.time(), counter, math.random(0, 0xffff))
end

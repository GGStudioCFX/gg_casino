casino = casino or {}

casino.office = casino.office or {}

local OF = casino.office

OF.MONITOR = {
    model  = "ex_prop_monitor_01_ex",
    target = "prop_ex_computer_screen",
    screen = { x = 0.0007, y = -0.0149, z = 0.3413, w = 0.809, h = 0.455, tilt = 5.0 },
}

OF.W, OF.H = 1280, 720

OF.REACH = 2.5
OF.SEE = 10.0

function OF.venueId(resource, seatName)
    return ("%s/%s"):format(resource, seatName)
end

' Milestone 2: the test screen is the whole app. The real home screen replaces it in milestone 3.
sub init()
    scanTask = m.top.findNode("scanTask")
    testScreen = m.top.findNode("testScreen")

    testScreen.scanTask = scanTask
    testScreen.setFocus(true)
    scanTask.control = "RUN"

    m.top.signalBeacon("AppLaunchComplete")
end sub

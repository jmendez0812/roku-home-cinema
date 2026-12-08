' Milestone 1: proves the app installs, draws, hears the remote and logs.
sub init()
    m.keyLabel = m.top.findNode("keyLabel")

    device = CreateObject("roDeviceInfo")
    os = device.GetOSVersion()
    ui = device.GetUIResolution()
    summary = "Model " + device.GetModel() + "  |  Roku OS " + os.major + "." + os.minor + "  |  Interface " + ui.name

    m.top.findNode("deviceLabel").text = summary
    print "[HomeCinema] Hello from the TV. "; summary

    m.top.setFocus(true)
    m.top.signalBeacon("AppLaunchComplete")
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    ' Back is left to Roku OS, which closes the app.
    if not press or key = "back" then return false

    m.keyLabel.text = "Remote works: " + key
    print "[HomeCinema] Key: "; key
    return true
end function

sub init()
    m.homeView = m.top.findNode("homeView")
    m.testScreen = m.top.findNode("testScreen")
    m.notice = m.top.findNode("notice")
    m.noticeText = m.top.findNode("noticeText")
    m.noticeTimer = m.top.findNode("noticeTimer")
    scanTask = m.top.findNode("scanTask")

    m.noticeTimer.observeField("fire", "hideNotice")
    m.homeView.observeField("selected", "onSelected")
    m.homeView.observeField("openSettings", "onOpenSettings")

    m.homeView.scanTask = scanTask
    m.testScreen.scanTask = scanTask
    m.homeView.setFocus(true)
    scanTask.control = "RUN"

    m.top.signalBeacon("AppLaunchComplete")
end sub

sub onOpenSettings()
    showTests(true)
end sub

sub onSelected(event as object)
    if event.getData().itemKind = "album"
        showNotice("Photo albums open in milestone 7")
    else
        showNotice("Playing from here arrives in milestone 4")
    end if
end sub

sub showNotice(text as string)
    m.noticeText.text = text
    m.notice.visible = true
    m.noticeTimer.control = "stop"
    m.noticeTimer.control = "start"
end sub

sub hideNotice()
    m.notice.visible = false
end sub

sub showTests(show as boolean)
    m.testScreen.visible = show
    m.homeView.visible = not show
    if show
        m.testScreen.setFocus(true)
    else
        m.homeView.setFocus(true)
    end if
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not press then return false
    if key = "options" and m.homeView.visible
        showTests(true)
        return true
    else if key = "back" and m.testScreen.visible
        showTests(false)
        return true
    end if
    ' Back on the home screen closes the app.
    return false
end function

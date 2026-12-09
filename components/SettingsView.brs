sub init()
    m.buttons = [m.top.findNode("scanButton"), m.top.findNode("testButton"), m.top.findNode("showButton")]
    m.showLabel = m.top.findNode("showLabel")
    m.index = 0
    m.isActive = false
    m.beforeMovie = ""
    m.top.findNode("versionLabel").text = "MENDEZ " + CreateObject("roAppInfo").GetVersion()
    showChoice()
end sub

sub setActive(isActive as boolean)
    m.isActive = isActive
    ' The saved settings arrive shortly after the app starts.
    if isActive and m.beforeMovie = "" then showChoice()
    updateButtons()
end sub

sub updateButtons()
    for i = 0 to m.buttons.Count() - 1
        m.buttons[i].isFocused = (m.isActive and m.index = i)
    end for
end sub

sub showChoice()
    choice = "off"
    task = m.top.stateTask
    if m.beforeMovie <> ""
        choice = m.beforeMovie
    else if task <> invalid and task.settings <> invalid and task.settings.beforeMovie <> invalid
        choice = task.settings.beforeMovie
    end if
    m.showLabel.text = BeforeMovieName(choice)
    if task <> invalid and task.settings <> invalid then m.beforeMovie = choice
end sub

sub changeShow()
    showChoice()
    m.beforeMovie = NextBeforeMovie(m.beforeMovie)
    m.showLabel.text = BeforeMovieName(m.beforeMovie)
    if m.top.stateTask <> invalid then m.top.stateTask.saveSetting = { name: "beforeMovie", value: m.beforeMovie }
end sub

function handleKey(key as string) as boolean
    if key = "up"
        if m.index > 0 then m.index = m.index - 1
    else if key = "down"
        if m.index < m.buttons.Count() - 1 then m.index = m.index + 1
    else if key = "OK"
        if m.index = 2
            changeShow()
        else
            name = "rescan"
            if m.index = 1 then name = "tests"
            m.top.action = { name: name }
        end if
    else
        return false
    end if
    updateButtons()
    return true
end function

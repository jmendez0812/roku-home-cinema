sub init()
    m.buttons = [m.top.findNode("scanButton"), m.top.findNode("testButton")]
    m.index = 0
    m.isActive = false
    m.top.findNode("versionLabel").text = "MENDEZ " + CreateObject("roAppInfo").GetVersion()
end sub

sub setActive(isActive as boolean)
    m.isActive = isActive
    updateButtons()
end sub

sub updateButtons()
    for i = 0 to m.buttons.Count() - 1
        m.buttons[i].isFocused = (m.isActive and m.index = i)
    end for
end sub

function handleKey(key as string) as boolean
    if key = "up"
        m.index = 0
    else if key = "down"
        m.index = 1
    else if key = "OK"
        name = "rescan"
        if m.index = 1 then name = "tests"
        m.top.action = { name: name }
    else
        return false
    end if
    updateButtons()
    return true
end function

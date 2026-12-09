sub init()
    m.parts = ["logoArc", "letter0", "letter1", "letter2", "letter3", "letter4", "letter5"]
    ' Colour of the light behind the letters and the one on the arc
    m.colours = { morning: "0xFFB45AFF", day: "0x3CBEFFFF", evening: "0xFF9A3CFF", night: "0x4A86FFFF" }
    m.show = invalid
end sub

' Style: "morning", "day", "evening" or "night"
sub playLogo(style as string)
    m.top.isDone = false
    m.top.findNode("logoGlow").blendColor = m.colours[style]
    m.top.findNode("logoLight").blendColor = m.colours[style]
    ' A moon paler than the arc it crosses
    if style = "night" then m.top.findNode("logoLight").blendColor = "0xDCE8FFFF"
    m.show = m.top.findNode(style + "Show")
    m.show.observeField("state", "onShowState")
    m.show.control = "start"
end sub

sub onShowState()
    if m.show.state = "stopped" then m.top.isDone = true
end sub

' Shows the whole logo at once.
sub finishLogo()
    if m.show <> invalid
        m.show.unobserveField("state")
        m.show.control = "stop"
    end if
    for each id in m.parts
        m.top.findNode(id).opacity = 1
    end for
    m.top.findNode("logoLight").opacity = 0
    m.top.isDone = true
end sub

' Stops and hides everything, ready to play again.
sub hideLogo()
    if m.show <> invalid
        m.show.unobserveField("state")
        m.show.control = "stop"
    end if
    for each id in m.parts
        m.top.findNode(id).opacity = 0
    end for
    m.top.findNode("logoLight").opacity = 0
    m.top.findNode("logoGlow").opacity = 0
    m.top.isDone = false
end sub

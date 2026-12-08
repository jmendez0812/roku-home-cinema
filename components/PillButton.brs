sub init()
    m.pill = m.top.findNode("pill")
    m.symbol = m.top.findNode("symbol")
    m.label = m.top.findNode("label")
    m.width = 240
    m.image = "button"
end sub

sub onText()
    m.label.text = m.top.text
    ' Centre the icon and the text together.
    x = (m.width - 42 - m.label.boundingRect().width) / 2
    m.symbol.translation = [x, 16]
    m.label.translation = [x + 42, 0]
end sub

sub onWide()
    m.width = 340
    m.image = "button_wide"
    m.pill.width = 376
    onFocused()
    onText()
end sub

sub onIcon()
    m.symbol.uri = "pkg:/images/icon_" + m.top.icon + ".png"
end sub

sub onFocused()
    if m.top.isFocused
        m.pill.uri = "pkg:/images/" + m.image + "_focus.png"
    else
        m.pill.uri = "pkg:/images/" + m.image + ".png"
    end if
end sub

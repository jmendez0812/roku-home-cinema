sub init()
    m.keyFocus = m.top.findNode("keyFocus")
    m.wideFocus = m.top.findNode("wideFocus")
    m.rows = [
        ["a", "b", "c", "d", "e", "f", "g", "h", "i", "j", "k", "l", "Space"]
        ["m", "n", "o", "p", "q", "r", "s", "t", "u", "v", "w", "x", "Delete"]
        ["y", "z", "0", "1", "2", "3", "4", "5", "6", "7", "8", "9", "Clear"]
    ]
    keys = m.top.findNode("keys")
    for row = 0 to 2
        for column = 0 to 12
            label = keys.createChild("Label")
            if column = 12
                label.text = m.rows[row][column]
                label.width = 200
                label.font = "font:SmallBoldSystemFont"
            else
                label.text = UCase(m.rows[row][column])
                label.width = 66
                label.font = "font:MediumBoldSystemFont"
            end if
            label.height = 66
            label.horizAlign = "center"
            label.vertAlign = "center"
            label.color = "0xD1D5DBFF"
            label.translation = [column * 84, row * 72]
        end for
    end for
    reset()
end sub

sub reset()
    m.row = 0
    m.column = 0
    update()
end sub

' Returns false when there is no key in that direction.
function moveFocus(key as string) as boolean
    if key = "left" and m.column > 0
        m.column = m.column - 1
    else if key = "right" and m.column < 12
        m.column = m.column + 1
    else if key = "up" and m.row > 0
        m.row = m.row - 1
    else if key = "down" and m.row < 2
        m.row = m.row + 1
    else
        return false
    end if
    update()
    return true
end function

sub update()
    m.top.focusedKey = m.rows[m.row][m.column]
    m.keyFocus.visible = (m.top.isActive and m.column < 12)
    m.wideFocus.visible = (m.top.isActive and m.column = 12)
    place = [m.column * 84 - 18, m.row * 72 - 18]
    m.keyFocus.translation = place
    m.wideFocus.translation = place
end sub

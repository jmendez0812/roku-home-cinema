sub init()
    m.headingLabel = m.top.getChild(0)
    m.countLabel = m.top.getChild(1)
    m.highlight = m.top.getChild(2)
    m.check = m.top.getChild(3)
    m.rows = []
    for i = 0 to 7
        row = m.top.getChild(4).createChild("Label")
        row.translation = [0, i * 56]
        row.width = 460
        row.height = 56
        row.vertAlign = "center"
        row.font = "font:SmallSystemFont"
        m.rows.Push(row)
    end for
    m.names = []
    m.checked = -1
    m.first = 0
end sub

sub onHeading()
    m.headingLabel.text = m.top.heading
end sub

sub setNames(names as object, checked as integer)
    m.names = names
    m.checked = checked
    m.first = 0
    m.top.index = 0
    if checked > 0 then m.top.index = checked
    draw()
end sub

sub moveBy(change as integer)
    index = m.top.index + change
    if index < 0 or index >= m.names.Count() then return
    m.top.index = index
    draw()
end sub

sub draw()
    if m.top.index < m.first then m.first = m.top.index
    if m.top.index > m.first + 7 then m.first = m.top.index - 7

    for i = 0 to 7
        row = m.rows[i]
        place = m.first + i
        row.visible = (place < m.names.Count())
        if row.visible
            row.text = m.names[place]
            row.color = "0x9CA3AFFF"
            if place = m.checked or (m.top.isActive and place = m.top.index) then row.color = "0xFFFFFFFF"
        end if
    end for
    m.countLabel.text = ""
    if m.names.Count() > 8 then m.countLabel.text = (m.top.index + 1).ToStr() + " of " + m.names.Count().ToStr()
    m.highlight.visible = m.top.isActive
    m.highlight.translation = [-18, 56 + (m.top.index - m.first) * 56]
    m.check.visible = (m.checked >= m.first and m.checked <= m.first + 7)
    m.check.translation = [20, 86 + (m.checked - m.first) * 56]
end sub

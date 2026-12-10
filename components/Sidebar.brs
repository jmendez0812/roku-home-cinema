sub init()
    m.currentPill = m.top.findNode("currentPill")
    m.focusPill = m.top.findNode("focusPill")
    m.icons = []
    m.labels = []
    entries = m.top.findNode("entries")
    for each entry in [["home", "Home"], ["search", "Search"], ["movies", "Movies"], ["tv", "TV Shows"], ["library", "Library"], ["roulette", "Roulette"], ["collection", "Collection"], ["settings", "Settings"]]
        y = 231 + m.icons.Count() * 72
        icon = entries.createChild("Poster")
        icon.uri = "pkg:/images/icon_" + entry[0] + ".png"
        icon.width = 32
        icon.height = 32
        icon.translation = [38, y + 17]
        m.icons.Push(icon)

        label = entries.createChild("Label")
        label.font = "font:SmallestBoldSystemFont"
        label.text = entry[1]
        label.height = 66
        label.vertAlign = "center"
        label.translation = [84, y]
        m.labels.Push(label)
    end for
    update()
end sub

sub update()
    ' Only one entry is ever bright. The open screen's entry is dim while another is highlighted.
    m.focusPill.visible = m.top.isActive
    m.focusPill.translation = [2, 213 + m.top.index * 72]
    m.currentPill.visible = (not m.top.isActive or m.top.index <> m.top.current)
    m.currentPill.translation = [2, 213 + m.top.current * 72]
    for i = 0 to m.labels.Count() - 1
        colour = "0x9CA3AFFF"
        if i = m.top.current or (m.top.isActive and i = m.top.index) then colour = "0xFFFFFFFF"
        m.labels[i].color = colour
        m.icons[i].blendColor = colour
    end for
end sub

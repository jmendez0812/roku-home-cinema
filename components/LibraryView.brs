sub init()
    m.rows = m.top.findNode("rows")
    m.emptyLabel = m.top.findNode("emptyLabel")
    m.name = ""
end sub

' name is "Movies", "TV Shows" or "Library". Opening the same one again, after a scan, keeps your place.
sub openSection(name as string, library as object)
    keepPlace = (name = m.name)
    m.name = name
    rows = []
    for i = 0 to library.getChildCount() - 1
        section = library.getChild(i)
        title = SectionTitle(section.title)
        items = section.getChild(0)
        if name = "Library"
            AddGridRows(rows, title, section.tileStyle, items, items.getChildCount())
        else if name = title
            AddGridRows(rows, "", section.tileStyle, items, items.getChildCount())
        end if
    end for

    m.rows.title = name
    m.rows.callFunc("setRows", rows, keepPlace)
    m.emptyLabel.visible = (rows.Count() = 0)
    if name = "TV Shows"
        m.emptyLabel.text = "No shows found. Put episodes in a folder called TV Series on your drive, or include S01E02 in their names."
    else
        m.emptyLabel.text = "No movies found. Put them in a folder called Movies on your drive."
    end if
end sub

sub setActive(isActive as boolean)
    m.rows.callFunc("setActive", isActive)
end sub

function handleKey(key as string) as boolean
    if key = "OK" or key = "play" or key = "options"
        item = m.rows.callFunc("focusedItem")
        if item = invalid then return true
        name = "details"
        if key = "play" then name = "play"
        if item.itemKind = "album" then name = "album"
        m.top.action = { name: name, item: item }
        return true
    end if
    return m.rows.callFunc("handleKey", key)
end function

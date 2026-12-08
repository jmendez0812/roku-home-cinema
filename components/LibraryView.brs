sub init()
    for each id in ["rows", "emptyLabel", "bar", "sortButton", "filterButton"]
        m[id] = m.top.findNode(id)
    end for
    m.name = ""
    m.library = invalid
    m.entries = {}
    m.isActive = false
    m.hasTitles = false
    ' The part the remote controls: "bar" or "rows"
    m.area = "rows"
    m.buttonIndex = 0
    m.orders = []
    m.order = ""
    m.filters = []
    m.filter = "Everything"
    m.rows.observeField("rowIndex", "onRowIndex")
end sub

' name is "Movies", "TV Shows" or "Library". Opening the same one again, after a scan, keeps your place.
sub openSection(name as string, library as object, entries as object)
    keepPlace = (name = m.name)
    m.name = name
    m.library = library
    m.entries = entries
    if not keepPlace
        m.area = "rows"
        m.buttonIndex = 0
        m.filter = "Everything"
        m.orders = ["A to Z", "Recently added", "Newest first"]
        ' In Library, family videos and photos are normally kept by folder.
        if name = "Library" then m.orders = ["Standard", "A to Z", "Recently added", "Newest first"]
        m.order = m.orders[0]
    end if
    buildRows(keepPlace)
end sub

' After watching something, or when details were read from the files.
sub refresh(entries as object)
    m.entries = entries
    if m.library <> invalid then buildRows(true)
end sub

sub buildRows(keepPlace as boolean)
    sections = []
    all = []
    for i = 0 to m.library.getChildCount() - 1
        section = m.library.getChild(i)
        title = SectionTitle(section.title)
        if m.name = "Library" or m.name = title
            items = section.getChild(0).getChildren(-1, 0)
            if m.name <> "Library" then title = ""
            sections.Push({ title: title, style: section.tileStyle, items: items })
            all.Append(items)
        end if
    end for

    m.filters = FilterNames(all, m.entries)
    if indexOf(m.filters, m.filter) < 0 then m.filter = "Everything"
    rows = []
    for each section in sections
        AddGridRows(rows, section.title, section.style, SortTitles(FilterTitles(section.items, m.filter, m.entries), m.order))
    end for

    m.rows.title = m.name
    m.rows.callFunc("setRows", rows, keepPlace)
    m.sortButton.text = m.order
    m.filterButton.text = m.filter
    m.filterButton.visible = (m.filters.Count() > 1)
    if not m.filterButton.visible then m.buttonIndex = 0
    m.hasTitles = (rows.Count() > 0)
    if not m.hasTitles then m.area = "rows"
    onRowIndex()
    showFocus()

    m.emptyLabel.visible = not m.hasTitles
    if m.name = "TV Shows"
        m.emptyLabel.text = "No shows found. Put episodes in a folder called TV Series on your drive, or include S01E02 in their names."
    else
        m.emptyLabel.text = "No movies found. Put them in a folder called Movies on your drive."
    end if
end sub

function indexOf(list as object, value as string) as integer
    for i = 0 to list.Count() - 1
        if list[i] = value then return i
    end for
    return -1
end function

' The buttons scroll away with the title.
sub onRowIndex()
    m.bar.visible = (m.hasTitles and m.rows.rowIndex = 0)
end sub

sub setActive(isActive as boolean)
    m.isActive = isActive
    showFocus()
end sub

sub showFocus()
    isBar = (m.isActive and m.area = "bar")
    m.sortButton.isFocused = (isBar and m.buttonIndex = 0)
    m.filterButton.isFocused = (isBar and m.buttonIndex = 1)
    m.rows.callFunc("setActive", (m.isActive and m.area = "rows"))
end sub

function focusedCard() as object
    return m.rows.callFunc("focusedCard")
end function

function handleKey(key as string) as boolean
    if m.area = "bar" then return handleBarKey(key)
    if key = "OK" or key = "play" or key = "options"
        item = m.rows.callFunc("focusedItem")
        if item = invalid then return true
        name = "details"
        if key = "play" then name = "play"
        if item.itemKind = "album" then name = "album"
        m.top.action = { name: name, item: item }
        return true
    end if
    if m.rows.callFunc("handleKey", key) then return true
    if key <> "up" or not m.hasTitles then return false
    m.area = "bar"
    showFocus()
    return true
end function

function handleBarKey(key as string) as boolean
    if key = "down"
        m.area = "rows"
    else if key = "right"
        if m.filterButton.visible then m.buttonIndex = 1
    else if key = "left"
        if m.buttonIndex = 0 then return false
        m.buttonIndex = 0
    else if key = "OK"
        ' Each press goes to the next choice.
        if m.buttonIndex = 0
            m.order = m.orders[(indexOf(m.orders, m.order) + 1) mod m.orders.Count()]
        else
            m.filter = m.filters[(indexOf(m.filters, m.filter) + 1) mod m.filters.Count()]
        end if
        buildRows(false)
    else
        return (key <> "back")
    end if
    showFocus()
    return true
end function

sub init()
    m.board = m.top.findNode("board")
    m.rows = m.top.findNode("rows")
    m.hintLabel = m.top.findNode("hintLabel")
    m.query = ""
    m.isActive = false
    m.hasResults = false
    ' The part the remote controls: "board" or "rows"
    m.area = "board"
    m.posters = []
    m.wides = []
    m.rows.observeField("rowIndex", "onRowIndex")
end sub

sub openSearch(library as object)
    m.query = ""
    m.area = "board"
    m.board.callFunc("reset")
    setLibrary(library)
end sub

' After a new scan, what was typed stays.
sub setLibrary(library as object)
    m.posters = []
    m.wides = []
    for i = 0 to library.getChildCount() - 1
        section = library.getChild(i)
        items = section.getChild(0).getChildren(-1, 0)
        if section.tileStyle = "poster"
            m.posters.Append(items)
        else
            m.wides.Append(items)
        end if
    end for
    showResults(true)
end sub

sub showResults(keepPlace as boolean)
    rows = []
    AddGridRows(rows, "Movies and shows", "poster", FindTitles(m.posters, m.query))
    AddGridRows(rows, "Videos and photos", "wide", FindTitles(m.wides, m.query))
    m.rows.callFunc("setRows", rows, keepPlace)

    m.hasResults = (rows.Count() > 0)
    if not m.hasResults then m.area = "board"
    if m.query = ""
        m.rows.title = "Search"
    else
        m.rows.title = UCase(m.query) + "_"
    end if
    m.hintLabel.visible = not m.hasResults
    if m.query = ""
        m.hintLabel.text = "Choose letters to find a title. The first few letters of any word are enough."
    else
        m.hintLabel.text = "Nothing found. Try fewer letters."
    end if
    showFocus()
end sub

sub setActive(isActive as boolean)
    m.isActive = isActive
    showFocus()
end sub

sub showFocus()
    m.board.isActive = (m.isActive and m.area = "board")
    m.rows.callFunc("setActive", (m.isActive and m.area = "rows"))
end sub

' The keyboard makes way for the rows once they scroll up.
sub onRowIndex()
    m.board.visible = (m.rows.rowIndex = 0)
end sub

function focusedCard() as object
    return m.rows.callFunc("focusedCard")
end function

function handleKey(key as string) as boolean
    if m.area = "board"
        if key = "OK"
            pressKey(m.board.focusedKey)
        else if key = "replay"
            pressKey("Delete")
        else if not m.board.callFunc("moveFocus", key)
            if key = "down" and m.hasResults then setArea("rows")
            return (key <> "left" and key <> "back")
        end if
        return true
    end if

    if key = "back"
        m.rows.callFunc("goToTop")
        setArea("board")
    else if key = "OK" or key = "play" or key = "options"
        item = m.rows.callFunc("focusedItem")
        name = "details"
        if key = "play" then name = "play"
        if item.itemKind = "album" then name = "album"
        m.top.action = { name: name, item: item }
    else if not m.rows.callFunc("handleKey", key)
        if key <> "up" then return false
        setArea("board")
    end if
    return true
end function

sub setArea(area as string)
    m.area = area
    showFocus()
end sub

sub pressKey(name as string)
    old = m.query
    if name = "Delete"
        if old <> "" then m.query = Left(old, Len(old) - 1)
    else if name = "Clear"
        m.query = ""
    else if Len(old) < 24
        if name <> "Space"
            m.query = old + name
        else if old <> "" and Right(old, 1) <> " "
            m.query = old + " "
        end if
    end if
    if m.query <> old then showResults(false)
end sub

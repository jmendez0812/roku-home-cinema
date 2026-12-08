sub init()
    m.page = m.top.findNode("page")
    m.scroll = m.top.findNode("scroll")
    m.scrollPath = m.top.findNode("scrollPath")
    m.prepareTimer = m.top.findNode("prepareTimer")
    m.prepareTimer.observeField("fire", "prepareRows")
    m.rows = []
    m.index = 0
    m.isActive = false
    ' Six row nodes are reused: the highlighted row, two above and three below.
    m.nodes = []
    m.shown = []
end sub

' Grid rows after the first have no title, so those are recognised by position.
function rowKey(row as object, index as integer) as string
    if row.title <> "" then return row.title
    return "#" + index.ToStr()
end function

' Replaces everything. Unless asked to start at the top, stays on the same row and card where possible.
sub setRows(rows as object, keepPlace as boolean)
    oldRows = {}
    oldKey = ""
    if keepPlace
        for i = 0 to m.rows.Count() - 1
            oldRows[rowKey(m.rows[i], i)] = m.rows[i]
        end for
        if m.rows.Count() > 0 then oldKey = rowKey(m.rows[m.index], m.index)
    end if

    m.rows = rows
    m.index = 0
    PlaceRows(m.rows, m.top.startY, m.top.gap)
    for i = 0 to m.rows.Count() - 1
        row = m.rows[i]
        row.first = 0
        row.column = 0
        key = rowKey(row, i)
        if key = oldKey then m.index = i
        old = oldRows[key]
        ' The video watched last moves to the front of Continue Watching, so that row starts over.
        if old <> invalid and not row.isStarted and old.column < row.count
            row.column = old.column
            row.first = old.first
        end if
    end for

    for i = 0 to m.nodes.Count() - 1
        m.shown[i] = -1
        m.nodes[i].visible = false
    end for
    update(false)
end sub

sub setActive(isActive as boolean)
    if m.isActive = isActive then return
    m.isActive = isActive
    showColumn(m.index)
end sub

' Returns false when the press should leave the rows: Left from the first card, or Up from the first row.
function handleKey(key as string) as boolean
    row = m.rows[m.index]
    if row = invalid then return false

    if key = "left"
        if row.column = 0 then return false
        moveColumn(row.column - 1)
    else if key = "right"
        if row.column < row.count - 1 then moveColumn(row.column + 1)
    else if key = "up"
        if m.index = 0 then return false
        moveRow(m.index - 1)
    else if key = "down"
        if m.index < m.rows.Count() - 1 then moveRow(m.index + 1)
    else
        return false
    end if
    return true
end function

sub moveColumn(column as integer)
    row = m.rows[m.index]
    row.column = column
    row.first = FirstVisible(row.first, column, CardSize(row.style).visible)
    showColumn(m.index)
end sub

sub moveRow(index as integer)
    old = m.rows[m.index]
    row = m.rows[index]
    row.column = NearestColumn(old.style, old.column - old.first, row.style, row.first, row.count)
    oldIndex = m.index
    m.index = index
    showColumn(oldIndex)
    update(true)
end sub

sub goToTop()
    if m.rows.Count() = 0 then return
    oldIndex = m.index
    m.index = 0
    showColumn(oldIndex)
    update(false)
end sub

function focusedItem() as object
    row = m.rows[m.index]
    if row = invalid then return invalid
    return RowItem(row, row.column)
end function

' The highlighted card and where it is on screen, or invalid.
function focusedCard() as object
    row = m.rows[m.index]
    if row = invalid or not m.isActive then return invalid
    size = CardSize(row.style)
    return {
        item: RowItem(row, row.column), isStarted: row.isStarted
        centreX: 302 + (row.column - row.first) * size.stride + size.width / 2
        centreY: row.cardTop + scrollTarget()[1] + size.height / 2
    }
end function

function focusedRowIsStarted() as boolean
    row = m.rows[m.index]
    return row <> invalid and row.isStarted
end function

sub showColumn(index as integer)
    row = m.rows[index]
    slot = index mod 6
    if row = invalid or slot >= m.nodes.Count() or m.shown[slot] <> index then return
    m.nodes[slot].callFunc("moveTo", row.first, highlightFor(index), true)
end sub

function highlightFor(index as integer) as integer
    if m.isActive and index = m.index then return m.rows[index].column
    return -1
end function

' Scrolls to the highlighted row. Only rows that will be on screen are filled now, so the movement starts
' at once. Their neighbours follow when it has finished.
sub update(isAnimated as boolean)
    target = scrollTarget()
    fillRows(-target[1], 1080 - target[1])
    showColumn(m.index)
    m.prepareTimer.control = "stop"
    m.prepareTimer.control = "start"

    m.scroll.control = "stop"
    if isAnimated and SlideSeconds() > 0
        m.scroll.duration = SlideSeconds()
        m.scrollPath.keyValue = [m.page.translation, target]
        m.scroll.control = "start"
    else
        m.page.translation = target
    end if
    ' Rows that are off the screen are switched off, so the TV has less to go through for each picture.
    if SlideSeconds() = 0
        for i = 0 to m.nodes.Count() - 1
            m.nodes[i].visible = isOnScreen(m.shown[i], -target[1])
        end for
    end if
    if m.top.rowIndex <> m.index then m.top.rowIndex = m.index
end sub

function scrollTarget() as object
    ' The first page never scrolls the wrong way.
    if m.index = 0 or m.rows[m.index].cardTop <= m.top.anchorY then return [0, 0]
    return [0, m.top.anchorY - m.rows[m.index].cardTop]
end function

function isOnScreen(index as integer, top as float) as boolean
    if index < 0 or index >= m.rows.Count() then return false
    row = m.rows[index]
    return row.top < top + 1080 and row.cardTop + CardSize(row.style).height > top
end function

sub prepareRows()
    top = -scrollTarget()[1]
    fillRows(top - 800, top + 1400)
end sub

' Fills the rows between two heights on the page, unless they already are.
sub fillRows(top as float, bottom as float)
    for i = m.index - 2 to m.index + 3
        if i >= 0 and i < m.rows.Count()
            row = m.rows[i]
            if row.top < bottom and row.cardTop + CardSize(row.style).height > top then fillRow(i)
        end if
    end for
end sub

sub fillRow(index as integer)
    slot = index mod 6
    while m.nodes.Count() <= slot
        m.nodes.Push(m.page.createChild("MediaRow"))
        m.shown.Push(-1)
    end while
    if m.shown[slot] = index then return
    m.shown[slot] = index
    row = m.rows[index]
    m.nodes[slot].translation = [0, row.top]
    m.nodes[slot].callFunc("showRow", row, row.first, highlightFor(index))
    m.nodes[slot].visible = (SlideSeconds() > 0 or isOnScreen(index, -scrollTarget()[1]))
end sub

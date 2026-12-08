sub init()
    m.browse = m.top.findNode("browse")
    m.message = m.top.findNode("message")
    m.messageTitle = m.top.findNode("messageTitle")
    m.messageText = m.top.findNode("messageText")
    m.scanLabel = m.top.findNode("scanLabel")
    m.titleLabel = m.top.findNode("titleLabel")
    m.metaLabel = m.top.findNode("metaLabel")
    m.descriptionLabel = m.top.findNode("descriptionLabel")
    m.backdrop = m.top.findNode("backdrop")
    m.backdropFade = m.top.findNode("backdropFade")
    m.backdropDelay = m.top.findNode("backdropDelay")
    m.rows = m.top.findNode("rows")
    m.focusedItem = invalid

    m.rows.observeField("rowItemFocused", "onItemFocused")
    m.rows.observeField("rowItemSelected", "onItemSelected")
    m.backdropDelay.observeField("fire", "loadBackdrop")
    m.backdrop.observeField("loadStatus", "onBackdropStatus")
    m.top.observeField("focusedChild", "onFocusChanged")

    showMessage("Home Cinema", "Looking for your drive")
end sub

sub onScanTask()
    m.top.scanTask.observeField("status", "onScanStatus")
    m.top.scanTask.observeField("library", "onLibrary")
end sub

sub onScanStatus(event as object)
    status = event.getData()
    if status.state = "waiting"
        m.rows.content = invalid
        m.focusedItem = invalid
        showMessage("Connect your drive", "Plug your SSD into the TV's USB port. This screen continues by itself.")
    else if status.state = "scanning"
        text = "Scanning your drive"
        if status.totals <> invalid then text = text + ": " + status.totals.videos.ToStr() + " videos, " + status.totals.photos.ToStr() + " photos"
        ' Rows from an earlier scan stay usable while a new one runs.
        if m.browse.visible
            m.scanLabel.text = text
        else
            showMessage("Home Cinema", text)
        end if
    else
        m.scanLabel.text = "Press * for SSD tests"
    end if
end sub

sub onLibrary(event as object)
    library = event.getData()
    if library = invalid or library.getChildCount() = 0
        showMessage("Nothing to show yet", "No supported videos or photos were found on this drive.")
        return
    end if

    ' Posters are tall; family videos and albums are wide.
    sizes = []
    heights = []
    for i = 0 to library.getChildCount() - 1
        if library.getChild(i).tileStyle = "poster"
            sizes.Push([200, 300])
            heights.Push(356)
        else
            sizes.Push([360, 203])
            heights.Push(259)
        end if
    end for
    m.rows.rowItemSize = sizes
    m.rows.rowHeights = heights
    m.rows.content = library

    m.message.visible = false
    m.browse.visible = true
    if m.top.isInFocusChain() then m.rows.setFocus(true)
end sub

sub showMessage(title as string, text as string)
    m.messageTitle.text = title
    m.messageText.text = text
    m.message.visible = true
    m.browse.visible = false
    ' Keeps the remote working while there are no rows to focus.
    if m.rows.isInFocusChain() then m.top.setFocus(true)
end sub

sub onFocusChanged()
    if m.top.hasFocus() and m.browse.visible then m.rows.setFocus(true)
end sub

function itemAt(position as object) as object
    if m.rows.content = invalid or position = invalid or position.Count() < 2 then return invalid
    row = m.rows.content.getChild(position[0])
    if row = invalid then return invalid
    return row.getChild(position[1])
end function

sub onItemFocused()
    item = itemAt(m.rows.rowItemFocused)
    if item = invalid then return
    m.focusedItem = item

    parts = []
    if item.releaseYear > 0 then parts.Push(item.releaseYear.ToStr())
    if item.qualityText <> "" then parts.Push(item.qualityText)
    if item.captionText <> "" then parts.Push(item.captionText)

    m.titleLabel.text = item.title
    m.metaLabel.text = parts.Join("    ")
    m.descriptionLabel.text = item.description

    ' Place the lines under the title, whether it takes one line or two.
    below = 170 + m.titleLabel.boundingRect().height + 16
    m.metaLabel.translation = [120, below]
    m.descriptionLabel.translation = [120, below + 54]

    m.backdropDelay.control = "stop"
    m.backdropDelay.control = "start"
end sub

sub loadBackdrop()
    if m.focusedItem = invalid or m.backdrop.uri = m.focusedItem.backdropPath then return
    m.backdropFade.control = "stop"
    m.backdrop.opacity = 0
    m.backdrop.uri = m.focusedItem.backdropPath
end sub

sub onBackdropStatus()
    if m.backdrop.loadStatus = "ready" then m.backdropFade.control = "start"
end sub

sub onItemSelected()
    item = itemAt(m.rows.rowItemSelected)
    if item <> invalid then m.top.selected = item
end sub

sub init()
    for each id in ["browse", "message", "messageTitle", "messageText", "statusLabel", "titleLabel", "metaLabel", "descriptionLabel", "rowLabel", "heroPicture", "heroFade", "heroDelay", "tabDelay", "rows", "recent", "railRing", "tabActive", "tabFocus", "tabLabels"]
        m[id] = m.top.findNode(id)
    end for
    m.library = invalid
    m.heroItem = invalid
    m.heroArt = ""
    m.tabIndex = 0
    m.shownTab = -1
    m.railIndex = 0
    m.statusText = ""
    ' The part of the screen the remote controls: "rows", "tabs", "recent" or "rail"
    m.area = "rows"

    m.rows.observeField("rowItemFocused", "onRowItemFocused")
    m.rows.observeField("rowItemSelected", "onRowItemSelected")
    m.recent.observeField("itemFocused", "onRecentFocused")
    m.recent.observeField("itemSelected", "onRecentSelected")
    m.heroDelay.observeField("fire", "loadHero")
    m.tabDelay.observeField("fire", "showTab")
    m.heroPicture.observeField("loadStatus", "onHeroStatus")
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
        clearLibrary()
        showMessage("Connect your drive", "Plug your SSD into the TV's USB port. This screen continues by itself.")
        return
    end if

    text = ""
    if status.totals <> invalid then text = status.totals.videos.ToStr() + " videos, " + status.totals.photos.ToStr() + " photos"
    if status.state = "scanning"
        ' Tiles from an earlier scan stay usable while a new one runs.
        m.statusText = "Scanning your drive"
        if not m.browse.visible
            if text <> "" then text = ": " + text
            showMessage("Home Cinema", m.statusText + text)
        end if
    else
        m.statusText = text
    end if
    updateStatus()
end sub

sub clearLibrary()
    m.heroDelay.control = "stop"
    m.tabDelay.control = "stop"
    m.library = invalid
    m.heroItem = invalid
    m.rows.content = invalid
    m.recent.content = invalid
    m.heroPicture.uri = ""
end sub

sub onLibrary(event as object)
    library = event.getData()
    if library = invalid or library.getChildCount() = 0
        clearLibrary()
        showMessage("Nothing to show yet", "No supported videos or photos were found on this drive.")
        return
    end if

    ' After a rescan, stay on the same tab if it still exists.
    previous = ""
    if m.library <> invalid then previous = m.library.getChild(m.tabIndex).title
    m.library = library
    m.tabIndex = 0
    for i = 0 to library.getChildCount() - 1
        if library.getChild(i).title = previous then m.tabIndex = i
    end for

    m.recent.content = m.top.scanTask.recent
    if m.area = "recent" and not hasRecent() then m.area = "rows"
    buildTabs()
    m.shownTab = -1
    showTab()

    m.message.visible = false
    m.browse.visible = true
    if m.top.isInFocusChain() then focusArea(m.area)
end sub

function hasRecent() as boolean
    return m.recent.content <> invalid and m.recent.content.getChildCount() > 0
end function

sub showMessage(title as string, text as string)
    m.messageTitle.text = title
    m.messageText.text = text
    m.message.visible = true
    m.browse.visible = false
    ' Keeps the remote working while there are no tiles to focus.
    if m.top.isInFocusChain() and not m.top.hasFocus() then m.top.setFocus(true)
end sub

' ---- Tabs ----

sub buildTabs()
    m.tabLabels.removeChildrenIndex(m.tabLabels.getChildCount(), 0)
    m.tabWidth = 1192 / m.library.getChildCount()
    for i = 0 to m.library.getChildCount() - 1
        label = m.tabLabels.createChild("Label")
        label.font = "font:SmallBoldSystemFont"
        label.width = m.tabWidth
        label.height = 76
        label.horizAlign = "center"
        label.vertAlign = "center"
        label.translation = [12 + i * m.tabWidth, 0]
        label.text = m.library.getChild(i).title
    end for
    markTab()
end sub

sub markTab()
    position = [12 + m.tabIndex * m.tabWidth + (m.tabWidth - 220) / 2, 10]
    m.tabActive.translation = position
    m.tabFocus.translation = position
    for i = 0 to m.tabLabels.getChildCount() - 1
        if i = m.tabIndex
            m.tabLabels.getChild(i).color = "0xFFFFFFFF"
        else
            m.tabLabels.getChild(i).color = "0xB5B0D0FF"
        end if
    end for
end sub

sub showTab()
    if m.library = invalid or m.shownTab = m.tabIndex then return
    m.shownTab = m.tabIndex
    section = m.library.getChild(m.tabIndex)
    m.rowLabel.text = section.getChild(0).title

    ' Posters are tall. Family videos and albums are wide cards with their name underneath.
    m.rows.content = invalid
    if section.tileStyle = "poster"
        m.rows.rowItemSize = [[210, 315]]
        m.rows.rowItemSpacing = [[25, 0]]
    else
        m.rows.rowItemSize = [[368, 315]]
        m.rows.rowItemSpacing = [[24, 0]]
    end if
    m.rows.content = section
    if m.area <> "recent" then showHero(section.getChild(0).getChild(0))
end sub

' ---- Focus ----

sub onFocusChanged()
    if m.top.hasFocus() and m.browse.visible then focusArea(m.area)
end sub

sub focusArea(area as string)
    m.area = area
    m.tabFocus.visible = (area = "tabs")
    m.railRing.visible = (area = "rail")
    m.railRing.translation = [46, 466 + m.railIndex * 100]
    updateStatus()

    if area = "rows"
        ' Finish a tab change that is still waiting, so OK can't open a tile from the old tab.
        m.tabDelay.control = "stop"
        showTab()
        m.rows.setFocus(true)
        showHero(itemAt(m.rows.rowItemFocused))
    else if area = "recent"
        m.recent.setFocus(true)
        onRecentFocused()
    else if not m.top.hasFocus()
        m.top.setFocus(true)
    end if
end sub

' The icons have no names, so the top right panel says what the focused one does.
sub updateStatus()
    if m.area <> "rail"
        m.statusLabel.text = m.statusText
    else if m.railIndex = 0
        m.statusLabel.text = "Scan the drive again"
    else
        m.statusLabel.text = "SSD tests"
    end if
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not press or not m.browse.visible then return false

    if m.area = "rows"
        if key = "up" then return moveTo("tabs")
        if key = "left" then return moveTo("rail")
        if key = "right" and hasRecent() then return moveTo("recent")
    else if m.area = "recent"
        if key = "left" then return moveTo("rows")
        if key = "up" then return moveTo("tabs")
    else if m.area = "tabs"
        if key = "down" or key = "OK" then return moveTo("rows")
        if key = "left"
            if m.tabIndex = 0 then return moveTo("rail")
            return moveTab(-1)
        else if key = "right"
            if m.tabIndex < m.library.getChildCount() - 1 then return moveTab(1)
            if hasRecent() then return moveTo("recent")
        end if
    else
        if key = "right" then return moveTo("rows")
        if key = "up" or key = "down"
            m.railIndex = 0
            if key = "down" then m.railIndex = 1
            return moveTo("rail")
        else if key = "OK"
            if m.railIndex = 0
                m.top.scanTask.rescan = true
                return moveTo("rows")
            end if
            m.top.openSettings = true
            return true
        end if
    end if
    return false
end function

function moveTo(area as string) as boolean
    focusArea(area)
    return true
end function

function moveTab(change as integer) as boolean
    m.tabIndex = m.tabIndex + change
    markTab()
    m.tabDelay.control = "stop"
    m.tabDelay.control = "start"
    return true
end function

' ---- Tiles ----

function itemAt(position as object) as object
    if m.rows.content = invalid then return invalid
    row = m.rows.content.getChild(0)
    if row = invalid then return invalid
    if position = invalid or position.Count() < 2 or position[1] < 0 then return row.getChild(0)
    return row.getChild(position[1])
end function

sub onRowItemFocused()
    if m.area <> "recent" then showHero(itemAt(m.rows.rowItemFocused))
end sub

sub onRowItemSelected()
    item = itemAt(m.rows.rowItemSelected)
    if item <> invalid then m.top.selected = item
end sub

sub onRecentFocused()
    if m.area <> "recent" or not hasRecent() then return
    index = m.recent.itemFocused
    if index < 0 then index = 0
    showHero(m.recent.content.getChild(index))
end sub

sub onRecentSelected()
    if not hasRecent() then return
    item = m.recent.content.getChild(m.recent.itemSelected)
    if item <> invalid then m.top.selected = item
end sub

' ---- The large card ----

sub showHero(item as object)
    if item = invalid then return
    if m.heroItem <> invalid and m.heroItem.isSameNode(item) then return
    m.heroItem = item

    parts = []
    if item.releaseYear > 0 then parts.Push(item.releaseYear.ToStr())
    if item.qualityText <> "" then parts.Push(item.qualityText)
    if item.captionText <> "" then parts.Push(item.captionText)
    m.metaLabel.text = parts.Join("   ")
    m.titleLabel.text = item.title
    m.descriptionLabel.text = item.description
    ' The title can take one line or two.
    m.descriptionLabel.translation = [192, 246 + m.titleLabel.boundingRect().height + 16]

    m.heroDelay.control = "stop"
    m.heroDelay.control = "start"
end sub

sub loadHero()
    item = m.heroItem
    if item = invalid then return
    m.heroArt = "pkg:/images/art" + item.artNumber.ToStr() + ".jpg"
    path = item.backdropPath
    if path = "" then path = item.posterPath
    if path = "" then path = m.heroArt
    setHeroPicture(path)
end sub

sub setHeroPicture(path as string)
    if m.heroPicture.uri = path then return
    m.heroFade.control = "stop"
    m.heroPicture.opacity = 0
    m.heroPicture.uri = path
    ' A picture still in memory can be ready at once, without a status change.
    if m.heroPicture.loadStatus = "ready" then onHeroStatus()
end sub

sub onHeroStatus()
    if m.heroPicture.loadStatus = "failed"
        if m.heroPicture.uri <> m.heroArt then setHeroPicture(m.heroArt)
        return
    end if
    if m.heroPicture.loadStatus <> "ready" then return

    ' Fill the card without stretching. Tall pictures favour the upper part, where faces usually are.
    width = m.heroPicture.bitmapWidth
    height = m.heroPicture.bitmapHeight
    if width <= 0 or height <= 0 then return
    scale = 836 / width
    if height * scale < 468 then scale = 468 / height
    m.heroPicture.width = width * scale
    m.heroPicture.height = height * scale
    m.heroPicture.translation = [(836 - width * scale) / 2, (468 - height * scale) * 0.3]
    m.heroFade.control = "start"
end sub

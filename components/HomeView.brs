sub init()
    for each id in ["browse", "message", "messageTitle", "messageText", "statusLabel", "titleLabel", "metaLabel", "descriptionLabel", "rowLabel", "heroPicture", "heroFade", "heroDelay", "tabDelay", "rows", "recent", "railRing", "tabActive", "tabFocus", "tabLabels", "watchLabel", "restartButton", "buttonFocus", "continuePanel", "recentTitle"]
        m[id] = m.top.findNode(id)
    end for
    ' "continue" is a reserved word, so this list gets another name.
    m.started = m.top.findNode("continue")
    m.library = invalid
    m.places = {}
    m.entries = {}
    m.isStale = false
    m.tilePositions = {}
    m.heroItem = invalid
    m.heroArt = ""
    m.buttonIndex = 0
    m.tabIndex = 0
    m.shownTab = -1
    m.railIndex = 0
    m.statusText = ""
    ' The part of the screen the remote controls. The middle column is "tabs", "hero" and "rows" from
    ' top to bottom. "rail" is to its left; "started" and "recent" are to its right.
    m.area = "rows"
    ' Where Left or Right returns to from the sides
    m.middleArea = "rows"

    m.rows.observeField("rowItemFocused", "onRowItemFocused")
    m.rows.observeField("rowItemSelected", "onRowItemSelected")
    for each list in [m.started, m.recent]
        list.observeField("itemFocused", "onSideFocused")
        list.observeField("itemSelected", "onSideSelected")
    end for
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

sub onStateTask()
    m.top.stateTask.observeField("entries", "onEntries")
end sub

sub onEntries(event as object)
    m.entries = event.getData()
    ' Progress is saved during playback too, when this screen is hidden and needn't be redrawn.
    if m.top.visible
        showProgress()
    else
        m.isStale = true
    end if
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
    m.started.content = invalid
    m.places = {}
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
    m.places = m.top.scanTask.places
    m.tabIndex = 0
    for i = 0 to library.getChildCount() - 1
        if library.getChild(i).title = previous then m.tabIndex = i
    end for

    m.recent.content = m.top.scanTask.recent
    showProgress()
    buildTabs()
    m.shownTab = -1
    showTab()

    m.message.visible = false
    m.browse.visible = true
    if m.top.isInFocusChain() then focusArea(m.area)
end sub

function hasItems(list as object) as boolean
    return list.content <> invalid and list.content.getChildCount() > 0
end function

' ---- Continue Watching ----

' Fills the Continue Watching list, gives Recently Added the space that is left,
' and refreshes the buttons on the large card.
sub showProgress()
    m.isStale = false
    content = CreateObject("roSGNode", "ContentNode")
    if m.library <> invalid
        for each id in NewestProgress(m.entries)
            ' Videos on another drive keep their progress but aren't listed.
            if m.places.DoesExist(id) and content.getChildCount() < 10
                place = m.places[id]
                item = m.library.getChild(place[0]).getChild(0).getChild(place[1])
                if item <> invalid then content.appendChild(startedItem(item, m.entries[id]))
            end if
        end for
    end if
    m.started.content = content
    ' The video just watched is now at the top.
    if content.getChildCount() > 0 then m.started.jumpToItem = 0

    count = content.getChildCount()
    if count > 3 then count = 3
    m.continuePanel.visible = (count > 0)
    top = 164
    rows = 8
    if count > 0
        m.started.numRows = count
        top = 240 + count * 100
        rows = 7 - count
    end if
    m.recentTitle.visible = hasItems(m.recent)
    m.recentTitle.translation = [1416, top]
    m.recent.translation = [1408, top + 56]
    m.recent.numRows = rows

    if (m.area = "started" and not hasItems(m.started)) or (m.area = "recent" and not hasItems(m.recent))
        m.area = "rows"
        if m.top.isInFocusChain() and m.browse.visible then focusArea("rows")
    end if
    showHeroText()
end sub

' A node can only be in one list, so this is a copy.
function startedItem(item as object, entry as object) as object
    copy = CreateObject("roSGNode", "ContentNode")
    copy.title = item.title
    copy.description = item.description
    percent = 0.0
    if entry.duration > 0 then percent = entry.position / entry.duration
    copy.addFields({
        itemKind: item.itemKind, filePath: item.filePath, captionText: item.captionText
        releaseYear: item.releaseYear, qualityText: item.qualityText
        posterPath: item.posterPath, backdropPath: item.backdropPath
        artNumber: item.artNumber, videoId: item.videoId, subtitleFiles: item.subtitleFiles
        detailText: TimeLeftText(entry), progressPercent: percent
    })
    return copy
end function

function entryFor(item as object) as object
    if item = invalid or item.videoId = "" then return invalid
    return m.entries[item.videoId]
end function

sub playItem(item as object, fromStart as boolean)
    if item = invalid then return
    if item.itemKind = "album"
        m.top.albumSelected = item
        return
    end if
    startAt = 0
    entry = entryFor(item)
    ' A few seconds earlier helps to pick up the story again.
    if entry <> invalid and not fromStart then startAt = entry.position - 5
    m.top.playRequest = { item: item, startAt: startAt }
end sub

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
            m.tabLabels.getChild(i).color = "0xA9BAD6FF"
        end if
    end for
end sub

sub showTab()
    if m.library = invalid or m.shownTab = m.tabIndex then return
    m.shownTab = m.tabIndex
    section = m.library.getChild(m.tabIndex)
    ' Each tab reopens at the tile you left.
    index = tileIndex(section)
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
    if index > 0 then m.rows.jumpToRowItem = [0, index]
    if not isSide(m.area) then showHero(section.getChild(0).getChild(index))
end sub

function tileIndex(section as object) as integer
    index = m.tilePositions[section.title]
    if index = invalid or index < 0 or index >= section.getChild(0).getChildCount() then return 0
    return index
end function

' ---- Focus ----

sub onFocusChanged()
    if not m.top.hasFocus() or not m.browse.visible then return
    if m.isStale then showProgress()
    focusArea(m.area)
end sub

function isSide(area as string) as boolean
    return area = "started" or area = "recent"
end function

sub focusArea(area as string)
    m.area = area
    if area = "tabs" or area = "hero" or area = "rows" then m.middleArea = area
    m.tabFocus.visible = (area = "tabs")
    m.buttonFocus.visible = (area = "hero")
    m.buttonFocus.translation = [m.buttonIndex * 244, 0]
    m.railRing.visible = (area = "rail")
    m.railRing.translation = [46, 466 + m.railIndex * 100]
    updateStatus()

    if area = "hero" or area = "rows"
        ' Finish a tab change that is still waiting, so OK can't open a title from the old tab.
        m.tabDelay.control = "stop"
        showTab()
    end if

    if area = "rows"
        m.rows.setFocus(true)
        if m.rows.content <> invalid then showHero(tileAt(tileIndex(m.rows.content)))
    else if isSide(area)
        sideList().setFocus(true)
        onSideFocused()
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
    area = m.area

    ' Back goes to the tabs first, so one press can't close the app by accident.
    if key = "back"
        if area = "tabs" then return false
        return moveTo("tabs")
    else if key = "play" and area <> "tabs" and area <> "rail"
        playItem(m.heroItem, false)
        return true
    end if

    if area = "rail"
        if key = "right" then return moveTo(m.middleArea)
        if key = "up" or key = "down"
            m.railIndex = 0
            if key = "down" then m.railIndex = 1
            return moveTo("rail")
        else if key = "OK"
            if m.railIndex = 0
                m.top.scanTask.rescan = true
                return moveTo(m.middleArea)
            end if
            m.top.openSettings = true
            return true
        end if
    else if isSide(area)
        if key = "left" then return moveTo(m.middleArea)
        if key = "down" and area = "started" and hasItems(m.recent) then return moveTo("recent")
        if key = "up" and area = "recent" and hasItems(m.started) then return moveTo("started")
    else if area = "rows"
        if key = "up"
            m.buttonIndex = 0
            return moveTo("hero")
        end if
        if key = "left" then return moveTo("rail")
        if key = "right" then return moveToSide()
    else if area = "hero"
        if key = "up" then return moveTo("tabs")
        if key = "down" then return moveTo("rows")
        if key = "left"
            if m.buttonIndex = 0 then return moveTo("rail")
            m.buttonIndex = 0
            return moveTo("hero")
        else if key = "right"
            if m.buttonIndex = 1 or not m.restartButton.visible then return moveToSide()
            m.buttonIndex = 1
            return moveTo("hero")
        else if key = "OK"
            playItem(m.heroItem, (m.buttonIndex = 1))
            return true
        end if
    else if area = "tabs"
        if key = "OK" then return moveTo("rows")
        if key = "down"
            m.buttonIndex = 0
            return moveTo("hero")
        else if key = "left"
            if m.tabIndex = 0 then return moveTo("rail")
            return moveTab(-1)
        else if key = "right"
            if m.tabIndex < m.library.getChildCount() - 1 then return moveTab(1)
            return moveToSide()
        end if
    end if
    return false
end function

function moveToSide() as boolean
    if hasItems(m.started) then return moveTo("started")
    if hasItems(m.recent) then return moveTo("recent")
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

function tileAt(index as integer) as object
    if m.rows.content = invalid or index < 0 then return invalid
    return m.rows.content.getChild(0).getChild(index)
end function

sub onRowItemFocused()
    ' The list also reports changes while tabs are switching. Those aren't the person's choice.
    if m.area <> "rows" or m.rows.content = invalid then return
    position = m.rows.rowItemFocused
    if position = invalid or position.Count() < 2 then return
    m.tilePositions[m.rows.content.title] = position[1]
    showHero(tileAt(position[1]))
end sub

sub onRowItemSelected()
    position = m.rows.rowItemSelected
    if position <> invalid and position.Count() > 1 then playItem(tileAt(position[1]), false)
end sub

function sideList() as object
    if m.area = "started" then return m.started
    return m.recent
end function

sub onSideFocused()
    list = sideList()
    if not isSide(m.area) or not hasItems(list) then return
    index = list.itemFocused
    if index < 0 or index >= list.content.getChildCount() then index = 0
    showHero(list.content.getChild(index))
end sub

sub onSideSelected()
    list = sideList()
    if not isSide(m.area) or not hasItems(list) then return
    playItem(list.content.getChild(list.itemSelected), false)
end sub

' ---- The large card ----

sub showHero(item as object)
    if item = invalid then return
    if m.heroItem <> invalid and m.heroItem.isSameNode(item) then return
    m.heroItem = item

    m.buttonIndex = 0
    showHeroText()

    m.heroDelay.control = "stop"
    m.heroDelay.control = "start"
end sub

sub showHeroText()
    item = m.heroItem
    if item = invalid then return
    entry = entryFor(item)

    parts = []
    if item.releaseYear > 0 then parts.Push(item.releaseYear.ToStr())
    if item.qualityText <> "" then parts.Push(item.qualityText)
    if item.captionText <> "" then parts.Push(item.captionText)
    if entry <> invalid then parts.Push(TimeLeftText(entry))
    m.metaLabel.text = parts.Join("   ")
    m.titleLabel.text = item.title
    m.descriptionLabel.text = item.description
    ' The title can take one line or two.
    m.descriptionLabel.translation = [192, 246 + m.titleLabel.boundingRect().height + 12]

    if item.itemKind = "album"
        m.watchLabel.text = "Open"
    else if entry <> invalid
        m.watchLabel.text = "Resume"
    else
        m.watchLabel.text = "Watch"
    end if
    m.restartButton.visible = (entry <> invalid)
    if entry = invalid then m.buttonIndex = 0
    m.buttonFocus.translation = [m.buttonIndex * 244, 0]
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

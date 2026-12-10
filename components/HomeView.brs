sub init()
    m.banner = m.top.findNode("banner")
    m.rows = m.top.findNode("rows")
    m.rotateTimer = m.top.findNode("rotateTimer")
    m.library = invalid
    m.isActive = false
    ' The part the remote controls: "banner" or "rows"
    m.area = "banner"
    m.isAtTop = true

    m.rows.observeField("rowIndex", "onRowIndex")
    m.rotateTimer.observeField("fire", "onRotate")
    m.banner.observeField("clipEnded", "onBannerClipEnded")
    m.rotateTimer.control = "start"
end sub

sub setLibrary(library as object, recent as object, places as object, entries as object)
    m.library = library
    m.recent = recent
    m.places = places
    m.entries = entries
    m.banner.callFunc("setItems", featuredItems(), entries)
    buildRows()
end sub

' Shows details that were read from the files after the library appeared.
sub refreshBanner()
    m.banner.callFunc("setEntries", m.entries)
end sub

sub setEntries(entries as object)
    m.entries = entries
    if m.library = invalid then return
    m.banner.callFunc("setEntries", entries)
    buildRows()
end sub

' Up to five recently added videos. Those with a wide picture go first, then those with a poster.
function featuredItems() as object
    groups = [[], [], []]
    for i = 0 to m.recent.getChildCount() - 1
        item = m.recent.getChild(i)
        if item.backdropPath <> ""
            groups[0].Push(item)
        else if item.posterPath <> ""
            groups[1].Push(item)
        else
            groups[2].Push(item)
        end if
    end for
    items = []
    for each group in groups
        for each item in group
            if items.Count() < 5 then items.Push(item)
        end for
    end for
    ' A drive with only photos
    if items.Count() = 0 then items.Push(m.library.getChild(0).getChild(0).getChild(0))
    return items
end function

sub buildRows()
    rows = []
    addRow(rows, "Continue Watching", "wide", startedItems(), true)
    addRow(rows, "Recently Added", "poster", m.recent, false)
    for i = 0 to m.library.getChildCount() - 1
        section = m.library.getChild(i)
        addRow(rows, SectionTitle(section.title), section.tileStyle, section.getChild(0), false)
    end for
    m.rows.callFunc("setRows", rows, (m.area = "rows"))
end sub

sub addRow(rows as object, title as string, style as string, source as object, isStarted as boolean)
    count = source.getChildCount()
    if count = 0 then return
    rows.Push({ title: title, style: style, source: source, offset: 0, count: count, isStarted: isStarted })
end sub

function startedItems() as object
    content = CreateObject("roSGNode", "ContentNode")
    for each id in NewestProgress(m.entries)
        ' Videos on another drive keep their progress but aren't listed.
        if m.places.DoesExist(id) and content.getChildCount() < 10
            place = m.places[id]
            item = m.library.getChild(place[0]).getChild(0).getChild(place[1])
            if item <> invalid then content.appendChild(startedItem(item, m.entries[id]))
        end if
    end for
    return content
end function

' A node can only be in one list, so this is a copy with what a card and the player need.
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
        progressPercent: percent, lengthSeconds: item.lengthSeconds
        formatText: item.formatText, pictureNote: item.pictureNote, sectionName: item.sectionName
    })
    return copy
end function

' ---- Remote ----

sub setActive(isActive as boolean)
    m.isActive = isActive
    showFocus()
end sub

sub showFocus()
    m.banner.callFunc("setActive", (m.isActive and m.area = "banner"))
    m.rows.callFunc("setActive", (m.isActive and m.area = "rows"))
end sub

' Returns false when this screen has no use for the press.
function handleKey(key as string) as boolean
    if key = "play"
        raiseAction("play", focusedItem())
        return true
    else if key = "options"
        raiseAction("details", focusedItem())
        return true
    end if

    if m.area = "banner"
        ' The title waits until the banner has been left alone for a while.
        m.rotateTimer.control = "stop"
        m.rotateTimer.control = "start"
        if key = "down"
            setArea("rows")
        else if key = "left"
            return m.banner.callFunc("moveButton", -1)
        else if key = "right"
            m.banner.callFunc("moveButton", 1)
        else if key = "OK"
            if m.banner.callFunc("selectedButton") = 0
                raiseAction("play", focusedItem())
            else
                raiseAction("details", focusedItem())
            end if
        else
            return (key = "up")
        end if
        return true
    end if

    if key = "back"
        m.rows.callFunc("goToTop")
        setArea("banner")
    else if key = "OK"
        if m.rows.callFunc("focusedRowIsStarted")
            raiseAction("play", focusedItem())
        else
            raiseAction("details", focusedItem())
        end if
    else if not m.rows.callFunc("handleKey", key)
        if key <> "up" then return false
        setArea("banner")
    end if
    return true
end function

sub setArea(area as string)
    m.area = area
    showFocus()
end sub

function focusedItem() as object
    if m.area = "banner" then return m.banner.callFunc("currentItem")
    return m.rows.callFunc("focusedItem")
end function

function focusedCard() as object
    return m.rows.callFunc("focusedCard")
end function

' Only while the large title is highlighted. Returns true if a clip started.
function playBannerClip() as boolean
    if not isOnBanner() then return false
    return m.banner.callFunc("playClip")
end function

function isOnBanner() as boolean
    return (m.isActive and m.area = "banner" and m.top.visible and m.isAtTop)
end function

' True while the clip plays and the highlight is still on the banner's buttons.
function keepsBannerClip() as boolean
    return isOnBanner() and m.banner.callFunc("isClipPlaying")
end function

' After a clip, the next title and its clip.
sub onBannerClipEnded()
    if not isOnBanner() then return
    showNextTitle()
end sub

sub showNextTitle()
    m.banner.callFunc("showNext")
    m.rotateTimer.control = "stop"
    m.rotateTimer.control = "start"
    if isOnBanner() and m.banner.callFunc("playClip") then m.top.clipStarted = true
end sub

sub stopBannerClip()
    m.banner.callFunc("stopClip")
end sub

sub raiseAction(name as string, item as object)
    if item = invalid then return
    if item.itemKind = "album" then name = "album"
    m.top.action = { name: name, item: item }
end sub

' ---- Banner ----

' The banner makes way for the rows once they scroll up.
sub onRowIndex()
    isAtTop = (m.rows.rowIndex = 0)
    if isAtTop = m.isAtTop then return
    m.isAtTop = isAtTop
    if isAtTop
        m.banner.opacity = 1
    else
        m.banner.opacity = 0
    end if
end sub

' On the banner, every press restarts the wait, and a playing clip is never cut short.
sub onRotate()
    if m.library = invalid or not m.top.visible or not m.isAtTop then return
    if m.banner.callFunc("isClipPlaying") then return
    if isOnBanner()
        showNextTitle()
    else
        m.banner.callFunc("showNext")
    end if
end sub

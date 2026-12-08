sub init()
    for each id in ["remote", "homeView", "libraryView", "settingsView", "sidebar", "detailsView", "message", "messageTitle", "messageText", "player", "testScreen", "notice", "noticeText", "noticeTimer", "holdTimer", "fade", "fadePath", "scanTask", "stateTask"]
        m[id] = m.top.findNode(id)
    end for
    m.sections = ["Home", "Movies", "TV Shows", "Library", "Settings"]
    m.section = 0
    m.library = invalid
    m.entries = {}
    m.isSidebarOpen = false
    m.isDetailsOpen = false
    ' True when progress changed while the home screen was hidden
    m.isHomeStale = false
    m.heldKey = ""
    m.shownView = invalid
    m.fadingView = invalid

    for each view in [m.homeView, m.libraryView, m.settingsView, m.detailsView]
        view.observeField("action", "onAction")
    end for
    m.player.observeField("closed", "onPlayerClosed")
    m.noticeTimer.observeField("fire", "hideNotice")
    m.holdTimer.observeField("fire", "onHold")
    m.scanTask.observeField("status", "onScanStatus")
    m.scanTask.observeField("library", "onLibrary")
    m.stateTask.observeField("entries", "onEntries")

    m.player.stateTask = m.stateTask
    m.testScreen.scanTask = m.scanTask
    setMessage("Looking for your drive", "")
    m.remote.setFocus(true)
    m.stateTask.control = "RUN"
    m.scanTask.control = "RUN"

    m.top.signalBeacon("AppLaunchComplete")
end sub

' ---- Library and progress ----

sub onScanStatus(event as object)
    status = event.getData()
    if status.state = "waiting"
        clearLibrary()
        setMessage("Connect your drive", "Plug your SSD into the TV's USB port. This screen continues by itself.")
        return
    end if

    text = ""
    if status.totals <> invalid then text = status.totals.videos.ToStr() + " videos, " + status.totals.photos.ToStr() + " photos"
    if status.state = "scanning"
        m.sidebar.status = "Scanning your drive"
        if m.library = invalid then setMessage("Scanning your drive", text)
    else
        m.sidebar.status = ""
        m.settingsView.summary = text
    end if
end sub

sub onLibrary(event as object)
    library = event.getData()
    if library = invalid or library.getChildCount() = 0
        clearLibrary()
        setMessage("Nothing to show yet", "No supported videos or photos were found on this drive.")
        return
    end if

    m.library = library
    m.isHomeStale = false
    m.homeView.callFunc("setLibrary", library, m.scanTask.recent, m.scanTask.places, m.entries)
    if currentSectionView().isSameNode(m.libraryView) then m.libraryView.callFunc("openSection", m.sections[m.section], library)
    showScreen()
end sub

sub clearLibrary()
    m.library = invalid
    m.isDetailsOpen = false
    m.isSidebarOpen = false
    m.section = 0
    stopHold()
end sub

sub setMessage(title as string, text as string)
    m.messageTitle.text = title
    m.messageText.text = text
    showScreen()
end sub

sub onEntries(event as object)
    m.entries = event.getData()
    m.isHomeStale = true
    ' Progress is also saved during playback, when nothing else needs redrawing.
    if not m.player.visible then refreshProgress()
end sub

sub refreshProgress()
    if m.isDetailsOpen then m.detailsView.callFunc("setEntry", entryFor(m.detailsItem))
    if m.isHomeStale and m.library <> invalid
        m.isHomeStale = false
        m.homeView.callFunc("setEntries", m.entries)
    end if
end sub

function entryFor(item as object) as object
    if item.videoId = "" then return invalid
    return m.entries[item.videoId]
end function

' ---- Screens ----

function currentSectionView() as object
    if m.section = 0 then return m.homeView
    if m.section = 4 then return m.settingsView
    return m.libraryView
end function

function currentView() as object
    if m.isDetailsOpen then return m.detailsView
    return currentSectionView()
end function

' Makes the screen match the current state. Hidden screens cost the TV nothing to draw.
sub showScreen()
    isCovered = (m.player.visible or m.testScreen.visible)
    hasLibrary = (m.library <> invalid)
    m.message.visible = (not isCovered and not hasLibrary)
    m.sidebar.visible = (not isCovered and hasLibrary and not m.isDetailsOpen)
    m.sidebar.current = m.section
    m.sidebar.isActive = m.isSidebarOpen

    current = invalid
    if not isCovered and hasLibrary then current = currentView()
    for each view in [m.homeView, m.libraryView, m.settingsView, m.detailsView]
        isCurrent = (current <> invalid and view.isSameNode(current))
        view.visible = isCurrent
        view.callFunc("setActive", (isCurrent and not m.isSidebarOpen))
    end for

    if current = invalid
        m.shownView = invalid
    else if m.shownView = invalid or not m.shownView.isSameNode(current)
        fadeIn(current)
    end if
end sub

sub fadeIn(view as object)
    m.fade.control = "stop"
    ' An unfinished fade must not leave the last screen half visible.
    if m.fadingView <> invalid then m.fadingView.opacity = 1
    m.fadingView = view
    m.shownView = view
    view.opacity = 0
    m.fadePath.fieldToInterp = view.id + ".opacity"
    m.fade.control = "start"
end sub

sub openSection(index as integer)
    m.isSidebarOpen = false
    if index <> m.section
        m.section = index
        if currentSectionView().isSameNode(m.libraryView)
            m.libraryView.callFunc("openSection", m.sections[index], m.library)
            ' Movies, TV Shows and Library share one screen, so ask for the fade again.
            m.shownView = invalid
        end if
    end if
    showScreen()
end sub

sub openSidebar()
    m.isSidebarOpen = true
    m.sidebar.index = m.section
    showScreen()
end sub

sub onAction(event as object)
    action = event.getData()
    if action.name = "play"
        playItem(action.item, false)
    else if action.name = "restart"
        playItem(action.item, true)
    else if action.name = "details"
        m.detailsItem = action.item
        m.isDetailsOpen = true
        m.detailsView.callFunc("openItem", action.item, entryFor(action.item))
        showScreen()
    else if action.name = "album"
        showNotice("Photo albums come in a later version")
    else if action.name = "rescan"
        m.scanTask.rescan = true
        showNotice("Scanning your drive")
    else if action.name = "tests"
        showTests(true)
    end if
end sub

sub playItem(item as object, fromStart as boolean)
    stopHold()
    hideNotice()
    startAt = 0
    entry = entryFor(item)
    ' A few seconds earlier helps to pick up the story again.
    if entry <> invalid and not fromStart then startAt = entry.position - 5
    m.player.visible = true
    showScreen()
    m.player.request = { item: item, startAt: startAt }
end sub

sub onPlayerClosed()
    m.player.visible = false
    refreshProgress()
    showScreen()
    m.remote.setFocus(true)
    print "[HomeCinema] Player: closed, remote returned: "; m.remote.hasFocus()
end sub

sub showTests(show as boolean)
    stopHold()
    m.testScreen.visible = show
    showScreen()
    if show
        m.testScreen.setFocus(true)
    else
        m.remote.setFocus(true)
    end if
end sub

sub showNotice(text as string)
    m.noticeText.text = text
    m.notice.visible = true
    m.noticeTimer.control = "stop"
    m.noticeTimer.control = "start"
end sub

sub hideNotice()
    m.notice.visible = false
end sub

' ---- Remote ----

function onKeyEvent(key as string, press as boolean) as boolean
    if m.player.visible then return false
    if m.testScreen.visible
        if not press or key <> "back" then return false
        showTests(false)
        return true
    end if

    stopHold()
    if not press then return false
    if key = "up" or key = "down" or key = "left" or key = "right"
        m.heldKey = key
        m.holdTimer.duration = 0.3
        m.holdTimer.control = "start"
    end if
    return handleKey(key, false)
end function

sub onHold()
    if m.heldKey = "" then return
    handleKey(m.heldKey, true)
    if m.heldKey = "" then return
    m.holdTimer.duration = 0.09
    m.holdTimer.control = "start"
end sub

sub stopHold()
    m.heldKey = ""
    m.holdTimer.control = "stop"
end sub

' Returns false only when the TV should act on the press itself. For Back, that closes the app.
function handleKey(key as string, isRepeat as boolean) as boolean
    if m.library = invalid
        if key = "options" then showTests(true)
        return (key <> "back")
    end if

    if m.isSidebarOpen
        if key = "up" and m.sidebar.index > 0
            m.sidebar.index = m.sidebar.index - 1
        else if key = "down" and m.sidebar.index < m.sections.Count() - 1
            m.sidebar.index = m.sidebar.index + 1
        else if key = "OK" or (key = "right" and not isRepeat)
            openSection(m.sidebar.index)
        else if key = "back"
            if m.section = 0 then return false
            openSection(0)
        end if
        return true
    end if

    if currentView().callFunc("handleKey", key) then return true

    if key = "back"
        if m.isDetailsOpen
            m.isDetailsOpen = false
            showScreen()
            m.detailsView.callFunc("closeItem")
        else if m.section > 0
            openSection(0)
        else
            openSidebar()
        end if
        return true
    end if
    ' Holding Left stops at the first card instead of running into the sidebar.
    if key = "left" and not isRepeat then openSidebar()
    return (key = "left" or key = "right" or key = "up" or key = "down" or key = "OK")
end function

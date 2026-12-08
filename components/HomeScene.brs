sub init()
    for each id in ["remote", "homeView", "libraryView", "settingsView", "sidebar", "detailsView", "message", "messageTitle", "messageText", "player", "testScreen", "notice", "noticeText", "noticeTimer", "loadAheadTimer", "holdTimer", "scanTask", "stateTask"]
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
    m.pressTimes = { sideways: { count: 0, total: 0, slowest: 0 }, vertical: { count: 0, total: 0, slowest: 0 }, opening: { count: 0, total: 0, slowest: 0 } }

    for each view in [m.homeView, m.libraryView, m.settingsView, m.detailsView]
        view.observeField("action", "onAction")
    end for
    m.player.observeField("closed", "onPlayerClosed")
    m.noticeTimer.observeField("fire", "hideNotice")
    m.loadAheadTimer.observeField("fire", "prepareVideo")
    m.holdTimer.observeField("fire", "onHold")
    m.holdSteps = []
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
    stopPreparing()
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
    if m.isDetailsOpen
        m.detailsView.callFunc("setEntry", entryFor(m.detailsItem))
        m.loadAheadTimer.control = "start"
    end if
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
end sub

sub openSection(index as integer)
    m.isSidebarOpen = false
    if index <> m.section
        m.section = index
        if currentSectionView().isSameNode(m.libraryView)
            m.libraryView.callFunc("openSection", m.sections[index], m.library)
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
        m.loadAheadTimer.control = "start"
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
    m.loadAheadTimer.control = "stop"
    startAt = 0
    if not fromStart then startAt = resumePosition(item)
    m.player.visible = true
    showScreen()
    m.player.request = { item: item, startAt: startAt }
end sub

function resumePosition(item as object) as integer
    entry = entryFor(item)
    if entry = invalid then return 0
    ' A few seconds earlier helps to pick up the story again.
    return entry.position - 5
end function

' Loads the open title in the background, so Play or Resume starts sooner.
sub prepareVideo()
    if m.isDetailsOpen and not m.player.visible then m.player.callFunc("prepareVideo", m.detailsItem, resumePosition(m.detailsItem))
end sub

sub stopPreparing()
    m.loadAheadTimer.control = "stop"
    if not m.player.visible then m.player.callFunc("cancelPrepared")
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
        m.holdClock = CreateObject("roTimespan")
        m.holdTimer.duration = 0.25
        m.holdTimer.control = "start"
    end if
    return timedKey(key, false)
end function

sub onHold()
    if m.heldKey = "" then return
    m.holdSteps.Push(m.holdClock.TotalMilliseconds())
    timedKey(m.heldKey, true)
    if m.heldKey = "" then return
    m.holdTimer.duration = 0.06
    m.holdTimer.control = "start"
end sub

' Logs whether a held arrow slows down. Unlike the times below, this includes the TV's drawing.
' Each step should take about 60 ms.
sub logHold()
    steps = m.holdSteps
    last = steps.Count() - 1
    if last >= 16
        print "[HomeCinema] Remote: held "; last; " steps, first 8 took "; (steps[8] - steps[0]) / 8; " ms each, last 8 took "; (steps[last] - steps[last - 8]) / 8; " ms each"
    end if
    m.holdSteps = []
end sub

sub stopHold()
    logHold()
    m.heldKey = ""
    m.holdTimer.control = "stop"
end sub

' Logs how long our code takes for arrows, and for OK and Back, 20 at a time. Drawing on the TV comes on top of this.
function timedKey(key as string, isRepeat as boolean) as boolean
    timer = CreateObject("roTimespan")
    isHandled = handleKey(key, isRepeat)
    name = ""
    if key = "left" or key = "right" then name = "sideways"
    if key = "up" or key = "down" then name = "vertical"
    if key = "OK" or key = "back" then name = "opening"
    if name = "" then return isHandled

    spent = timer.TotalMilliseconds()
    times = m.pressTimes[name]
    times.count = times.count + 1
    times.total = times.total + spent
    if spent > times.slowest then times.slowest = spent
    if times.count = 20
        print "[HomeCinema] Remote: "; name; " average "; times.total / 20; " ms, slowest "; times.slowest; " ms"
        m.pressTimes[name] = { count: 0, total: 0, slowest: 0 }
    end if
    return isHandled
end function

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
            stopPreparing()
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

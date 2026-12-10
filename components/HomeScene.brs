sub init()
    for each id in ["remote", "homeView", "searchView", "libraryView", "rouletteView", "collectionView", "settingsView", "sidebar", "detailsView", "albumView", "preview", "message", "messageTitle", "messageText", "player", "testScreen", "notice", "noticeText", "noticeTimer", "loadAheadTimer", "restTimer", "releaseTimer", "holdTimer", "entrance", "scanTask", "stateTask", "gallery", "idleTimer", "collected"]
        m[id] = m.top.findNode(id)
    end for
    m.sections = ["Home", "Search", "Movies", "TV Shows", "Library", "Roulette", "Collection", "Settings"]
    ' { videoId: { time, count, nameKey } } for the poster collection, and a poster waiting to be shown
    m.finished = {}
    m.pendingCollected = invalid
    m.section = 0
    m.library = invalid
    m.entries = {}
    m.isSidebarOpen = false
    m.isDetailsOpen = false
    m.isAlbumOpen = false
    ' True when progress changed while the home screen was hidden
    m.isHomeStale = false
    m.heldKey = ""
    ' The entrance covers the screen until its show is over and there is something to see behind it.
    m.isEntering = true
    m.isShowOver = false
    m.canEnter = false
    ' The details screen first plays its clip, then loads the video: "due", "playing" or "done"
    m.clipStage = "done"
    ' True while a preview or a video from Continue Watching may be loading
    m.isBusyAhead = false
    m.pressTimes = { sideways: { count: 0, total: 0, slowest: 0 }, vertical: { count: 0, total: 0, slowest: 0 }, opening: { count: 0, total: 0, slowest: 0 } }

    for each view in [m.homeView, m.searchView, m.libraryView, m.rouletteView, m.collectionView, m.settingsView, m.detailsView]
        view.observeField("action", "onAction")
    end for
    m.detailsView.observeField("clipEnded", "onClipEnded")
    m.homeView.observeField("clipStarted", "onBannerClipStarted")
    m.player.observeField("closed", "onPlayerClosed")
    m.entrance.observeField("ended", "onEntranceEnded")
    m.noticeTimer.observeField("fire", "hideNotice")
    m.loadAheadTimer.observeField("fire", "prepareVideo")
    m.holdTimer.observeField("fire", "onHold")
    m.restTimer.observeField("fire", "onRest")
    m.releaseTimer.observeField("fire", "releaseVideos")
    m.idleTimer.observeField("fire", "onIdle")
    m.holdSteps = []
    m.scanTask.observeField("status", "onScanStatus")
    m.scanTask.observeField("library", "onLibrary")
    m.scanTask.observeField("details", "onDetails")
    m.stateTask.observeField("entries", "onEntries")
    m.stateTask.observeField("finished", "onFinished")
    m.stateTask.observeField("collected", "onCollected")

    m.player.stateTask = m.stateTask
    m.settingsView.stateTask = m.stateTask
    m.testScreen.scanTask = m.scanTask
    setMessage("Looking for your drive", "")
    m.remote.setFocus(true)
    m.stateTask.control = "RUN"
    m.scanTask.control = "RUN"

    m.top.signalBeacon("AppLaunchComplete")
end sub

' ---- Entrance ----

sub startEntrance(hasClip as boolean)
    m.entrance.callFunc("startEntrance", hasClip)
end sub

sub onEntranceEnded()
    m.isShowOver = true
    enterWhenReady()
end sub

sub enterWhenReady()
    if not m.isEntering or not m.isShowOver or not m.canEnter then return
    m.isEntering = false
    m.entrance.callFunc("closeEntrance")
    ' The banner's clip starts once the home screen has been left alone for a moment.
    m.restTimer.control = "start"
    restartIdle()
end sub

' Any button skips the show. If the library is still loading after that, Back closes the app.
function entranceKey(key as string, press as boolean) as boolean
    if not press then return false
    if m.isShowOver then return (key <> "back")
    m.entrance.callFunc("skipEntrance")
    return true
end function

' ---- Library and progress ----

sub onScanStatus(event as object)
    status = event.getData()
    if status.state = "waiting"
        clearLibrary()
        setMessage("Connect your drive", "Plug your SSD into the TV's USB port. This screen continues by itself.")
        m.canEnter = true
        enterWhenReady()
        return
    end if

    text = ""
    if status.totals <> invalid then text = status.totals.videos.ToStr() + " videos, " + status.totals.photos.ToStr() + " photos"
    if status.state = "scanning"
        m.sidebar.status = "Scanning your drive"
        if m.library = invalid then setMessage("Scanning your drive", "")
    else
        m.sidebar.status = ""
        m.settingsView.summary = text
    end if
end sub

sub onLibrary(event as object)
    showLibrary(event.getData())
    m.canEnter = true
    enterWhenReady()
end sub

sub showLibrary(library as object)
    if library = invalid or library.getChildCount() = 0
        clearLibrary()
        setMessage("Nothing to show yet", "No supported videos or photos were found on this drive.")
        return
    end if

    stopResting()
    releaseVideos()
    m.library = library
    m.isHomeStale = false
    m.homeView.callFunc("setLibrary", library, m.scanTask.recent, m.scanTask.places, m.entries)
    if currentSectionView().isSameNode(m.libraryView) then m.libraryView.callFunc("openSection", m.sections[m.section], library, m.entries)
    if currentSectionView().isSameNode(m.searchView) then m.searchView.callFunc("setLibrary", library)
    if currentSectionView().isSameNode(m.rouletteView) then m.rouletteView.callFunc("openRoulette", library)
    moveCollected()
    if currentSectionView().isSameNode(m.collectionView) then m.collectionView.callFunc("openCollection", library, m.finished)
    showScreen()
end sub

' Length, picture and tracks, read from the files after the library appeared.
sub onDetails(event as object)
    if m.library = invalid then return
    details = event.getData()
    lists = [m.scanTask.recent]
    for i = 0 to m.library.getChildCount() - 1
        lists.Push(m.library.getChild(i).getChild(0))
    end for
    for each list in lists
        for each item in list.getChildren(-1, 0)
            if item.videoId <> "" and details.DoesExist(item.videoId) then item.update(details[item.videoId], false)
        end for
    end for
    m.homeView.callFunc("refreshBanner")
    if currentSectionView().isSameNode(m.libraryView) then m.libraryView.callFunc("refresh", m.entries)
    if m.isDetailsOpen then m.detailsView.callFunc("setEntry", entryFor(m.detailsItem))
end sub

sub clearLibrary()
    m.library = invalid
    stopResting()
    releaseVideos()
    stopPreparing()
    m.isDetailsOpen = false
    closeAlbum()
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
        if currentSectionView().isSameNode(m.libraryView) then m.libraryView.callFunc("refresh", m.entries)
    end if
end sub

function entryFor(item as object) as object
    if item.videoId = "" then return invalid
    return m.entries[item.videoId]
end function

' ---- Screens ----

function currentSectionView() as object
    if m.section = 0 then return m.homeView
    if m.section = 1 then return m.searchView
    if m.section = 5 then return m.rouletteView
    if m.section = 6 then return m.collectionView
    if m.section = 7 then return m.settingsView
    return m.libraryView
end function

function currentView() as object
    if m.isDetailsOpen then return m.detailsView
    if m.isAlbumOpen then return m.albumView
    return currentSectionView()
end function

' Makes the screen match the current state. Hidden screens cost the TV nothing to draw.
sub showScreen()
    isCovered = (m.player.visible or m.testScreen.visible)
    hasLibrary = (m.library <> invalid)
    m.message.visible = (not isCovered and not hasLibrary)
    m.sidebar.visible = (not isCovered and hasLibrary and not m.isDetailsOpen and not m.isAlbumOpen)
    m.sidebar.current = m.section
    m.sidebar.isActive = m.isSidebarOpen

    current = invalid
    if not isCovered and hasLibrary then current = currentView()
    for each view in [m.homeView, m.searchView, m.libraryView, m.rouletteView, m.collectionView, m.settingsView, m.detailsView, m.albumView]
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
            m.libraryView.callFunc("openSection", m.sections[index], m.library, m.entries)
        else if currentSectionView().isSameNode(m.searchView)
            m.searchView.callFunc("openSearch", m.library)
        else if currentSectionView().isSameNode(m.rouletteView)
            m.rouletteView.callFunc("openRoulette", m.library)
        else if currentSectionView().isSameNode(m.collectionView)
            m.collectionView.callFunc("openCollection", m.library, m.finished)
        end if
    end if
    showScreen()
end sub

sub openSidebar()
    m.isSidebarOpen = true
    m.sidebar.index = m.section
    showScreen()
end sub

sub openDetails(item as object)
    m.detailsItem = libraryItem(item)
    m.isDetailsOpen = true
    ' A title you already started skips the clip, so Resume is ready sooner.
    m.clipStage = "due"
    if entryFor(m.detailsItem) <> invalid then m.clipStage = "done"
    m.detailsView.callFunc("openItem", m.detailsItem, entryFor(m.detailsItem))
    showScreen()
    m.loadAheadTimer.control = "start"
end sub

sub onAction(event as object)
    action = event.getData()
    if action.name = "play"
        playItem(action.item, false)
    else if action.name = "restart"
        playItem(action.item, true)
    else if action.name = "details"
        openDetails(action.item)
    else if action.name = "album"
        m.isAlbumOpen = true
        m.albumView.callFunc("openAlbum", action.item.title, action.item.photoList)
        showScreen()
    else if action.name = "rescan"
        m.scanTask.rescan = true
        showNotice("Scanning your drive")
    else if action.name = "tests"
        showTests(true)
    end if
end sub

sub closeAlbum()
    if not m.isAlbumOpen then return
    m.isAlbumOpen = false
    m.albumView.callFunc("closeAlbum")
end sub

' Continue Watching holds copies, which lack the details read from the file.
function libraryItem(item as object) as object
    place = m.scanTask.places[item.videoId]
    if place = invalid then return item
    return m.library.getChild(place[0]).getChild(0).getChild(place[1])
end function

sub playItem(item as object, fromStart as boolean)
    stopHold()
    stopResting()
    stopPreviews()
    stopClip()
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

' Plays the open title's clip. The TV handles one video at a time, so after that it loads the title itself,
' which makes Play or Resume start sooner.
sub prepareVideo()
    if not m.isDetailsOpen or m.player.visible then return
    if m.clipStage = "playing" then return
    stopPreviews()
    if m.clipStage = "due" and m.detailsItem.clipPath <> ""
        m.player.callFunc("cancelPrepared")
        m.clipStage = "playing"
        m.detailsView.callFunc("playClip")
        return
    end if
    m.clipStage = "done"
    m.player.callFunc("prepareVideo", m.detailsItem, resumePosition(m.detailsItem))
end sub

sub onClipEnded()
    m.clipStage = "done"
    prepareVideo()
end sub

sub stopClip()
    m.clipStage = "done"
    m.detailsView.callFunc("stopClip")
end sub

sub stopPreparing()
    m.loadAheadTimer.control = "stop"
    stopClip()
    if not m.player.visible then m.player.callFunc("cancelPrepared")
end sub

' ---- Resting on a card ----

sub onRest()
    if m.library = invalid or m.isSidebarOpen or m.isDetailsOpen or m.isAlbumOpen or m.player.visible or m.testScreen.visible then return
    view = currentSectionView()
    if view.isSameNode(m.settingsView) or view.isSameNode(m.rouletteView) then return
    card = view.callFunc("focusedCard")
    ' On the home screen's large title, its clip plays in place of the picture.
    if card = invalid and view.isSameNode(m.homeView)
        releaseVideos()
        m.isBusyAhead = m.homeView.callFunc("playBannerClip")
        return
    end if
    if card = invalid or card.item.itemKind = "album" then return
    releaseVideos()
    m.isBusyAhead = true
    ' The TV loads one video at a time. In Continue Watching, OK plays at once, so loading that matters more.
    if card.isStarted
        m.player.callFunc("prepareVideo", card.item, resumePosition(card.item))
    else
        m.preview.callFunc("showItem", card)
    end if
end sub

' The TV plays one video at a time, so the small previews make way for anything else.
sub stopPreviews()
    m.preview.callFunc("stopVideo")
    m.homeView.callFunc("stopBannerClip")
end sub

' The banner went on to the next title by itself. Pressing a button stops its clip as usual.
sub onBannerClipStarted()
    if m.player.visible or m.isDetailsOpen
        stopPreviews()
        return
    end if
    m.isBusyAhead = true
end sub

sub stopResting()
    m.restTimer.control = "stop"
    m.preview.visible = false
end sub

sub releaseVideos()
    m.releaseTimer.control = "stop"
    if not m.isBusyAhead then return
    ' Moving between the banner's buttons leaves its clip playing.
    if m.homeView.callFunc("keepsBannerClip") then return
    m.isBusyAhead = false
    stopPreviews()
    ' The details screen and the player look after their own video.
    if not m.isDetailsOpen and not m.player.visible then m.player.callFunc("cancelPrepared")
end sub

sub onPlayerClosed()
    m.player.visible = false
    restartIdle()
    if m.pendingCollected <> invalid then showCollected()
    refreshProgress()
    showScreen()
    m.restTimer.control = "start"
    m.remote.setFocus(true)
    print "[HomeCinema] Player: closed, remote returned: "; m.remote.hasFocus()
end sub

' ---- The poster collection ----

sub onFinished(event as object)
    m.finished = event.getData()
    if m.library <> invalid and currentSectionView().isSameNode(m.collectionView) then m.collectionView.callFunc("openCollection", m.library, m.finished)
end sub

function moviesOf(library as object) as object
    if library = invalid then return []
    for i = 0 to library.getChildCount() - 1
        section = library.getChild(i)
        if SectionTitle(section.title) = "Movies" then return section.getChild(0).getChildren(-1, 0)
    end for
    return []
end function

' Movies moved or renamed on the drive keep their posters under their new ids.
sub moveCollected()
    for each move in MatchCollection(moviesOf(m.library), m.finished).moves
        m.stateTask.rekey = move
    end for
end sub

' A video was watched to its end. It is shown once the player has closed.
sub onCollected(event as object)
    m.pendingCollected = event.getData()
    if not m.player.visible then showCollected()
end sub

' A movie's first time: its poster flies in. Again: a star for it. Other videos aren't collected.
sub showCollected()
    collected = m.pendingCollected
    m.pendingCollected = invalid
    if collected = invalid or m.library = invalid then return
    match = MatchCollection(moviesOf(m.library), m.finished)
    entry = CollectedEntry(match, collected.id)
    if entry = invalid then return
    if collected.count > 1
        showNotice(SeenAgainText(collected.count))
        return
    end if
    stopHold()
    stopResting()
    stopClip()
    stopPreviews()
    m.collected.callFunc("showPoster", entry.item, entry.number, match.collected.Count())
end sub

function collectedKey(press as boolean) as boolean
    if press
        m.collected.callFunc("closePoster")
        m.restTimer.control = "start"
    end if
    return true
end function

' ---- The gallery ----

' Minutes before the gallery opens, or 0 for never. Two unless changed in Settings.
function galleryMinutes() as integer
    settings = m.stateTask.settings
    if settings = invalid or settings.gallery = invalid then return 2
    if settings.gallery = "off" then return 0
    return Val(settings.gallery)
end function

sub restartIdle()
    m.idleTimer.control = "stop"
    minutes = galleryMinutes()
    if minutes <= 0 then return
    m.idleTimer.duration = minutes * 60
    m.idleTimer.control = "start"
end sub

' Not over a video, photos, the tests or the entrance. Videos loading for the screen below are stopped.
sub onIdle()
    if m.library = invalid or m.isEntering or m.player.visible or m.isAlbumOpen or m.testScreen.visible or m.gallery.visible or m.collected.visible then return
    stopHold()
    stopResting()
    m.loadAheadTimer.control = "stop"
    stopClip()
    stopPreviews()
    m.isBusyAhead = false
    m.player.callFunc("cancelPrepared")
    settings = m.stateTask.settings
    isMusicOn = (settings = invalid or settings.galleryMusic <> "off")
    m.gallery.callFunc("openGallery", m.library, isMusicOn)
end sub

' OK opens the movie on screen, Play turns the music on or off, and any other button closes the gallery.
function galleryKey(key as string, press as boolean) as boolean
    if not press then return true
    if key = "play"
        value = "off"
        if m.gallery.callFunc("toggleMusic") then value = "on"
        m.stateTask.saveSetting = { name: "galleryMusic", value: value }
        return true
    end if
    item = m.gallery.callFunc("currentItem")
    m.gallery.callFunc("closeGallery")
    restartIdle()
    if key = "OK" and item <> invalid
        m.isSidebarOpen = false
        openDetails(item)
    else if m.isDetailsOpen
        ' Its video was stopped for the gallery
        m.loadAheadTimer.control = "start"
    end if
    m.restTimer.control = "start"
    return true
end function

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
    if m.isEntering then return entranceKey(key, press)
    if m.gallery.visible then return galleryKey(key, press)
    if m.collected.visible then return collectedKey(press)
    if m.player.visible then return false
    restartIdle()
    if m.testScreen.visible
        if not press or key <> "back" then return false
        showTests(false)
        return true
    end if

    stopHold()
    stopResting()
    if not press
        m.restTimer.control = "start"
        return false
    end if
    if m.isBusyAhead then m.releaseTimer.control = "start"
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
        else if m.isAlbumOpen
            closeAlbum()
            showScreen()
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

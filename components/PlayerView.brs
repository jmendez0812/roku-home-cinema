sub init()
    m.video = m.top.findNode("video")
    m.loading = m.top.findNode("loading")
    m.loadingTitle = m.top.findNode("loadingTitle")
    m.loadingText = m.top.findNode("loadingText")
    m.menu = m.top.findNode("menu")
    m.audioList = m.top.findNode("audioList")
    m.subtitleList = m.top.findNode("subtitleList")
    m.sleepList = m.top.findNode("sleepList")
    m.lists = [m.audioList, m.subtitleList, m.sleepList]
    m.listIndex = 0
    for each id in ["controls", "settleTimer", "startTimer", "hideTimer", "jumpTimer", "landTimer", "repeatTimer", "pauseTimer", "pauseScreen", "pausePoster", "pauseChip", "pauseTitle", "pauseFacts", "pauseText", "pauseTime", "pauseDrift", "pauseFloat", "sleepTimer", "sleepTick", "sleepNotice", "sleepText"]
        m[id] = m.top.findNode(id)
    end for
    m.isActive = false
    m.isShowing = false
    m.is24Hour = (CreateObject("roDeviceInfo").GetClockFormat() = "24h")
    ' Minutes the sleep timer was set to, or 0
    m.sleepMinutes = 0
    m.show = m.top.findNode("show")
    m.show.observeField("ended", "onShowEnded")
    resetControls()
    ' { path, startAt, isReady } while a video loads ahead of time
    m.prepared = invalid

    m.video.observeField("bufferingStatus", "onBuffering")
    m.video.observeField("state", "onState")
    m.video.observeField("position", "onPosition")
    m.settleTimer.observeField("fire", "onSettleTimeout")
    m.startTimer.observeField("fire", "onStartTimer")
    m.hideTimer.observeField("fire", "onHideTimer")
    m.jumpTimer.observeField("fire", "jump")
    m.landTimer.observeField("fire", "land")
    m.repeatTimer.observeField("fire", "onRepeat")
    m.pauseTimer.observeField("fire", "onPauseTimer")
    m.sleepTimer.observeField("fire", "onSleepWarning")
    m.sleepTick.observeField("fire", "onSleepTick")
end sub

' ---- Loading ahead ----

sub prepareVideo(item as object, startAt as integer)
    if m.isActive then return
    if m.prepared <> invalid and m.prepared.path = item.filePath and m.prepared.startAt = startAt then return
    cancelPrepared()
    m.prepared = { path: item.filePath, startAt: startAt, isReady: false }
    setVideo(item, startAt)
    bufferPath()
end sub

sub cancelPrepared()
    if m.prepared = invalid then return
    m.prepared = invalid
    m.video.control = "stop"
    m.video.content = invalid
end sub

sub bufferPath()
    content = videoContent()
    content.playStart = m.startAt
    m.video.content = content
    m.video.control = "prebuffer"
end sub

sub onBuffering()
    status = m.video.bufferingStatus
    if m.prepared <> invalid and status <> invalid and status.prebufferDone <> invalid and status.prebufferDone then m.prepared.isReady = true
end sub

' Problems stay silent here. Playing the video tries again and explains them.
sub onPrepareError()
    if m.pathIndex + 1 < m.paths.Count()
        m.pathIndex = m.pathIndex + 1
        bufferPath()
    else
        cancelPrepared()
    end if
end sub

' ---- Playing ----

sub setVideo(item as object, startAt as integer)
    m.item = item
    m.startAt = startAt
    ' Every save of one viewing carries the same number, so it is collected once.
    if m.playId = invalid then m.playId = 0
    m.playId = m.playId + 1
    m.paths = PathVariants(item.filePath)
    m.pathIndex = 0
end sub

sub onRequest()
    request = m.top.request
    prepared = m.prepared
    m.isPrepared = (prepared <> invalid and prepared.path = request.item.filePath and prepared.startAt = request.startAt)
    if m.isPrepared
        m.prepared = invalid
        print "[HomeCinema] Player: loaded ahead, ready: "; prepared.isReady
    else
        cancelPrepared()
        setVideo(request.item, request.startAt)
    end if
    m.hasStarted = false
    ' True once the right place is on screen. Until then the position isn't worth saving.
    m.isSettled = false
    m.lastPosition = 0
    m.savedPosition = m.startAt
    m.duration = 0
    resetControls()
    m.isActive = true
    m.controls.title = m.item.title
    ' Not the video, which could keep some presses for itself
    m.top.setFocus(true)

    settings = invalid
    if m.top.stateTask <> invalid then settings = m.top.stateTask.settings
    choice = invalid
    if settings <> invalid then choice = settings.beforeMovie
    show = ShowBeforeMovie(choice, m.item.sectionName, m.startAt)
    if show <> ""
        ' The movie loads while the show plays.
        if not m.isPrepared
            bufferPath()
            m.isPrepared = true
        end if
        m.isShowing = true
        m.loading.visible = false
        m.show.callFunc("playShow", show)
        return
    end if
    m.loadingTitle.text = m.item.title
    m.loadingText.text = startingText()
    beginPlayback()
end sub

function startingText() as string
    return "Starting. During the video, press Down for audio and subtitles."
end function

sub beginPlayback()
    m.clock = CreateObject("roTimespan")
    m.startTimer.control = "start"
    m.loading.visible = true
    if m.isPrepared
        showVideo()
    else
        playPath()
    end if
end sub

function videoContent() as object
    content = CreateObject("roSGNode", "ContentNode")
    content.title = m.item.title
    content.url = m.paths[m.pathIndex]
    content.streamFormat = StreamFormatFor(m.item.filePath)
    if m.item.subtitleFiles <> invalid and m.item.subtitleFiles.Count() > 0 then content.subtitleTracks = m.item.subtitleFiles
    return content
end function

sub showVideo()
    m.video.visible = true
    m.video.control = "play"
end sub

sub playPath()
    m.isPrepared = false
    m.video.content = videoContent()
    showVideo()
    if m.startAt > 0 then m.video.seek = m.startAt
end sub

sub onState()
    if m.isShowing
        if m.video.state = "error" then onShowLoadError()
        return
    end if
    if not m.isActive
        if m.prepared <> invalid and m.video.state = "error" then onPrepareError()
        return
    end if
    state = m.video.state
    if state = "playing" and not m.hasStarted
        m.hasStarted = true
        m.startTimer.control = "stop"
        m.settleTimer.control = "start"
        if m.startAt = 0 then settle()
    else if state = "paused"
        saveProgress()
    else if state = "finished" and not m.hasStarted
        ' Ended without ever playing, so nothing was watched.
        onPlaybackError()
    else if state = "finished"
        ' Watched to the end, so it leaves Continue Watching.
        m.top.stateTask.save = { id: m.item.videoId, position: 0, duration: videoLength(), isFinished: true, playId: m.playId, nameKey: nameKeyOf(m.item) }
        closePlayer()
    else if state = "error"
        onPlaybackError()
    end if

    if not m.isActive or m.loading.visible then return
    if state <> "paused"
        m.pauseTimer.control = "stop"
        hidePauseScreen()
    end if
    if state = "buffering"
        m.hasBuffered = true
        showControls()
    else if state = "paused"
        showControls()
        m.pauseTimer.control = "start"
    else if state = "playing"
        if m.hasBuffered then land()
        if m.controls.visible then showControls()
    end if
end sub

sub onPosition()
    if not m.isActive or not m.hasStarted then return
    position = Int(m.video.position)
    if not m.isSettled
        ' Seeking lands on the nearest key frame, which can be a little early.
        if position < m.startAt - 30
            ' A video loaded ahead should already start in the right place. If not, jump there once.
            if m.isPrepared
                m.isPrepared = false
                m.video.seek = m.startAt
            end if
            return
        end if
        settle()
    end if
    if m.isJumping
        ' Until the jump lands, the TV may still report the old place.
        if position < m.lastPosition - 12 or position > m.lastPosition + 5 then return
        land()
    end if
    m.lastPosition = position
    if m.video.duration > 0 then m.duration = Int(m.video.duration)
    if Abs(position - m.savedPosition) >= 30 then saveProgress()
    if m.controls.visible then drawControls()
end sub

sub settle()
    if m.isSettled then return
    m.isSettled = true
    m.settleTimer.control = "stop"
    m.loading.visible = false
    print "[HomeCinema] Player: started in "; m.clock.TotalMilliseconds() / 1000; "s, resumed: "; (m.startAt > 0); " path: "; m.pathIndex
end sub

sub onSettleTimeout()
    if not m.isActive or m.isSettled then return
    print "[HomeCinema] Player: the first jump didn't land, trying again"
    m.video.seek = m.startAt
    ' Show the picture either way. Progress is still only saved once the jump lands.
    m.loading.visible = false
end sub

' ---- The show before a movie ----

' Problems stay silent during the show. Playing the video afterwards explains them.
sub onShowLoadError()
    if m.pathIndex + 1 < m.paths.Count()
        m.pathIndex = m.pathIndex + 1
        bufferPath()
    else
        m.isPrepared = false
    end if
end sub

' Black, without words, unless the movie takes a while. Then onStartTimer shows the usual text.
sub onShowEnded()
    if not m.isShowing then return
    m.isShowing = false
    m.loadingTitle.text = ""
    m.loadingText.text = ""
    if not m.isPrepared then m.pathIndex = 0
    beginPlayback()
end sub

' Some problems change nothing that the app is told about, so this looks for itself.
sub onStartTimer()
    if not m.isActive or m.hasStarted then return
    seconds = m.clock.TotalSeconds()
    if seconds >= 3 and m.loadingText.text = ""
        m.loadingTitle.text = m.item.title
        m.loadingText.text = startingText()
    end if
    ' The first moments can still show the state of the video before.
    if (m.video.state = "error" and seconds >= 2) or seconds >= 30
        m.pathIndex = m.paths.Count() - 1
        onPlaybackError()
    end if
end sub

sub onPlaybackError()
    if not m.hasStarted and m.pathIndex + 1 < m.paths.Count()
        m.pathIndex = m.pathIndex + 1
        playPath()
        return
    end if
    ' The TV's error text can contain a file name, so only the number is logged.
    print "[HomeCinema] Player: error "; m.video.errorCode; " state "; m.video.state; " started: "; m.hasStarted; " after "; m.clock.TotalMilliseconds() / 1000; "s"
    ' -5 is Roku's number for an unknown or unsupported format. Read before stopping, which may clear it.
    isFormatError = (m.video.errorCode = -5)
    saveProgress()
    wasPlaying = m.hasStarted
    m.isActive = false
    stopVideo()
    m.loadingText.text = PlaybackProblem(wasPlaying, isFormatError, m.item.formatText, m.item.pictureNote)
    m.loading.visible = true
    m.top.setFocus(true)
end sub

sub saveProgress()
    if not m.isSettled then return
    m.savedPosition = m.lastPosition
    m.top.stateTask.save = { id: m.item.videoId, position: m.lastPosition, duration: m.duration, playId: m.playId, nameKey: nameKeyOf(m.item) }
end sub

function nameKeyOf(item as object) as string
    if item.nameKey = invalid then return ""
    return item.nameKey
end function

sub stopVideo()
    m.startTimer.control = "stop"
    m.settleTimer.control = "stop"
    resetControls()
    m.video.control = "stop"
    m.video.visible = false
    m.video.content = invalid
end sub

sub closePlayer()
    cancelSleep()
    if m.isShowing
        m.isShowing = false
        m.show.callFunc("stopShow")
    end if
    m.isActive = false
    stopVideo()
    m.loading.visible = false
    m.top.closed = true
end sub

' ---- The bar, pausing and skipping ----

sub resetControls()
    for each timer in [m.hideTimer, m.jumpTimer, m.landTimer, m.repeatTimer, m.pauseTimer]
        timer.control = "stop"
    end for
    hidePauseScreen()
    m.controls.visible = false
    m.menu.visible = false
    ' Where the presses so far would go, or -1
    m.target = -1
    ' True from a jump until the picture is there. lastPosition is then the place it is going to.
    m.isJumping = false
    m.hasBuffered = false
    m.isPausedForSkip = false
    m.heldKey = ""
    m.repeats = 0
end sub

sub showControls()
    drawControls()
    ' The menu covers the same part of the screen.
    m.controls.visible = not m.menu.visible
    m.hideTimer.control = "stop"
    m.hideTimer.control = "start"
end sub

sub drawControls()
    now = { position: m.lastPosition, duration: videoLength(), isChoosing: (m.target >= 0), icon: "play", status: "" }
    if m.target >= 0 then now.position = m.target
    if m.video.state = "paused" then now.icon = "pause"
    if m.target < 0 and (m.isJumping or m.video.state = "buffering") then now.status = "Loading"
    m.controls.callFunc("showTimes", now)
end sub

' The bar stays while paused, loading or choosing a place.
sub onHideTimer()
    if m.target < 0 and not m.isJumping and m.video.state = "playing"
        m.controls.visible = false
    else
        m.hideTimer.control = "start"
    end if
end sub

function videoLength() as integer
    if m.video.duration > 0 then return Int(m.video.duration)
    return m.item.lengthSeconds
end function

sub togglePause()
    if m.video.state = "paused"
        m.video.control = "resume"
    else
        m.video.control = "pause"
    end if
    showControls()
end sub

sub startHold(key as string)
    m.heldKey = key
    m.repeats = 0
    m.repeatTimer.duration = 0.4
    m.repeatTimer.control = "start"
    useHeldKey()
end sub

sub onRepeat()
    if m.heldKey = "" then return
    ' Holding can take a while, so the video waits. A few quick presses don't need that.
    if not m.menu.visible and m.repeats = 0 and m.video.state = "playing"
        m.isPausedForSkip = true
        m.video.control = "pause"
    end if
    m.repeats = m.repeats + 1
    useHeldKey()
    m.repeatTimer.duration = 0.1
    m.repeatTimer.control = "start"
end sub

sub stopHold()
    m.heldKey = ""
    m.repeatTimer.control = "stop"
end sub

sub useHeldKey()
    if m.menu.visible
        change = 1
        if m.heldKey = "up" then change = -1
        activeList().callFunc("moveBy", change)
        return
    end if
    if m.target < 0 then m.target = m.lastPosition
    m.target = SkipTarget(m.target, SkipStep(m.heldKey, m.repeats), videoLength())
    m.jumpTimer.control = "stop"
    m.jumpTimer.control = "start"
    showControls()
end sub

sub jump()
    if m.target < 0 then return
    stopHold()
    m.jumpTimer.control = "stop"
    settle()
    m.lastPosition = m.target
    m.target = -1
    m.isJumping = true
    m.hasBuffered = false
    m.jumpClock = CreateObject("roTimespan")
    m.landTimer.control = "stop"
    m.landTimer.control = "start"
    m.video.seek = m.lastPosition
    if m.isPausedForSkip or m.video.state = "paused" then m.video.control = "resume"
    m.isPausedForSkip = false
    showControls()
end sub

sub land()
    if not m.isJumping then return
    m.isJumping = false
    m.landTimer.control = "stop"
    print "[HomeCinema] Player: jump took "; m.jumpClock.TotalMilliseconds() / 1000; "s"
end sub

sub cancelSkip()
    stopHold()
    m.jumpTimer.control = "stop"
    m.target = -1
    if m.isPausedForSkip then m.video.control = "resume"
    m.isPausedForSkip = false
    showControls()
end sub

' ---- Audio and subtitles ----

sub openMenu()
    m.audioTracks = listOrEmpty(m.video.availableAudioTracks)
    names = []
    checked = -1
    for i = 0 to m.audioTracks.Count() - 1
        track = m.audioTracks[i]
        names.Push(TrackLabel(track.Language, track.Name, i + 1))
        if track.Track = m.video.currentAudioTrack then checked = i
    end for
    if names.Count() = 0
        names.Push("Standard")
        checked = 0
    end if
    m.audioList.callFunc("setNames", names, checked)

    m.subtitleTracks = listOrEmpty(m.video.availableSubtitleTracks)
    names = ["Off"]
    checked = 0
    isOn = (LCase(m.video.globalCaptionMode) = "on")
    for i = 0 to m.subtitleTracks.Count() - 1
        track = m.subtitleTracks[i]
        names.Push(TrackLabel(track.Language, track.Description, i + 1))
        if isOn and track.TrackName = m.video.currentSubtitleTrack then checked = i + 1
    end for
    m.subtitleList.callFunc("setNames", names, checked)

    checked = 0
    choices = SleepChoices()
    for i = 0 to choices.Count() - 1
        if choices[i] = m.sleepMinutes then checked = i
    end for
    m.sleepList.callFunc("setNames", SleepNames(m.sleepMinutes, sleepMinutesLeft()), checked)

    hidePauseScreen()
    m.controls.visible = false
    m.menu.visible = true
    if m.audioTracks.Count() > 1
        chooseList(0)
    else
        chooseList(1)
    end if
end sub

sub chooseList(index as integer)
    if index < 0 or index >= m.lists.Count() then return
    m.listIndex = index
    for i = 0 to m.lists.Count() - 1
        m.lists[i].isActive = (i = index)
    end for
end sub

function activeList() as object
    return m.lists[m.listIndex]
end function

sub closeMenu()
    m.menu.visible = false
    if m.video.state <> "playing" then showControls()
    if m.video.state = "paused" then m.pauseTimer.control = "start"
end sub

sub useTrack()
    index = activeList().index
    if m.listIndex = 2
        setSleep(SleepChoices()[index])
    else if m.listIndex = 0
        if index < m.audioTracks.Count() then m.video.audioTrack = m.audioTracks[index].Track
    else if index = 0
        ' Roku has one caption setting for the whole TV, so this also applies to other apps.
        m.video.globalCaptionMode = "Off"
    else
        m.video.subtitleTrack = m.subtitleTracks[index - 1].TrackName
        m.video.globalCaptionMode = "On"
    end if
    closeMenu()
end sub

function listOrEmpty(value as dynamic) as object
    if value = invalid then return []
    return value
end function

' ---- Remote ----

function onKeyEvent(key as string, press as boolean) as boolean
    ' Once closed, the player must never take a press meant for another screen.
    if not m.top.visible then return false
    stopHold()
    if not press then return true
    if m.isShowing
        ' Back leaves the movie. Any other button skips the show.
        if key = "back"
            m.isShowing = false
            m.show.callFunc("stopShow")
            closePlayer()
        else
            m.show.callFunc("skipShow")
        end if
        return true
    end if
    ' A minute before the sleep timer ends, any button keeps the video going.
    if m.sleepNotice.visible
        print "[HomeCinema] Sleep timer: cancelled"
        cancelSleep()
        return true
    end if
    if m.pauseScreen.visible and key <> "back"
        hidePauseScreen()
        if key = "OK" or key = "play"
            togglePause()
        else
            showControls()
            m.pauseTimer.control = "start"
        end if
        return true
    end if
    if key = "back"
        if m.menu.visible
            closeMenu()
        else if m.target >= 0
            cancelSkip()
        else
            if m.isActive then saveProgress()
            closePlayer()
        end if
        return true
    end if
    ' Roku has its own use for this button.
    if key = "options" then return false
    if not m.isActive or m.loading.visible then return true

    if m.menu.visible
        if key = "left"
            chooseList(m.listIndex - 1)
        else if key = "right"
            chooseList(m.listIndex + 1)
        else if key = "up" or key = "down"
            startHold(key)
        else if key = "OK"
            useTrack()
        else if key = "play"
            togglePause()
        end if
    else if key = "OK" or key = "play"
        if m.target >= 0
            jump()
        else
            togglePause()
        end if
    else if key = "up" or key = "down"
        jump()
        openMenu()
    else if SkipStep(key, 0) <> 0
        startHold(key)
    end if
    return true
end function

' ---- The pause screen ----

' A while after pausing, the title and the time it would end, unless something else is going on.
sub onPauseTimer()
    if not m.isActive or m.loading.visible or m.video.state <> "paused" then return
    if m.target >= 0 or m.isJumping or m.isPausedForSkip or m.menu.visible then return
    m.pauseTitle.text = m.item.title
    m.pauseFacts.text = FactsText(m.item, invalid)
    m.pauseText.text = m.item.description
    now = CreateObject("roDateTime")
    now.ToLocalTime()
    secondsLeft = videoLength() - m.lastPosition
    if secondsLeft < 0 then secondsLeft = 0
    m.pauseTime.text = EndsAtText(now.GetHours(), now.GetMinutes(), secondsLeft, m.is24Hour) + "   " + Chr(8226) + "   " + LengthText(secondsLeft) + " left"

    ' Stacked downwards from the middle of the screen
    y = 300
    for each label in [m.pauseChip, m.pauseTitle, m.pauseFacts, m.pauseText, m.pauseTime]
        if label.text <> ""
            label.translation = [302, y]
            y = y + label.boundingRect().height + 18
        end if
    end for
    m.pausePoster.uri = m.item.posterPath
    m.pausePoster.visible = (m.item.posterPath <> "")
    m.controls.visible = false
    m.hideTimer.control = "stop"
    m.pauseScreen.visible = true
    m.pauseDrift.control = "start"
    m.pauseFloat.control = "start"
end sub

sub hidePauseScreen()
    if not m.pauseScreen.visible then return
    m.pauseScreen.visible = false
    m.pauseDrift.control = "stop"
    m.pauseFloat.control = "stop"
end sub

' ---- The sleep timer ----

sub setSleep(minutes as integer)
    cancelSleep()
    if minutes <= 0 then return
    m.sleepMinutes = minutes
    m.sleepClock = CreateObject("roTimespan")
    ' Warns a minute before the end
    m.sleepTimer.duration = minutes * 60 - 60
    m.sleepTimer.control = "start"
    print "[HomeCinema] Sleep timer: "; minutes; " minutes"
end sub

sub cancelSleep()
    m.sleepMinutes = 0
    m.sleepTimer.control = "stop"
    m.sleepTick.control = "stop"
    m.sleepNotice.visible = false
end sub

function sleepSecondsLeft() as integer
    if m.sleepMinutes = 0 then return 0
    return m.sleepMinutes * 60 - m.sleepClock.TotalSeconds()
end function

function sleepMinutesLeft() as integer
    return Int((sleepSecondsLeft() + 59) / 60)
end function

sub onSleepWarning()
    if m.sleepMinutes = 0 or not m.isActive then return
    m.sleepNotice.visible = true
    m.sleepTick.control = "start"
    onSleepTick()
end sub

sub onSleepTick()
    if m.sleepMinutes = 0 then return
    seconds = sleepSecondsLeft()
    if seconds <= 0
        print "[HomeCinema] Sleep timer: stopped the video"
        if m.isActive then saveProgress()
        closePlayer()
        return
    end if
    m.sleepText.text = "Sleep timer: stopping in " + seconds.ToStr() + " seconds. Press any button to keep watching."
end sub

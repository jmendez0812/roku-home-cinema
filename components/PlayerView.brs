sub init()
    m.video = m.top.findNode("video")
    m.loading = m.top.findNode("loading")
    m.loadingTitle = m.top.findNode("loadingTitle")
    m.loadingText = m.top.findNode("loadingText")
    m.menu = m.top.findNode("menu")
    m.audioList = m.top.findNode("audioList")
    m.subtitleList = m.top.findNode("subtitleList")
    m.settleTimer = m.top.findNode("settleTimer")
    m.isActive = false
    ' { path, startAt, isReady } while a video loads ahead of time
    m.prepared = invalid

    m.video.observeField("bufferingStatus", "onBuffering")
    m.video.observeField("state", "onState")
    m.video.observeField("position", "onPosition")
    m.settleTimer.observeField("fire", "onSettleTimeout")
    m.audioList.observeField("itemSelected", "onAudioSelected")
    m.subtitleList.observeField("itemSelected", "onSubtitleSelected")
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
    m.clock = CreateObject("roTimespan")
    m.isActive = true

    m.loadingTitle.text = m.item.title
    m.loadingText.text = "Starting. During the video, press Down for audio and subtitles."
    m.loading.visible = true
    m.menu.visible = false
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
    m.video.setFocus(true)
    m.video.control = "play"
end sub

sub playPath()
    m.isPrepared = false
    m.video.content = videoContent()
    showVideo()
    if m.startAt > 0 then m.video.seek = m.startAt
end sub

sub onState()
    if not m.isActive
        if m.prepared <> invalid and m.video.state = "error" then onPrepareError()
        return
    end if
    state = m.video.state
    if state = "playing" and not m.hasStarted
        m.hasStarted = true
        m.settleTimer.control = "start"
        if m.startAt = 0 then settle()
    else if state = "paused"
        saveProgress()
    else if state = "finished"
        ' Watched to the end, so it leaves Continue Watching.
        m.lastPosition = 0
        m.isSettled = true
        saveProgress()
        closePlayer()
    else if state = "error"
        onPlaybackError()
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
    m.lastPosition = position
    if m.video.duration > 0 then m.duration = Int(m.video.duration)
    if Abs(position - m.savedPosition) >= 30 then saveProgress()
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

sub onPlaybackError()
    if not m.hasStarted and m.pathIndex + 1 < m.paths.Count()
        m.pathIndex = m.pathIndex + 1
        playPath()
        return
    end if
    ' The TV's error text can contain a file name, so only the number is logged.
    print "[HomeCinema] Player: error "; m.video.errorCode
    saveProgress()
    wasPlaying = m.hasStarted
    m.isActive = false
    stopVideo()
    if wasPlaying
        m.loadingText.text = "Playback stopped. Check that the drive is still connected. Press Back to return."
    else
        m.loadingText.text = "This video couldn't be played. The TV may not support its format. Press Back to return."
    end if
    m.loading.visible = true
    m.top.setFocus(true)
end sub

sub saveProgress()
    if not m.isSettled then return
    m.savedPosition = m.lastPosition
    m.top.stateTask.save = { id: m.item.videoId, position: m.lastPosition, duration: m.duration }
end sub

sub stopVideo()
    m.settleTimer.control = "stop"
    m.menu.visible = false
    m.video.control = "stop"
    m.video.visible = false
    m.video.content = invalid
end sub

sub closePlayer()
    m.isActive = false
    stopVideo()
    m.loading.visible = false
    m.top.closed = true
end sub

' ---- Audio and subtitles ----

sub openMenu()
    m.audioTracks = listOrEmpty(m.video.availableAudioTracks)
    labels = []
    checked = -1
    for i = 0 to m.audioTracks.Count() - 1
        track = m.audioTracks[i]
        labels.Push(TrackLabel(track.Language, track.Name, i + 1))
        if track.Track = m.video.currentAudioTrack then checked = i
    end for
    if labels.Count() = 0 then labels.Push("Standard")
    fillList(m.audioList, labels, checked)

    m.subtitleTracks = listOrEmpty(m.video.availableSubtitleTracks)
    labels = ["Off"]
    checked = 0
    isOn = (LCase(m.video.globalCaptionMode) = "on")
    for i = 0 to m.subtitleTracks.Count() - 1
        track = m.subtitleTracks[i]
        labels.Push(TrackLabel(track.Language, track.Description, i + 1))
        if isOn and track.TrackName = m.video.currentSubtitleTrack then checked = i + 1
    end for
    fillList(m.subtitleList, labels, checked)

    m.menu.visible = true
    if m.audioTracks.Count() > 1
        m.audioList.setFocus(true)
    else
        m.subtitleList.setFocus(true)
    end if
end sub

sub fillList(list as object, labels as object, checked as integer)
    content = CreateObject("roSGNode", "ContentNode")
    for each label in labels
        content.createChild("ContentNode").title = label
    end for
    list.content = content
    list.checkedItem = checked
    if checked > 0 then list.jumpToItem = checked
end sub

sub closeMenu()
    m.menu.visible = false
    m.video.setFocus(true)
end sub

sub onAudioSelected()
    index = m.audioList.itemSelected
    if index >= 0 and index < m.audioTracks.Count() then m.video.audioTrack = m.audioTracks[index].Track
    closeMenu()
end sub

sub onSubtitleSelected()
    index = m.subtitleList.itemSelected
    ' Roku has one caption setting for the whole TV, so this also applies to other apps.
    if index = 0
        m.video.globalCaptionMode = "Off"
    else if index > 0 and index <= m.subtitleTracks.Count()
        m.video.subtitleTrack = m.subtitleTracks[index - 1].TrackName
        m.video.globalCaptionMode = "On"
    end if
    closeMenu()
end sub

function listOrEmpty(value as dynamic) as object
    if value = invalid then return []
    return value
end function

function onKeyEvent(key as string, press as boolean) as boolean
    ' Once closed, the player must never take a press meant for another screen.
    if not press or not m.top.visible then return false
    if m.menu.visible
        if key = "back"
            closeMenu()
        else if key = "left"
            m.audioList.setFocus(true)
        else if key = "right"
            m.subtitleList.setFocus(true)
        end if
        return true
    end if
    if key = "back"
        if m.isActive then saveProgress()
        closePlayer()
        return true
    else if (key = "down" or key = "up") and m.isActive and not m.loading.visible
        openMenu()
        return true
    end if
    return false
end function

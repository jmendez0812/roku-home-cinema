sub init()
    m.driveLabel = m.top.findNode("driveLabel")
    m.countLabel = m.top.findNode("countLabel")
    m.hintLabel = m.top.findNode("hintLabel")
    m.resultLabel = m.top.findNode("resultLabel")
    m.pulse = m.top.findNode("pulse")
    m.pulseAnimation = m.top.findNode("pulseAnimation")
    m.menu = m.top.findNode("menu")
    m.video = m.top.findNode("video")
    m.timeout = m.top.findNode("timeout")

    m.tests = testList()
    m.results = {}
    m.notes = {}
    m.videos = []
    m.testRoot = ""
    m.showingVideos = false
    m.session = invalid
    m.dialog = invalid
    m.savedCaptionMode = invalid

    m.menu.observeField("itemFocused", "onItemFocused")
    m.menu.observeField("itemSelected", "onItemSelected")
    m.video.observeField("state", "onVideoState")
    m.video.observeField("position", "onVideoPosition")
    m.timeout.observeField("fire", "onTimeout")
    m.top.observeField("focusedChild", "onFocusChanged")

    showDisplaySupport()
    showTests(0)
end sub

' mode "auto" decides by itself. Mode "ask" needs a person to say what they saw or heard.
function testList() as object
    return [
        { id: "play-plain", title: "Play MKV from the SSD", file: "plain.mkv", mode: "auto"
            hint: "Plays, then jumps to 1:00. Stops by itself." }
        { id: "play-spaces", title: "Spaces and brackets in names", file: "Space Test (2024)/Space Test (2024).mkv", mode: "auto"
            hint: "Same as above, with a name like your movies have." }
        { id: "audio-tracks", title: "Switch audio track", file: "plain.mkv", mode: "ask", action: "audio"
            hint: "The tone should change after about 4 seconds. Then press Back."
            question: "Did the tone change?" }
        { id: "subs-embedded", title: "Subtitles inside the MKV", file: "plain.mkv", mode: "ask", action: "embedded"
            hint: "Look for the words EMBEDDED SUBTITLE. Then press Back."
            question: "Did you see EMBEDDED SUBTITLE?" }
        { id: "subs-srt", title: "Separate .srt subtitles", file: "nosubs.mkv", mode: "ask", action: "sidecar", subtitle: "sidecar.srt"
            hint: "Look for the words SRT FILE SUBTITLE. Then press Back."
            question: "Did you see SRT FILE SUBTITLE?" }
        { id: "subs-vtt", title: "Separate .vtt subtitles", file: "nosubs.mkv", mode: "ask", action: "sidecar", subtitle: "sidecar.vtt"
            hint: "Look for the words VTT FILE SUBTITLE. Then press Back."
            question: "Did you see VTT FILE SUBTITLE?" }
        { id: "bif", title: "Scrubbing thumbnails", file: "nosubs.mkv", mode: "ask", bif: "nosubs.bif"
            hint: "Press Fast Forward and look for small preview pictures. Press Play, then Back."
            question: "Did preview pictures appear while fast-forwarding?" }
        { id: "hdr10", title: "HDR10 video", file: "hdr10.mkv", mode: "ask"
            hint: "Look for an HDR notice as it starts. Then press Back."
            question: "Did the TV show an HDR notice?" }
        { id: "hlg", title: "HLG video", file: "hlg.mkv", mode: "ask"
            hint: "Look for an HDR or HLG notice as it starts. Then press Back."
            question: "Did the TV show an HDR or HLG notice?" }
        { id: "own", title: "Play one of your own videos", mode: "list"
            hint: "Opens a list of videos found on the SSD. Try a few different MKVs." }
    ]
end function

sub showDisplaySupport()
    display = CreateObject("roDeviceInfo").GetDisplayProperties()
    names = [["Hdr10", "HDR10"], ["Hdr10Plus", "HDR10+"], ["HLG", "HLG"], ["DolbyVision", "Dolby Vision"]]
    parts = []
    for each pair in names
        answer = "no"
        if display[pair[0]] = true then answer = "yes"
        parts.Push(pair[1] + ": " + answer)
    end for
    summary = parts.Join("    ")
    m.top.findNode("displayLabel").text = "This TV reports    " + summary
    print "[HomeCinema] TEST display "; summary
end sub

' ---------- Drive and scan ----------

sub onScanTask()
    m.top.scanTask.observeField("status", "onScanStatus")
    m.top.scanTask.observeField("videos", "onVideosFound")
end sub

sub onScanStatus(event as object)
    status = event.getData()
    scanning = (status.state = "scanning")
    m.pulse.visible = scanning
    if scanning
        if m.pulseAnimation.state <> "running" then m.pulseAnimation.control = "start"
    else
        m.pulseAnimation.control = "stop"
    end if

    if status.state = "waiting"
        m.videos = []
        m.testRoot = ""
        m.driveLabel.text = "Connect your SSD to the TV's USB port"
        m.countLabel.text = ""
        return
    end if

    ' A new scan starts with no totals.
    if status.totals = invalid then m.videos = []
    m.testRoot = status.testRoot

    text = "Drive found: " + status.volumes.Join(" ")
    if status.testRoot = "" then text = text + "    (test clips missing: copy _TVApp to the SSD)"
    m.driveLabel.text = text

    if status.totals <> invalid
        t = status.totals
        verb = "Scanning"
        if status.state = "done" then verb = "Scan finished"
        text = verb + ", " + Str(Int(status.seconds * 10) / 10).Trim() + "s:  "
        text = text + t.videos.ToStr() + " videos,  " + t.photos.ToStr() + " photos,  "
        text = text + t.subtitles.ToStr() + " subtitles,  " + t.folders.ToStr() + " folders"
        if t.unsupported > 0 then text = text + ",  " + t.unsupported.ToStr() + " in unsupported formats"
        if t.unreadable > 0 then text = text + ",  " + t.unreadable.ToStr() + " unreadable"
        m.countLabel.text = text
    end if
end sub

sub onVideosFound(event as object)
    m.videos.Append(event.getData())
end sub

' ---------- Menu ----------

sub onFocusChanged()
    if m.top.hasFocus() then m.menu.setFocus(true)
end sub

sub showTests(focusIndex as integer)
    m.showingVideos = false
    titles = []
    for each test in m.tests
        mark = ""
        if m.results.DoesExist(test.id) then mark = m.results[test.id] + "   "
        titles.Push(mark + test.title)
    end for
    fillMenu(titles, focusIndex)
end sub

sub showVideos(focusIndex as integer)
    m.showingVideos = true
    ' Kept separately so a scan still running can't shift the list.
    if focusIndex = 0 then m.listedVideos = firstItems(m.videos, 300)
    titles = []
    for each item in m.listedVideos
        parts = item.path.Split("/")
        titles.Push(parts[parts.Count() - 1])
    end for
    fillMenu(titles, focusIndex)
end sub

function firstItems(list as object, limit as integer) as object
    result = []
    for each item in list
        if result.Count() >= limit then exit for
        result.Push(item)
    end for
    return result
end function

sub fillMenu(titles as object, focusIndex as integer)
    content = CreateObject("roSGNode", "ContentNode")
    for each title in titles
        child = content.createChild("ContentNode")
        child.title = title
    end for
    m.menu.content = content
    if focusIndex < titles.Count() then m.menu.jumpToItem = focusIndex
    showHint(focusIndex)
end sub

sub onItemFocused()
    showHint(m.menu.itemFocused)
end sub

sub showHint(index as integer)
    m.resultLabel.text = ""
    if m.showingVideos
        m.hintLabel.text = "Press OK to play. Check picture and sound, then press Back. Press Back here to return to the tests."
        if m.notes.own <> invalid then m.resultLabel.text = m.notes.own
    else if index >= 0 and index < m.tests.Count()
        test = m.tests[index]
        m.hintLabel.text = test.hint
        if m.notes.DoesExist(test.id) then m.resultLabel.text = m.notes[test.id]
    end if
end sub

sub onItemSelected()
    index = m.menu.itemSelected
    if m.showingVideos
        if index < m.listedVideos.Count() then startOwnVideo(m.listedVideos[index], index)
        return
    end if

    test = m.tests[index]
    if test.mode = "list"
        if m.videos.Count() = 0
            m.resultLabel.text = "No videos found on the SSD yet."
        else
            showVideos(0)
        end if
    else if m.testRoot = ""
        m.resultLabel.text = "Copy the _TVApp folder to the top level of the SSD first."
    else
        startTest(test, index)
    end if
end sub

' ---------- Playback ----------

sub startTest(test as object, index as integer)
    session = {
        id: test.id, mode: test.mode, action: "", question: test.question, index: index
        variants: PathVariants(m.testRoot + test.file), format: StreamFormatFor(test.file)
        subtitle: "", bif: "", isPrivate: false
    }
    if test.action <> invalid then session.action = test.action
    if test.subtitle <> invalid then session.subtitle = m.testRoot + test.subtitle
    if test.bif <> invalid then session.bif = m.testRoot + test.bif
    beginSession(session)
end sub

sub startOwnVideo(item as object, index as integer)
    beginSession({
        id: "own", mode: "ask", action: "", index: index
        question: "Did picture and sound both work?"
        variants: PathVariants(item.path), format: StreamFormatFor(item.path)
        subtitle: "", bif: "", isPrivate: true
    })
end sub

sub beginSession(session as object)
    session.variant = 0
    session.started = false
    session.acted = false
    m.session = session

    if session.action = "embedded" or session.action = "sidecar"
        ' This is the TV's own caption setting, so it is put back afterwards.
        m.savedCaptionMode = m.video.globalCaptionMode
        m.video.globalCaptionMode = "On"
    end if
    playVariant()
end sub

sub playVariant()
    s = m.session
    content = CreateObject("roSGNode", "ContentNode")
    content.url = s.variants[s.variant]
    content.streamFormat = s.format
    if s.subtitle <> ""
        content.subtitleTracks = [{ TrackName: s.subtitle, Language: "eng", Description: "Test" }]
    end if
    if s.bif <> ""
        content.SDBifUrl = s.bif
        content.HDBifUrl = s.bif
        content.FHDBifUrl = s.bif
    end if

    m.video.content = content
    m.video.visible = true
    m.video.setFocus(true)
    m.video.control = "play"
    restartTimeout()
end sub

sub restartTimeout()
    m.timeout.control = "stop"
    m.timeout.control = "start"
end sub

sub onVideoState()
    s = m.session
    if s = invalid then return
    state = m.video.state

    if state = "playing" and not s.started
        s.started = true
        if s.mode <> "auto" then m.timeout.control = "stop"
    else if state = "error"
        if not s.started and s.variant + 1 < s.variants.Count()
            s.variant = s.variant + 1
            playVariant()
        else
            endSession("FAIL", "Playback error " + m.video.errorCode.ToStr() + ". " + m.video.errorMsg)
        end if
    else if state = "finished"
        finishWatching()
    end if
end sub

sub onVideoPosition()
    s = m.session
    if s = invalid or not s.started then return
    position = m.video.position

    if s.mode = "auto"
        if not s.acted and position >= 3
            s.acted = true
            m.video.seek = 60
            restartTimeout()
        else if s.acted and position >= 60.5 and position < 80
            endSession("PASS", "Played, then jumped to 1:00.")
        end if
    else if s.action = "audio" and not s.acted and position >= 4
        s.acted = true
        tracks = listOrEmpty(m.video.availableAudioTracks)
        if tracks.Count() < 2
            endSession("FAIL", "The TV found " + tracks.Count().ToStr() + " audio track(s) instead of 2.")
            return
        end if
        for each track in tracks
            if track.Track <> m.video.currentAudioTrack
                m.video.audioTrack = track.Track
                exit for
            end if
        end for
    else if s.action = "embedded" and not s.acted and position >= 1
        s.acted = true
        tracks = listOrEmpty(m.video.availableSubtitleTracks)
        if tracks.Count() = 0
            endSession("FAIL", "The TV found no subtitles inside the MKV.")
        else
            m.video.subtitleTrack = tracks[0].TrackName
        end if
    else if s.action = "sidecar" and not s.acted
        s.acted = true
        m.video.subtitleTrack = s.subtitle
    end if
end sub

sub onTimeout()
    if m.session = invalid then return
    if m.session.started
        endSession("FAIL", "It played, but jumping to 1:00 did not work.")
    else
        endSession("FAIL", "Nothing played within 25 seconds.")
    end if
end sub

' The person pressed Back, or the clip reached its end.
sub finishWatching()
    s = m.session
    if s.mode = "auto" or not s.started
        endSession("", "Stopped before the test finished.")
        return
    end if
    s.details = playbackDetails()
    stopVideo()

    dialog = CreateObject("roSGNode", "StandardMessageDialog")
    dialog.title = "What happened?"
    dialog.message = [s.question]
    dialog.buttons = ["Yes", "No"]
    dialog.observeField("buttonSelected", "onAnswer")
    dialog.observeField("wasClosed", "onDialogClosed")
    m.dialog = dialog
    m.top.getScene().dialog = dialog
end sub

sub onAnswer()
    if m.dialog = invalid or m.session = invalid then return
    if m.dialog.buttonSelected = 0
        m.session.answer = "PASS"
    else
        m.session.answer = "FAIL"
    end if
    m.dialog.close = true
end sub

sub onDialogClosed()
    if m.dialog = invalid then return
    m.dialog = invalid
    if m.session = invalid then return
    if m.session.answer = invalid
        endSession("", "Not answered.")
    else
        endSession(m.session.answer, "Your answer.")
    end if
end sub

function playbackDetails() as string
    form = "plain"
    if m.session.variant > 0 then form = "encoded"
    audioCount = listOrEmpty(m.video.availableAudioTracks).Count().ToStr()
    subtitleCount = listOrEmpty(m.video.availableSubtitleTracks).Count().ToStr()
    text = "video " + m.video.videoFormat + ", audio " + m.video.audioFormat
    return text + ", audio tracks " + audioCount + ", subtitle tracks " + subtitleCount + ", path " + form
end function

function listOrEmpty(value as dynamic) as object
    if value = invalid then return []
    return value
end function

sub stopVideo()
    m.timeout.control = "stop"
    m.video.control = "stop"
    m.video.visible = false
    if m.savedCaptionMode <> invalid
        m.video.globalCaptionMode = m.savedCaptionMode
        m.savedCaptionMode = invalid
    end if
end sub

' result is "PASS", "FAIL" or "" when there was no verdict.
sub endSession(result as string, note as string)
    s = m.session
    details = s.details
    if details = invalid then details = playbackDetails()
    ' Cleared first so stopping the video can't trigger these handlers again.
    m.session = invalid
    stopVideo()

    if result <> "" then m.results[s.id] = result
    m.notes[s.id] = note + " (" + details + ")"

    ' Error text can contain a file name, so it is never logged for the family's own videos.
    logNote = note
    if s.isPrivate then logNote = ""
    label = result
    if label = "" then label = "NO RESULT"
    print "[HomeCinema] TEST "; s.id; " "; label; " | "; details; " | "; logNote

    nextIndex = s.index
    if s.isPrivate
        showVideos(nextIndex)
    else
        if result <> "" and nextIndex + 1 < m.tests.Count() then nextIndex = nextIndex + 1
        showTests(nextIndex)
        m.resultLabel.text = "Last test: " + label + ". " + m.notes[s.id]
    end if
    m.menu.setFocus(true)
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not press or key <> "back" then return false
    if m.session <> invalid and m.dialog = invalid
        finishWatching()
        return true
    else if m.showingVideos
        showTests(m.tests.Count() - 1)
        return true
    end if
    ' Roku OS closes the app.
    return false
end function

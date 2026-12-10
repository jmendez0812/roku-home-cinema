' Runs the real screens and presses remote buttons. Started by remote.test.mjs.
sub Main()
    m.failures = 0
    scene = CreateObject("roSGNode", "HomeScene")
    m.scene = scene
    tasks = scene.findNode("scanTask")
    state = scene.findNode("stateTask")
    testEntrance()
    tasks.status = { state: "waiting" }
    check("the show goes on without a drive", scene.findNode("entranceFade").control = "start", false)
    press("OK")
    check("a button opens the app", scene.findNode("entranceFade").control, "start")
    scene.findNode("entranceFade").state = "stopped"
    check("entrance is gone", scene.findNode("entrance").visible, false)
    check("message without a drive", scene.findNode("message").visible, true)
    check("back closes the app without a drive", press("back"), false)

    loadDrive(tasks)
    expect("starts on Play", "button Play")
    expectPress("right", "button More Info")
    expectPress("right", "button More Info")
    expectPress("left", "button Play")
    expectPress("left", "sidebar 0")
    expectPress("right", "button Play")

    ' Rows: Recently Added, Movies, TV Shows, Family, Photos
    expectPress("down", "card Recent 1")
    expectPress("down", "card Movie 1")
    ' The complaint that started this: Up, then Right at once, must move in the upper row.
    expectPress("up", "card Recent 1")
    expectPress("right", "card Recent 2")
    expectPress("down", "card Movie 2")
    for i = 3 to 12
        expectPress("right", "card Movie " + i.ToStr())
    end for
    expectPress("down", "card Episode 2")
    expectPress("down", "card Family 1")
    expectPress("down", "card Album 1")
    expectPress("down", "card Album 1")
    expectPress("up", "card Family 1")
    expectPress("up", "card Episode 1")
    expectPress("up", "card Movie 6")
    expectPress("back", "button Play")
    expectPress("back", "sidebar 0")
    check("back in the sidebar closes the app", press("back"), false)

    ' Library
    expectPress("down", "sidebar 1")
    expectPress("down", "sidebar 2")
    expectPress("OK", "card Movie 1")
    expectPress("down", "card Movie 8")
    expectPress("down", "card Movie 15")
    expectPress("right", "card Movie 16")
    expectPress("down", "card Movie 16")
    expectPress("up", "card Movie 9")
    expectPress("OK", "button Play")
    check("details open", scene.findNode("detailsView").visible, true)

    ' Back, after watching from the details screen
    player = scene.findNode("player")
    expectPress("OK", "nothing")
    check("player takes Back while open", player.callFunc("onKeyEvent", "back", true), true)
    check("player closed", player.visible, false)
    check("remote returned", scene.findNode("remote").hasFocus(), true)
    check("closed player ignores Back", player.callFunc("onKeyEvent", "back", true), false)
    expect("details again", "button Play")

    ' The open title loads ahead, at the right place
    video = player.getChild(0)
    state.entries = { movie9: { position: 600, duration: 1200, time: 5 } }
    scene.callFunc("prepareVideo")
    check("loads ahead", video.control, "prebuffer")
    check("loads from the saved place", video.content.playStart, 595)
    expectPress("OK", "nothing")
    check("plays what was loaded", video.control, "play")
    check("keeps what was loaded", video.content.playStart, 595)
    player.callFunc("onKeyEvent", "back", true)
    scene.callFunc("prepareVideo")
    press("right")
    expect("start over", "button Start over")
    press("OK")
    check("start over drops what was loaded", video.content.playStart = 595, false)
    player.callFunc("onKeyEvent", "back", true)
    state.entries = {}
    scene.callFunc("prepareVideo")
    check("loads from the start", video.control, "prebuffer")
    expectPress("left", "button Play")
    expectPress("back", "card Movie 9")
    check("leaving stops the loading", video.control, "stop")

    ' Holding Left stops at the first card
    for i = 1 to 4
        press("right")
        release("right")
    end for
    expect("before holding", "card Movie 13")
    press("left")
    for i = 1 to 12
        scene.callFunc("onHold")
    end for
    expect("held Left", "card Movie 8")
    release("left")
    scene.callFunc("onHold")
    expect("nothing repeats after release", "card Movie 8")
    expectPress("left", "sidebar 2")
    expectPress("down", "sidebar 3")
    expectPress("down", "sidebar 4")
    expectPress("right", "card Movie 1")
    expectPress("back", "button Play")

    testPreviews(scene, tasks)
    testLists(scene, state)
    testSearch()
    testPlayer(scene, state)
    testBeforeMovie(scene, state)
    testAlbum(scene)

    ' Watching. Home rows started over, because progress changed while its banner was selected.
    press("down")
    press("down")
    expectPress("play", "nothing")
    check("player open", scene.findNode("player").visible, true)
    state.entries = { movie1: { position: 600, duration: 1200, time: 5 } }
    scene.findNode("player").callFunc("onKeyEvent", "back", true)
    expect("after watching", "card Movie 1")
    press("up")
    expectPress("up", "card Movie 1")
    ' Resting there loads the video ahead, and OK uses it
    video = scene.findNode("player").getChild(0)
    scene.callFunc("onRest")
    check("Continue Watching loads ahead", video.control, "prebuffer")
    check("no preview there", scene.findNode("preview").visible, false)
    press("right")
    scene.callFunc("releaseVideos")
    check("moving on stops the loading", video.control, "stop")
    scene.callFunc("onRest")
    expectPress("OK", "nothing")
    scene.callFunc("releaseVideos")
    check("plays what Continue Watching loaded", video.content.playStart, 595)
    check("still playing", video.control, "play")
    scene.findNode("player").callFunc("onKeyEvent", "back", true)
    check("first row is Continue Watching", scene.findNode("homeView").callFunc("handleKey", "OK"), true)
    check("resumes 5 seconds early", scene.findNode("player").request.startAt, 595)
    state.entries = {}
    scene.findNode("player").closed = true
    expect("finished video leaves the row", "card Recent 1")

    ' A drive pulled out and returned
    tasks.status = { state: "waiting" }
    expect("no drive", "nothing")
    loadDrive(tasks)
    expectHighlight("drive returned")

    ' Settings
    press("back")
    press("back")
    for i = 1 to 7
        press("down")
    end for
    expectPress("OK", "button Scan again")
    expectPress("down", "button SSD tests")
    expectPress("down", "button Before the movie")
    showLabel = scene.findNode("showLabel")
    check("starts without a show", showLabel.text, "Off")
    press("OK")
    check("OK picks the next show", showLabel.text, "Logo and sound")
    check("and saves it", state.saveSetting.value, "logo")
    for i = 1 to 6
        press("OK")
    end for
    check("goes round to Off", showLabel.text, "Off")
    expectPress("down", "button Gallery when idle")
    galleryLabel = scene.findNode("galleryLabel")
    check("gallery after 2 minutes", galleryLabel.text, "After 2 minutes")
    press("OK")
    check("then 5", galleryLabel.text, "After 5 minutes")
    check("saves the gallery setting", state.saveSetting.value, "5")
    for i = 1 to 3
        press("OK")
    end for
    check("round to 2 again", galleryLabel.text, "After 2 minutes")
    expectPress("down", "button Gallery when idle")
    expectPress("up", "button Before the movie")
    expectPress("up", "button SSD tests")
    expectPress("up", "button Scan again")
    expectPress("left", "sidebar 7")
    testRoulette(scene, tasks)
    testGallery(scene, state)
    testCollection(scene, state)
    expectPress("back", "button Play")

    ' Any mix of presses leaves exactly one thing highlighted.
    keys = ["up", "down", "left", "right", "right", "down", "left", "OK", "back", "options"]
    seed = 7
    for i = 1 to 400
        seed = (seed * 137 + 59) mod 10007
        key = keys[seed mod keys.Count()]
        if not (key = "back" and scene.findNode("sidebar").isActive) then press(key)
        if scene.findNode("player").visible then scene.findNode("player").closed = true
        if scene.findNode("testScreen").visible then press("back")
        if i mod 3 = 0 then scene.callFunc("onRest")
        expectHighlight("mixed press " + i.ToStr() + " " + key)
    end for
    if m.failures = 0 then print "FINISHED"
end sub

' Uses screens of its own. Leaves the main one with its show running.
sub testEntrance()
    main = m.scene
    ' The whole show: clip, logo over its dark end, then the home screen
    m.scene = CreateObject("roSGNode", "HomeScene")
    view = childById(m.scene, "entrance")
    body = childById(view, "entranceBody")
    clip = childById(body, "entranceClip")
    logo = childById(body, "entranceLogo")
    fade = childById(view, "entranceFade")
    m.scene.callFunc("startEntrance", true)
    check("clip plays", clip.control, "play")
    check("splash stays until it does", childById(body, "entranceCover").visible, true)
    clip.duration = 6
    clip.state = "playing"
    check("then the clip shows", childById(body, "entranceCover").visible, false)
    loadDrive(childById(m.scene, "scanTask"))
    clip.position = 3
    check("no logo yet", logo.visible, false)
    clip.position = 4.2
    check("logo at the end", logo.visible, true)
    check("clip goes on", clip.control, "play")
    clip.state = "finished"
    check("waits for the logo", fade.control = "start", false)
    logo.isDone = true
    check("then the app opens", fade.control, "start")
    check("remote works at once", press("right"), true)

    ' Skipped before the library is there
    m.scene = CreateObject("roSGNode", "HomeScene")
    view = childById(m.scene, "entrance")
    body = childById(view, "entranceBody")
    clip = childById(body, "entranceClip")
    m.scene.callFunc("startEntrance", true)
    clip.state = "playing"
    check("Back only skips", press("back"), true)
    check("clip stops", clip.control, "stop")
    check("logo stays", childById(body, "entranceLogo").visible, true)
    check("nothing to open yet", childById(view, "entranceFade").control = "start", false)
    check("then Back closes the app", press("back"), false)
    loadDrive(childById(m.scene, "scanTask"))
    check("opens with the library", childById(view, "entranceFade").control, "start")

    ' A clip that fails leaves the logo
    m.scene = CreateObject("roSGNode", "HomeScene")
    body = childById(childById(m.scene, "entrance"), "entranceBody")
    m.scene.callFunc("startEntrance", true)
    childById(body, "entranceClip").state = "error"
    check("logo after a broken clip", childById(body, "entranceLogo").visible, true)

    m.scene = main
    main.callFunc("startEntrance", false)
end sub

' Starts and ends on the home screen's Play button.
sub testPreviews(scene as object, tasks as object)
    preview = scene.findNode("preview")
    window = preview.getChild(1)
    clip = window.getChild(0)
    scene.callFunc("onRest")
    check("no preview on the banner", preview.visible, false)
    press("down")
    scene.callFunc("onRest")
    check("no preview without anything to show", preview.visible, false)

    item = tasks.recent.getChild(0)
    tasks.details = { recent1: { lengthSeconds: 1000, hdrText: "", qualityText: "1080p", audioText: "English", subtitleText: "" } }
    check("details reach the item", item.lengthSeconds, 1000)
    scene.callFunc("onRest")
    check("preview of the movie", preview.visible, true)
    check("preview is past the titles", clip.content.playStart, 200)
    check("preview plays", clip.control, "play")
    check("preview is silent", clip.mute, true)
    clip.state = "playing"
    check("picture makes way", preview.getChild(2).visible, false)
    expectPress("right", "card Recent 2")
    check("moving hides the preview", preview.visible, false)
    scene.callFunc("releaseVideos")
    check("moving stops the preview", clip.control, "stop")

    ' HDR movies only get a picture, unless there is a clip.
    press("left")
    item.hdrText = "HDR10"
    item.backdropPath = "ext1:/a.jpg"
    scene.callFunc("onRest")
    check("HDR shows its picture", preview.visible, true)
    check("HDR doesn't play", clip.control, "stop")
    item.clipPath = "ext1:/_TVApp/pictures/a.mp4"
    scene.callFunc("onRest")
    check("clip plays", clip.content.url, "ext1:/_TVApp/pictures/a.mp4")
    clip.state = "finished"
    check("picture stays after the clip", preview.visible, true)
    scene.callFunc("onRest")
    expectPress("OK", "button Play")
    check("details hide the preview", preview.visible, false)
    scene.callFunc("prepareVideo")
    check("preview stops before the details clip", clip.control, "stop")
    details = scene.findNode("detailsView")
    behind = details.getChild(0).getChild(0)
    picture = details.getChild(1)
    video = scene.findNode("player").getChild(0)
    check("details play the clip", behind.control, "play")
    check("picture stays until it plays", picture.visible, true)
    behind.state = "playing"
    check("then the clip shows", picture.visible, false)
    check("the video waits", video.control = "prebuffer", false)
    behind.state = "finished"
    check("picture returns", picture.visible, true)
    check("then the video loads", video.control, "prebuffer")
    badges = childById(childById(details, "column"), "badges")
    check("quality badge", badges.getChild(0).getChild(0).text, "1080p")
    check("HDR badge", badges.getChild(1).getChild(0).text, "HDR10")
    tasks.details = { recent1: { hdrText: "Dolby Vision", pictureNote: "Plays in HDR10." } }
    check("badge follows the file", badges.getChild(1).getChild(0).text, "Dolby Vision")
    check("note shows", childById(childById(details, "column"), "noteLabel").text, "Plays in HDR10.")
    press("back")
    press("OK")
    scene.callFunc("prepareVideo")
    behind.state = "playing"
    expectPress("OK", "nothing")
    check("Play stops the clip", behind.control, "stop")
    check("Play starts the video", video.control, "play")
    scene.findNode("player").callFunc("onKeyEvent", "back", true)
    expect("back on details", "button Play")
    check("picture is back", picture.visible, true)
    scene.callFunc("prepareVideo")
    check("after watching, the video loads at once", video.control, "prebuffer")
    scene.callFunc("onRest")
    check("no preview over the details", preview.visible, false)

    ' A started title skips the clip
    state = scene.findNode("stateTask")
    state.entries = { recent1: { position: 600, duration: 1200, time: 5 } }
    press("back")
    expectPress("OK", "button Resume")
    scene.callFunc("prepareVideo")
    check("no clip before Resume", behind.control, "stop")
    check("Resume loads straight away", video.control, "prebuffer")
    check("at the right place", video.content.playStart, 595)
    state.entries = {}
    press("back")
    expectPress("back", "button Play")

    ' The large title plays its clip in place of its picture
    bannerClip = childById(childById(scene.findNode("homeView"), "banner"), "clip").getChild(0)
    scene.callFunc("onRest")
    check("banner plays its clip", bannerClip.content.url, "ext1:/_TVApp/pictures/a.mp4")
    check("banner clip is silent", bannerClip.mute, true)
    bannerClip.state = "playing"
    press("right")
    release("right")
    scene.callFunc("releaseVideos")
    scene.callFunc("onRest")
    check("moving between its buttons keeps it", bannerClip.control, "play")
    press("left")
    release("left")
    banner = childById(scene.findNode("homeView"), "banner")
    bannerClip.state = "finished"
    check("then the next title", childById(banner, "titleLabel").text, "Recent 2")
    banner.callFunc("showNext")
    for i = 1 to 4
        if childById(banner, "titleLabel").text <> "Recent 1" then banner.callFunc("showNext")
    end for
    scene.callFunc("onRest")
    press("down")
    scene.callFunc("releaseVideos")
    check("leaving the banner stops it", bannerClip.control, "stop")
    expectPress("up", "button Play")
    scene.callFunc("onRest")
    expectPress("OK", "nothing")
    check("playing stops the banner clip", bannerClip.control, "stop")
    scene.findNode("player").callFunc("onKeyEvent", "back", true)
    expect("after the banner", "button Play")
end sub

' Starts and ends on the home screen's Play button.
sub testPlayer(scene as object, state as object)
    player = scene.findNode("player")
    video = player.getChild(0)
    controls = childById(player, "controls")
    menu = childById(player, "menu")
    time = childById(controls, "playerTime")
    press("OK")
    check("player has the remote", player.hasFocus(), true)
    playerKey(player, "right")
    check("no bar before it starts", controls.visible, false)
    video.duration = 6000
    video.state = "playing"
    video.position = 1000
    check("no bar while watching", controls.visible, false)

    playerKey(player, "OK")
    check("OK pauses", video.control, "pause")
    video.state = "paused"
    player.callFunc("onHideTimer")
    check("bar stays while paused", controls.visible, true)
    check("shows the time", time.text, "16:40")
    check("shows the time left", childById(controls, "playerLeft").text, "-1:23:20")
    playerKey(player, "play")
    check("Play goes on", video.control, "resume")
    video.state = "playing"
    player.callFunc("onHideTimer")
    check("bar goes away", controls.visible, false)

    ' Quick presses become one jump
    video.seek = 0
    playerKey(player, "right")
    playerKey(player, "right")
    playerKey(player, "left")
    check("no jump yet", video.seek, 0)
    check("shows the place", time.text, "17:30")
    player.callFunc("jump")
    check("one jump", video.seek, 1050)
    video.position = 1001
    check("ignores the old place", time.text, "17:30")
    video.state = "buffering"
    check("shows loading", childById(controls, "playerStatus").text, "Loading")
    player.callFunc("onHideTimer")
    check("bar stays while loading", controls.visible, true)
    video.state = "playing"
    video.position = 1046
    check("landed", time.text, "17:26")
    check("loading is over", childById(controls, "playerStatus").text, "")

    ' Holding pauses, and Back changes your mind
    player.callFunc("onKeyEvent", "right", true)
    player.callFunc("onRepeat")
    check("holding pauses", video.control, "pause")
    video.state = "paused"
    player.callFunc("onKeyEvent", "right", false)
    player.callFunc("onRepeat")
    check("release stops it", time.text, "18:26")
    playerKey(player, "back")
    check("Back cancels the jump", video.seek, 1050)
    check("and goes on", video.control, "resume")
    check("without closing", player.visible, true)
    video.state = "playing"
    player.callFunc("onKeyEvent", "left", true)
    player.callFunc("onRepeat")
    video.state = "paused"
    playerKey(player, "OK")
    check("OK jumps at once", video.seek, 1026)
    check("and plays", video.control, "resume")
    video.state = "buffering"
    video.state = "playing"

    ' Audio and subtitles
    video.availableAudioTracks = [{ Track: "1", Language: "eng", Name: "" }, { Track: "2", Language: "spa", Name: "" }]
    video.currentAudioTrack = "1"
    tracks = []
    for i = 1 to 12
        tracks.Push({ TrackName: "s" + i.ToStr(), Language: "eng", Description: "Number " + i.ToStr() })
    end for
    video.availableSubtitleTracks = tracks
    video.globalCaptionMode = "Off"
    playerKey(player, "down")
    check("menu opens", menu.visible, true)
    check("bar makes way", controls.visible, false)
    playerKey(player, "down")
    playerKey(player, "down")
    playerKey(player, "OK")
    check("audio chosen", video.audioTrack, "2")
    check("menu closes", menu.visible, false)
    playerKey(player, "down")
    playerKey(player, "right")
    player.callFunc("onKeyEvent", "down", true)
    for i = 1 to 20
        player.callFunc("onRepeat")
    end for
    check("holding in the menu doesn't pause", video.control, "resume")
    playerKey(player, "OK")
    check("last subtitles", video.subtitleTrack, "s12")
    check("subtitles on", video.globalCaptionMode, "On")
    video.currentSubtitleTrack = "s12"
    playerKey(player, "up")
    playerKey(player, "right")
    subtitles = menu.getChild(2)
    check("opens on the subtitles in use", subtitles.index, 12)
    check("and shows them", subtitles.getChild(4).getChild(7).text, "English - Number 12")
    playerKey(player, "back")
    check("Back closes the menu", menu.visible, false)
    check("but not the video", player.visible, true)

    ' The pause screen
    pauseScreen = childById(player, "pauseScreen")
    playerKey(player, "OK")
    video.state = "paused"
    player.callFunc("onPauseTimer")
    check("pause screen after a while", pauseScreen.visible, true)
    check("instead of the bar", controls.visible, false)
    check("says when it ends", Left(childById(pauseScreen, "pauseTime").text, 8), "Ends at ")
    check("shows the title", childById(pauseScreen, "pauseTitle").text, "Recent 1")
    playerKey(player, "left")
    check("other buttons bring back the bar", pauseScreen.visible, false)
    check("bar is back", controls.visible, true)
    check("without skipping", video.seek, 1026)
    player.callFunc("onPauseTimer")
    playerKey(player, "OK")
    check("OK goes on from the pause screen", video.control, "resume")
    check("and the screen goes", pauseScreen.visible, false)
    video.state = "playing"
    player.callFunc("onPauseTimer")
    check("never while playing", pauseScreen.visible, false)

    ' Sleep timer, in a third column of the menu
    sleepList = menu.getChild(3)
    notice = childById(player, "sleepNotice")
    playerKey(player, "down")
    playerKey(player, "right")
    playerKey(player, "right")
    check("sleep timer column", sleepList.isActive, true)
    check("starts off", sleepList.index, 0)
    playerKey(player, "down")
    playerKey(player, "OK")
    check("menu closes after choosing", menu.visible, false)
    playerKey(player, "down")
    check("shows the time left", sleepList.getChild(4).getChild(1).text, "30 minutes (30 left)")
    playerKey(player, "back")
    player.callFunc("onSleepWarning")
    check("warns before stopping", notice.visible, true)
    check("says how long", Left(childById(notice, "sleepText").text, 24), "Sleep timer: stopping in")
    playerKey(player, "left")
    check("any button keeps watching", notice.visible, false)
    check("without skipping", video.seek, 1026)
    check("still open", player.visible, true)
    player.callFunc("onSleepWarning")
    check("the timer is off", notice.visible, false)

    playerKey(player, "right")
    player.callFunc("jump")
    playerKey(player, "back")
    check("then Back closes it", player.visible, false)
    check("saves where the jump was going", state.save.position, 1056)
    check("bar is gone", controls.visible, false)
    video.state = "stopped"
    video.duration = 0
    expect("after the video", "button Play")

    ' Videos the TV can't play: it may say so, or just end
    message = childById(childById(player, "loading"), "loadingText")
    for each ending in ["error", "finished"]
        state.save = { id: "none" }
        press("OK")
        ' Once for each way to write the path
        video.state = ending
        video.state = ending
        check("stays open after " + ending, player.visible, true)
        check("explains " + ending, Left(message.text, 30), "This video couldn't be played.")
        check("progress is kept after " + ending, state.save.id, "none")
        playerKey(player, "back")
        check("Back closes the message", player.visible, false)
        video.state = "stopped"
    end for
    press("OK")
    player.callFunc("onStartTimer")
    check("waits at first", Left(message.text, 8), "Starting")
    video.state = "playing"
    player.callFunc("onStartTimer")
    check("leaves a started video alone", player.visible and video.visible, true)
    playerKey(player, "back")
    video.state = "stopped"
    expect("after the messages", "button Play")
end sub

' A movie from the start: the show plays while it loads. Ends where it started.
sub testBeforeMovie(scene as object, state as object)
    player = scene.findNode("player")
    video = player.getChild(0)
    show = childById(player, "show")
    movie = CreateObject("roSGNode", "ContentNode")
    movie.title = "Film"
    movie.addFields({ filePath: "ext1:/Film.mkv", videoId: "film", subtitleFiles: [], sectionName: "movies", formatText: "", pictureNote: "" })
    state.settings = { beforeMovie: "nova" }

    player.visible = true
    player.request = { item: movie, startAt: 0 }
    check("show plays", show.visible, true)
    check("movie loads behind it", video.control, "prebuffer")
    check("movie hidden", video.visible, false)
    check("NOVA numbers", childById(childById(show, "countdown"), "countRing").uri, "pkg:/images/show_ring_nova.png")
    check("its sound", childById(show, "showSound").uri, "pkg:/sounds/show_nova.wav")
    video.state = "buffering"
    check("loading doesn't end it", show.visible, true)
    playerKey(player, "right")
    check("a button skips it", show.visible, false)
    check("movie starts", video.control, "play")
    check("without words at first", childById(childById(player, "loading"), "loadingTitle").text, "")
    playerKey(player, "back")

    ' Ends by itself
    state.settings = { beforeMovie: "doors" }
    player.visible = true
    player.request = { item: movie, startAt: 0 }
    check("doors open", childById(childById(show, "doorsShow"), "doorLeft").uri, "pkg:/images/show_door_left.jpg")
    childById(show, "doorAnim").state = "stopped"
    check("then the movie", video.control, "play")
    check("pictures let go", childById(childById(show, "doorsShow"), "doorLeft").uri, "")
    playerKey(player, "back")

    ' Back leaves at once, and a file that fails still ends in the usual message
    player.visible = true
    player.request = { item: movie, startAt: 0 }
    playerKey(player, "back")
    check("Back leaves", player.visible, false)
    check("and stops loading", video.control, "stop")
    check("and the show", show.visible, false)
    player.visible = true
    player.request = { item: movie, startAt: 0 }
    video.state = "error"
    video.state = "error"
    check("no message during the show", show.visible, true)
    childById(show, "doorAnim").state = "stopped"
    check("tries again after it", video.control, "play")
    playerKey(player, "back")
    video.state = "stopped"

    ' Resuming and other sections start at once
    player.visible = true
    player.request = { item: movie, startAt: 600 }
    check("no show when resuming", show.visible, false)
    playerKey(player, "back")
    movie.sectionName = "tv"
    player.visible = true
    player.request = { item: movie, startAt: 0 }
    check("no show for episodes", show.visible, false)
    playerKey(player, "back")
    state.settings = {}
    expect("after the shows", "button Play")
end sub

' Starts and ends on the home screen's Play button.
sub testAlbum(scene as object)
    for i = 1 to 5
        press("down")
    end for
    expect("album card", "card Album 1")
    expectPress("OK", "photo 1")
    check("sidebar hidden", scene.findNode("sidebar").visible, false)
    expectPress("left", "photo 1")
    expectPress("up", "photo 1")
    expectPress("right", "photo 2")
    expectPress("down", "photo 8")
    for i = 1 to 6
        press("down")
    end for
    expect("eighth row", "photo 44")
    release("down")
    expectPress("down", "photo 50")
    expectPress("down", "photo 50")
    expectPress("right", "photo 50")

    view = scene.findNode("albumView")
    viewer = childById(view, "photoViewer")
    slots = [childById(viewer, "photo0"), childById(viewer, "photo1"), childById(viewer, "photo2")]
    expectPress("OK", "showing 50")
    loadPhotos(viewer, slots)
    check("shows the last photo", shownPhoto(slots), "l50")
    check("loads both sides", hasPhoto(slots, "l49") and hasPhoto(slots, "l1"), true)
    expectPress("right", "showing 50")
    expectPress("left", "showing 49")
    check("the next one is there at once", shownPhoto(slots), "l49")
    loadPhotos(viewer, slots)

    ' Held: the photos passed over are never loaded
    for i = 1 to 10
        press("left")
    end for
    release("left")
    expect("held Left", "showing 39")
    loadPhotos(viewer, slots)
    check("shows where it stopped", shownPhoto(slots), "l39")

    viewer.callFunc("onSlide")
    expect("no slideshow yet", "showing 39")
    press("play")
    viewer.callFunc("onSlide")
    expect("slideshow moves on", "showing 40")
    press("OK")
    viewer.callFunc("onSlide")
    expect("slideshow paused", "showing 40")
    expectPress("back", "photo 40")
    check("photos let go", hasPhoto(slots, "l40"), false)
    press("down")
    press("down")
    expectPress("play", "showing 50")
    loadPhotos(viewer, slots)
    viewer.callFunc("onSlide")
    expect("slideshow starts over", "showing 1")
    press("back")
    viewer.callFunc("onSlide")
    expect("Back ends the slideshow", "photo 1")
    expectPress("back", "card Album 1")
    expectPress("back", "button Play")
end sub

' Plays the part of the TV: the timer fires, and every photo loads.
sub loadPhotos(viewer as object, slots as object)
    for i = 1 to 2
        viewer.callFunc("loadNear")
        for each slot in slots
            if slot.uri <> "" then slot.loadStatus = "ready"
        end for
        viewer.callFunc("showWhenReady")
    end for
end sub

function shownPhoto(slots as object) as string
    names = []
    for each slot in slots
        if slot.opacity = 1 then names.Push(slot.uri)
    end for
    return names.Join("+")
end function

function hasPhoto(slots as object, name as string) as boolean
    for each slot in slots
        if slot.uri = name then return true
    end for
    return false
end function

sub playerKey(player as object, key as string)
    player.callFunc("onKeyEvent", key, true)
    player.callFunc("onKeyEvent", key, false)
end sub

sub testLists(scene as object, state as object)
    press("left")
    press("down")
    press("down")
    expectPress("OK", "card Movie 1")
    expectPress("up", "button A to Z")
    expectPress("up", "button A to Z")
    expectPress("OK", "button Recently added")
    expectPress("down", "card Movie 20")
    expectPress("up", "button Recently added")
    expectPress("right", "button Everything")
    expectPress("OK", "button 4K")
    expectPress("OK", "button Everything")
    state.entries = { movie3: { position: 600, duration: 1200, time: 5 } }
    expectPress("OK", "button Started")
    expectPress("down", "card Movie 3")
    expectPress("right", "card Movie 3")
    state.entries = {}
    expect("empty filter goes back to everything", "card Movie 20")
    press("up")
    press("left")
    expectPress("left", "sidebar 2")
    press("right")
    expectPress("back", "button Play")
end sub

sub testSearch()
    press("left")
    press("down")
    expectPress("OK", "key a")
    expectPress("up", "key a")
    expectPress("down", "key m")
    expectPress("down", "key y")
    expectPress("down", "key y")
    expectPress("up", "key m")
    press("OK")
    press("right")
    press("right")
    expectPress("OK", "key o")
    expectPress("down", "key 0")
    expectPress("down", "card Movie 1")
    expectPress("down", "card Movie 8")
    expectPress("OK", "button Play")
    expectPress("back", "card Movie 8")
    expectPress("back", "key 0")
    press("OK")
    expectPress("down", "key 0")
    for i = 1 to 10
        press("right")
    end for
    expect("last key", "key Clear")
    press("OK")
    expectPress("up", "key Delete")
    expectPress("back", "button Play")
end sub

' Starts and ends with the sidebar on Settings.
sub testCollection(scene as object, state as object)
    collection = scene.findNode("collectionView")
    rows = childById(collection, "rows")
    ' Movie 3 was watched first, Movie 1 later and three times
    state.finished = { movie3: { time: 1000, count: 1, nameKey: "" }, movie1: { time: 2000, count: 3, nameKey: "" } }
    expectPress("up", "sidebar 6")
    expectPress("OK", "card Movie 3")
    check("collection summary", childById(collection, "summary").text, "2 of 20 collected  " + Chr(8226) + "  8 more for the silver frame")
    card = rows.callFunc("focusedItem")
    check("first poster", card.collectFrame + " " + Left(card.collectNote, 2), "bronze #1")
    expectPress("right", "card Movie 1")
    card = rows.callFunc("focusedItem")
    check("second poster", card.collectFrame + " " + card.collectStars.ToStr(), "plain 2")
    expectPress("down", "card Movie 4")
    check("still to watch is dimmed", rows.callFunc("focusedItem").isLocked, true)
    press("play")
    check("plays from the collection", scene.findNode("player").request.item.title, "Movie 4")
    scene.findNode("player").callFunc("onKeyEvent", "back", true)
    expect("back from the movie", "card Movie 4")

    ' Watched to the end: its poster flies in.
    reveal = scene.findNode("collected")
    state.finished = { movie3: { time: 1000, count: 1, nameKey: "" }, movie1: { time: 2000, count: 3, nameKey: "" }, movie2: { time: 3000, count: 1, nameKey: "" } }
    state.collected = { id: "movie2", count: 1 }
    check("the poster flies in", reveal.visible, true)
    check("with its number", childById(childById(reveal, "words"), "numberLabel").text, "#3")
    check("and a chime", childById(reveal, "chime").control, "play")
    check("no gallery over it", scene.callFunc("onIdle") = invalid and scene.findNode("gallery").visible, false)
    expectPress("down", "card Movie 3")
    check("any button closes it", reveal.visible, false)
    ' Seen again: a star instead
    state.finished = { movie3: { time: 1000, count: 1, nameKey: "" }, movie1: { time: 2000, count: 3, nameKey: "" }, movie2: { time: 3000, count: 2, nameKey: "" } }
    state.collected = { id: "movie2", count: 2 }
    check("seen again", reveal.visible, false)
    check("says so", scene.findNode("noticeText").text, "Seen 2 times. Another star for its poster.")
    ' Family videos aren't collected.
    state.collected = { id: "family1", count: 1 }
    check("only movies", reveal.visible, false)
    expectPress("left", "sidebar 6")
    expectPress("down", "sidebar 7")
end sub

sub testGallery(scene as object, state as object)
    gallery = scene.findNode("gallery")
    music = childById(gallery, "music")
    check("gallery waits 2 minutes", scene.findNode("idleTimer").duration, 120)
    scene.callFunc("onIdle")
    check("gallery opens", gallery.visible, true)
    check("with music", music.control, "play")
    check("music loops", music.loop, true)
    check("shows the time", childById(gallery, "clock").text <> "", true)
    press("play")
    check("Play stops the music", music.control, "stop")
    check("and remembers", state.saveSetting.value, "off")
    check("the gallery stays", gallery.visible, true)
    expectPress("down", "sidebar 7")
    check("other buttons close it", gallery.visible, false)
    check("and its music", music.control, "stop")
    scene.findNode("player").visible = true
    scene.callFunc("onIdle")
    check("never over a video", gallery.visible, false)
    scene.findNode("player").visible = false
end sub

sub testRoulette(scene as object, tasks as object)
    roulette = scene.findNode("rouletteView")
    movies = tasks.library.getChild(0).getChild(0)
    movies.getChild(2).genreList = ["Drama"]
    movies.getChild(4).genreList = ["Drama", "Comedy"]
    movies.getChild(4).lengthSeconds = 5000
    press("up")
    press("up")
    expectPress("OK", "button Genre: Any")
    count = childById(roulette, "countLabel")
    check("all movies to begin with", count.text, "20 movies match")
    expectPress("OK", "button Genre: Comedy")
    check("genre filter", count.text, "1 movie matches")
    press("OK")
    expectPress("OK", "button Genre: Any")
    expectPress("right", "button Length: Any")
    expectPress("OK", "button Length: Under 1 h 30")
    check("length filter", count.text, "1 movie matches")
    expectPress("right", "button Year: Any")
    expectPress("right", "button Spin")
    spinAnim = childById(roulette, "spinAnim")
    expectPress("OK", "button Spin")
    check("the wheel turns", spinAnim.control, "start")
    check("with its sound", childById(roulette, "spinSound").control, "play")
    check("buttons wait", press("left"), true)
    spinAnim.state = "stopped"
    expect("after the spin", "button Play")
    check("only the match can win", childById(childById(roulette, "result"), "resultTitle").text, "Movie 5")
    wheel = childById(roulette, "wheel")
    top = Int(wheel.rotation / (2 * 3.14159265 / 16) + 0.5) mod 16
    if top < 0 then top = top + 16
    check("the winner stops at the top", wheel.getChild(top).getChild(3).text, "Movie 5")
    expectPress("right", "button More Info")
    expectPress("up", "button Spin")
    expectPress("down", "button Play")
    expectPress("OK", "nothing")
    check("plays the winner", scene.findNode("player").request.item.title, "Movie 5")
    scene.findNode("player").callFunc("onKeyEvent", "back", true)
    expect("back from the movie", "button Play")
    press("up")
    press("left")
    press("left")
    expectPress("left", "button Genre: Any")
    expectPress("left", "sidebar 5")
    expectPress("down", "sidebar 6")
    expectPress("down", "sidebar 7")
    movies.getChild(2).genreList = []
    movies.getChild(4).genreList = []
    movies.getChild(4).lengthSeconds = 0
end sub

sub loadDrive(tasks as object)
    tasks.recent = list("Recent", 6)
    library = CreateObject("roSGNode", "ContentNode")
    places = {}
    for each section in [["Movies", "poster", "Movie", 20], ["TV Series", "poster", "Episode", 2], ["Family", "wide", "Family", 3], ["Photos", "wide", "Album", 1]]
        node = library.createChild("ContentNode")
        node.title = section[0]
        node.addFields({ tileStyle: section[1] })
        items = list(section[2], section[3])
        node.appendChild(items)
        if section[2] = "Album"
            photos = []
            for i = 1 to 50
                photos.Push({ small: "s" + i.ToStr(), large: "l" + i.ToStr() })
            end for
            items.getChild(0).itemKind = "album"
            items.getChild(0).videoId = ""
            items.getChild(0).addFields({ photoList: photos })
        end if
    end for
    places["movie1"] = [0, 0]
    tasks.places = places
    tasks.library = library
    tasks.status = {
        state: "done", volumes: ["ext1:/"], testRoot: "", seconds: 0.4
        totals: { folders: 1, videos: 25, photos: 0, subtitles: 0, unsupported: 0, unreadable: 0, badSizes: 0 }
    }
end sub

function list(name as string, count as integer) as object
    root = CreateObject("roSGNode", "ContentNode")
    for i = 1 to count
        node = root.createChild("ContentNode")
        node.title = name + " " + i.ToStr()
        node.description = ""
        node.addFields({
            itemKind: "video", filePath: "ext1:/" + node.title + ".mkv", captionText: ""
            releaseYear: 2000 + i, qualityText: "4K", posterPath: "", backdropPath: ""
            artNumber: 1, videoId: LCase(name) + i.ToStr(), subtitleFiles: []
            progressPercent: 0.0, clipPath: "", genreList: [], addedAt: i
            sortTitle: LCase(name) + Right("0" + i.ToStr(), 2), searchText: " " + LCase(node.title)
            lengthSeconds: 0, hdrText: "", audioText: "", subtitleText: "", pictureNote: "", formatText: ""
        })
    end for
    return root
end function

function press(key as string) as boolean
    return m.scene.callFunc("onKeyEvent", key, true)
end function

sub release(key as string)
    m.scene.callFunc("onKeyEvent", key, false)
end sub

sub expectPress(key as string, expected as string)
    press(key)
    release(key)
    expect("after " + key, expected)
end sub

sub expect(name as string, expected as string)
    check(name, highlights(m.scene).Join(" + "), expected)
end sub

sub expectHighlight(name as string)
    found = highlights(m.scene)
    if found.Count() <> 1 then check(name, found.Join(" + "), "one highlight")
end sub

' Everything that looks highlighted on screen
function highlights(scene as object) as object
    found = []
    collect(scene, found)
    if found.Count() = 0 then found.Push("nothing")
    return found
end function

sub collect(node as object, found as object)
    if node.visible = invalid or not node.visible then return
    kind = node.subtype()
    if kind = "Sidebar"
        if node.isActive then found.Push("sidebar " + node.index.ToStr())
        return
    else if kind = "AlbumView"
        if childById(node, "photoViewer").visible
            found.Push("showing " + (childById(node, "photoViewer").index + 1).ToStr())
        else if childById(childById(node, "albumGrid"), "albumRing").visible
            found.Push("photo " + (node.index + 1).ToStr())
        end if
        return
    else if kind = "LetterBoard"
        if node.isActive then found.Push("key " + node.focusedKey)
        return
    else if kind = "PillButton"
        if node.isFocused then found.Push("button " + node.text)
        return
    else if kind = "MediaCard"
        ' The interpreter's findNode searches the whole screen, so look inside the card directly.
        body = node.getChild(0)
        if childById(body, "ring").visible then found.Push("card " + childById(body, "titleLabel").text)
        return
    end if
    if kind <> "Group" and kind <> "HomeScene" and Right(kind, 4) <> "View" and kind <> "MediaRow" and kind <> "FeaturedBanner" then return
    for i = 0 to node.getChildCount() - 1
        collect(node.getChild(i), found)
    end for
end sub

function childById(parent as object, id as string) as object
    for i = 0 to parent.getChildCount() - 1
        if parent.getChild(i).id = id then return parent.getChild(i)
    end for
    return invalid
end function

sub check(name as string, actual as dynamic, expected as dynamic)
    if actual = expected then return
    m.failures = m.failures + 1
    print "NOT OK " + name + ": got "; actual; " expected "; expected
end sub

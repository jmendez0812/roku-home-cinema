' Runs the real screens and presses remote buttons. Started by remote.test.mjs.
sub Main()
    m.failures = 0
    scene = CreateObject("roSGNode", "HomeScene")
    m.scene = scene
    tasks = scene.findNode("scanTask")
    state = scene.findNode("stateTask")
    tasks.status = { state: "waiting" }
    check("message without a drive", scene.findNode("message").visible, true)
    check("back closes the app without a drive", press("back"), false)

    loadDrive(tasks)
    expect("starts on Play", "button Play")
    expectPress("right", "button More Info")
    expectPress("right", "button More Info")
    expectPress("left", "button Play")
    expectPress("left", "sidebar 0")
    expectPress("right", "button Play")

    ' Rows: Recently Added, Movies, TV Shows, Family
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
    expectPress("down", "card Family 1")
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
    for i = 1 to 5
        press("down")
    end for
    expectPress("OK", "button Scan again")
    expectPress("down", "button SSD tests")
    expectPress("up", "button Scan again")
    expectPress("left", "sidebar 5")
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
    press("back")
    expectPress("back", "button Play")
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

sub loadDrive(tasks as object)
    tasks.recent = list("Recent", 6)
    library = CreateObject("roSGNode", "ContentNode")
    places = {}
    for each section in [["Movies", "poster", "Movie", 20], ["TV Series", "poster", "Episode", 2], ["Family", "wide", "Family", 3]]
        node = library.createChild("ContentNode")
        node.title = section[0]
        node.addFields({ tileStyle: section[1] })
        node.appendChild(list(section[2], section[3]))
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
            lengthSeconds: 0, hdrText: "", audioText: "", subtitleText: ""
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

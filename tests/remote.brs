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
    expectPress("left", "sidebar 1")
    expectPress("down", "sidebar 2")
    expectPress("down", "sidebar 3")
    expectPress("right", "card Movie 1")
    expectPress("back", "button Play")

    ' Watching. Home rows started over, because progress changed while its banner was selected.
    press("down")
    press("down")
    expectPress("play", "nothing")
    check("player open", scene.findNode("player").visible, true)
    state.entries = { movie1: { position: 600, duration: 1200, time: 5 } }
    scene.findNode("player").closed = true
    expect("after watching", "card Movie 1")
    press("up")
    expectPress("up", "card Movie 1")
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
    for i = 1 to 4
        press("down")
    end for
    expectPress("OK", "button Scan again")
    expectPress("down", "button SSD tests")
    expectPress("up", "button Scan again")
    expectPress("left", "sidebar 4")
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
        expectHighlight("mixed press " + i.ToStr() + " " + key)
    end for
    if m.failures = 0 then print "FINISHED"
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
            detailText: "", progressPercent: 0.0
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

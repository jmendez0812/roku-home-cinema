sub init()
    for each id in ["clip", "still", "previewTitle", "previewFacts", "limitTimer"]
        m[id] = m.top.findNode(id)
    end for
    m.paths = []
    m.pathIndex = 0
    m.isRunning = false
    m.clip.observeField("state", "onState")
    m.limitTimer.observeField("fire", "endVideo")
end sub

sub showItem(target as object)
    stopVideo()
    item = target.item
    m.isMade = (item.clipPath <> "")
    m.hasStill = (item.backdropPath <> "")
    m.startAt = 0
    m.paths = []
    if m.isMade
        m.paths = PathVariants(item.clipPath)
    else if item.lengthSeconds > 0 and item.hdrText = ""
        m.paths = PathVariants(item.filePath)
        ' Past the opening titles, but not far enough to give much away
        m.startAt = Int(item.lengthSeconds * 0.2)
    end if
    ' Nothing to add to what the card already shows
    if not m.hasStill and m.paths.Count() = 0 then return

    m.previewTitle.text = item.title
    m.previewFacts.text = FactsText(item, invalid)
    if m.hasStill
        m.still.uri = item.backdropPath
    else
        m.still.uri = "pkg:/images/scene" + item.artNumber.ToStr() + "_small.jpg"
    end if
    m.still.visible = true
    m.top.translation = [between(target.centreX - 264, 270, 1362), between(target.centreY - 196, 30, 658)]
    m.top.visible = true
    if m.paths.Count() = 0 then return

    m.isRunning = true
    m.pathIndex = 0
    m.clock = CreateObject("roTimespan")
    m.limitTimer.control = "start"
    playPath()
end sub

function between(value as float, low as float, high as float) as float
    if value < low then return low
    if value > high then return high
    return value
end function

sub playPath()
    content = CreateObject("roSGNode", "ContentNode")
    content.url = m.paths[m.pathIndex]
    content.streamFormat = StreamFormatFor(m.paths[m.pathIndex])
    if m.startAt > 0 then content.playStart = m.startAt
    m.clip.content = content
    m.clip.visible = true
    m.clip.control = "play"
end sub

sub onState()
    if not m.isRunning then return
    state = m.clip.state
    if state = "playing"
        if m.still.visible then print "[HomeCinema] Preview: started in "; m.clock.TotalMilliseconds() / 1000; "s, clip from the PC: "; m.isMade
        m.still.visible = false
    else if state = "finished"
        endVideo()
    else if state = "error"
        if m.pathIndex + 1 < m.paths.Count()
            m.pathIndex = m.pathIndex + 1
            playPath()
        else
            print "[HomeCinema] Preview: error "; m.clip.errorCode
            endVideo()
        end if
    end if
end sub

' Goes back to the picture, or closes if there is none.
sub endVideo()
    stopVideo()
    m.still.visible = true
    if not m.hasStill then m.top.visible = false
end sub

' Frees the TV's video player for the real thing.
sub stopVideo()
    if not m.isRunning then return
    m.isRunning = false
    m.limitTimer.control = "stop"
    timer = CreateObject("roTimespan")
    m.clip.control = "stop"
    m.clip.visible = false
    m.clip.content = invalid
    spent = timer.TotalMilliseconds()
    if spent > 30 then print "[HomeCinema] Preview: stopping took "; spent; " ms"
end sub

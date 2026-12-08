sub init()
    m.clip = m.top.findNode("clip")
    m.limitTimer = m.top.findNode("limitTimer")
    m.isRunning = false
    m.clip.observeField("state", "onState")
    m.limitTimer.observeField("fire", "endClip")
end sub

sub startClip(path as string, startAt as integer)
    stopClip()
    m.isRunning = true
    m.paths = PathVariants(path)
    m.pathIndex = 0
    m.startAt = startAt
    m.clock = CreateObject("roTimespan")
    m.limitTimer.control = "start"
    playPath()
end sub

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
        if m.top.stage <> "playing"
            print "[HomeCinema] Preview: started in "; m.clock.TotalMilliseconds() / 1000; "s"
            m.top.stage = "playing"
        end if
    else if state = "finished"
        endClip()
    else if state = "error"
        if m.pathIndex + 1 < m.paths.Count()
            m.pathIndex = m.pathIndex + 1
            playPath()
        else
            print "[HomeCinema] Preview: error "; m.clip.errorCode
            endClip()
        end if
    end if
end sub

sub endClip()
    if not m.isRunning then return
    stopVideo()
    m.top.stage = "ended"
end sub

' Frees the TV's video player for the real thing.
sub stopClip()
    if m.isRunning then stopVideo()
    m.top.stage = ""
end sub

sub stopVideo()
    m.isRunning = false
    m.limitTimer.control = "stop"
    timer = CreateObject("roTimespan")
    m.clip.control = "stop"
    m.clip.visible = false
    m.clip.content = invalid
    spent = timer.TotalMilliseconds()
    if spent > 30 then print "[HomeCinema] Preview: stopping took "; spent; " ms"
end sub

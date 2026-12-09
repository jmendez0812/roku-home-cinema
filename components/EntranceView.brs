sub init()
    for each id in ["entranceClip", "entranceCover", "entranceLogo", "entranceFade", "entranceStartTimer", "entranceLimitTimer"]
        m[id] = m.top.findNode(id)
    end for
    m.isRunning = false
    m.isClipOver = false
    m.isLogoStarted = false
    m.entranceClip.observeField("state", "onClipState")
    m.entranceClip.observeField("position", "onClipPosition")
    m.entranceLogo.observeField("isDone", "endWhenDone")
    m.entranceFade.observeField("state", "onFadeState")
    m.entranceStartTimer.observeField("fire", "onStartTimeout")
    m.entranceLimitTimer.observeField("fire", "skipEntrance")
end sub

sub startEntrance(hasClip as boolean)
    m.isRunning = true
    m.clock = CreateObject("roTimespan")
    m.entranceLimitTimer.control = "start"
    if not hasClip
        endClip()
        return
    end if
    content = CreateObject("roSGNode", "ContentNode")
    content.url = "pkg:/videos/entrance.mp4"
    content.streamFormat = "mp4"
    m.entranceClip.content = content
    m.entranceClip.visible = true
    m.entranceClip.control = "play"
    m.entranceStartTimer.control = "start"
end sub

sub onClipState()
    if not m.isRunning or m.isClipOver then return
    state = m.entranceClip.state
    if state = "playing"
        if m.entranceCover.visible then print "[HomeCinema] Entrance: clip started in "; m.clock.TotalMilliseconds() / 1000; "s"
        m.entranceStartTimer.control = "stop"
        m.entranceCover.visible = false
    else if state = "finished"
        endClip()
    else if state = "error"
        print "[HomeCinema] Entrance: clip error "; m.entranceClip.errorCode
        endClip()
    end if
end sub

sub onStartTimeout()
    if not m.isRunning or m.isClipOver or m.entranceClip.state = "playing" then return
    print "[HomeCinema] Entrance: the clip didn't start"
    endClip()
end sub

' The clip ends with a dark stretch for the logo.
sub onClipPosition()
    if not m.isRunning or m.isClipOver then return
    if LogoIsDue(m.entranceClip.position, m.entranceClip.duration) then showLogo()
end sub

sub endClip()
    m.isClipOver = true
    stopClip()
    showLogo()
    endWhenDone()
end sub

sub stopClip()
    m.entranceStartTimer.control = "stop"
    m.entranceCover.visible = false
    if m.entranceClip.content = invalid then return
    m.entranceClip.control = "stop"
    m.entranceClip.visible = false
    m.entranceClip.content = invalid
end sub

sub showLogo()
    if m.isLogoStarted then return
    m.isLogoStarted = true
    now = CreateObject("roDateTime")
    now.ToLocalTime()
    m.entranceLogo.visible = true
    m.entranceLogo.callFunc("playLogo", LogoStyle(now.GetHours()))
end sub

sub endWhenDone()
    if m.isRunning and m.isClipOver and m.entranceLogo.isDone then endShow()
end sub

' Frees the TV's video player at once. The logo stays in case the library isn't ready.
sub skipEntrance()
    if not m.isRunning then return
    m.isClipOver = true
    stopClip()
    m.isLogoStarted = true
    m.entranceLogo.visible = true
    m.entranceLogo.callFunc("finishLogo")
    ' Finishing the logo may already have ended the show.
    if m.isRunning then endShow()
end sub

sub endShow()
    m.isRunning = false
    m.entranceLimitTimer.control = "stop"
    print "[HomeCinema] Entrance: over after "; m.clock.TotalMilliseconds() / 1000; "s"
    m.top.ended = true
end sub

sub closeEntrance()
    m.entranceFade.control = "start"
end sub

sub onFadeState()
    if m.entranceFade.state = "stopped" then m.top.visible = false
end sub

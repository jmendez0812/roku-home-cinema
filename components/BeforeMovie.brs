sub init()
    for each id in ["logoShow", "showLogo", "showBeam", "countdown", "countBg", "countGlow", "countRing", "countHand", "countScratch", "doorsShow", "lobby", "doorLeft", "doorRight", "logoAnim", "logoDelay", "countAnim", "flickerAnim", "doorAnim", "showSound"]
        m[id] = m.top.findNode(id)
    end for
    m.numbers = []
    for i = 0 to 4
        m.numbers.Push(m.top.findNode("number" + i.ToStr()))
    end for
    ' ring and hand: picture and size, colour: numbers, glow: tint or "" for none, font and size of the numbers
    bold = "font:BoldSystemFontFile"
    m.styles = {
        modern: { bg: "", ring: "show_ring_modern.png", ringSize: 600, hand: "show_dot_modern.png", handSize: 600, glow: "", colour: "0xF4F6FAFF", font: "font:SystemFontFile", size: 300 }
        vintage: { bg: "show_bg_vintage.jpg", ring: "show_ring_vintage.png", ringSize: 800, hand: "show_hand_vintage.png", handSize: 800, glow: "", colour: "0x2B2118FF", font: bold, size: 380 }
        luxury: { bg: "show_bg_luxury.jpg", ring: "show_ring_luxury.png", ringSize: 700, hand: "", handSize: 0, glow: "0xE8B85CFF", colour: "0xF2D08AFF", font: bold, size: 330 }
        nova: { bg: "show_bg_nova.jpg", ring: "show_ring_nova.png", ringSize: 700, hand: "show_dot_nova.png", handSize: 700, glow: "0x00A8FFFF", colour: "0xD8F1FFFF", font: bold, size: 330 }
    }
    m.show = ""
    m.anim = invalid
    m.isSoundDue = false
    setCountdownKeys()
    setDoorKeys()
    for each anim in [m.logoAnim, m.countAnim, m.doorAnim]
        anim.observeField("state", "onAnimState")
    end for
    m.logoDelay.observeField("fire", "startLogo")
    m.showSound.observeField("loadStatus", "onSoundLoaded")
end sub

' A second for each number: it appears large and settles, the hand turns once, the glow pulses.
sub setCountdownKeys()
    s = 1 / 5.6
    m.top.findNode("countFade").key = [0, 0.04, 0.89, 1]
    m.top.findNode("countFade").keyValue = [0, 1, 1, 0]
    m.top.findNode("handTurn").key = [0, 5 * s]
    ' Negative turns clockwise
    m.top.findNode("handTurn").keyValue = [0, -10 * 3.14159265]
    glowKeys = []
    glowValues = []
    for k = 0 to 4
        glowKeys.Append([k * s, k * s + 0.08 * s, (k + 1) * s - 0.01 * s])
        glowValues.Append([0.15, 0.7, 0.15])
        fade = m.top.findNode("show" + k.ToStr())
        if k < 4
            fade.key = [k * s, k * s + 0.06 * s, (k + 1) * s - 0.1 * s, (k + 1) * s]
            fade.keyValue = [0, 1, 1, 0]
        else
            fade.key = [k * s, k * s + 0.06 * s]
            fade.keyValue = [0, 1]
        end if
        grow = m.top.findNode("grow" + k.ToStr())
        grow.key = [k * s, k * s + 0.25 * s]
        grow.keyValue = [[1.3, 1.3], [1, 1]]
    end for
    m.top.findNode("glowPulse").key = glowKeys
    m.top.findNode("glowPulse").keyValue = glowValues
end sub

' The doors swing open towards you from 1.0 s to 3.4 s, slow at first and at the end.
sub setDoorKeys()
    keys = []
    values = []
    for i = 0 to 8
        t = i / 8
        eased = t * t * (3 - 2 * t)
        keys.Push((1 + 2.4 * t) / 4.8)
        values.Push([1 - 0.92 * eased, 1 + 0.06 * eased])
    end for
    m.top.findNode("swingLeft").key = keys
    m.top.findNode("swingLeft").keyValue = values
    m.top.findNode("swingRight").key = keys
    m.top.findNode("swingRight").keyValue = values
end sub

sub playShow(show as string)
    stopShow()
    if show <> "logo" and show <> "doors" and not IsCountdown(show)
        m.top.ended = true
        return
    end if
    m.show = show
    m.clock = CreateObject("roTimespan")
    m.top.visible = true
    m.logoShow.visible = (show = "logo")
    m.countdown.visible = IsCountdown(show)
    m.doorsShow.visible = (show = "doors")
    if show = "logo"
        m.showBeam.uri = "pkg:/images/show_beam.png"
        m.anim = m.logoAnim
        m.logoDelay.control = "start"
    else if show = "doors"
        m.lobby.uri = "pkg:/images/show_lobby.jpg"
        m.doorLeft.uri = "pkg:/images/show_door_left.jpg"
        m.doorRight.uri = "pkg:/images/show_door_right.jpg"
        m.anim = m.doorAnim
    else
        styleCountdown(show)
        m.anim = m.countAnim
    end if
    playSound("pkg:/sounds/show_" + show + ".wav")
    m.anim.control = "start"
    print "[HomeCinema] Show: "; show; " started, sound "; m.showSound.loadStatus
end sub

sub styleCountdown(show as string)
    style = m.styles[show]
    m.countBg.visible = (style.bg <> "")
    if style.bg <> "" then m.countBg.uri = "pkg:/images/" + style.bg
    placeCentred(m.countRing, style.ring, style.ringSize)
    placeCentred(m.countHand, style.hand, style.handSize)
    m.countGlow.visible = (style.glow <> "")
    if style.glow <> "" then m.countGlow.blendColor = style.glow
    for each label in m.numbers
        font = CreateObject("roSGNode", "Font")
        font.uri = style.font
        font.size = style.size
        label.font = font
        label.color = style.colour
    end for
    m.countScratch.visible = (show = "vintage")
    if show = "vintage"
        m.countScratch.uri = "pkg:/images/show_scratch.png"
        m.flickerAnim.control = "start"
    end if
end sub

sub placeCentred(poster as object, picture as string, size as integer)
    poster.visible = (picture <> "")
    if picture = "" then return
    poster.uri = "pkg:/images/" + picture
    poster.width = size
    poster.height = size
    poster.translation = [960 - size / 2, 540 - size / 2]
    poster.scaleRotateCenter = [size / 2, size / 2]
    poster.rotation = 0
end sub

sub startLogo()
    if m.show <> "logo" then return
    now = CreateObject("roDateTime")
    now.ToLocalTime()
    m.showLogo.callFunc("playLogo", LogoStyle(now.GetHours()))
end sub

sub playSound(uri as string)
    m.isSoundDue = true
    if m.showSound.uri <> uri then m.showSound.uri = uri
    onSoundLoaded()
end sub

sub onSoundLoaded()
    if not m.isSoundDue or m.showSound.loadStatus <> "ready" then return
    m.isSoundDue = false
    m.showSound.control = "play"
end sub

sub onAnimState(event as object)
    if m.show <> "" and m.anim <> invalid and m.anim.isSameNode(event.getRoSGNode()) and m.anim.state = "stopped" then endShow()
end sub

' Any button: the show stops and the movie begins.
sub skipShow()
    if m.show = "" then return
    print "[HomeCinema] Show: skipped after "; m.clock.TotalMilliseconds() / 1000; "s"
    endShow()
end sub

sub endShow()
    stopShow()
    m.top.ended = true
end sub

' Ends the show without saying so, for Back. Large pictures are let go to free memory.
sub stopShow()
    m.show = ""
    m.isSoundDue = false
    for each node in [m.logoAnim, m.countAnim, m.flickerAnim, m.doorAnim, m.logoDelay]
        node.control = "stop"
    end for
    m.showSound.control = "stop"
    m.showLogo.callFunc("hideLogo")
    for each poster in [m.countBg, m.countScratch, m.lobby, m.doorLeft, m.doorRight]
        poster.uri = ""
    end for
    m.top.visible = false
end sub

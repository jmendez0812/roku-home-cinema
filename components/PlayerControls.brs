sub init()
    for each id in ["playerTarget", "playerBar", "playerKnob", "playerIcon", "playerTime", "playerStatus", "playerLeft"]
        m[id] = m.top.findNode(id)
    end for
end sub

sub showTimes(now as object)
    share = 0
    m.playerLeft.text = ""
    if now.duration > 0
        share = now.position / now.duration
        if share > 1 then share = 1
        m.playerLeft.text = "-" + ClockText(now.duration - now.position)
    end if
    x = 120 + Int(1680 * share)
    m.playerBar.width = x - 120
    m.playerKnob.translation = [x - 24, 903]
    m.playerTime.text = ClockText(now.position)
    m.playerStatus.text = now.status
    m.playerIcon.uri = "pkg:/images/icon_" + now.icon + ".png"

    ' While choosing a place, its time follows the knob.
    m.playerTarget.visible = now.isChoosing
    if now.isChoosing
        m.playerTarget.text = ClockText(now.position)
        m.playerTarget.translation = [x - 120, 856]
    end if
end sub

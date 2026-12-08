sub init()
    m.time = m.top.findNode("time")
    m.is24Hour = (CreateObject("roDeviceInfo").GetClockFormat() = "24h")
    tick = m.top.findNode("tick")
    tick.observeField("fire", "showTime")
    tick.control = "start"
    showTime()
end sub

sub showTime()
    now = CreateObject("roDateTime")
    now.ToLocalTime()
    hours = now.GetHours()
    minutes = now.GetMinutes().ToStr()
    if Len(minutes) = 1 then minutes = "0" + minutes
    suffix = ""
    if not m.is24Hour
        suffix = " AM"
        if hours >= 12 then suffix = " PM"
        hours = hours mod 12
        if hours = 0 then hours = 12
    end if
    text = hours.ToStr() + ":" + minutes + suffix
    if m.time.text <> text then m.time.text = text
end sub

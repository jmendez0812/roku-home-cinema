' Rules for the playback bar. No screen code, so it can be tested on the PC.

' 4205 seconds becomes "1:10:05", and 65 becomes "1:05".
function ClockText(seconds as integer) as string
    if seconds < 0 then seconds = 0
    rest = Right("0" + (seconds mod 60).ToStr(), 2)
    minutes = Int(seconds / 60)
    if minutes < 60 then return minutes.ToStr() + ":" + rest
    return Int(minutes / 60).ToStr() + ":" + Right("0" + (minutes mod 60).ToStr(), 2) + ":" + rest
end function

' Seconds to move for a button, or 0 if it doesn't skip. Holding it speeds up.
' The TV lands on the nearest key frame before the target, which can be 10 seconds early. Right therefore
' moves 30 seconds, because 10 might not get anywhere.
function SkipStep(key as string, repeats as integer) as integer
    amounts = { left: -10, replay: -10, right: 30, rewind: -60, fastforward: 60 }
    amount = amounts[key]
    if amount = invalid then return 0
    fastest = 0
    if repeats > 30
        fastest = 120
    else if repeats > 15
        fastest = 60
    else if repeats > 5
        fastest = 30
    end if
    if Abs(amount) >= fastest then return amount
    if amount < 0 then return -fastest
    return fastest
end function

' Stays inside the video, and far enough from its end to see where it landed. duration is 0 when unknown.
function SkipTarget(position as integer, change as integer, duration as integer) as integer
    target = position + change
    if duration > 0 and target > duration - 10
        target = duration - 10
        ' Skipping forward in the last seconds must not go back.
        if change > 0 and target < position then target = position
    end if
    if target < 0 then return 0
    return target
end function

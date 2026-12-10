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

' What the player says when a video stops or won't start.
' formats: such as "HEVC video and TrueHD audio", or ""
function PlaybackProblem(wasPlaying as boolean, isFormatError as boolean, formats as string, note as string) as string
    ending = " Press Back to return."
    if wasPlaying and not isFormatError then return "Playback stopped. Check that the drive is still connected." + ending
    text = "This video couldn't be played."
    if wasPlaying then text = "Playback stopped."
    if formats <> ""
        text = text + " It has " + formats + ". The TV may not support that."
    else
        text = text + " The TV may not support its format."
    end if
    if note <> "" then text = text + " " + note
    return text + ending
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

' "Ends at 10:42 PM": now plus what is left of the video. hours 0 to 23.
function EndsAtText(hours as integer, minutes as integer, secondsLeft as integer, is24Hour as boolean) as string
    total = hours * 60 + minutes + Int((secondsLeft + 59) / 60)
    endHours = Int(total / 60) mod 24
    endMinutes = (total mod 60).ToStr()
    if Len(endMinutes) = 1 then endMinutes = "0" + endMinutes
    if is24Hour then return "Ends at " + endHours.ToStr() + ":" + endMinutes
    suffix = " AM"
    if endHours >= 12 then suffix = " PM"
    endHours = endHours mod 12
    if endHours = 0 then endHours = 12
    return "Ends at " + endHours.ToStr() + ":" + endMinutes + suffix
end function

' The sleep timer's choices, in minutes. 0 is off.
function SleepChoices() as object
    return [0, 30, 60, 90]
end function

' Names for the menu. The one running also shows the minutes left.
function SleepNames(minutes as integer, minutesLeft as integer) as object
    names = []
    for each choice in SleepChoices()
        if choice = 0
            names.Push("Off")
        else if choice = minutes
            names.Push(choice.ToStr() + " minutes (" + minutesLeft.ToStr() + " left)")
        else
            names.Push(choice.ToStr() + " minutes")
        end if
    end for
    return names
end function

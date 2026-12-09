' Rules for the show when the app opens. No screen code, so it can be tested on the PC.

' Which logo animation suits the hour, 0 to 23
function LogoStyle(hour as integer) as string
    if hour >= 5 and hour < 11 then return "morning"
    if hour >= 11 and hour < 17 then return "day"
    if hour >= 17 and hour < 22 then return "evening"
    return "night"
end function

' The logo starts 2 seconds before the clip ends. scripts/entrance.mjs makes that part dark.
function LogoIsDue(position as float, duration as float) as boolean
    return duration > 0 and position >= duration - 2
end function

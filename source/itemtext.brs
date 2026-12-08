' Text and pictures for one title. Shared by the banner and the details screen.

' "2021 • 2 h 14 min • 4K • HDR10 • 45 min left". entry is the saved progress, or invalid.
' The details screen shows the picture's quality as badges instead.
function FactsText(item as object, entry as object, withPicture = true as boolean) as string
    parts = []
    if item.releaseYear > 0 then parts.Push(item.releaseYear.ToStr())
    if item.lengthSeconds > 0 then parts.Push(LengthText(item.lengthSeconds))
    if withPicture and item.qualityText <> "" then parts.Push(item.qualityText)
    if withPicture and item.hdrText <> "" then parts.Push(item.hdrText)
    if item.captionText <> "" and item.captionText <> item.releaseYear.ToStr() then parts.Push(item.captionText)
    if entry <> invalid then parts.Push(TimeLeftText(entry))
    return parts.Join("  " + Chr(8226) + "  ")
end function

function PlayText(item as object, entry as object) as string
    if item.itemKind = "album" then return "Open"
    if entry <> invalid then return "Resume"
    return "Play"
end function

function LengthText(seconds as integer) as string
    minutes = Int((seconds + 30) / 60)
    if minutes < 1 then return seconds.ToStr() + " sec"
    if minutes < 60 then return minutes.ToStr() + " min"
    text = Int(minutes / 60).ToStr() + " h"
    if minutes mod 60 > 0 then text = text + " " + (minutes mod 60).ToStr() + " min"
    return text
end function

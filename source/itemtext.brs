' Text and pictures for one title. Shared by the banner and the details screen.

' "2021 • 4K • 45 min left". entry is the saved progress, or invalid.
function FactsText(item as object, entry as object) as string
    parts = []
    if item.releaseYear > 0 then parts.Push(item.releaseYear.ToStr())
    if item.qualityText <> "" then parts.Push(item.qualityText)
    if item.captionText <> "" and item.captionText <> item.releaseYear.ToStr() then parts.Push(item.captionText)
    if entry <> invalid then parts.Push(TimeLeftText(entry))
    return parts.Join("  " + Chr(8226) + "  ")
end function

function PlayText(item as object, entry as object) as string
    if item.itemKind = "album" then return "Open"
    if entry <> invalid then return "Resume"
    return "Play"
end function

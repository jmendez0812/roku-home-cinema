' Turns what ReadMkvInfo found into the text shown on screen. Needs tracks.brs.

function DetailFields(info as object) as object
    fields = { lengthSeconds: info.seconds, hdrText: info.hdr, audioText: AudioText(info.audio), subtitleText: LanguageList(info.subtitles) }
    quality = QualityFor(info.width, info.height)
    if quality <> "" then fields.qualityText = quality
    return fields
end function

' Goes by the longer side, because wide movies have fewer lines: 3840 x 1600 is still 4K.
function QualityFor(width as integer, height as integer) as string
    longest = width
    if height > longest then longest = height
    if longest >= 3200 then return "4K"
    if longest >= 2400 then return "1440p"
    if longest >= 1800 then return "1080p"
    if longest >= 1200 then return "720p"
    if longest > 0 then return "SD"
    return ""
end function

' "English 5.1, Spanish"
function AudioText(tracks as object) as string
    names = []
    for i = 0 to tracks.Count() - 1
        name = LanguageName(tracks[i].language)
        if name = "" then name = "Track " + (i + 1).ToStr()
        if tracks[i].channels = 6 then name = name + " 5.1"
        if tracks[i].channels = 8 then name = name + " 7.1"
        names.Push(name)
    end for
    return ShortList(names)
end function

function LanguageList(tracks as object) as string
    names = []
    for i = 0 to tracks.Count() - 1
        name = LanguageName(tracks[i].language)
        if name = "" then name = "Track " + (i + 1).ToStr()
        names.Push(name)
    end for
    return ShortList(names)
end function

' Leaves out repeats, and ends with "+ 12 more" when there are many.
function ShortList(names as object) as string
    seen = {}
    unique = []
    for each name in names
        if not seen.DoesExist(name)
            seen[name] = true
            unique.Push(name)
        end if
    end for
    shown = []
    for each name in unique
        if shown.Count() < 5 then shown.Push(name)
    end for
    text = shown.Join(", ")
    if unique.Count() > 5 then text = text + " + " + (unique.Count() - 5).ToStr() + " more"
    return text
end function

' Turns what ReadMkvInfo or ReadMp4Info found into the text shown on screen. Needs tracks.brs.

' info:     invalid if the file couldn't be read. Its name may still mention HDR.
' supports: the HDR formats this TV can show, such as { "HDR10": true, "HLG": true }
function DetailFields(info as object, fileName as string, supports as object) as object
    picture = HdrFor(info, fileName)
    fields = { hdrText: picture.hdr, pictureNote: PictureNote(picture, supports) }
    if info = invalid then return fields
    fields.lengthSeconds = info.seconds
    fields.audioText = AudioText(info.audio)
    fields.subtitleText = LanguageList(info.subtitles)
    fields.formatText = FormatText(info)
    quality = QualityFor(info.width, info.height)
    if quality <> "" then fields.qualityText = quality
    return fields
end function

' Returns { hdr, base }. hdr is the format's name, or "" for an ordinary picture.
' base is what a TV without that format can show instead: "HDR10", "HLG", "SDR", "none", or "" if not known.
function HdrFor(info as object, fileName as string) as object
    hasPlus = CreateObject("roRegex", "hdr10(?:\+|plus|p(?![a-z0-9]))", "i").IsMatch(fileName)
    if info <> invalid
        if info.dolby <> invalid then return { hdr: "Dolby Vision", base: DolbyBase(info.dolby, info.curve) }
        if info.curve = 18 then return { hdr: "HLG", base: "SDR" }
        if info.curve = 16
            ' Only the movie's own data says so for certain, and reading that would be slow. The name is a good clue.
            if hasPlus then return { hdr: "HDR10+", base: "HDR10" }
            return { hdr: "HDR10", base: "SDR" }
        end if
        ' 2 means "not given". H.264 movies are practically never HDR.
        if info.codec = "H.264" or (info.curve <> 0 and info.curve <> 2) then return { hdr: "", base: "" }
    end if

    if hasPlus then return { hdr: "HDR10+", base: "" }
    for each pair in [["dolby[ ._-]?vision|dovi", "Dolby Vision"], ["hdr10", "HDR10"], ["hlg", "HLG"], ["hdr", "HDR"]]
        if CreateObject("roRegex", "(?:^|[^a-z0-9])(?:" + pair[0] + ")(?![a-z0-9])", "i").IsMatch(fileName) then return { hdr: pair[1], base: "" }
    end for
    return { hdr: "", base: "" }
end function

function DolbyBase(dolby as object, curve as integer) as string
    ' Profile 5 has colours that only Dolby Vision understands, whatever else the file says.
    if dolby.profile = 5 then return "none"
    if dolby.match = 1 or dolby.match = 6 then return "HDR10"
    if dolby.match = 2 then return "SDR"
    if dolby.match = 4 then return "HLG"
    if curve = 16 then return "HDR10"
    if curve = 18 then return "HLG"
    return "none"
end function

' What this TV does with a format it doesn't have. "" when there is nothing to say.
function PictureNote(picture as object, supports as object) as string
    if picture.hdr = "" or picture.base = "" or supports[picture.hdr] = true then return ""
    if picture.base = "none"
        return "This video only has " + picture.hdr + ", which this TV doesn't support. Its colours may look wrong."
    end if
    if supports[picture.base] = true then return "This TV doesn't support " + picture.hdr + ", so it should play in " + picture.base + "."
    return "This TV doesn't support " + picture.hdr + ", so it should play without HDR."
end function

' "HEVC video and TrueHD audio", for when a video won't play
function FormatText(info as object) as string
    parts = []
    if info.codec <> "" then parts.Push(info.codec + " video")
    if info.audio.Count() > 0 and info.audio[0].codec <> "" then parts.Push(info.audio[0].codec + " audio")
    return parts.Join(" and ")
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

' "English 5.1, Spanish", or just "Stereo" when the only track has no language
function AudioText(tracks as object) as string
    if tracks.Count() = 1 and LanguageName(tracks[0].language) = ""
        known = { "1": "Mono", "2": "Stereo", "6": "5.1", "8": "7.1" }
        text = known[tracks[0].channels.ToStr()]
        if text = invalid then return ""
        return text
    end if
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

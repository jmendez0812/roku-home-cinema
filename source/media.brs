' File and folder rules. No Roku screen code here, so it can be tested on the PC.

' Returns "video", "photo", "subtitle", "unsupported" or "" (not media, or a folder).
function MediaKind(name as string) as string
    if Left(name, 1) = "." then return ""
    ext = FileExtension(name)
    kinds = {
        mkv: "video", mp4: "video", m4v: "video", mov: "video", webm: "video",
        jpg: "photo", jpeg: "photo", png: "photo",
        srt: "subtitle", vtt: "subtitle",
        avi: "unsupported", wmv: "unsupported", mpg: "unsupported", mpeg: "unsupported",
        m2ts: "unsupported", iso: "unsupported", heic: "unsupported"
    }
    if ext <> "" and kinds.DoesExist(ext) then return kinds[ext]
    return ""
end function

function FileExtension(name as string) as string
    parts = name.Split(".")
    if parts.Count() < 2 then return ""
    return LCase(parts[parts.Count() - 1])
end function

' A .dll means an installed program. An .exe alone could just be a download beside some movies.
function HasProgramFiles(names as object) as boolean
    for each name in names
        if FileExtension(name) = "dll" then return true
    end for
    return false
end function

' Our own data, hidden folders and Windows system folders.
function ShouldSkipFolder(name as string) as boolean
    first = Left(name, 1)
    if first = "." or first = "$" then return true
    skipped = { "_tvapp": true, "system volume information": true, "recycler": true, "found.000": true }
    return skipped.DoesExist(LCase(name))
end function

' "ext1:" and "ext1:/" both become "ext1:/". Anything that isn't USB becomes "".
function UsbRoot(volume as string) as string
    if LCase(Left(volume, 3)) <> "ext" then return ""
    colon = Instr(1, volume, ":")
    if colon = 0 then return ""
    return Left(volume, colon) + "/"
end function

' Stat's "size" overflows above 2 GB. This TV also returns an undocumented "sizeex",
' used only when it really is a 64-bit number. Returns 0 if the size isn't known.
function FileSize(info as object) as dynamic
    if Instr(1, LCase(type(info.sizeex)), "longint") > 0 then return info.sizeex
    if info.size = invalid or info.size < 0 then return 0
    return info.size
end function

' File dates are also undocumented, so a missing or unexpected one counts as "unknown" (0).
function DateAdded(info as object) as dynamic
    kind = LCase(type(info.ctime))
    if kind = "rodatetime" then return info.ctime.AsSeconds()
    if Instr(1, kind, "int") > 0 and info.ctime > 0 then return info.ctime
    return 0
end function

function StreamFormatFor(name as string) as string
    ext = FileExtension(name)
    if ext = "mkv" or ext = "webm" then return "mkv"
    return "mp4"
end function

' Ways to write the same path for the video player, plainest first.
' Roku's docs say paths can't contain spaces, so an encoded form is the fallback.
function PathVariants(path as string) as object
    encoded = path.Replace("%", "%25").Replace(" ", "%20").Replace("#", "%23").Replace("?", "%3F")
    if encoded = path then return [path]
    return [path, encoded]
end function

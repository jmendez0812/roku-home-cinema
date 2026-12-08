' Prints what the app reads from each synthetic clip. Started by mkv.test.mjs.
sub Main()
    for each name in ["plain.mkv", "hdr.mkv", "live.mkv", "broken.mkv", "text.mkv", "dolby.mkv", "film.mp4", "hlg.mov", "dolby.mp4", "only.mp4", "front.mp4", "broken.mp4", "text.mp4"]
        ' The interpreter can only read bytes from its temporary folder.
        CopyFile("pkg:/" + name, "tmp:/" + name)
        file = { path: "tmp:/" + name, ReadAt: readPart }
        if Right(name, 4) = ".mkv"
            info = ReadMkvInfo(file)
        else
            info = ReadMp4Info(file)
        end if
        result = { name: name }
        if info <> invalid
            result.info = info
            result.fields = DetailFields(info, name, { "HDR10": true, "HLG": true })
        end if
        print FormatJson(result)
    end for
end sub

function readPart(position as longinteger, length as integer) as object
    bytes = CreateObject("roByteArray")
    start% = position
    if not bytes.ReadFile(m.path, start%, length) then return invalid
    return bytes
end function

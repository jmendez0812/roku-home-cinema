' Prints what the app reads from each synthetic clip. Started by mkv.test.mjs.
sub Main()
    for each name in ["plain", "hdr", "live", "broken", "text"]
        ' The interpreter can only read bytes from its temporary folder.
        CopyFile("pkg:/" + name + ".mkv", "tmp:/" + name + ".mkv")
        info = ReadMkvInfo({ path: "tmp:/" + name + ".mkv", ReadAt: readPart })
        result = { name: name }
        if info <> invalid
            result.info = info
            result.fields = DetailFields(info)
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

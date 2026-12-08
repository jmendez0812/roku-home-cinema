' Reads a movie's length, picture, HDR and audio from an MP4, M4V or MOV file. Needs mkv.brs, which loads the bytes.
' Only the parts that describe the movie are read, never the movie itself. Also runs in tests on the PC.

' Returns the same as ReadMkvInfo, or invalid if the description can't be found or reached.
' Subtitles are left out: it isn't known whether the TV can show the kind used inside these files.
function ReadMp4Info(file as object) as object
    reader = { file: file, start: 0&, bytes: CreateObject("roByteArray") }
    position = 0&
    ' Normally two to four steps. The limit protects against damaged files.
    for i = 1 to 40
        part = Mp4Box(reader, position)
        if part = invalid then return invalid
        if part.kind = "moov" then return ReadMp4Movie(reader, part)
        position = part.finish
    end for
    return invalid
end function

function ReadMp4Movie(reader as object, movie as object) as object
    info = EmptyInfo()
    for each part in Mp4Boxes(reader, movie.body, movie.finish)
        if part.kind = "mvhd"
            if Mp4Number(reader, part.body, 1) = 1
                scale = Mp4Number(reader, part.body + 20, 4)
                length = Mp4Number(reader, part.body + 24, 8)
            else
                scale = Mp4Number(reader, part.body + 12, 4)
                length = Mp4Number(reader, part.body + 16, 4)
                ' All ones means "not known".
                if length = 4294967295& then length = 0&
            end if
            if scale > 0 and length > 0 then info.seconds = Int((length * 1.0#) / scale)
        else if part.kind = "trak"
            ReadMp4Track(reader, part, info)
        end if
    end for
    if info.codec = "" and info.audio.Count() = 0 then return invalid
    return info
end function

sub ReadMp4Track(reader as object, track as object, info as object)
    media = Mp4Child(reader, track, "mdia")
    handler = Mp4Child(reader, media, "hdlr")
    samples = Mp4Child(reader, Mp4Child(reader, Mp4Child(reader, media, "minf"), "stbl"), "stsd")
    if handler = invalid or samples = invalid then return
    entry = Mp4Box(reader, samples.body + 8)
    if entry = invalid or entry.finish > samples.finish then return
    kind = Mp4Text(reader, handler.body + 8)
    codec = CodecName(entry.kind)

    if kind = "vide"
        ' A cover picture can be stored as a second video. It has no codec name here.
        if info.codec <> "" or codec = "" then return
        info.codec = codec
        info.width = Mp4Integer(reader, entry.body + 24, 2)
        info.height = Mp4Integer(reader, entry.body + 26, 2)
        for each part in Mp4Boxes(reader, entry.body + 78, entry.finish)
            if part.kind = "colr"
                form = Mp4Text(reader, part.body)
                if form = "nclx" or form = "nclc" then info.curve = Mp4Integer(reader, part.body + 6, 2)
            else if part.kind = "dvcC" or part.kind = "dvvC" or part.kind = "dvwC"
                info.dolby = ReadDolbyConfig(reader, part.body)
            end if
        end for
    else if kind = "soun"
        channels = Mp4Integer(reader, entry.body + 16, 2)
        ' Dolby audio keeps its real channel count in a box of its own.
        for each part in Mp4Boxes(reader, entry.body + 28, entry.finish)
            if part.kind = "dac3"
                value = Mp4Integer(reader, part.body + 1, 1)
                channels = DolbyChannels(Int(value / 8) mod 8, Int(value / 4) mod 2)
            else if part.kind = "dec3"
                value = Mp4Integer(reader, part.body + 3, 1)
                channels = DolbyChannels(Int(value / 2) mod 8, value mod 2)
            end if
        end for
        info.audio.Push({ language: Mp4Language(reader, media), name: "", channels: channels, codec: codec })
    end if
end sub

function DolbyChannels(layout as integer, bass as integer) as integer
    return [2, 1, 2, 3, 3, 4, 4, 5][layout] + bass
end function

' Three letters of five bits each
function Mp4Language(reader as object, media as object) as string
    header = Mp4Child(reader, media, "mdhd")
    if header = invalid then return ""
    position = header.body + 20
    if Mp4Number(reader, header.body, 1) = 1 then position = header.body + 32
    code% = Mp4Number(reader, position, 2)
    ' Old QuickTime files use a small number here instead.
    if code% < 1024 or code% > 32767 then return ""
    return Chr(96 + Int(code% / 1024) mod 32) + Chr(96 + Int(code% / 32) mod 32) + Chr(96 + code% mod 32)
end function

' ---- The file format: nested boxes, each with a size, a four-letter name and a body ----

function Mp4Box(reader as object, position as longinteger) as object
    if MkvLoad(reader, position, 8) < 0 then return invalid
    size = Mp4Number(reader, position, 4)
    kind = Mp4Text(reader, position + 4)
    header = 8
    if size = 1
        size = Mp4Number(reader, position + 8, 8)
        header = 16
    end if
    ' A size of 0 means "to the end of the file", so nothing follows it.
    if size < header then return invalid
    return { kind: kind, body: position + header, finish: position + size }
end function

function Mp4Boxes(reader as object, position as longinteger, finish as longinteger) as object
    boxes = []
    while position + 8 <= finish and boxes.Count() < 200
        part = Mp4Box(reader, position)
        if part = invalid or part.finish > finish then exit while
        boxes.Push(part)
        position = part.finish
    end while
    return boxes
end function

' parent may be invalid, so that calls can be nested.
function Mp4Child(reader as object, parent as object, kind as string) as object
    if parent = invalid then return invalid
    for each part in Mp4Boxes(reader, parent.body, parent.finish)
        if part.kind = kind then return part
    end for
    return invalid
end function

function Mp4Number(reader as object, position as longinteger, length as integer) as longinteger
    offset = MkvLoad(reader, position, length)
    value = 0&
    if offset < 0 then return value
    for i = 0 to length - 1
        value = value * 256 + reader.bytes[offset + i]
    end for
    return value
end function

' Four letters
function Mp4Text(reader as object, position as longinteger) as string
    offset = MkvLoad(reader, position, 4)
    if offset < 0 then return ""
    text = ""
    for i = 0 to 3
        text = text + Chr(reader.bytes[offset + i])
    end for
    return text
end function

' For values of up to two bytes
function Mp4Integer(reader as object, position as longinteger, length as integer) as integer
    value% = Mp4Number(reader, position, length)
    return value%
end function

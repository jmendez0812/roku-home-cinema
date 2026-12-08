' Reads a movie's length, picture size, HDR, audio and subtitles from the start of an MKV or WebM file.
' Only the parts that describe the movie are read, never the movie itself. Also runs in tests on the PC.

' file has ReadAt(position, length), which returns an roByteArray or invalid.
' Returns invalid if this isn't a readable MKV.
' Otherwise the fields of EmptyInfo, with audio: [{ language, name, channels, codec }] and subtitles: [{ language, name }].
function ReadMkvInfo(file as object) as object
    reader = { file: file, start: 0&, bytes: CreateObject("roByteArray") }
    header = MkvElement(reader, 0&)
    if header = invalid or header.id <> "1A45DFA3" then return invalid
    segment = MkvElement(reader, header.finish)
    if segment = invalid or segment.id <> "18538067" then return invalid

    info = EmptyInfo()
    hasLength = false
    hasTracks = false
    position = segment.body
    ' Normally about five steps. The limit protects against damaged files.
    for i = 1 to 40
        element = MkvElement(reader, position)
        ' The movie's own data starts at the first cluster.
        if element = invalid or element.id = "1F43B675" then exit for
        if element.id = "1549A966"
            ReadMkvLength(reader, element, info)
            hasLength = true
        else if element.id = "1654AE6B"
            for each track in MkvChildren(reader, element)
                if track.id = "AE" then ReadMkvTrack(reader, track, info)
            end for
            hasTracks = true
        end if
        if hasLength and hasTracks then exit for
        position = element.finish
    end for
    if not hasTracks then return invalid
    return info
end function

' curve: how brightness is stored. 16 is HDR10's, 18 is HLG's, 0 is not known.
' dolby: { profile, match } for Dolby Vision, otherwise invalid
function EmptyInfo() as object
    return { seconds: 0, width: 0, height: 0, codec: "", curve: 0, dolby: invalid, audio: [], subtitles: [] }
end function

' The same few bytes in MKV and MP4. match says which ordinary format the video also works as.
function ReadDolbyConfig(reader as object, position as longinteger) as object
    offset = MkvLoad(reader, position, 5)
    if offset < 0 then return { profile: 0, match: 0 }
    return { profile: Int(reader.bytes[offset + 2] / 2), match: Int(reader.bytes[offset + 4] / 16) }
end function

' "V_MPEGH/ISO/HEVC" and "hvc1" both become "HEVC". Unknown ones become "".
function CodecName(id as string) as string
    names = [
        ["v_mpegh", "HEVC"], ["hvc1", "HEVC"], ["hev1", "HEVC"], ["dvh1", "HEVC"], ["dvhe", "HEVC"]
        ["v_mpeg4/iso/avc", "H.264"], ["avc1", "H.264"], ["avc3", "H.264"], ["dva1", "H.264"], ["dvav", "H.264"]
        ["v_av1", "AV1"], ["av01", "AV1"], ["dav1", "AV1"], ["v_vp9", "VP9"], ["vp09", "VP9"], ["v_vp8", "VP8"]
        ["v_mpeg4", "MPEG-4"], ["mp4v", "MPEG-4"], ["v_mpeg2", "MPEG-2"], ["v_mpeg1", "MPEG-1"]
        ["apc", "ProRes"], ["ap4", "ProRes"]
        ["a_aac", "AAC"], ["mp4a", "AAC"], ["a_ac3", "AC3"], ["ac-3", "AC3"], ["a_eac3", "E-AC3"], ["ec-3", "E-AC3"]
        ["a_truehd", "TrueHD"], ["mlpa", "TrueHD"], ["a_dts", "DTS"], ["dts", "DTS"], ["a_flac", "FLAC"], ["flac", "FLAC"]
        ["a_opus", "Opus"], ["opus", "Opus"], ["a_vorbis", "Vorbis"], ["a_mpeg/l3", "MP3"], ["a_mpeg", "MPEG"], ["alac", "ALAC"]
        ["a_pcm", "PCM"], ["lpcm", "PCM"], ["sowt", "PCM"], ["twos", "PCM"], ["ipcm", "PCM"]
    ]
    key = LCase(id)
    for each pair in names
        if Left(key, Len(pair[0])) = pair[0] then return pair[1]
    end for
    return ""
end function

sub ReadMkvLength(reader as object, element as object, info as object)
    scale = 1000000.0#
    length = 0.0#
    for each child in MkvChildren(reader, element)
        if child.id = "2AD7B1" then scale = MkvNumber(reader, child)
        if child.id = "4489" then length = MkvFloat(reader, child)
    end for
    info.seconds = Int(length * scale / 1000000000.0#)
end sub

sub ReadMkvTrack(reader as object, track as object, info as object)
    kind = 0
    ' The format says a missing language means English.
    result = { language: "eng", name: "", channels: 1, codec: "" }
    picture = EmptyInfo()
    for each child in MkvChildren(reader, track)
        if child.id = "83"
            kind = MkvNumber(reader, child)
        else if child.id = "22B59C"
            result.language = MkvText(reader, child)
        else if child.id = "86"
            result.codec = CodecName(MkvText(reader, child))
        else if child.id = "536E"
            result.name = MkvText(reader, child)
        else if child.id = "E1"
            for each detail in MkvChildren(reader, child)
                if detail.id = "9F" then result.channels = MkvNumber(reader, detail)
            end for
        else if child.id = "E0"
            ReadMkvPicture(reader, child, picture)
        else if child.id = "41E4"
            isDolby = false
            config = invalid
            for each detail in MkvChildren(reader, child)
                if detail.id = "41E7"
                    ' "dvcC", "dvvC" and "dvwC"
                    mapping = MkvNumber(reader, detail)
                    isDolby = (mapping = 1685480259 or mapping = 1685485123 or mapping = 1685485379)
                else if detail.id = "41ED"
                    config = detail
                end if
            end for
            if isDolby and config <> invalid then picture.dolby = ReadDolbyConfig(reader, config.body)
        end if
    end for
    ' Only the first picture counts. A second one can hold Dolby Vision extras or a cover.
    if kind = 1 and info.width = 0
        info.width = picture.width
        info.height = picture.height
        info.codec = result.codec
        info.curve = picture.curve
        info.dolby = picture.dolby
    end if
    if kind = 2 then info.audio.Push(result)
    if kind = 17 then info.subtitles.Push({ language: result.language, name: result.name })
end sub

sub ReadMkvPicture(reader as object, element as object, picture as object)
    for each child in MkvChildren(reader, element)
        if child.id = "B0" then picture.width = MkvNumber(reader, child)
        if child.id = "BA" then picture.height = MkvNumber(reader, child)
        if child.id = "55B0"
            for each detail in MkvChildren(reader, child)
                if detail.id = "55BA" then picture.curve = MkvNumber(reader, detail)
            end for
        end if
    end for
end sub

' ---- The file format: nested elements, each with an ID, a size and a body ----

function MkvElement(reader as object, position as longinteger) as object
    offset = MkvLoad(reader, position, 12)
    if offset < 0 then return invalid
    bytes = reader.bytes

    idLength = MkvWidth(bytes[offset])
    if idLength > 4 then return invalid
    idBytes = CreateObject("roByteArray")
    for i = 0 to idLength - 1
        idBytes.Push(bytes[offset + i])
    end for
    id = UCase(idBytes.ToHexString())

    offset = offset + idLength
    sizeLength = MkvWidth(bytes[offset])
    if sizeLength > 8 then return invalid
    ' The first byte also holds the width, which is removed here.
    size = 0& + bytes[offset] - MkvPower(8 - sizeLength)
    isUnknown = (size = MkvPower(8 - sizeLength) - 1)
    for i = 1 to sizeLength - 1
        size = size * 256 + bytes[offset + i]
        if bytes[offset + i] <> 255 then isUnknown = false
    end for
    body = position + idLength + sizeLength
    ' A size of "unknown" is allowed for the segment, whose end isn't needed.
    if isUnknown then size = 0&
    return { id: id, body: body, finish: body + size }
end function

function MkvChildren(reader as object, parent as object) as object
    children = []
    position = parent.body
    while position < parent.finish and children.Count() < 200
        child = MkvElement(reader, position)
        if child = invalid or child.finish > parent.finish then exit while
        children.Push(child)
        position = child.finish
    end while
    return children
end function

' Makes sure some bytes are in memory and returns where they start, or -1.
function MkvLoad(reader as object, position as longinteger, length as integer) as integer
    offset = position - reader.start
    if offset >= 0 and offset + length <= reader.bytes.Count() then return offset
    ' The TV can only jump within the first 2 GB of a file. The description is at the start.
    if position > 2000000000& then return -1
    bytes = reader.file.ReadAt(position, 32768)
    if bytes = invalid or bytes.Count() < length then return -1
    reader.bytes = bytes
    reader.start = position
    return 0
end function

' How many bytes a number takes: the position of its first 1 bit.
function MkvWidth(first as integer) as integer
    width = 1
    edge = 128
    while width < 9 and first < edge
        edge = Int(edge / 2)
        width = width + 1
        if edge = 0 then return 9
    end while
    return width
end function

function MkvPower(exponent as integer) as integer
    result = 1
    for i = 1 to exponent
        result = result * 2
    end for
    return result
end function

' Text and numbers are short. Anything longer gives 0, which the readers below reject.
function MkvLength(element as object) as integer
    if element.finish - element.body > 300 then return 0
    return element.finish - element.body
end function

function MkvNumber(reader as object, element as object) as integer
    length = MkvLength(element)
    if length < 1 or length > 8 then return 0
    offset = MkvLoad(reader, element.body, length)
    if offset < 0 then return 0
    value = 0
    for i = 0 to length - 1
        value = value * 256 + reader.bytes[offset + i]
    end for
    return value
end function

function MkvFloat(reader as object, element as object) as double
    length = MkvLength(element)
    if length <> 4 and length <> 8 then return 0
    offset = MkvLoad(reader, element.body, length)
    if offset < 0 then return 0
    b = reader.bytes
    if length = 4
        exponent = (b[offset] mod 128) * 2 + Int(b[offset + 1] / 128) - 127
        fraction = 1.0# + (b[offset + 1] mod 128) / 128.0#
        first = 2
        unit = 1 / 128.0#
    else
        exponent = (b[offset] mod 128) * 16 + Int(b[offset + 1] / 16) - 1023
        fraction = 1.0# + (b[offset + 1] mod 16) / 16.0#
        first = 2
        unit = 1 / 16.0#
    end if
    for i = first to length - 1
        unit = unit / 256
        fraction = fraction + b[offset + i] * unit
    end for
    ' No movie is longer than this allows, and shorter than a moment means "not known".
    if exponent < 0 or exponent > 60 then return 0
    for i = 1 to exponent
        fraction = fraction * 2
    end for
    return fraction
end function

function MkvText(reader as object, element as object) as string
    length = MkvLength(element)
    if length < 1 or length > 300 then return ""
    offset = MkvLoad(reader, element.body, length)
    if offset < 0 then return ""
    text = CreateObject("roByteArray")
    for i = 0 to length - 1
        ' Some files pad text with zeros.
        if reader.bytes[offset + i] = 0 then exit for
        text.Push(reader.bytes[offset + i])
    end for
    return text.ToAsciiString()
end function

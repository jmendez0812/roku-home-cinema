sub init()
    ' Created here, not in the task thread, so an early rescan request is never missed.
    m.port = CreateObject("roMessagePort")
    m.top.observeField("rescan", m.port)
    m.top.functionName = "watchDrives"
end sub

sub watchDrives()
    ' What was read from inside each video, by ID. Kept while the app is open, so a new scan needn't read it again.
    m.details = {}
    m.supports = hdrSupport()
    fs = CreateObject("roFileSystem")
    fs.SetMessagePort(m.port)
    scanned = invalid

    while true
        roots = findUsbRoots(fs)
        current = roots.Join("|")

        if scanned = invalid or current <> scanned
            if roots.Count() = 0
                print "[HomeCinema] USB: no drive"
                m.top.status = { state: "waiting" }
                scanned = current
            else if scanAll(fs, roots) and readDetails()
                scanned = current
            else
                ' Interrupted by a drive change or rescan request, so start again.
                scanned = invalid
            end if
        end if

        if scanned <> invalid
            ' Events wake this early. The timeout covers drives that are slow to mount.
            msg = wait(3000, m.port)
            if msg <> invalid then scanned = invalid
        end if
    end while
end sub

function findUsbRoots(fs as object) as object
    roots = []
    for each volume in fs.GetVolumeList()
        root = UsbRoot(volume)
        if root <> "" then roots.Push(root)
    end for
    return roots
end function

' Returns false if the scan was interrupted.
function scanAll(fs as object, roots as object) as boolean
    timer = CreateObject("roTimespan")
    testRoot = ""
    for each root in roots
        if fs.Exists(root + "_TVApp/test") then testRoot = root + "_TVApp/test/"
    end for

    print "[HomeCinema] USB: found "; roots.Join(" "); " test files: "; (testRoot <> "")
    if testRoot <> "" then logStatFields(fs, testRoot + "plain.mkv")
    m.top.status = { state: "scanning", volumes: roots, testRoot: testRoot, totals: invalid, seconds: 0 }

    videos = []
    albums = []
    maxYear = CreateObject("roDateTime").GetYear() + 1
    sum = { folders: 0, videos: 0, photos: 0, subtitles: 0, unsupported: 0, unreadable: 0, badSizes: 0 }
    for each root in roots
        sink = {
            fs: fs, top: m.top, port: m.port, roots: roots, testRoot: testRoot
            timer: timer, lastReport: 0, base: sum
            root: root, pictures: madePictures(fs, root), edits: pcEdits(fs, root), videos: videos, albums: albums, maxYear: maxYear
            OnFolder: sinkOnFolder, OnProgress: sinkOnProgress, ShouldStop: sinkShouldStop
        }
        totals = ScanDrive(fs, root, sink)
        if totals.stopped
            print "[HomeCinema] USB: scan interrupted, starting again"
            return false
        end if
        sum = addTotals(sum, totals)
    end for

    print "[HomeCinema] Hidden on the PC: "; sum.videos - videos.Count()
    sum.videos = videos.Count()
    m.videos = videos
    built = BuildRows(videos, albums)
    rows = built.rows
    seconds = timer.TotalMilliseconds() / 1000
    ' Counts only. Names from the family's library are never logged.
    print "[HomeCinema] USB: scan done in "; seconds; "s "; FormatJson(sum)
    print "[HomeCinema] Home rows: "; rowSummary(rows)
    m.top.videos = pathList(videos)
    m.top.recent = recentNode(built.recent)
    m.top.places = videoPlaces(rows)
    m.top.library = libraryNode(rows)
    m.top.status = { state: "done", volumes: roots, testRoot: testRoot, totals: sum, seconds: seconds }
    return true
end function

' Changes made on the admin page. If the file is damaged, the copy from the save before is used.
function pcEdits(fs as object, root as string) as object
    if not fs.Exists(root + "_TVApp/library.json") then return {}
    for each name in ["library.json", "library.backup.json"]
        if fs.Exists(root + "_TVApp/" + name)
            edits = EditsFrom(ReadAsciiFile(root + "_TVApp/" + name))
            if edits <> invalid
                print "[HomeCinema] Videos changed on the PC: "; edits.Count()
                return edits
            end if
            print "[HomeCinema] Damaged file: "; name
        end if
    end for
    return {}
end function

' Files made on the PC, in _TVApp/pictures. Returns { key: path } with these keys:
' "id.jpg" still, "id_clip.mp4" or the older "id.mp4" clip, "id_poster" and "id_wide" the owner's own pictures
function madePictures(fs as object, root as string) as object
    found = {}
    if not fs.Exists(root + "_TVApp/pictures") then return found
    names = fs.GetDirectoryListing(root + "_TVApp/pictures/")
    if names = invalid then return found
    for each name in names
        key = LCase(name)
        ' The owner's pictures end in a changing part: id_poster_abc123.jpg
        parts = key.Split("_")
        if parts.Count() = 3 and Right(key, 4) = ".jpg" then key = parts[0] + "_" + parts[1]
        found[key] = root + "_TVApp/pictures/" + name
    end for
    print "[HomeCinema] Pictures and clips made on the PC: "; found.Count()
    return found
end function

' The HDR formats this TV can show
function hdrSupport() as object
    display = CreateObject("roDeviceInfo").GetDisplayProperties()
    result = {}
    for each pair in [["Hdr10", "HDR10"], ["Hdr10Plus", "HDR10+"], ["HLG", "HLG"], ["DolbyVision", "Dolby Vision"]]
        result[pair[1]] = (display[pair[0]] = true)
    end for
    return result
end function

' Reads length, picture and tracks from each new video, after the library is already on screen.
' Returns false if a drive change or rescan request came in.
function readDetails() as boolean
    timer = CreateObject("roTimespan")
    found = {}
    tried = { mkv: 0, mp4: 0 }
    done = { mkv: 0, mp4: 0 }
    formats = {}
    for each item in m.videos
        if not m.details.DoesExist(item.id)
            if m.port.GetMessage() <> invalid then return false
            kind = StreamFormatFor(item.path)
            tried[kind] = tried[kind] + 1
            file = { path: item.path, size: item.size, ReadAt: readFilePart }
            if kind = "mkv"
                info = ReadMkvInfo(file)
            else
                info = ReadMp4Info(file)
            end if
            fields = DetailFields(info, Mid(item.path, Len(item.folder) + 1), m.supports)
            found[item.id] = fields
            if info <> invalid
                m.details[item.id] = fields
                done[kind] = done[kind] + 1
            end if
            if fields.hdrText <> ""
                name = fields.hdrText
                if info <> invalid and info.dolby <> invalid then name = name + " " + info.dolby.profile.ToStr() + "." + info.dolby.match.ToStr()
                if not formats.DoesExist(name) then formats[name] = 0
                formats[name] = formats[name] + 1
            end if
            ' Leaves room for the screen and for a video that is starting.
            sleep(10)
        end if
    end for
    if found.Count() > 0
        print "[HomeCinema] Details: read "; done.mkv; " of "; tried.mkv; " MKV and "; done.mp4; " of "; tried.mp4; " MP4 or MOV files in "; timer.TotalMilliseconds() / 1000; "s"
        print "[HomeCinema] HDR: "; FormatJson(formats)
    end if
    if found.Count() > 0 then m.top.details = found
    return true
end function

function readFilePart(position as longinteger, length as integer) as object
    bytes = CreateObject("roByteArray")
    start% = position
    count% = length
    ' Never past the end of the file
    if m.size > 0 and position + length > m.size then count% = m.size - position
    if count% < 1 then return invalid
    if not bytes.ReadFile(m.path, start%, count%) then return invalid
    return bytes
end function

' Answers "does the TV give us file dates?" using our own test clip.
sub logStatFields(fs as object, path as string)
    info = fs.Stat(path)
    if info = invalid then return
    print "[HomeCinema] TEST stat-fields "; FormatJson(info.Keys()); " size type "; type(info.size); " sizeex type "; type(info.sizeex); " ctime type "; type(info.ctime)
end sub

function addTotals(a as object, b as object) as object
    result = {}
    for each key in a
        result[key] = a[key] + b[key]
    end for
    return result
end function

function rowSummary(rows as object) as string
    parts = []
    for each row in rows
        parts.Push(row.title + " " + row.items.Count().ToStr())
    end for
    return parts.Join(", ")
end function

function pathList(videos as object) as object
    list = []
    for each item in videos
        list.Push({ path: item.path, size: item.size })
    end for
    return list
end function

' Built here, in the background, then handed to the screen in one go.
function libraryNode(rows as object) as object
    root = CreateObject("roSGNode", "ContentNode")
    for each row in rows
        section = root.createChild("ContentNode")
        section.title = row.title
        section.addFields({ tileStyle: row.style })
        rowNode = section.createChild("ContentNode")
        rowNode.title = row.title + "   " + row.items.Count().ToStr()
        addItems(rowNode, row.items)
    end for
    return root
end function

' Lets the screen find a video by its ID without searching the whole library.
function videoPlaces(rows as object) as object
    places = {}
    for i = 0 to rows.Count() - 1
        for j = 0 to rows[i].items.Count() - 1
            if rows[i].items[j].id <> "" then places[rows[i].items[j].id] = [i, j]
        end for
    end for
    return places
end function

' Copies of an album's photos made on the PC, in _TVApp/photos/<id>/small and large
sub addPhotos(album as object, fs as object, root as string)
    copies = root + "_TVApp/photos/" + shortId("photos|" + Mid(album.path, Len(root) + 1)) + "/"
    copied = {}
    if fs.Exists(copies + "small")
        names = fs.GetDirectoryListing(copies + "small/")
        if names <> invalid
            for each name in names
                copied[LCase(name)] = name
            end for
        end if
    end if
    album.photos = PhotoList(album.path, album.names, copies, copied)
    album.poster = album.photos[0].large
    album.backdrop = album.poster
    print "[HomeCinema] Album: "; album.photos.Count(); " photos, "; copied.Count(); " copies from the PC"
end sub

' Based on the path within the drive and the size, so progress survives a change of USB port.
function videoIdFor(path as string, size as dynamic) as string
    return shortId(path + "|" + size.ToStr())
end function

' Must match scripts/drive.mjs.
function shortId(text as string) as string
    bytes = CreateObject("roByteArray")
    bytes.FromAsciiString(text)
    digest = CreateObject("roEVPDigest")
    digest.Setup("md5")
    return Left(digest.Process(bytes), 12)
end function

function recentNode(items as object) as object
    root = CreateObject("roSGNode", "ContentNode")
    addItems(root, items)
    return root
end function

sub addItems(parent as object, items as object)
    for each item in items
        node = parent.createChild("ContentNode")
        node.title = item.title
        node.description = item.description
        ' Distinct names, because ContentNode has many built-in fields of its own.
        node.addFields({
            itemKind: item.kind, filePath: item.path, captionText: item.caption
            releaseYear: item.year, qualityText: item.quality
            posterPath: item.poster, backdropPath: item.backdrop
            artNumber: ArtNumber(item.title)
            videoId: item.id, subtitleFiles: item.subtitles
            progressPercent: 0.0, clipPath: "", genreList: item.genres, addedAt: item.added
            sortTitle: item.sortTitle, searchText: SearchKey(item.title)
            lengthSeconds: 0, hdrText: "", audioText: "", subtitleText: ""
            pictureNote: "", formatText: "", sectionName: "", nameKey: ""
        })
        if item.nameKey <> invalid then node.nameKey = item.nameKey
        if item.clip <> invalid then node.clipPath = item.clip
        if item.category <> invalid then node.sectionName = item.category
        if item.photos <> invalid then node.addFields({ photoList: item.photos })
        if item.id <> "" and m.details.DoesExist(item.id) then node.update(m.details[item.id], false)
    end for
end sub

sub sinkOnFolder(folder as object)
    info = invalid
    if folder.hasInfo and folder.videos.Count() = 1
        text = ReadAsciiFile(folder.path + "info.json")
        if text <> "" then info = ParseJson(text)
    end if
    ' The name key stays the same when a video moves to another folder, for the poster collection.
    nameKeys = {}
    for each file in folder.videos
        file.id = videoIdFor(Mid(folder.path + file.name, Len(m.root) + 1), file.size)
        nameKeys[file.id] = Left(shortId(file.name + "|" + file.size.ToStr()), 8)
    end for
    built = BuildFolder(folder, m.root, info, m.maxYear, m.edits)
    for each item in built.videos
        AddPictures(item, m.pictures)
        item.nameKey = nameKeys[item.id]
    end for
    m.videos.Append(built.videos)
    if built.album <> invalid
        built.album.id = ""
        built.album.subtitles = []
        addPhotos(built.album, m.fs, m.root)
        m.albums.Push(built.album)
    end if
end sub

sub sinkOnProgress(totals as object)
    now = m.timer.TotalMilliseconds()
    if now - m.lastReport < 300 then return
    m.lastReport = now
    m.top.status = {
        state: "scanning", volumes: m.roots, testRoot: m.testRoot
        totals: addTotals(m.base, totals), seconds: now / 1000
    }
end sub

function sinkShouldStop() as boolean
    return m.port.GetMessage() <> invalid
end function

' Turns scanned folders into titles and home screen rows. No screen code, so it can be tested on the PC.

' "The.Example.2020.2160p.BluRay" becomes { title: "The Example", year: 2020, quality: "4K" }.
function ParseMovieName(name as string, maxYear as integer) as object
    text = ReadableName(name)
    quality = QualityFrom(text)

    ' Drop everything from the first release tag onwards.
    tags = "2160p|1080p|1080i|720p|576p|480p|4k|uhd|blu-?ray|b[dr]rip|web-?rip|web-dl|web dl|hdtv|hdrip|dvd-?rip|remux|[xh][ .]?26[45]|hevc|hdr10|hdr"
    cut = CreateObject("roRegex", "^(.+?)[ \(\[\-]+(?:" + tags + ")(?![a-z0-9]).*$", "i").Match(text)
    if cut.Count() > 1 then text = cut[1]
    isRelease = (cut.Count() > 1)

    ' A year in brackets is the safest clue. Otherwise use the last one: "1917 2019".
    found = CreateObject("roRegex", "^(.+?) *[\(\[]((?:19|20)[0-9][0-9])[\)\]]", "").Match(text)
    if found.Count() > 2 then isRelease = true
    if found.Count() < 3
        found = CreateObject("roRegex", "^(.*[^ ]) +((?:19|20)[0-9][0-9])(?: .*)?$", "").Match(text)
    end if
    year = 0
    if found.Count() > 2 and Val(found[2], 10) <= maxYear
        text = found[1]
        year = Val(found[2], 10)
    end if

    title = CreateObject("roRegex", "[ \-\(\[]+$", "").Replace(text, "")
    if title = "" then title = ReadableName(name)
    return { title: title, year: year, quality: quality, isRelease: isRelease }
end function

' "Show.Name.S01E02" becomes { title: "Show Name", season: 1, episode: 2 }. Otherwise invalid.
function ParseEpisode(name as string) as object
    found = CreateObject("roRegex", "^(.+?)[ \-]+s([0-9]{1,2}) ?e([0-9]{1,3})(?![0-9])", "i").Match(ReadableName(name))
    if found.Count() < 4 then return invalid
    return { title: found[1], season: Val(found[2], 10), episode: Val(found[3], 10) }
end function

' For videos outside the known folders: release-style names, "Title (Year)" and MKVs are movies.
' Cameras and phones don't record MKV, but screen recorders do, with the date first.
function LooksLikeMovie(fileName as string, parsed as object) as boolean
    if CreateObject("roRegex", "^[0-9]{4}-[0-9]{2}-[0-9]{2}", "").IsMatch(fileName) then return false
    return parsed.isRelease or FileExtension(fileName) = "mkv"
end function

' Dots become spaces only when they were clearly used instead of spaces.
function ReadableName(name as string) as string
    text = name.Replace("_", " ")
    if Instr(1, text, " ") = 0 then text = text.Replace(".", " ")
    return CreateObject("roRegex", " +", "").ReplaceAll(text, " ").Trim()
end function

function QualityFrom(text as string) as string
    if CreateObject("roRegex", "(?:^|[^a-z0-9])(?:2160p|4k|uhd)(?![a-z0-9])", "i").IsMatch(text) then return "4K"
    if CreateObject("roRegex", "(?:^|[^a-z0-9])1080[pi](?![a-z0-9])", "i").IsMatch(text) then return "1080p"
    return ""
end function

function BaseName(fileName as string) as string
    ext = FileExtension(fileName)
    if ext = "" then return fileName
    return Left(fileName, Len(fileName) - Len(ext) - 1)
end function

' The top folder decides. Anything else is judged by its file name.
function CategoryFor(topFolder as string) as string
    names = {
        "movies": "movies", "movie": "movies", "films": "movies"
        "tv series": "tv", "tv shows": "tv", "tv": "tv", "series": "tv", "shows": "tv"
        "family videos": "family", "home videos": "family", "family": "family"
        "photos": "family", "pictures": "family"
    }
    key = LCase(topFolder)
    if names.DoesExist(key) then return names[key]
    return "other"
end function

' folder: { path, videos: [{ id, name, size, added }], images: [name], subtitles: [name] }
' info:   contents of info.json, or invalid
' edits:  changes made on the PC, by video ID
' Returns { videos: [item], album: item or invalid }. Hidden videos are left out.
' The admin page shows the same titles and sections, so keep scripts/names.mjs in step.
function BuildFolder(folder as object, root as string, info as object, maxYear as integer, edits = {} as object) as object
    parts = Mid(folder.path, Len(root) + 1).Tokenize("/")
    top = ""
    folderName = ""
    parentName = ""
    if parts.Count() > 0
        top = parts[0]
        folderName = parts[parts.Count() - 1]
    end if
    if parts.Count() > 2 then parentName = parts[parts.Count() - 2]

    category = CategoryFor(top)
    onlyVideo = (folder.videos.Count() = 1)
    images = {}
    for each name in folder.images
        images[LCase(name)] = name
    end for

    videos = []
    for each file in folder.videos
        base = BaseName(file.name)
        parsed = ParseMovieName(base, maxYear)
        episode = ParseEpisode(base)
        edit = EditFor(edits, file.id)
        videoCategory = category
        if edit.section <> ""
            videoCategory = edit.section
        else if category = "other"
            if episode <> invalid
                videoCategory = "tv"
            else if LooksLikeMovie(file.name, parsed)
                videoCategory = "movies"
            end if
        end if

        order = ""
        if videoCategory = "tv" and episode <> invalid
            parsed.title = episode.title
            parsed.year = 0
            caption = "Season " + episode.season.ToStr() + ", Episode " + episode.episode.ToStr()
            order = " " + Right("0" + episode.season.ToStr(), 2) + Right("00" + episode.episode.ToStr(), 3)
        else if videoCategory = "movies"
            ' A tidy "Title (Year)" folder beats a messy file name.
            if onlyVideo and parsed.year = 0 and parts.Count() > 1
                fromFolder = ParseMovieName(folderName, maxYear)
                if fromFolder.year > 0
                    parsed.title = fromFolder.title
                    parsed.year = fromFolder.year
                end if
            end if
            caption = ""
        else
            parsed = { title: ReadableName(base), year: 0, quality: QualityFrom(base) }
            caption = ReadableName(folderName)
            if parentName <> "" then caption = ReadableName(parentName) + "  /  " + caption
        end if

        posterNames = [base, base + "-poster"]
        backdropNames = [base + "-backdrop", base + "-fanart"]
        if onlyVideo
            posterNames.Append(["poster", "folder", "cover"])
            backdropNames.Append(["backdrop", "fanart", "background"])
        end if

        item = {
            id: file.id, kind: "video", category: videoCategory, order: order, folder: folder.path
            title: parsed.title, year: parsed.year, quality: parsed.quality
            caption: caption, description: "", genres: []
            path: folder.path + file.name, size: file.size, added: file.added
            poster: TakeImage(images, posterNames, folder.path)
            backdrop: TakeImage(images, backdropNames, folder.path)
            subtitles: SubtitlesFor(base, folder.subtitles, folder.path, onlyVideo)
        }
        if onlyVideo then ApplyInfo(item, info)
        ApplyInfo(item, edit.values)
        if not edit.hidden then videos.Push(item)
    end for

    album = invalid
    if category <> "movies" and category <> "tv" and images.Count() > 0
        names = []
        for each key in images
            names.Push(images[key])
        end for
        names.Sort()
        title = ReadableName(folderName)
        if title = "" then title = "Photos on this drive"
        album = {
            kind: "album", category: "photos", folder: folder.path
            title: title, year: 0, quality: "", description: "", genres: [], sortTitle: SortKey(title)
            caption: CountText(names.Count(), "photo"), path: folder.path, size: 0, added: 0
            poster: folder.path + names[0], backdrop: folder.path + names[0], names: names
        }
    end if
    return { videos: videos, album: album }
end function

' Finds artwork and removes it from the list so it isn't also shown as a family photo.
function TakeImage(images as object, names as object, folderPath as string) as string
    for each name in names
        for each ext in [".jpg", ".jpeg", ".png"]
            key = LCase(name) + ext
            if images.DoesExist(key)
                path = folderPath + images[key]
                images.Delete(key)
                return path
            end if
        end for
    end for
    return ""
end function

' Pictures from the admin page come first, then those beside the video, then a still from the video itself.
' pictures: { "id_poster", "id_wide", "id.jpg", "id_clip.mp4", "id.mp4": path }, each only if it exists
sub AddPictures(item as object, pictures as object)
    if pictures.DoesExist(item.id + "_poster") then item.poster = pictures[item.id + "_poster"]
    if pictures.DoesExist(item.id + "_wide")
        item.backdrop = pictures[item.id + "_wide"]
    else if item.backdrop = "" and pictures.DoesExist(item.id + ".jpg")
        item.backdrop = pictures[item.id + ".jpg"]
    end if
    for each ending in [".mp4", "_clip.mp4"]
        if pictures.DoesExist(item.id + ending) then item.clip = pictures[item.id + ending]
    end for
end sub

' The admin page's changes, from the text of library.json: { videoId: { title, year, description, genres, section, hidden } }
' Returns invalid if the file is damaged.
function EditsFrom(text as string) as object
    data = ParseJson(text)
    if data = invalid or GetInterface(data, "ifAssociativeArray") = invalid then return invalid
    if data.videos = invalid or GetInterface(data.videos, "ifAssociativeArray") = invalid then return invalid
    return data.videos
end function

' Returns { section: "" if unchanged, hidden, values: for ApplyInfo }. Anything of the wrong type is ignored.
function EditFor(edits as object, id as dynamic) as object
    result = { section: "", hidden: false, values: invalid }
    if id = invalid then return result
    edit = edits[id]
    if edit = invalid or GetInterface(edit, "ifAssociativeArray") = invalid then return result
    result.values = edit
    if edit.section <> invalid and GetInterface(edit.section, "ifString") <> invalid
        for each name in ["movies", "tv", "family", "other"]
            if edit.section = name then result.section = name
        end for
    end if
    if edit.hidden <> invalid and GetInterface(edit.hidden, "ifBoolean") <> invalid then result.hidden = edit.hidden
    return result
end function

' info.json is written by hand, so anything of the wrong type is ignored.
sub ApplyInfo(item as object, info as object)
    if info = invalid then return
    if GetInterface(info, "ifAssociativeArray") = invalid then return
    for each key in ["title", "description"]
        value = info[key]
        if value <> invalid and GetInterface(value, "ifString") <> invalid
            if value.Trim() <> "" then item[key] = value.Trim()
        end if
    end for
    ' Genres from the admin page replace those of info.json.
    if info.genres <> invalid and GetInterface(info.genres, "ifArray") <> invalid
        genres = []
        for each genre in info.genres
            if genre <> invalid and GetInterface(genre, "ifString") <> invalid
                if genre.Trim() <> "" then genres.Push(genre.Trim())
            end if
        end for
        item.genres = genres
    end if
    if info.year <> invalid and GetInterface(info.year, "ifInt") <> invalid then item.year = info.year
end sub

function CountText(count as integer, noun as string) as string
    if count = 1 then return "1 " + noun
    return count.ToStr() + " " + noun + "s"
end function

' Ignores a leading "The", "A" or "An" when sorting.
function SortKey(title as string) as string
    return CreateObject("roRegex", "^(?:the|a|an) +", "").Replace(LCase(title), "")
end function

' Returns { recent: [item], rows: [{ title, style: "poster" or "wide", items }] }. Empty rows are left out.
function BuildRows(videos as object, albums as object) as object
    groups = { movies: [], tv: [], family: [], other: [] }
    recent = []
    for each item in videos
        groups[item.category].Push(item)
        if item.added > 0 then recent.Push(item)
        item.sortTitle = SortKey(item.title) + item.order
    end for
    recent.SortBy("added", "r")
    groups.movies.SortBy("sortTitle")
    groups.tv.SortBy("sortTitle")
    groups.other.SortBy("sortTitle")

    rows = []
    AddRow(rows, "Movies", "poster", groups.movies)
    AddRow(rows, "TV Series", "poster", groups.tv)
    AddRow(rows, "Family", "wide", NewestFoldersFirst(groups.family))
    AddRow(rows, "Photos", "wide", NewestFoldersFirst(albums))
    AddRow(rows, "Other", "wide", groups.other)
    return { recent: FirstOf(recent, 20), rows: rows }
end function

sub AddRow(rows as object, title as string, style as string, items as object)
    if items.Count() > 0 then rows.Push({ title: title, style: style, items: items })
end sub

function FirstOf(list as object, limit as integer) as object
    result = []
    for each item in list
        if result.Count() >= limit then exit for
        result.Push(item)
    end for
    return result
end function

' Folders run 2025, 2024, 2023, but clips inside each stay in order.
function NewestFoldersFirst(items as object) as object
    byFolder = {}
    for each item in items
        if not byFolder.DoesExist(item.folder) then byFolder[item.folder] = []
        byFolder[item.folder].Push(item)
    end for
    folders = byFolder.Keys()
    folders.Sort("r")
    result = []
    for each folder in folders
        byFolder[folder].SortBy("path")
        result.Append(byFolder[folder])
    end for
    return result
end function

' Picks one of four built-in pictures for titles without artwork. A title always gets the same one.
function ArtNumber(title as string) as integer
    total = 0
    for i = 1 to Len(title)
        total = total + Asc(Mid(title, i, 1))
    end for
    return total mod 6 + 1
end function

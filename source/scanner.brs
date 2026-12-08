' Walks one drive. Read-only: it uses nothing but GetDirectoryListing and Stat.
'
' fs    roFileSystem, or a stand-in during tests
' root  for example "ext1:/"
' sink  receives results: OnFolder(folder), OnProgress(totals), ShouldStop()
'       folder is { path, videos: [{ name, size, added }], images: [name], subtitles: [name], hasInfo }
function ScanDrive(fs as object, root as string, sink as object) as object
    maxDepth = 12

    totals = {
        folders: 0, videos: 0, photos: 0, subtitles: 0, unsupported: 0
        unreadable: 0, badSizes: 0, stopped: false
    }
    pending = [{ path: root, depth: 0, isProgram: false }]

    while pending.Count() > 0
        if sink.ShouldStop()
            totals.stopped = true
            return totals
        end if

        folder = pending.Pop()
        totals.folders = totals.folders + 1
        names = fs.GetDirectoryListing(folder.path)

        if names = invalid
            totals.unreadable = totals.unreadable + 1
        else
            found = { path: folder.path, videos: [], images: [], subtitles: [], hasInfo: false }
            ' Installed programs are full of icons that aren't family photos. Their videos still count.
            isProgram = folder.isProgram or HasProgramFiles(names)
            for each name in names
                kind = MediaKind(name)
                if kind = "photo"
                    ' Not worth a disk lookup each: there may be tens of thousands.
                    if not isProgram
                        totals.photos = totals.photos + 1
                        found.images.Push(name)
                    end if
                else if kind = "subtitle"
                    totals.subtitles = totals.subtitles + 1
                    found.subtitles.Push(name)
                else if LCase(name) = "info.json"
                    found.hasInfo = true
                else if not ShouldSkipFolder(name)
                    ' Folders can be named like files ("Movie.2020.mkv"), so ask the drive.
                    info = fs.Stat(folder.path + name)
                    if info = invalid or info.type = invalid
                        totals.unreadable = totals.unreadable + 1
                    else if info.type = "directory"
                        if folder.depth < maxDepth
                            pending.Push({ path: folder.path + name + "/", depth: folder.depth + 1, isProgram: isProgram })
                        end if
                    else if kind = "video"
                        totals.videos = totals.videos + 1
                        size = FileSize(info)
                        if size <= 0 then totals.badSizes = totals.badSizes + 1
                        found.videos.Push({ name: name, size: size, added: DateAdded(info) })
                    else if kind = "unsupported"
                        totals.unsupported = totals.unsupported + 1
                    end if
                end if
            end for
            if found.videos.Count() + found.images.Count() > 0 then sink.OnFolder(found)
        end if
        sink.OnProgress(totals)
    end while

    return totals
end function

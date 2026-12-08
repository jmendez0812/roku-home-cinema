' Walks one drive. Read-only: it uses nothing but GetDirectoryListing and Stat.
'
' fs    roFileSystem, or a stand-in during tests
' root  for example "ext1:/"
' sink  receives results: OnVideos(list), OnProgress(totals), ShouldStop()
function ScanDrive(fs as object, root as string, sink as object) as object
    maxDepth = 12
    batchSize = 25

    totals = {
        folders: 0, videos: 0, photos: 0, subtitles: 0, unsupported: 0
        unreadable: 0, badSizes: 0, stopped: false
    }
    pending = [{ path: root, depth: 0 }]
    batch = []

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
            for each name in names
                kind = MediaKind(name)
                if kind = "photo"
                    ' Not worth a disk lookup each: there may be tens of thousands.
                    totals.photos = totals.photos + 1
                else if kind = "subtitle"
                    totals.subtitles = totals.subtitles + 1
                else if not ShouldSkipFolder(name)
                    ' Folders can be named like files ("Movie.2020.mkv"), so ask the drive.
                    info = fs.Stat(folder.path + name)
                    if info = invalid or info.type = invalid
                        totals.unreadable = totals.unreadable + 1
                    else if info.type = "directory"
                        if folder.depth < maxDepth
                            pending.Push({ path: folder.path + name + "/", depth: folder.depth + 1 })
                        end if
                    else if kind = "video"
                        totals.videos = totals.videos + 1
                        size = FileSize(info)
                        if size <= 0 then totals.badSizes = totals.badSizes + 1
                        batch.Push({ path: folder.path + name, size: size })
                        if batch.Count() >= batchSize
                            sink.OnVideos(batch)
                            batch = []
                        end if
                    else if kind = "unsupported"
                        totals.unsupported = totals.unsupported + 1
                    end if
                end if
            end for
        end if
        sink.OnProgress(totals)
    end while

    if batch.Count() > 0 then sink.OnVideos(batch)
    return totals
end function

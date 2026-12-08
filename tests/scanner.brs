' Runs the real scan code against a pretend drive. Started by scanner.test.mjs.
sub Main()
    check("mkv", MediaKind("Movie.2020.MKV"), "video")
    check("mac junk file", MediaKind("._Movie.mkv"), "")
    check("heic", MediaKind("IMG_1.HEIC"), "unsupported")
    check("no extension", MediaKind("Movies"), "")
    check("own folder", ShouldSkipFolder("_TVApp"), true)
    check("recycle bin", ShouldSkipFolder("$RECYCLE.BIN"), true)
    check("normal folder", ShouldSkipFolder("Family Videos"), false)
    check("volume ext1:", UsbRoot("ext1:"), "ext1:/")
    check("volume ext2:/", UsbRoot("ext2:/"), "ext2:/")
    check("volume tmp:", UsbRoot("tmp:"), "")
    check("size over 2 GB", FileSize({ size: -5, sizeex: 5000000000& }), 5000000000&)
    check("overflow without sizeex", FileSize({ size: -5 }), 0)
    check("unexpected sizeex", FileSize({ size: 700, sizeex: "x" }), 700)
    check("webm format", StreamFormatFor("a.webm"), "mkv")
    check("mov format", StreamFormatFor("a.mov"), "mp4")
    check("one path form", PathVariants("ext1:/a.mkv").Count(), 1)
    check("encoded path", PathVariants("ext1:/A 100% (1).mkv")[1], "ext1:/A%20100%25%20(1).mkv")

    fs = { folders: pretendDrive(), listed: [], GetDirectoryListing: pretendListing, Stat: pretendStat }
    sink = newSink(1000000)
    totals = ScanDrive(fs, "ext1:/", sink)
    check("videos", totals.videos, 32)
    check("videos delivered", sink.videos.Count(), 32)
    check("photos delivered", sink.images, 2)
    check("info.json noticed", sink.infos, 1)
    check("bad date is unknown", DateAdded({ ctime: "x" }), 0)
    check("missing date is unknown", DateAdded({}), 0)
    check("photos", totals.photos, 2)
    check("subtitles", totals.subtitles, 1)
    check("unsupported", totals.unsupported, 1)
    check("unreadable", totals.unreadable, 1)
    check("bad sizes", totals.badSizes, 1)
    check("not stopped", totals.stopped, false)
    for each path in fs.listed
        check("never opens " + path, Instr(1, path, "_TVApp") + Instr(1, path, "RECYCLE"), 0)
    end for

    stopped = ScanDrive(fs, "ext1:/", newSink(2))
    check("stops when asked", stopped.stopped, true)
    check("stops promptly", stopped.folders, 2)
    print "FINISHED"
end sub

sub check(name as string, actual as dynamic, expected as dynamic)
    if actual = expected
        print "ok " + name
    else
        print "NOT OK " + name + ": got "; actual; " expected "; expected
    end if
end sub

function pretendDrive() as object
    many = []
    for i = 1 to 30
        many.Push("clip" + i.ToStr() + ".mp4")
    end for
    drive = {}
    drive["ext1:/"] = ["Movies", "Family Videos", "Photos", "_TVApp", "$RECYCLE.BIN", "Locked", "App", "notes.txt"]
    drive["ext1:/App/"] = ["run.exe", "core.dll", "icon.png", "Icons"]
    drive["ext1:/App/Icons/"] = ["big.png"]
    drive["ext1:/Movies/"] = ["Folder.Named.Like.A.mkv", "broken.mkv", "old.avi"]
    drive["ext1:/Movies/Folder.Named.Like.A.mkv/"] = ["Real Movie (2020).mkv", "Real Movie (2020).srt", "info.json"]
    drive["ext1:/Family Videos/"] = many
    drive["ext1:/Photos/"] = ["a.jpg", "b.PNG"]
    return drive
end function

function pretendListing(path as string) as object
    m.listed.Push(path)
    return m.folders[path]
end function

function pretendStat(path as string) as object
    if m.folders.DoesExist(path + "/") or path = "ext1:/Locked" then return { type: "directory", size: 0 }
    if path = "ext1:/Movies/broken.mkv" then return { type: "file", size: 0 }
    return { type: "file", size: 5000 }
end function

function newSink(stopAfter as integer) as object
    return {
        videos: [], images: 0, infos: 0, asked: 0, stopAfter: stopAfter
        OnFolder: sinkFolder, OnProgress: sinkProgress, ShouldStop: sinkStop
    }
end function

sub sinkFolder(folder as object)
    m.videos.Append(folder.videos)
    m.images = m.images + folder.images.Count()
    if folder.hasInfo then m.infos = m.infos + 1
end sub

sub sinkProgress(totals as object)
end sub

function sinkStop() as boolean
    m.asked = m.asked + 1
    return m.asked > m.stopAfter
end function

sub init()
    ' Created here, not in the task thread, so an early rescan request is never missed.
    m.port = CreateObject("roMessagePort")
    m.top.observeField("rescan", m.port)
    m.top.functionName = "watchDrives"
end sub

sub watchDrives()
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
            else if scanAll(fs, roots)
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

    sum = { folders: 0, videos: 0, photos: 0, subtitles: 0, unsupported: 0, unreadable: 0, badSizes: 0 }
    for each root in roots
        sink = {
            top: m.top, port: m.port, roots: roots, testRoot: testRoot
            timer: timer, lastReport: 0, base: sum
            OnVideos: sinkOnVideos, OnProgress: sinkOnProgress, ShouldStop: sinkShouldStop
        }
        totals = ScanDrive(fs, root, sink)
        if totals.stopped
            print "[HomeCinema] USB: scan interrupted, starting again"
            return false
        end if
        sum = addTotals(sum, totals)
    end for

    seconds = timer.TotalMilliseconds() / 1000
    ' Counts only. Names from the family's library are never logged.
    print "[HomeCinema] USB: scan done in "; seconds; "s "; FormatJson(sum)
    m.top.status = { state: "done", volumes: roots, testRoot: testRoot, totals: sum, seconds: seconds }
    return true
end function

' Answers "does the TV give us file dates?" using our own test clip.
sub logStatFields(fs as object, path as string)
    info = fs.Stat(path)
    if info = invalid then return
    print "[HomeCinema] TEST stat-fields "; FormatJson(info.Keys()); " size type "; type(info.size); " sizeex type "; type(info.sizeex); " mtime type "; type(info.mtime)
end sub

function addTotals(a as object, b as object) as object
    result = {}
    for each key in a
        result[key] = a[key] + b[key]
    end for
    return result
end function

sub sinkOnVideos(list as object)
    m.top.videos = list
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

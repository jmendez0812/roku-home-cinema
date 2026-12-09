sub init()
    m.port = CreateObject("roMessagePort")
    m.top.observeField("save", m.port)
    m.top.functionName = "keepProgress"
end sub

sub keepProgress()
    ' Entries take about 45 bytes each, well inside the registry's 32 KB for the whole app.
    limit = 200
    section = CreateObject("roRegistrySection", "progress")
    entries = {}
    for each id in section.GetKeyList()
        entry = DecodeProgress(section.Read(id))
        if entry <> invalid then entries[id] = entry
    end for
    ' When each video was first watched to its end, about 25 bytes each. For the poster collection.
    finished = CreateObject("roRegistrySection", "finished")
    finishedLimit = 500
    finishedCount = finished.GetKeyList().Count()
    print "[HomeCinema] Progress: loaded "; entries.Count(); ", finished "; finishedCount
    m.top.entries = entries

    while true
        msg = wait(0, m.port)
        change = msg.GetData()
        now = CreateObject("roDateTime").AsSeconds()
        if IsWatchedThrough(change) and finishedCount < finishedLimit and not finished.Exists(change.id)
            if finished.Write(change.id, now.ToStr()) and finished.Flush()
                finishedCount = finishedCount + 1
                print "[HomeCinema] Progress: finished "; finishedCount
            else
                print "[HomeCinema] Progress: could not remember a finished video"
            end if
        end if
        result = ApplyProgress(entries, change, now, limit)
        saved = true
        if result.written <> "" then saved = section.Write(result.written, EncodeProgress(entries[result.written]))
        for each id in result.deleted
            section.Delete(id)
        end for
        if result.written <> "" or result.deleted.Count() > 0
            if not section.Flush() then saved = false
            if not saved then print "[HomeCinema] Progress: could not be saved"
            m.top.entries = entries
        end if
    end while
end sub

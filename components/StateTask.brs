sub init()
    m.port = CreateObject("roMessagePort")
    m.top.observeField("save", m.port)
    m.top.observeField("saveSetting", m.port)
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
    m.settingsSection = CreateObject("roRegistrySection", "settings")
    settings = {}
    for each name in m.settingsSection.GetKeyList()
        settings[name] = m.settingsSection.Read(name)
    end for
    m.top.settings = settings

    while true
        msg = wait(0, m.port)
        change = msg.GetData()
        if msg.GetField() = "saveSetting"
            keepSetting(settings, change)
        else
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
        end if
    end while
end sub

sub keepSetting(settings as object, change as object)
    if change = invalid or GetInterface(change.name, "ifString") = invalid or GetInterface(change.value, "ifString") = invalid then return
    settings[change.name] = change.value
    m.top.settings = settings
    if not (m.settingsSection.Write(change.name, change.value) and m.settingsSection.Flush()) then print "[HomeCinema] Settings: could not be saved"
end sub

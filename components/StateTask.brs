sub init()
    m.port = CreateObject("roMessagePort")
    m.top.observeField("save", m.port)
    m.top.observeField("saveSetting", m.port)
    m.top.observeField("rekey", m.port)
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
    ' Videos watched to their end, about 33 bytes each. For the poster collection.
    m.finishedSection = CreateObject("roRegistrySection", "finished")
    finishedLimit = 300
    finished = {}
    for each id in m.finishedSection.GetKeyList()
        entry = DecodeFinished(m.finishedSection.Read(id))
        if entry <> invalid then finished[id] = entry
    end for
    ' The viewing each video was last counted for, so one viewing counts once
    counted = {}
    print "[HomeCinema] Progress: loaded "; entries.Count(); ", finished "; finished.Count()
    m.top.entries = entries
    m.top.finished = finished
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
        else if msg.GetField() = "rekey"
            moveFinished(finished, change)
        else
            now = CreateObject("roDateTime").AsSeconds()
            play = ""
            if change.playId <> invalid then play = change.playId.ToStr()
            isCounted = (counted.DoesExist(change.id) and counted[change.id] = play)
            isRoom = (finished.Count() < finishedLimit or finished.DoesExist(change.id))
            if IsWatchedThrough(change) and not isCounted and isRoom
                nameKey = ""
                if change.nameKey <> invalid then nameKey = change.nameKey
                entry = AddFinish(finished[change.id], nameKey, now)
                if m.finishedSection.Write(change.id, EncodeFinished(entry)) and m.finishedSection.Flush()
                    finished[change.id] = entry
                    counted[change.id] = play
                    print "[HomeCinema] Progress: finished, "; finished.Count(); " in all, this one "; entry.count; " times"
                    m.top.finished = finished
                    m.top.collected = { id: change.id, count: entry.count }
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

' A finished video moved or renamed on the drive keeps its place in the collection under its new id.
sub moveFinished(finished as object, change as object)
    if change = invalid or GetInterface(change.oldId, "ifString") = invalid or GetInterface(change.newId, "ifString") = invalid then return
    if not finished.DoesExist(change.oldId) or finished.DoesExist(change.newId) then return
    entry = finished[change.oldId]
    if not m.finishedSection.Write(change.newId, EncodeFinished(entry)) then return
    m.finishedSection.Delete(change.oldId)
    m.finishedSection.Flush()
    finished[change.newId] = entry
    finished.Delete(change.oldId)
    m.top.finished = finished
end sub

sub keepSetting(settings as object, change as object)
    if change = invalid or GetInterface(change.name, "ifString") = invalid or GetInterface(change.value, "ifString") = invalid then return
    settings[change.name] = change.value
    m.top.settings = settings
    if not (m.settingsSection.Write(change.name, change.value) and m.settingsSection.Flush()) then print "[HomeCinema] Settings: could not be saved"
end sub

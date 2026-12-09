' Rules for watch progress. No screen or storage code, so it can be tested on the PC.
' entries: { videoId: { position, duration, time } }, with whole seconds.

' Applies one change and returns the IDs that must be written or deleted.
' Barely started, finished and very short videos aren't kept. The oldest go first when full.
function ApplyProgress(entries as object, change as object, now as integer, limit as integer) as object
    result = { written: "", deleted: [] }
    if not IsWorthKeeping(change.position, change.duration)
        if entries.Delete(change.id) then result.deleted.Push(change.id)
        return result
    end if

    ' The TV's clock can be wrong without internet, so the newest entry always gets the highest time.
    for each id in entries
        if entries[id].time >= now then now = entries[id].time + 1
    end for
    entries[change.id] = { position: change.position, duration: change.duration, time: now }
    result.written = change.id

    newest = NewestProgress(entries)
    for i = limit to newest.Count() - 1
        entries.Delete(newest[i])
        result.deleted.Push(newest[i])
    end for
    return result
end function

function IsWorthKeeping(position as integer, duration as integer) as boolean
    if position < 30 then return false
    ' Duration is 0 when the file doesn't say.
    if duration <= 0 then return true
    return duration >= 120 and position < duration * 0.95
end function

' True for a video watched to its end. This is remembered for good, unlike progress.
function IsWatchedThrough(change as object) as boolean
    if change.duration > 0 and change.duration < 120 then return false
    if change.isFinished <> invalid and change.isFinished then return true
    return change.duration > 0 and change.position >= change.duration * 0.95
end function

' IDs, most recently watched first
function NewestProgress(entries as object) as object
    list = []
    for each id in entries
        list.Push({ id: id, time: entries[id].time })
    end for
    list.SortBy("time", "r")
    ids = []
    for each item in list
        ids.Push(item.id)
    end for
    return ids
end function

function EncodeProgress(entry as object) as string
    return entry.position.ToStr() + "," + entry.duration.ToStr() + "," + entry.time.ToStr()
end function

' Returns invalid if the stored text is damaged.
function DecodeProgress(text as string) as object
    parts = text.Split(",")
    if parts.Count() <> 3 then return invalid
    entry = { position: Val(parts[0], 10), duration: Val(parts[1], 10), time: Val(parts[2], 10) }
    if entry.position <= 0 or entry.time <= 0 then return invalid
    return entry
end function

' 4500 of 7200 seconds becomes "45 min left".
function TimeLeftText(entry as object) as string
    if entry.duration <= 0 then return "Started"
    minutes = Int((entry.duration - entry.position + 59) / 60)
    if minutes < 60 then return minutes.ToStr() + " min left"
    return Int(minutes / 60).ToStr() + "h " + (minutes mod 60).ToStr() + "m left"
end function

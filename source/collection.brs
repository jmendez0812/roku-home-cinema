' Rules for the poster collection. No screen code, so they can be tested on the PC.
' finished: { videoId: { time, count, nameKey } } from StateTask, for every video watched to its end.

' Posters that get a special frame, and the frame's name on screen
function CollectionMilestones() as object
    return [
        { number: 1, frame: "bronze", name: "bronze" }
        { number: 10, frame: "silver", name: "silver" }
        { number: 25, frame: "gold", name: "gold" }
        { number: 50, frame: "neon", name: "neon blue" }
        { number: 100, frame: "platinum", name: "platinum" }
    ]
end function

' The frame of poster number n: one of the milestones, or "plain"
function CollectionFrame(number as integer) as string
    milestone = CollectionMilestone(number)
    if milestone = invalid then return "plain"
    return milestone.frame
end function

' The milestone reached by poster number n, or invalid
function CollectionMilestone(number as integer) as object
    for each milestone in CollectionMilestones()
        if milestone.number = number then return milestone
    end for
    return invalid
end function

' With count posters: "3 more for the silver frame"
function NextMilestoneText(count as integer) as string
    for each milestone in CollectionMilestones()
        if milestone.number > count
            more = milestone.number - count
            if more = 1 then return "1 more for the " + milestone.name + " frame"
            return more.ToStr() + " more for the " + milestone.name + " frame"
        end if
    end for
    return "Every frame collected"
end function

' "7 of 18 collected"
function CollectionCountText(collected as integer, total as integer) as string
    return collected.ToStr() + " of " + total.ToStr() + " collected"
end function

' Matches the finished videos to the movies on the drive.
' Returns { collected: [{ item, time, count, number }] in the order they were earned, waiting: [items], moves: [{ oldId, newId }] }
' A movie that was moved or renamed is found by its name key, and moves says which ids to change.
function MatchCollection(movies as object, finished as object) as object
    result = { collected: [], waiting: [], moves: [] }
    present = {}
    for each item in movies
        present[item.videoId] = true
    end for
    byKey = {}
    for each id in finished
        key = finished[id].nameKey
        if not present.DoesExist(id) and key <> "" then byKey[key] = id
    end for
    for each item in movies
        id = item.videoId
        if not finished.DoesExist(id)
            key = ""
            if item.nameKey <> invalid then key = item.nameKey
            id = ""
            if key <> "" and byKey.DoesExist(key)
                id = byKey[key]
                byKey.Delete(key)
                result.moves.Push({ oldId: id, newId: item.videoId })
            end if
        end if
        if id = ""
            result.waiting.Push(item)
        else
            result.collected.Push({ item: item, time: finished[id].time, count: finished[id].count })
        end if
    end for
    result.collected.SortBy("time")
    for i = 0 to result.collected.Count() - 1
        result.collected[i].number = i + 1
    end for
    return result
end function

' The place of a video in the collection, or invalid
function CollectedEntry(match as object, videoId as string) as object
    for each entry in match.collected
        if entry.item.videoId = videoId then return entry
    end for
    return invalid
end function

' "Dec 9"
function CollectedDate(seconds as integer) as string
    date = CreateObject("roDateTime")
    date.FromSeconds(seconds)
    date.ToLocalTime()
    months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
    return months[date.GetMonth() - 1] + " " + date.GetDayOfMonth().ToStr()
end function

' Every viewing after the first adds a star, up to five on the poster.
function CollectionStars(count as integer) as integer
    stars = count - 1
    if stars > 5 then stars = 5
    if stars < 0 then stars = 0
    return stars
end function

' "Seen 3 times. Another star for its poster."
function SeenAgainText(count as integer) as string
    return "Seen " + count.ToStr() + " times. Another star for its poster."
end function

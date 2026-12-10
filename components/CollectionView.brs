sub init()
    for each id in ["rows", "summary", "emptyLabel"]
        m[id] = m.top.findNode(id)
    end for
    m.isActive = false
    ' The library's items, in the order of the cards' sourceIndex
    m.sources = []
    m.signature = ""
    m.rows.observeField("rowIndex", "onRowIndex")
end sub

sub openCollection(library as object, finished as object)
    movies = []
    if library <> invalid
        for i = 0 to library.getChildCount() - 1
            section = library.getChild(i)
            if SectionTitle(section.title) = "Movies" then movies = section.getChild(0).getChildren(-1, 0)
        end for
    end if
    if finished = invalid then finished = {}
    match = MatchCollection(movies, finished)

    ' Opening again with nothing new keeps your place.
    signature = movies.Count().ToStr()
    for each entry in match.collected
        signature = signature + "," + entry.item.videoId + entry.count.ToStr()
    end for
    keepPlace = (signature = m.signature)
    m.signature = signature

    m.sources = []
    collected = []
    for each entry in match.collected
        note = "#" + entry.number.ToStr() + "  " + Chr(8226) + "  " + CollectedDate(entry.time)
        collected.Push(cardFor(entry.item, CollectionFrame(entry.number), note, CollectionStars(entry.count), false))
    end for
    waiting = []
    for each item in SortTitles(match.waiting, "A to Z")
        waiting.Push(cardFor(item, "", "", 0, true))
    end for
    rows = []
    AddGridRows(rows, "Collected", "poster", collected)
    AddGridRows(rows, "Still to watch", "poster", waiting)
    m.rows.title = "Collection"
    m.rows.callFunc("setRows", rows, keepPlace)

    m.summary.text = ""
    if movies.Count() > 0 then m.summary.text = CollectionCountText(collected.Count(), movies.Count()) + "  " + Chr(8226) + "  " + NextMilestoneText(collected.Count())
    m.emptyLabel.visible = (movies.Count() = 0)
    m.emptyLabel.text = "No movies found. Put them in a folder called Movies on your drive."
    onRowIndex()
    m.rows.callFunc("setActive", m.isActive)
end sub

' A card of its own, so the library's items stay as they are.
function cardFor(item as object, frame as string, note as string, stars as integer, isLocked as boolean) as object
    card = CreateObject("roSGNode", "ContentNode")
    card.title = item.title
    card.addFields({
        itemKind: "video", videoId: item.videoId, posterPath: item.posterPath, backdropPath: item.backdropPath
        artNumber: item.artNumber, captionText: "", progressPercent: 0.0
        collectFrame: frame, collectNote: note, collectStars: stars, isLocked: isLocked, sourceIndex: m.sources.Count()
    })
    m.sources.Push(item)
    return card
end function

sub onRowIndex()
    m.summary.visible = (m.rows.rowIndex = 0)
end sub

sub setActive(isActive as boolean)
    m.isActive = isActive
    m.rows.callFunc("setActive", isActive)
end sub

' No previews play here.
function focusedCard() as object
    return invalid
end function

function handleKey(key as string) as boolean
    if key = "OK" or key = "play" or key = "options"
        card = m.rows.callFunc("focusedItem")
        if card = invalid then return true
        name = "details"
        if key = "play" then name = "play"
        m.top.action = { name: name, item: m.sources[card.sourceIndex] }
        return true
    end if
    return m.rows.callFunc("handleKey", key)
end function

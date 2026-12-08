sub init()
    for each id in ["clip", "still", "previewTitle", "previewFacts"]
        m[id] = m.top.findNode(id)
    end for
    m.hasStill = false
    m.clip.observeField("stage", "onStage")
end sub

sub showItem(target as object)
    stopVideo()
    item = target.item
    m.hasStill = (item.backdropPath <> "")
    path = item.clipPath
    startAt = 0
    if path = "" and item.lengthSeconds > 0 and item.hdrText = ""
        path = item.filePath
        ' Past the opening titles, but not far enough to give much away
        startAt = Int(item.lengthSeconds * 0.2)
    end if
    ' Nothing to add to what the card already shows
    if not m.hasStill and path = "" then return

    m.previewTitle.text = item.title
    m.previewFacts.text = FactsText(item, invalid)
    if m.hasStill
        m.still.uri = item.backdropPath
    else
        m.still.uri = "pkg:/images/scene" + item.artNumber.ToStr() + "_small.jpg"
    end if
    m.still.visible = true
    m.top.translation = [between(target.centreX - 264, 270, 1362), between(target.centreY - 196, 30, 658)]
    m.top.visible = true
    if path <> "" then m.clip.callFunc("startClip", path, startAt)
end sub

function between(value as float, low as float, high as float) as float
    if value < low then return low
    if value > high then return high
    return value
end function

' Afterwards it goes back to the picture, or closes if there is none.
sub onStage()
    m.still.visible = (m.clip.stage <> "playing")
    if m.clip.stage = "ended" and not m.hasStill then m.top.visible = false
end sub

sub stopVideo()
    m.clip.callFunc("stopClip")
end sub

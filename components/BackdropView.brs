sub init()
    m.box = m.top.findNode("box")
    m.fade = m.top.findNode("fade")
    m.pictures = [m.top.findNode("lower"), m.top.findNode("upper")]
    m.fadePath = m.top.findNode("fadePath")
    ' The picture on screen or coming up: 0 is the lower one, 1 the upper. The first to load is the upper.
    m.current = 0
    m.wanted = ""
    m.isWaiting = false
    for each picture in m.pictures
        picture.observeField("loadStatus", "onStatus")
    end for
end sub

sub showPicture(item as object)
    m.standIn = "pkg:/images/scene" + item.artNumber.ToStr() + ".jpg"
    path = item.backdropPath
    if path = "" then path = item.posterPath
    if path = "" then path = m.standIn
    loadPath(path)
end sub

sub clearPictures()
    m.fade.control = "stop"
    m.wanted = ""
    m.isWaiting = false
    m.current = 0
    m.pictures[1].opacity = 0
    for each picture in m.pictures
        picture.uri = ""
    end for
end sub

sub loadPath(path as string)
    if path = m.wanted then return
    m.wanted = path
    ' If the last picture never arrived, its place is still free.
    if not m.isWaiting then m.current = 1 - m.current
    m.isWaiting = true
    m.fade.control = "stop"
    ' The one that is loading stays out of sight: the upper is transparent, or covers the lower.
    m.pictures[1].opacity = 1 - m.current
    picture = m.pictures[m.current]
    if picture.uri <> path then picture.uri = path
    ' A picture still in memory can be ready at once, without a status change.
    onStatus()
end sub

sub onStatus()
    if not m.isWaiting then return
    picture = m.pictures[m.current]
    if picture.loadStatus = "failed"
        if m.wanted <> m.standIn then loadPath(m.standIn)
        return
    end if
    if picture.loadStatus <> "ready" or picture.bitmapWidth <= 0 or picture.bitmapHeight <= 0 then return
    m.isWaiting = false

    ' Tall pictures favour the upper part, where faces usually are.
    boxWidth = m.top.boxWidth
    boxHeight = m.top.boxHeight
    m.box.clippingRect = [0, 0, boxWidth, boxHeight]
    scale = boxWidth / picture.bitmapWidth
    if picture.bitmapHeight * scale < boxHeight then scale = boxHeight / picture.bitmapHeight
    width = picture.bitmapWidth * scale
    height = picture.bitmapHeight * scale
    picture.width = width
    picture.height = height
    picture.translation = [(boxWidth - width) / 2, (boxHeight - height) * 0.3]

    if m.current = 1
        m.fadePath.keyValue = [0.0, 1.0]
    else
        m.fadePath.keyValue = [1.0, 0.0]
    end if
    m.fade.control = "start"
end sub

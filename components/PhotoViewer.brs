sub init()
    for each id in ["photoProblem", "photoInfo", "photoCount", "photoHint", "photoFade", "photoFadeIn", "photoFadeOut", "slideTimer", "infoTimer", "nearTimer"]
        m[id] = m.top.findNode(id)
    end for
    m.slots = []
    for i = 0 to 2
        node = m.top.findNode("photo" + i.ToStr())
        node.observeField("loadStatus", "showWhenReady")
        ' index: the photo it holds, or -1
        m.slots.Push({ node: node, name: node.id, index: -1 })
    end for
    m.photos = []
    m.isOpen = false
    m.isPlaying = false
    ' The slot on screen
    m.shown = invalid
    m.isAutomatic = false
    m.slideTimer.observeField("fire", "onSlide")
    m.infoTimer.observeField("fire", "hideInfo")
    m.nearTimer.observeField("fire", "loadNear")
end sub

sub setPhotos(photos as object)
    m.photos = photos
end sub

sub openAt(index as integer, isPlaying as boolean)
    m.isOpen = true
    m.isPlaying = isPlaying
    goToPhoto(index, false)
    loadNear()
    showInfo()
end sub

sub closePhotos()
    m.isOpen = false
    m.isPlaying = false
    for each timer in [m.slideTimer, m.infoTimer, m.nearTimer]
        timer.control = "stop"
    end for
    m.photoFade.control = "stop"
    m.photoProblem.visible = false
    m.shown = invalid
    for each slot in m.slots
        slot.index = -1
        slot.node.opacity = 0
        slot.node.uri = ""
    end for
end sub

function handleKey(key as string) as boolean
    if key = "left" and m.top.index > 0
        goToPhoto(m.top.index - 1, false)
    else if key = "right" and m.top.index < m.photos.Count() - 1
        goToPhoto(m.top.index + 1, false)
    else if key = "play" or key = "OK"
        m.isPlaying = not m.isPlaying
        m.slideTimer.control = "stop"
        if m.isPlaying and isCurrentShown() then m.slideTimer.control = "start"
    end if
    showInfo()
    return true
end function

' The slideshow starts over after the last photo.
sub onSlide()
    if m.isOpen and m.isPlaying then goToPhoto((m.top.index + 1) mod m.photos.Count(), true)
end sub

' ---- Showing and loading ----

sub goToPhoto(index as integer, isAutomatic as boolean)
    m.top.index = index
    m.isAutomatic = isAutomatic
    m.clock = CreateObject("roTimespan")
    m.slideTimer.control = "stop"
    m.nearTimer.control = "stop"
    m.nearTimer.duration = 0.12
    m.nearTimer.control = "start"
    if isCurrentShown() and m.isPlaying then m.slideTimer.control = "start"
    showWhenReady()
end sub

function slotWith(index as integer) as object
    for each slot in m.slots
        if slot.index = index then return slot
    end for
    return invalid
end function

function isCurrentShown() as boolean
    return m.shown <> invalid and m.shown.index = m.top.index
end function

' First the photo that was asked for. Once that is on screen, the ones on both sides.
sub loadNear()
    if not m.isOpen then return
    index = m.top.index
    if not isCurrentShown()
        loadPhoto(index, [index])
        showWhenReady()
        return
    end if
    count = m.photos.Count()
    after = (index + 1) mod count
    before = (index + count - 1) mod count
    loadPhoto(after, [index, after, before])
    loadPhoto(before, [index, after, before])
end sub

' Uses a slot that is not on screen and holds none of the photos to keep.
sub loadPhoto(index as integer, keep as object)
    if slotWith(index) <> invalid then return
    for each slot in m.slots
        isFree = (m.shown = invalid or slot.name <> m.shown.name)
        for each kept in keep
            if slot.index = kept then isFree = false
        end for
        if isFree
            slot.index = index
            slot.node.uri = m.photos[index].large
            return
        end if
    end for
end sub

sub showWhenReady()
    if not m.isOpen or isCurrentShown() then return
    slot = slotWith(m.top.index)
    if slot = invalid then return
    status = slot.node.loadStatus
    if status <> "ready" and status <> "failed" then return

    old = m.shown
    m.shown = slot
    m.photoProblem.visible = (status = "failed")
    m.photoFade.control = "stop"
    if m.isAutomatic and old <> invalid
        m.photoFadeIn.fieldToInterp = slot.name + ".opacity"
        m.photoFadeOut.fieldToInterp = old.name + ".opacity"
        m.photoFade.control = "start"
    else
        for each other in m.slots
            other.node.opacity = 0
        end for
        slot.node.opacity = 1
    end if
    spent = m.clock.TotalMilliseconds()
    if spent > 250 then print "[HomeCinema] Photos: one took "; spent; " ms to appear"
    if m.isPlaying then m.slideTimer.control = "start"
    m.nearTimer.control = "stop"
    ' Loading would disturb the slideshow's fade.
    if m.isAutomatic then m.nearTimer.duration = 0.8
    m.nearTimer.control = "start"
end sub

' ---- Counter ----

sub showInfo()
    m.photoCount.text = (m.top.index + 1).ToStr() + " of " + m.photos.Count().ToStr()
    if m.isPlaying
        m.photoHint.text = "Play: pause the slideshow"
    else
        m.photoHint.text = "Play: start the slideshow"
    end if
    m.photoInfo.visible = true
    m.infoTimer.control = "stop"
    m.infoTimer.control = "start"
end sub

sub hideInfo()
    m.photoInfo.visible = false
end sub

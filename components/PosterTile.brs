sub init()
    m.card = m.top.findNode("card")
    m.cardTitle = m.top.findNode("cardTitle")
    m.picture = m.top.findNode("picture")
    m.strip = m.top.findNode("strip")
    m.stripTitle = m.top.findNode("stripTitle")
    m.picture.observeField("loadStatus", "onPictureStatus")
end sub

sub onSize()
    width = m.top.width
    height = m.top.height
    if width <= 0 or height <= 0 then return

    m.card.width = width
    m.card.height = height
    m.cardTitle.width = width - 36
    m.cardTitle.height = height - 58

    m.picture.width = width
    m.picture.height = height
    m.strip.width = width
    m.strip.translation = [0, height - 46]
    m.stripTitle.width = width - 28
    m.stripTitle.translation = [14, height - 46]
    showPicture()
end sub

sub onContent()
    item = m.top.itemContent
    if item = invalid then return
    m.cardTitle.text = item.title
    m.stripTitle.text = item.title
    showPicture()
    updateStrip()
end sub

' Tiles are reused while scrolling, and size and content can arrive in either order.
sub showPicture()
    item = m.top.itemContent
    if item = invalid or m.top.width <= 0 or m.top.height <= 0 then return
    ' Shrinks while loading, so a full-size photo never fills the TV's memory.
    m.picture.loadWidth = m.top.width
    m.picture.loadHeight = m.top.height
    m.picture.uri = item.posterPath
end sub

sub onPictureStatus()
    status = m.picture.loadStatus
    updateStrip()

    ' Counts only: names from the family's library are never logged.
    if status = "ready" and not m.global.pictureLoaded
        m.global.pictureLoaded = true
        print "[HomeCinema] TEST usb-pictures PASS"
    else if status = "failed"
        print "[HomeCinema] TEST usb-pictures one picture failed to load"
    end if
end sub

' Movie posters already show their title. Photos and family videos don't.
sub updateStrip()
    visible = (m.picture.loadStatus = "ready" and m.top.width > m.top.height)
    m.strip.visible = visible
    m.stripTitle.visible = visible
end sub

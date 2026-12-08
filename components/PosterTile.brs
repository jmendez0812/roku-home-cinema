sub init()
    m.picture = m.top.findNode("picture")
    m.cover = m.top.findNode("cover")
    m.titleLabel = m.top.findNode("titleLabel")
    m.captionLabel = m.top.findNode("captionLabel")
    m.ring = m.top.findNode("ring")
    m.picture.observeField("loadStatus", "onPictureStatus")
end sub

sub onSize()
    width = m.top.width
    height = m.top.height
    if width <= 0 or height <= 0 then return

    m.isWide = (width > height)
    style = "poster"
    pictureHeight = height
    if m.isWide
        style = "wide"
        pictureHeight = 207
        m.titleLabel.translation = [20, 214]
        m.titleLabel.maxLines = 1
        m.captionLabel.translation = [20, 260]
    else
        m.titleLabel.translation = [20, 28]
        m.titleLabel.maxLines = 6
    end if
    m.titleLabel.width = width - 40
    m.captionLabel.width = width - 40
    m.captionLabel.visible = m.isWide

    m.picture.width = width
    m.picture.height = pictureHeight
    ' Shrinks while loading, so a full-size photo never fills the TV's memory.
    m.picture.loadWidth = width
    m.picture.loadHeight = pictureHeight
    for each layer in [m.cover, m.ring]
        layer.width = width
        layer.height = height
    end for
    m.cover.uri = "pkg:/images/tile_" + style + ".png"
    m.ring.uri = "pkg:/images/ring_" + style + ".png"
    showItem()
end sub

sub onContent()
    showItem()
end sub

' Tiles are reused while scrolling, and size and content can arrive in either order.
sub showItem()
    item = m.top.itemContent
    if item = invalid or m.isWide = invalid then return
    m.titleLabel.text = item.title
    m.captionLabel.text = item.captionText

    art = "pkg:/images/art" + item.artNumber.ToStr() + ".jpg"
    m.picture.loadingBitmapUri = art
    m.picture.failedBitmapUri = art
    m.hasPicture = (item.posterPath <> "")
    if m.hasPicture
        m.picture.uri = item.posterPath
    else
        m.picture.uri = art
    end if
    updateTitle()
end sub

' Movie posters already show their title, so ours is only for posters that are missing.
sub updateTitle()
    m.titleLabel.visible = (m.isWide or not m.hasPicture or m.picture.loadStatus <> "ready")
end sub

sub onFocus()
    if m.top.rowListHasFocus
        m.ring.opacity = m.top.focusPercent
    else
        m.ring.opacity = 0
    end if
end sub

sub onPictureStatus()
    if m.isWide = invalid or m.hasPicture = invalid then return
    updateTitle()
    ' Names from the family's library are never logged.
    if m.hasPicture and m.picture.loadStatus = "failed" then print "[HomeCinema] One picture failed to load"
end sub

sub init()
    for each id in ["body", "picture", "mask", "titleLabel", "detailLabel", "started", "bar", "percentLabel", "ring", "frame", "badge", "noteLabel", "stars"]
        m[id] = m.top.findNode(id)
    end for
    m.style = ""
    m.hasArtwork = false
    m.hasPoster = false
    m.isFocused = false
    m.picture.observeField("loadStatus", "onPictureStatus")
end sub

' Cards are reused, so everything that can differ is set every time.
sub showItem(item as object, style as string, isStarted as boolean)
    if style <> m.style then setStyle(style)

    m.titleLabel.text = item.title
    m.started.visible = isStarted
    if style = "wide"
        if isStarted
            m.titleLabel.translation = [72, 88]
            m.titleLabel.width = 286
            m.titleLabel.height = 70
            m.titleLabel.maxLines = 2
            m.bar.width = 216 * item.progressPercent
            m.percentLabel.visible = (item.progressPercent > 0)
            m.percentLabel.text = Int(item.progressPercent * 100).ToStr() + "%"
        else
            m.titleLabel.translation = [20, 110]
            m.titleLabel.width = 338
            m.titleLabel.height = 44
            m.titleLabel.maxLines = 1
        end if
        m.detailLabel.visible = not isStarted
        m.detailLabel.text = item.captionText
    end if

    standIn = "pkg:/images/scene" + item.artNumber.ToStr() + "_small.jpg"
    path = item.posterPath
    ' Wide cards look better with the wide picture.
    if path = "" or (style = "wide" and item.backdropPath <> "") then path = item.backdropPath
    m.hasArtwork = (path <> "")
    if not m.hasArtwork then path = standIn
    if m.hasArtwork
        m.picture.loadingBitmapUri = standIn
        m.picture.failedBitmapUri = standIn
    end if
    ' Posters already show their title. Other pictures, such as stills from the movie, don't.
    m.hasPoster = (item.posterPath <> "")
    m.picture.uri = path
    updateTitle()
    showCollected(item)
end sub

' Only the collection's cards have a frame. Its movies still to watch are dimmed.
sub showCollected(item as object)
    frame = item.collectFrame
    if frame = invalid then frame = ""
    m.frame.visible = (frame <> "")
    m.badge.visible = (frame <> "")
    if frame <> ""
        m.frame.uri = "pkg:/images/frame_" + frame + ".png"
        m.noteLabel.text = item.collectNote
        count = item.collectStars
        while m.stars.getChildCount() < count
            star = m.stars.createChild("Poster")
            star.uri = "pkg:/images/icon_star.png"
            star.width = 28
            star.height = 28
            star.blendColor = "0xFFD25AFF"
        end while
        for i = 0 to m.stars.getChildCount() - 1
            star = m.stars.getChild(i)
            star.visible = (i < count)
            star.translation = [174 - i * 30, 0]
        end for
    end if
    isLocked = false
    if item.isLocked <> invalid then isLocked = item.isLocked
    if isLocked
        m.picture.opacity = 0.28
    else
        m.picture.opacity = 1.0
    end if
end sub

sub setStyle(style as string)
    m.style = style
    size = CardSize(style)
    ' Loading at card size keeps large photos out of the TV's memory.
    m.picture.loadWidth = size.width
    m.picture.loadHeight = size.height
    for each layer in [m.picture, m.mask]
        layer.width = size.width
        layer.height = size.height
    end for
    m.ring.width = size.width + 36
    m.ring.height = size.height + 36
    m.ring.uri = "pkg:/images/ring_" + style + ".png"
    m.body.scaleRotateCenter = [size.width / 2, size.height / 2]
    if style = "poster"
        m.titleLabel.translation = [16, 140]
        m.titleLabel.width = 176
        m.titleLabel.height = 152
        m.titleLabel.maxLines = 4
        m.titleLabel.horizAlign = "center"
        m.detailLabel.visible = false
    else
        m.titleLabel.horizAlign = "left"
        m.mask.uri = "pkg:/images/mask_wide.png"
    end if
end sub

sub onPictureStatus()
    if m.style <> "" then updateTitle()
    ' Names from the family's library are never logged.
    if m.hasArtwork and m.picture.loadStatus = "failed" then print "[HomeCinema] One picture failed to load"
end sub

sub updateTitle()
    if m.style <> "poster" then return
    needsTitle = (not m.hasPoster or m.picture.loadStatus <> "ready")
    m.titleLabel.visible = needsTitle
    if needsTitle
        m.mask.uri = "pkg:/images/mask_title.png"
    else
        m.mask.uri = "pkg:/images/mask_poster.png"
    end if
end sub

sub setFocused(isFocused as boolean)
    if isFocused = m.isFocused then return
    m.isFocused = isFocused
    m.ring.visible = isFocused
    if isFocused
        m.body.scale = [1.05, 1.05]
    else
        m.body.scale = [1.0, 1.0]
    end if
end sub

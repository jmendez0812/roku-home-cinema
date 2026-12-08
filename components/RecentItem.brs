sub init()
    m.picture = m.top.findNode("picture")
    m.titleLabel = m.top.findNode("titleLabel")
    m.detailLabel = m.top.findNode("detailLabel")
    m.track = m.top.findNode("track")
    m.bar = m.top.findNode("bar")
    m.ring = m.top.findNode("ring")
end sub

sub onContent()
    item = m.top.itemContent
    if item = invalid then return
    m.titleLabel.text = item.title

    detail = item.detailText
    if detail = "" then detail = item.captionText
    if detail = ""
        parts = []
        if item.releaseYear > 0 then parts.Push(item.releaseYear.ToStr())
        if item.qualityText <> "" then parts.Push(item.qualityText)
        detail = parts.Join("   ")
    end if
    m.detailLabel.text = detail
    m.track.visible = (item.progressPercent > 0)
    m.bar.visible = m.track.visible
    m.bar.width = 284 * item.progressPercent

    art = "pkg:/images/art" + item.artNumber.ToStr() + ".jpg"
    path = item.posterPath
    if path = "" then path = item.backdropPath
    if path = "" then path = art
    m.picture.loadingBitmapUri = art
    m.picture.failedBitmapUri = art
    m.picture.uri = path
end sub

sub onFocus()
    if m.top.listHasFocus
        m.ring.opacity = m.top.focusPercent
    else
        m.ring.opacity = 0
    end if
end sub

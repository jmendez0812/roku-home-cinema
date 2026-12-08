sub init()
    for each id in ["albumGrid", "albumTitle", "albumCount", "albumTiles", "albumRing", "photoViewer"]
        m[id] = m.top.findNode(id)
    end for
    m.photos = []
    m.tiles = []
    m.first = 0
end sub

sub openAlbum(title as string, photos as object)
    m.photos = photos
    m.albumTitle.text = title
    m.top.index = 0
    m.first = -1
    if m.tiles.Count() = 0 then makeTiles()
    m.photoViewer.callFunc("setPhotos", photos)
    draw()
end sub

' Six rows of six, used again and again: those on screen, and one more above and below.
sub makeTiles()
    for i = 0 to 35
        tile = m.albumTiles.createChild("Rectangle")
        tile.update({ width: 264, height: 264, color: "0x111722FF", visible: false }, false)
        picture = tile.createChild("Poster")
        ' The size to load must be set before the picture. It only matters for photos without a copy.
        picture.update({ width: 264, height: 264, loadWidth: 264, loadHeight: 264, loadDisplayMode: "scaleToZoom" }, false)
        m.tiles.Push({ node: tile, picture: picture, index: -1 })
    end for
end sub

' Frees the memory of every picture.
sub closeAlbum()
    closeViewer()
    for each tile in m.tiles
        tile.index = -1
        tile.node.visible = false
        tile.picture.uri = ""
    end for
    m.photos = []
end sub

sub setActive(isActive as boolean)
    m.albumRing.visible = isActive
end sub

sub draw()
    index = m.top.index
    m.albumCount.text = (index + 1).ToStr() + " of " + m.photos.Count().ToStr() + "     Play: slideshow"
    first = FirstPhotoRow(index, m.photos.Count())
    if first <> m.first
        m.first = first
        for i = 0 to 35
            placeTile(m.tiles[i], PhotoForTile(i, first))
        end for
    end if
    m.albumRing.translation = [102 + (index mod 6) * 283, 162 + (Int(index / 6) - first) * 283]
end sub

sub placeTile(tile as object, index as integer)
    isUsed = (index >= 0 and index < m.photos.Count())
    tile.node.visible = isUsed
    if not isUsed then return
    row = Int(index / 6) - m.first
    ' The row above waits out of sight instead of covering the title.
    y = -300
    if row >= 0 then y = 180 + row * 283
    tile.node.translation = [120 + (index mod 6) * 283, y]
    if tile.index <> index
        tile.index = index
        tile.picture.uri = m.photos[index].small
    end if
end sub

' Returns false only for Back on the grid, which closes the album.
function handleKey(key as string) as boolean
    if m.photoViewer.visible
        if key = "back"
            closeViewer()
        else
            m.photoViewer.callFunc("handleKey", key)
        end if
        return true
    end if
    if key = "back" then return false
    if key = "OK" or key = "play"
        m.albumGrid.visible = false
        m.photoViewer.visible = true
        m.photoViewer.callFunc("openAt", m.top.index, (key = "play"))
        return true
    end if
    m.top.index = MovePhoto(m.top.index, key, m.photos.Count())
    draw()
    return true
end function

sub closeViewer()
    if m.photoViewer.visible
        m.top.index = m.photoViewer.index
        m.photoViewer.callFunc("closePhotos")
        m.photoViewer.visible = false
        m.albumGrid.visible = true
        draw()
    end if
end sub

' Tests the photo grid's rules. Started by scanner.test.mjs.
sub Main()
    list = PhotoList("ext1:/P/", ["A.JPG", "b.png"], "ext1:/c/", { "a.jpg.jpg": "A.JPG.jpg" })
    check("copy for the grid", list[0].small, "ext1:/c/small/A.JPG.jpg")
    check("copy for the screen", list[0].large, "ext1:/c/large/A.JPG.jpg")
    check("without a copy", list[1].small + list[1].large, "ext1:/P/b.pngext1:/P/b.png")

    check("top", FirstPhotoRow(0, 100), 0)
    check("chosen row in the middle", FirstPhotoRow(30, 100), 4)
    check("bottom", FirstPhotoRow(99, 100), 14)
    check("small album", FirstPhotoRow(7, 8), 0)

    ' Every photo near the screen has exactly one tile, and keeps it when the grid moves.
    for first = 0 to 20
        seen = {}
        for tile = 0 to 35
            index = PhotoForTile(tile, first)
            seen[index.ToStr()] = tile
            if index mod 6 <> tile mod 6 and index >= 0 then check("column", index, tile)
        end for
        check("all tiles differ", seen.Count(), 36)
        for index = first * 6 to first * 6 + 29
            if not seen.DoesExist(index.ToStr()) then check("missing photo", index, first)
            if first > 0 and index < first * 6 + 24 then check("keeps its tile", PhotoForTile(seen[index.ToStr()], first - 1), index)
        end for
    end for
    check("right at the end of a row", MovePhoto(5, "right", 10), 6)
    check("down into a short row", MovePhoto(5, "down", 8), 7)
    check("down on the last row", MovePhoto(7, "down", 8), 7)
    check("up on the first row", MovePhoto(3, "up", 8), 3)
    check("other buttons", MovePhoto(3, "options", 8), 3)
    print "FINISHED"
end sub

sub check(name as string, actual as dynamic, expected as dynamic)
    if actual = expected
        print "ok " + name
    else
        print "NOT OK " + name + ": got "; actual; " expected "; expected
    end if
end sub

' Rules for albums and the photo grid, which has rows of 6. No screen code, so it can be tested on the PC.

' names: file names in the album. copied: { "name.jpg" in lower case: file name of its copy }
' Returns [{ small, large }]. A photo without copies is used as it is.
function PhotoList(folder as string, names as object, copies as string, copied as object) as object
    list = []
    for each name in names
        copy = copied[LCase(name) + ".jpg"]
        if copy = invalid
            list.Push({ small: folder + name, large: folder + name })
        else
            list.Push({ small: copies + "small/" + copy, large: copies + "large/" + copy })
        end if
    end for
    return list
end function

' The row at the top of the screen, where three fit. The chosen row stays in the middle when it can.
function FirstPhotoRow(index as integer, count as integer) as integer
    last = Int((count - 1) / 6) - 2
    first = Int(index / 6) - 1
    if first > last then first = last
    if first < 0 then first = 0
    return first
end function

' Each tile keeps its photo while that stays near the screen, so moving down a row only loads one row.
' Covers the rows from one above the screen to one below it. Can be below 0 or past the last photo.
function PhotoForTile(tile as integer, first as integer) as integer
    start = first - 1
    offset = (Int(tile / 6) - start) mod 6
    if offset < 0 then offset = offset + 6
    return (start + offset) * 6 + tile mod 6
end function

function MovePhoto(index as integer, key as string, count as integer) as integer
    changes = { left: -1, right: 1, up: -6, down: 6 }
    change = changes[key]
    if change = invalid then return index
    target = index + change
    if target < 0 then return index
    if target < count then return target
    ' Down into a last row that is too short goes to its last photo.
    if key = "down" and Int(index / 6) < Int((count - 1) / 6) then return count - 1
    return index
end function

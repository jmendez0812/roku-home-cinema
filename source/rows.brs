' Sizes and movement rules for rows of cards. No screen code, so it can be tested on the PC.
' A row is { title, style: "poster" or "wide", source: ContentNode, offset, count, isStarted }.
' Sorted and filtered rows have titles: [node] instead of source and offset.

' How long rows take to slide, in seconds. 0 moves them at once, which the owner's TV needs to feel quick.
' About 0.1 gives a short slide.
function SlideSeconds() as float
    return 0
end function

' "visible" is how many whole cards fit beside the sidebar. Sizes must match scripts/make-images.ps1.
function CardSize(style as string) as object
    if style = "poster" then return { width: 208, height: 312, stride: 226, visible: 7 }
    return { width: 378, height: 200, stride: 396, visible: 4 }
end function

' Scrolls only as far as needed to keep the chosen card fully on screen.
function FirstVisible(first as integer, column as integer, visible as integer) as integer
    if column < first then return column
    if column >= first + visible then return column - visible + 1
    return first
end function

' Up and Down go to the card that is closest on screen, whatever its size or how far its row has scrolled.
function NearestColumn(fromStyle as string, screenColumn as integer, toStyle as string, toFirst as integer, count as integer) as integer
    source = CardSize(fromStyle)
    target = CardSize(toStyle)
    centre = screenColumn * source.stride + source.width / 2
    column = Int(centre / target.stride)
    if column > target.visible - 1 then column = target.visible - 1
    column = toFirst + column
    if column > count - 1 then column = count - 1
    return column
end function

' Adds each row's position: top (its heading) and cardTop.
sub PlaceRows(rows as object, startY as integer, gap as integer)
    y = startY
    for each row in rows
        row.top = y
        row.cardTop = y
        if row.title <> "" then row.cardTop = y + 54
        y = row.cardTop + CardSize(row.style).height + gap
    end for
end sub

' Cuts one long list into grid rows. Only the first gets the heading.
sub AddGridRows(rows as object, title as string, style as string, items as object)
    size = CardSize(style).visible
    for offset = 0 to items.Count() - 1 step size
        part = []
        for i = offset to offset + size - 1
            if i < items.Count() then part.Push(items[i])
        end for
        rows.Push({ title: title, style: style, titles: part, count: part.Count(), isStarted: false })
        title = ""
    end for
end sub

function RowItem(row as object, index as integer) as object
    if row.titles <> invalid then return row.titles[index]
    return row.source.getChild(row.offset + index)
end function

' The scanner's section names match folder names on the drive. On screen, this one reads better as TV Shows.
function SectionTitle(title as string) as string
    if title = "TV Series" then return "TV Shows"
    return title
end function

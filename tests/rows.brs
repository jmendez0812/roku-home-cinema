' Tests movement between cards. Started by scanner.test.mjs.
sub Main()
    check("no scroll inside the screen", FirstVisible(0, 6, 7), 0)
    check("scrolls right by one", FirstVisible(0, 7, 7), 1)
    check("scrolls left by one", FirstVisible(5, 4, 7), 4)

    check("same column in a grid", NearestColumn("poster", 3, "poster", 0, 7), 3)
    check("wide to poster", NearestColumn("wide", 1, "poster", 0, 20), 2)
    check("poster to wide", NearestColumn("poster", 6, "wide", 0, 10), 3)
    check("respects a scrolled row", NearestColumn("poster", 2, "poster", 5, 20), 7)
    check("short row", NearestColumn("poster", 6, "wide", 0, 2), 1)
    ' Going down and straight back up must return to the same card.
    for column = 0 to 3
        there = NearestColumn("wide", column, "poster", 0, 20)
        check("down and up " + column.ToStr(), NearestColumn("poster", there, "wide", 0, 20), column)
    end for

    rows = []
    AddGridRows(rows, "Movies", "poster", numbers(20))
    AddGridRows(rows, "Other", "wide", numbers(4))
    check("grid rows", rows.Count(), 4)
    check("last movie row", rows[2].count, 6)
    check("item in a later row", RowItem(rows[2], 5), 20)
    check("heading once", rows[1].title, "")
    PlaceRows(rows, 100, 20)
    check("first cards", rows[0].cardTop, 154)
    check("second row", rows[1].cardTop, 486)
    AddGridRows(rows, "None", "wide", [])
    check("empty list adds nothing", rows.Count(), 4)
    print "FINISHED"
end sub

function numbers(count as integer) as object
    result = []
    for i = 1 to count
        result.Push(i)
    end for
    return result
end function

sub check(name as string, actual as dynamic, expected as dynamic)
    if actual = expected
        print "ok " + name
    else
        print "NOT OK " + name + ": got "; actual; " expected "; expected
    end if
end sub

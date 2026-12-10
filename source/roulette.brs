' The roulette's choices, the movies they match and the turn of the wheel. Used by RouletteView and the tests.

function RouletteLengths() as object
    return ["Any", "Under 1 h 30", "1 h 30 to 2 h", "Over 2 h"]
end function

function RouletteYears() as object
    return ["Any", "Before 1990", "1990s", "2000s", "2010s", "2020s"]
end function

' "Any" and each genre that some movie has, in order.
function RouletteGenres(items as object) as object
    genres = {}
    for each item in items
        ' The first spelling found is the one shown
        for each genre in item.genreList
            if not genres.DoesExist(LCase(genre)) then genres[LCase(genre)] = genre
        end for
    end for
    names = []
    for each key in genres
        names.Push(genres[key])
    end for
    names.Sort()
    result = ["Any"]
    result.Append(names)
    return result
end function

' A movie whose length or year isn't known only matches Any.
function RouletteMatches(items as object, genre as string, length as string, year as string) as object
    result = []
    for each item in items
        if rouletteHasGenre(item, genre) and rouletteHasLength(item.lengthSeconds, length) and rouletteHasYear(item.releaseYear, year)
            result.Push(item)
        end if
    end for
    return result
end function

function rouletteHasGenre(item as object, genre as string) as boolean
    if genre = "Any" then return true
    for each name in item.genreList
        if LCase(name) = LCase(genre) then return true
    end for
    return false
end function

function rouletteHasLength(seconds as integer, length as string) as boolean
    if length = "Any" then return true
    if seconds <= 0 then return false
    if length = "Under 1 h 30" then return (seconds < 5400)
    if length = "1 h 30 to 2 h" then return (seconds >= 5400 and seconds <= 7200)
    return (seconds > 7200)
end function

function rouletteHasYear(year as integer, choice as string) as boolean
    if choice = "Any" then return true
    if year <= 0 then return false
    if choice = "Before 1990" then return (year < 1990)
    decade = Val(Left(choice, 4))
    return (year >= decade and year < decade + 10)
end function

function RouletteCountText(count as integer) as string
    if count = 0 then return "No movies match. Try other choices."
    if count = 1 then return "1 movie matches"
    return count.ToStr() + " movies match"
end function

' ---- The wheel ----

' Places around the wheel
function WheelPlaces() as integer
    return 16
end function

' Every spin turns the wheel by 3 turns and 7 places, so the winner starts out of sight.
' scripts/make-sounds.mjs times the ticks for this.
function WheelTurnPlaces() as integer
    return 55
end function

function WheelSeconds() as float
    return 6
end function

' How far the turn has gone at time t, from 0 to 1, slowing to a stop.
function WheelProgress(t as float) as float
    u = 1 - t
    return 1 - u * u * u
end function

' The place at the top for a wheel rotation in radians. Places are counted clockwise from the top.
function WheelPlaceAtTop(rotation as float) as integer
    stepAngle = 2 * 3.14159265 / WheelPlaces()
    place = Int(rotation / stepAngle + 0.5) mod WheelPlaces()
    if place < 0 then place = place + WheelPlaces()
    return place
end function

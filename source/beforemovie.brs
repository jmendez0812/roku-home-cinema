' Rules for the "Before the movie" setting. No screen code, so it can be tested on the PC.

' The choices in the order OK steps through them
function BeforeMovieChoices() as object
    return [
        { id: "off", name: "Off" }
        { id: "logo", name: "Logo and sound" }
        { id: "modern", name: "Countdown: modern" }
        { id: "vintage", name: "Countdown: vintage film" }
        { id: "luxury", name: "Countdown: luxury theater" }
        { id: "nova", name: "Countdown: NOVA" }
        { id: "doors", name: "Theater doors" }
    ]
end function

' Where a choice is in the list, or 0 (Off) for anything unknown
function BeforeMovieIndex(choice as dynamic) as integer
    if GetInterface(choice, "ifString") = invalid then return 0
    choices = BeforeMovieChoices()
    for i = 0 to choices.Count() - 1
        if choices[i].id = choice then return i
    end for
    return 0
end function

function BeforeMovieName(choice as dynamic) as string
    return BeforeMovieChoices()[BeforeMovieIndex(choice)].name
end function

function NextBeforeMovie(choice as dynamic) as string
    choices = BeforeMovieChoices()
    return choices[(BeforeMovieIndex(choice) + 1) mod choices.Count()].id
end function

' The show to play, or "" to start at once. Only movies get one, and only from the beginning.
function ShowBeforeMovie(choice as dynamic, section as dynamic, startAt as integer) as string
    if startAt > 0 or GetInterface(section, "ifString") = invalid then return ""
    if section <> "movies" then return ""
    index = BeforeMovieIndex(choice)
    if index = 0 then return ""
    return BeforeMovieChoices()[index].id
end function

' "modern", "vintage", "luxury" and "nova" are countdowns
function IsCountdown(show as string) as boolean
    return show = "modern" or show = "vintage" or show = "luxury" or show = "nova"
end function

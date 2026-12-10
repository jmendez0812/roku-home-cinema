sub init()
    for each id in ["genreButton", "lengthButton", "yearButton", "spinButton", "countLabel", "wheel", "wheelTurn", "winGrow", "result", "resultTitle", "resultFacts", "playButton", "infoButton", "againButton", "emptyLabel", "spinAnim", "winAnim", "spinSound", "winGlow"]
        m[id] = m.top.findNode(id)
    end for
    m.movies = []
    m.genres = ["Any"]
    m.genre = "Any"
    m.length = "Any"
    m.year = "Any"
    m.matches = []
    m.isActive = false
    m.isSpinning = false
    m.winner = invalid
    ' "filters" or "result", and the button within it
    m.row = "filters"
    m.index = 0
    m.rotation = 0.0

    ' The places around the wheel, each turning back by as much as the wheel turns
    m.radius = 1150
    m.stepAngle = 2 * 3.14159265 / WheelPlaces()
    m.places = []
    m.placeItems = []
    m.placeTurns = []
    m.placeFades = []
    for i = 0 to WheelPlaces() - 1
        angle = i * m.stepAngle
        place = m.wheel.createChild("Group")
        place.id = "place" + i.ToStr()
        place.translation = [m.radius * Sin(angle) - 110, -m.radius * Cos(angle) - 165]
        place.scaleRotateCenter = [110, 165]
        frame = place.createChild("Poster")
        frame.uri = "pkg:/images/roulette_frame.png"
        frame.translation = [-20, -20]
        frame.width = 260
        frame.height = 370
        back = place.createChild("Rectangle")
        back.width = 220
        back.height = 330
        back.color = "0x10141CFF"
        picture = place.createChild("Poster")
        picture.width = 220
        picture.height = 330
        picture.loadWidth = 220
        picture.loadHeight = 330
        picture.loadDisplayMode = "scaleToZoom"
        title = place.createChild("Label")
        title.translation = [14, 220]
        title.width = 192
        title.wrap = true
        title.maxLines = 3
        title.horizAlign = "center"
        title.font = "font:SmallestBoldSystemFont"
        title.color = "0xFFFFFFFF"
        m.places.Push(place)
        m.placeItems.Push(invalid)

        turn = m.spinAnim.createChild("FloatFieldInterpolator")
        turn.fieldToInterp = place.id + ".rotation"
        m.placeTurns.Push(turn)
        fade = m.winAnim.createChild("FloatFieldInterpolator")
        fade.fieldToInterp = place.id + ".opacity"
        fade.key = [0, 1]
        fade.keyValue = [1.0, 1.0]
        m.placeFades.Push(fade)
    end for

    m.spinAnim.observeField("state", "onSpinState")
    m.spinSound.volume = 70
    showChoices()
end sub

' ---- The movies ----

sub openRoulette(library as object)
    movies = []
    if library <> invalid
        for i = 0 to library.getChildCount() - 1
            section = library.getChild(i)
            if SectionTitle(section.title) = "Movies" then movies = section.getChild(0).getChildren(-1, 0)
        end for
    end if
    isNew = (movies.Count() <> m.movies.Count())
    m.movies = movies
    m.genres = RouletteGenres(movies)
    if indexOf(m.genres, m.genre) < 0 then m.genre = "Any"
    showChoices()
    ' A full wheel to begin with
    if isNew or m.placeItems[0] = invalid
        for i = 0 to WheelPlaces() - 1
            setPlace(i, randomFrom(m.movies))
        end for
    end if
end sub

sub showChoices()
    m.matches = RouletteMatches(m.movies, m.genre, m.length, m.year)
    m.genreButton.text = "Genre: " + m.genre
    m.lengthButton.text = "Length: " + m.length
    m.yearButton.text = "Year: " + m.year
    hasMovies = (m.movies.Count() > 0)
    m.countLabel.text = ""
    if hasMovies then m.countLabel.text = RouletteCountText(m.matches.Count())
    m.emptyLabel.visible = not hasMovies
    m.wheel.visible = hasMovies

    ' Genre is only offered when some movie has one.
    m.filterButtons = []
    if m.genres.Count() > 1 then m.filterButtons.Push(m.genreButton)
    m.genreButton.visible = (m.genres.Count() > 1)
    m.filterButtons.Append([m.lengthButton, m.yearButton, m.spinButton])
    for i = 0 to m.filterButtons.Count() - 1
        x = 302 + i * 380
        m.filterButtons[i].translation = [x, 170]
    end for
    if m.row = "filters" and m.index >= m.filterButtons.Count() then m.index = m.filterButtons.Count() - 1
    updateButtons()
end sub

function nextChoice(choices as object, current as string) as string
    index = indexOf(choices, current) + 1
    if index >= choices.Count() then index = 0
    return choices[index]
end function

function indexOf(list as object, value as string) as integer
    for i = 0 to list.Count() - 1
        if list[i] = value then return i
    end for
    return -1
end function

function randomFrom(list as object) as object
    if list.Count() = 0 then return invalid
    return list[Rnd(list.Count()) - 1]
end function

sub setPlace(i as integer, item as object)
    m.placeItems[i] = item
    place = m.places[i]
    picture = place.getChild(2)
    title = place.getChild(3)
    if item = invalid
        picture.uri = ""
        title.text = ""
        return
    end if
    if item.posterPath <> ""
        picture.uri = item.posterPath
        title.text = ""
    else
        picture.uri = "pkg:/images/scene" + item.artNumber.ToStr() + "_small.jpg"
        title.text = item.title
    end if
end sub

' ---- The spin ----

sub spin()
    if m.isSpinning or m.matches.Count() = 0 then return
    winner = randomFrom(m.matches)
    ' A different movie than last time, when there is a choice
    if m.winner <> invalid and m.matches.Count() > 1
        while winner.isSameNode(m.winner)
            winner = randomFrom(m.matches)
        end while
    end if
    m.winner = winner

    ' Starts from the same place, counted within one turn
    turnAngle = 2 * 3.14159265
    start = m.rotation - Int(m.rotation / turnAngle) * turnAngle
    finish = start - WheelTurnPlaces() * m.stepAngle
    m.winnerPlace = WheelPlaceAtTop(finish)

    ' Places out of sight get movies that match. The winner's place is out of sight too.
    for i = 0 to WheelPlaces() - 1
        angle = i * m.stepAngle - start
        while angle > 3.14159265
            angle = angle - turnAngle
        end while
        while angle < -3.14159265
            angle = angle + turnAngle
        end while
        if Abs(angle) > 1.2 then setPlace(i, randomFrom(m.matches))
    end for
    setPlace(m.winnerPlace, winner)

    keys = []
    values = []
    turns = []
    steps = 40
    for k = 0 to steps
        keys.Push(k / steps)
        value = start - WheelTurnPlaces() * m.stepAngle * WheelProgress(k / steps)
        values.Push(value)
        turns.Push(-value)
    end for
    m.wheelTurn.key = keys
    m.wheelTurn.keyValue = values
    for each turn in m.placeTurns
        turn.key = keys
        turn.keyValue = turns
    end for
    m.wheel.rotation = start
    for each place in m.places
        place.rotation = -start
        place.scale = [1, 1]
        place.opacity = 1
    end for
    m.rotation = finish

    m.winAnim.control = "stop"
    m.winGlow.opacity = 0
    m.result.visible = false
    m.result.opacity = 0
    m.isSpinning = true
    m.row = "filters"
    m.index = m.filterButtons.Count() - 1
    updateButtons()
    m.spinSound.control = "stop"
    m.spinSound.control = "play"
    m.spinAnim.control = "start"
    print "[HomeCinema] Roulette: spinning, "; m.matches.Count(); " movies match"
end sub

sub onSpinState()
    if m.spinAnim.state = "stopped" and m.isSpinning then land()
end sub

' The winner grows and glows, the others dim, and its buttons appear.
sub land()
    m.isSpinning = false
    ' Exactly where the turn ends
    m.wheel.rotation = m.rotation
    for each place in m.places
        place.rotation = -m.rotation
    end for
    for i = 0 to WheelPlaces() - 1
        dimmed = 0.3
        if i = m.winnerPlace then dimmed = 1.0
        m.placeFades[i].keyValue = [1.0, dimmed]
    end for
    m.winGrow.fieldToInterp = m.places[m.winnerPlace].id + ".scale"
    m.resultTitle.text = m.winner.title
    m.resultFacts.text = FactsText(m.winner, invalid)
    m.result.visible = true
    m.winAnim.control = "start"
    m.row = "result"
    m.index = 0
    updateButtons()
end sub

' ---- Remote ----

sub setActive(isActive as boolean)
    m.isActive = isActive
    if not isActive then m.spinSound.control = "stop"
    updateButtons()
end sub

function rowButtons() as object
    if m.row = "result" then return [m.playButton, m.infoButton, m.againButton]
    return m.filterButtons
end function

sub updateButtons()
    for each button in [m.genreButton, m.lengthButton, m.yearButton, m.spinButton, m.playButton, m.infoButton, m.againButton]
        button.isFocused = false
    end for
    ' While the wheel turns, Spin stays highlighted.
    if not m.isActive or m.movies.Count() = 0 then return
    buttons = rowButtons()
    if m.index < buttons.Count() then buttons[m.index].isFocused = true
end sub

' Returns false when this screen has no use for the press.
function handleKey(key as string) as boolean
    if m.movies.Count() = 0 then return false
    ' The wheel is turning
    if m.isSpinning then return (key <> "back")
    buttons = rowButtons()
    if key = "left"
        if m.index = 0 then return false
        m.index = m.index - 1
    else if key = "right"
        if m.index < buttons.Count() - 1 then m.index = m.index + 1
    else if key = "down"
        if m.row = "filters" and m.result.visible
            m.row = "result"
            m.index = 0
        end if
    else if key = "up"
        if m.row = "result"
            m.row = "filters"
            m.index = m.filterButtons.Count() - 1
        end if
    else if key = "play"
        if m.result.visible
            m.top.action = { name: "play", item: m.winner }
        else
            spin()
        end if
    else if key = "OK"
        pressButton(buttons[m.index])
    else
        return false
    end if
    updateButtons()
    return true
end function

sub pressButton(button as object)
    if button.isSameNode(m.genreButton)
        m.genre = nextChoice(m.genres, m.genre)
        showChoices()
    else if button.isSameNode(m.lengthButton)
        m.length = nextChoice(RouletteLengths(), m.length)
        showChoices()
    else if button.isSameNode(m.yearButton)
        m.year = nextChoice(RouletteYears(), m.year)
        showChoices()
    else if button.isSameNode(m.spinButton) or button.isSameNode(m.againButton)
        spin()
    else if button.isSameNode(m.playButton)
        m.top.action = { name: "play", item: m.winner }
    else if button.isSameNode(m.infoButton)
        m.top.action = { name: "details", item: m.winner }
    end if
end sub

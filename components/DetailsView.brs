sub init()
    for each id in ["backdrop", "posterFrame", "poster", "column", "titleLabel", "factsLabel", "descriptionLabel", "subtitleLabel", "progress", "bar", "buttons", "playButton", "restartButton"]
        m[id] = m.top.findNode(id)
    end for
    m.item = invalid
    m.buttonIndex = 0
    m.isActive = false
end sub

sub openItem(item as object, entry as dynamic)
    m.item = item
    m.titleLabel.text = item.title
    m.descriptionLabel.text = item.description
    m.subtitleLabel.text = subtitleText(item.subtitleFiles)

    ' Without a poster, the text takes its place.
    m.posterFrame.visible = (item.posterPath <> "")
    m.poster.uri = item.posterPath
    if item.posterPath <> ""
        m.column.translation = [500, 300]
    else
        m.column.translation = [120, 300]
    end if
    m.backdrop.callFunc("clearPictures")
    m.backdrop.callFunc("showPicture", item)
    setEntry(entry)
end sub

' Large pictures are released when the screen closes.
sub closeItem()
    m.item = invalid
    m.poster.uri = ""
    m.backdrop.callFunc("clearPictures")
end sub

' Also used after watching, when the saved place has changed.
sub setEntry(entry as dynamic)
    if m.item = invalid then return
    m.factsLabel.text = FactsText(m.item, entry)
    m.playButton.text = PlayText(m.item, entry)
    m.restartButton.visible = (entry <> invalid)
    m.progress.visible = false
    if entry <> invalid and entry.duration > 0
        m.progress.visible = true
        m.bar.width = 504 * entry.position / entry.duration
    end if
    m.buttonIndex = 0
    updateButtons()

    y = 0
    for each label in [m.titleLabel, m.factsLabel, m.descriptionLabel, m.subtitleLabel]
        if label.text <> ""
            label.translation = [0, y]
            y = y + label.boundingRect().height + 22
        end if
    end for
    if m.progress.visible
        m.progress.translation = [0, y + 6]
        y = y + 28
    end if
    m.buttons.translation = [0, y + 18]
end sub

function subtitleText(files as object) as string
    if files = invalid or files.Count() = 0 then return ""
    names = []
    for i = 0 to files.Count() - 1
        names.Push(TrackLabel(files[i].Language, files[i].Description, i + 1))
    end for
    return "Subtitle files: " + names.Join(", ")
end function

sub setActive(isActive as boolean)
    m.isActive = isActive
    updateButtons()
end sub

sub updateButtons()
    m.playButton.isFocused = (m.isActive and m.buttonIndex = 0)
    m.restartButton.isFocused = (m.isActive and m.buttonIndex = 1)
end sub

function handleKey(key as string) as boolean
    if key = "back" then return false
    if key = "left"
        m.buttonIndex = 0
    else if key = "right"
        if m.restartButton.visible then m.buttonIndex = 1
    else if key = "play" or key = "OK"
        name = "play"
        if key = "OK" and m.buttonIndex = 1 then name = "restart"
        m.top.action = { name: name, item: m.item }
    end if
    updateButtons()
    return true
end function

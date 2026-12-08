sub init()
    for each id in ["clip", "backdrop", "posterFrame", "poster", "column", "titleLabel", "factsLabel", "descriptionLabel", "audioLabel", "subtitleLabel", "progress", "bar", "buttons", "playButton", "restartButton"]
        m[id] = m.top.findNode(id)
    end for
    m.item = invalid
    m.buttonIndex = 0
    m.isActive = false
    m.clip.observeField("stage", "onClipStage")
end sub

sub playClip()
    m.clip.callFunc("startClip", m.item.clipPath, 0)
end sub

sub stopClip()
    m.clip.callFunc("stopClip")
end sub

sub onClipStage()
    m.backdrop.visible = (m.clip.stage <> "playing")
    if m.clip.stage = "ended" then m.top.clipEnded = true
end sub

sub openItem(item as object, entry as dynamic)
    m.item = item
    m.titleLabel.text = item.title
    m.descriptionLabel.text = item.description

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

' Also used when the saved place has changed, or when details were read from the file.
sub setEntry(entry as dynamic)
    if m.item = invalid then return
    m.factsLabel.text = FactsText(m.item, entry)
    m.audioLabel.text = ""
    if m.item.audioText <> "" then m.audioLabel.text = "Audio: " + m.item.audioText
    m.subtitleLabel.text = subtitleLine(m.item.subtitleText, m.item.subtitleFiles)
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
    for each label in [m.titleLabel, m.factsLabel, m.descriptionLabel, m.audioLabel, m.subtitleLabel]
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

' inside: languages found in the video itself
function subtitleLine(inside as string, files as object) as string
    names = []
    if inside <> "" then names.Push(inside)
    if files = invalid then files = []
    for i = 0 to files.Count() - 1
        names.Push(TrackLabel(files[i].Language, files[i].Description, i + 1) + " (file)")
    end for
    if names.Count() = 0 then return ""
    return "Subtitles: " + names.Join(", ")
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

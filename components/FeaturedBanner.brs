sub init()
    for each id in ["backdrop", "clip", "chip", "titleLabel", "factsLabel", "descriptionLabel", "playButton", "infoButton"]
        m[id] = m.top.findNode(id)
    end for
    m.items = []
    m.entries = {}
    m.index = 0
    m.buttonIndex = 0
    m.isActive = false
    ' The video whose clip is playing, or ""
    m.clipItem = ""
    ' True once the clip has a picture, so a clip that fails doesn't count as watched
    m.clipPlayed = false
    m.clip.observeField("stage", "onClipStage")
end sub

sub onClipStage()
    stage = m.clip.stage
    if stage = "playing"
        m.clipPlayed = true
    else if stage = "ended" and m.clipItem <> ""
        m.clipItem = ""
        if m.clipPlayed then m.top.clipEnded = true
    end if
end sub

function isClipPlaying() as boolean
    return (m.clipItem <> "")
end function

' Stays on the same title if it is still in the list.
sub setItems(items as object, entries as object)
    old = currentItem()
    m.items = items
    m.entries = entries
    m.index = 0
    if old <> invalid
        for i = 0 to items.Count() - 1
            if items[i].filePath = old.filePath then m.index = i
        end for
    end if
    showItem()
end sub

sub setEntries(entries as object)
    m.entries = entries
    showItem()
end sub

sub showNext()
    if m.items.Count() < 2 then return
    m.index = (m.index + 1) mod m.items.Count()
    showItem()
end sub

function currentItem() as object
    return m.items[m.index]
end function

sub setActive(isActive as boolean)
    if isActive and not m.isActive then m.buttonIndex = 0
    m.isActive = isActive
    updateButtons()
end sub

' Returns false when there is no button in that direction.
function moveButton(change as integer) as boolean
    index = m.buttonIndex + change
    if index < 0 or index > 1 or (index = 1 and not m.infoButton.visible) then return false
    m.buttonIndex = index
    updateButtons()
    return true
end function

function selectedButton() as integer
    return m.buttonIndex
end function

sub updateButtons()
    m.playButton.isFocused = (m.isActive and m.buttonIndex = 0)
    m.infoButton.isFocused = (m.isActive and m.buttonIndex = 1)
end sub

function playClip() as boolean
    item = currentItem()
    if item = invalid then return false
    source = PreviewSource(item)
    if source.path = "" then return false
    ' Already running, for example after moving between the buttons
    if m.clipItem = item.filePath then return true
    m.clipItem = item.filePath
    m.clipPlayed = false
    m.clip.callFunc("startClip", source.path, source.startAt)
    return true
end function

sub stopClip()
    m.clipItem = ""
    m.clip.callFunc("stopClip")
end sub

sub showItem()
    item = currentItem()
    if item = invalid then return
    ' New details for the same title leave its clip playing.
    if item.filePath <> m.clipItem then stopClip()
    entry = invalid
    if item.videoId <> "" then entry = m.entries[item.videoId]

    m.titleLabel.text = item.title
    m.factsLabel.text = FactsText(item, entry)
    m.descriptionLabel.text = item.description
    m.playButton.text = PlayText(item, entry)
    m.infoButton.visible = (item.itemKind <> "album")
    if not m.infoButton.visible then m.buttonIndex = 0
    updateButtons()

    ' Stacked upwards from the buttons, so short and long titles both sit well.
    y = 440
    for each label in [m.descriptionLabel, m.factsLabel, m.titleLabel]
        if label.text <> ""
            y = y - label.boundingRect().height
            label.translation = [302, y]
            y = y - 14
        end if
    end for
    m.chip.translation = [302, y - 44]
    m.backdrop.callFunc("showPicture", item)
end sub

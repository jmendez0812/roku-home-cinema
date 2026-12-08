sub init()
    for each id in ["backdrop", "chip", "titleLabel", "factsLabel", "descriptionLabel", "playButton", "infoButton"]
        m[id] = m.top.findNode(id)
    end for
    m.items = []
    m.entries = {}
    m.index = 0
    m.buttonIndex = 0
    m.isActive = false
end sub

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

sub showItem()
    item = currentItem()
    if item = invalid then return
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

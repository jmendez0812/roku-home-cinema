sub init()
    m.heading = m.top.findNode("heading")
    m.line = m.top.findNode("line")
    m.strip = m.top.findNode("strip")
    m.slide = m.top.findNode("slide")
    m.slidePath = m.top.findNode("slidePath")
    m.prepareTimer = m.top.findNode("prepareTimer")
    m.prepareTimer.observeField("fire", "prepareCards")
    m.cards = []
    ' The item position each card is showing, or -1
    m.shown = []
    m.focusedCard = invalid
end sub

sub showRow(row as object, first as integer, column as integer)
    m.row = row
    m.size = CardSize(row.style)
    m.cardY = row.cardTop - row.top
    m.heading.visible = (row.title <> "")
    m.line.visible = m.heading.visible
    if m.heading.visible
        m.heading.text = row.title
        x = 302 + m.heading.boundingRect().width + 24
        m.line.translation = [x, 22]
        m.line.width = 1866 - x
    end if
    for i = 0 to m.cards.Count() - 1
        m.shown[i] = -1
        m.cards[i].visible = false
    end for
    moveTo(first, column, false)
end sub

' column is the highlighted card, or -1 for none.
sub moveTo(first as integer, column as integer, isAnimated as boolean)
    m.first = first
    ' Normally these are ready already, and the next ones are prepared after the movement.
    fillCards(first, first + m.size.visible)
    if m.row.count > m.size.visible
        m.prepareTimer.control = "stop"
        m.prepareTimer.control = "start"
    end if

    target = [302 - first * m.size.stride, m.cardY]
    m.slide.control = "stop"
    current = m.strip.translation
    if isAnimated and SlideSeconds() > 0 and current[0] <> target[0]
        ' Starts from wherever the row is now, so quick presses stay smooth.
        m.slidePath.keyValue = [current, target]
        m.slide.duration = SlideSeconds()
        m.slide.control = "start"
    else
        m.strip.translation = target
    end if

    card = invalid
    if column >= 0 then card = m.cards[column mod (m.size.visible + 3)]
    if m.focusedCard <> invalid and (card = invalid or not m.focusedCard.isSameNode(card)) then m.focusedCard.callFunc("setFocused", false)
    if card <> invalid then card.callFunc("setFocused", true)
    m.focusedCard = card
end sub

sub prepareCards()
    fillCards(m.first - 1, m.first + m.size.visible + 1)
end sub

sub fillCards(start as integer, finish as integer)
    amount = m.size.visible + 3
    for i = start to finish
        if i >= 0 and i < m.row.count
            slot = i mod amount
            while m.cards.Count() <= slot
                m.cards.Push(m.strip.createChild("MediaCard"))
                m.shown.Push(-1)
            end while
            if m.shown[slot] <> i
                m.shown[slot] = i
                card = m.cards[slot]
                card.callFunc("showItem", m.row.source.getChild(m.row.offset + i), m.row.style, m.row.isStarted)
                card.translation = [i * m.size.stride, 0]
                card.visible = true
            end if
        end if
    end for
end sub

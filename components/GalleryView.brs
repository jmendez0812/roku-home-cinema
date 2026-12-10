sub init()
    for each id in ["clock", "dateLabel", "nowTitle", "hint", "fadeAnim", "fadePath", "driftAnim", "driftScale", "driftMove", "slideTimer", "clockTimer", "music"]
        m[id] = m.top.findNode(id)
    end for
    m.slides = [m.top.findNode("slideA"), m.top.findNode("slideB")]
    names = ["galleryPictureA", "galleryPictureB"]
    for i = 0 to 1
        m.slides[i].getChild(0).id = names[i]
        m.slides[i].getChild(0).observeField("loadStatus", "onLoaded")
    end for
    font = CreateObject("roSGNode", "Font")
    font.uri = "font:SystemFontFile"
    font.size = 150
    m.clock.font = font
    m.is24Hour = (CreateObject("roDeviceInfo").GetClockFormat() = "24h")
    music = CreateObject("roSGNode", "ContentNode")
    music.url = "pkg:/sounds/gallery.mp3"
    music.streamFormat = "mp3"
    m.music.content = music

    m.list = []
    m.index = -1
    ' The slide on screen (0 or 1), and the one loading, or -1
    m.shown = 1
    m.loading = -1
    m.items = [invalid, invalid]
    m.isMusicOn = false
    m.slideTimer.observeField("fire", "nextSlide")
    m.clockTimer.observeField("fire", "showTime")
end sub

' Wide pictures first, posters when there are few, and the app's own scenes when there are none.
sub openGallery(library as object, isMusicOn as boolean)
    wide = []
    tall = []
    if library <> invalid
        for i = 0 to library.getChildCount() - 1
            items = library.getChild(i).getChild(0)
            for j = 0 to items.getChildCount() - 1
                item = items.getChild(j)
                if item.itemKind <> "album"
                    if item.backdropPath <> ""
                        wide.Push(item)
                    else if item.posterPath <> ""
                        tall.Push(item)
                    end if
                end if
            end for
        end for
    end if
    shuffle(wide)
    shuffle(tall)
    m.list = wide
    if wide.Count() < 6 then m.list.Append(tall)
    m.index = -1
    m.top.visible = true
    showTime()
    m.clockTimer.control = "start"
    m.slideTimer.control = "start"
    m.isMusicOn = isMusicOn
    showHint()
    if isMusicOn then m.music.control = "play"
    print "[HomeCinema] Gallery: opened with "; m.list.Count(); " pictures, music "; isMusicOn
    nextSlide()
end sub

sub closeGallery()
    if not m.top.visible then return
    m.top.visible = false
    m.slideTimer.control = "stop"
    m.clockTimer.control = "stop"
    m.fadeAnim.control = "stop"
    m.driftAnim.control = "stop"
    m.music.control = "stop"
    m.loading = -1
    ' Frees the memory of the large pictures
    for each slide in m.slides
        slide.getChild(0).uri = ""
        slide.getChild(2).uri = ""
    end for
end sub

function toggleMusic() as boolean
    m.isMusicOn = not m.isMusicOn
    if m.isMusicOn
        m.music.control = "play"
    else
        m.music.control = "stop"
    end if
    showHint()
    return m.isMusicOn
end function

function currentItem() as object
    return m.items[m.shown]
end function

sub showHint()
    music = "Play: music on"
    if m.isMusicOn then music = "Play: music off"
    more = ""
    if currentItem() <> invalid then more = "OK: more info  " + Chr(8226) + "  "
    m.hint.text = more + music + "  " + Chr(8226) + "  Other buttons: back"
end sub

sub shuffle(list as object)
    for i = list.Count() - 1 to 1 step -1
        j = Rnd(i + 1) - 1
        swap = list[i]
        list[i] = list[j]
        list[j] = swap
    end for
end sub

' ---- Slides ----

' Loads the next picture into the slide that is out of sight. It fades in once it has loaded.
sub nextSlide()
    if not m.top.visible then return
    m.index = m.index + 1
    target = 1 - m.shown
    slide = m.slides[target]
    picture = slide.getChild(0)
    shade = slide.getChild(1)
    card = slide.getChild(2)
    item = invalid
    if m.list.Count() > 0
        item = m.list[m.index mod m.list.Count()]
        if item.backdropPath <> ""
            picture.uri = item.backdropPath
            card.uri = ""
            shade.opacity = 0
        else
            picture.uri = "pkg:/images/scene" + item.artNumber.ToStr() + ".jpg"
            card.uri = item.posterPath
            shade.opacity = 0.55
        end if
    else
        picture.uri = "pkg:/images/scene" + ((m.index mod 6) + 1).ToStr() + ".jpg"
        card.uri = ""
        shade.opacity = 0
    end if
    m.items[target] = item
    picture.scale = [1, 1]
    picture.translation = [0, 0]
    m.loading = target
    onLoaded()
end sub

sub onLoaded()
    if m.loading < 0 then return
    picture = m.slides[m.loading].getChild(0)
    if picture.loadStatus = "failed"
        picture.uri = "pkg:/images/scene1.jpg"
        return
    end if
    if picture.loadStatus <> "ready" then return
    target = m.loading
    m.loading = -1
    ' Slide B lies over slide A: it fades in to show B, or out to show A.
    if target = 1
        m.fadePath.keyValue = [0.0, 1.0]
    else
        m.fadePath.keyValue = [1.0, 0.0]
    end if
    m.fadeAnim.control = "start"
    m.driftScale.fieldToInterp = picture.id + ".scale"
    m.driftMove.fieldToInterp = picture.id + ".translation"
    dx = 40
    if Rnd(2) = 1 then dx = -40
    dy = 20
    if Rnd(2) = 1 then dy = -20
    m.driftMove.keyValue = [[0, 0], [dx, dy]]
    m.driftAnim.control = "stop"
    m.driftAnim.control = "start"
    m.shown = target
    item = m.items[target]
    m.nowTitle.text = ""
    if item <> invalid
        m.nowTitle.text = item.title
        if item.releaseYear > 0 then m.nowTitle.text = item.title + "  " + Chr(8226) + "  " + item.releaseYear.ToStr()
    end if
    showHint()
end sub

' ---- Clock ----

sub showTime()
    now = CreateObject("roDateTime")
    now.ToLocalTime()
    hours = now.GetHours()
    minutes = now.GetMinutes().ToStr()
    if Len(minutes) = 1 then minutes = "0" + minutes
    if not m.is24Hour
        hours = hours mod 12
        if hours = 0 then hours = 12
    end if
    text = hours.ToStr() + ":" + minutes
    if m.clock.text <> text then m.clock.text = text
    months = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
    m.dateLabel.text = now.GetWeekday() + ", " + months[now.GetMonth() - 1] + " " + now.GetDayOfMonth().ToStr()
end sub

sub init()
    for each id in ["glow", "art", "picture", "artTitle", "frame", "words", "numberLabel", "titleLabel", "milestoneLabel", "nextLabel", "showAnim", "closeTimer", "chime", "fanfare"]
        m[id] = m.top.findNode(id)
    end for
    font = CreateObject("roSGNode", "Font")
    font.uri = "font:BoldSystemFontFile"
    font.size = 150
    m.numberLabel.font = font
    m.chime.volume = 80
    m.fanfare.volume = 80
    m.closeTimer.observeField("fire", "closePoster")
end sub

sub showPoster(item as object, number as integer, total as integer)
    if item.posterPath <> ""
        m.picture.uri = item.posterPath
        m.artTitle.text = ""
    else
        m.picture.uri = "pkg:/images/scene" + item.artNumber.ToStr() + "_small.jpg"
        m.artTitle.text = item.title
    end if
    m.frame.uri = "pkg:/images/frame_" + CollectionFrame(number) + ".png"
    m.numberLabel.text = "#" + number.ToStr()
    m.titleLabel.text = item.title
    milestone = CollectionMilestone(number)
    m.milestoneLabel.text = ""
    if milestone <> invalid
        if number = 1
            m.milestoneLabel.text = "Your first poster earns the bronze frame"
        else
            m.milestoneLabel.text = "Poster " + number.ToStr() + " earns the " + milestone.name + " frame"
        end if
    end if
    m.nextLabel.text = NextMilestoneText(total)
    m.art.opacity = 0
    m.words.opacity = 0
    m.glow.opacity = 0
    m.top.visible = true
    m.showAnim.control = "start"
    if milestone <> invalid
        m.fanfare.control = "play"
    else
        m.chime.control = "play"
    end if
    m.closeTimer.control = "start"
    print "[HomeCinema] Collection: poster "; number; " revealed"
end sub

sub closePoster()
    if not m.top.visible then return
    m.top.visible = false
    m.closeTimer.control = "stop"
    m.showAnim.control = "stop"
    m.chime.control = "stop"
    m.fanfare.control = "stop"
    m.picture.uri = ""
end sub

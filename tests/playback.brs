' Tests watch progress and track names. Started by scanner.test.mjs.
sub Main()
    entries = {}
    result = ApplyProgress(entries, { id: "a", position: 600, duration: 6000 }, 100, 3)
    check("saved", result.written, "a")
    check("round trip", DecodeProgress(EncodeProgress(entries.a)).position, 600)
    ApplyProgress(entries, { id: "b", position: 700, duration: 0 }, 50, 3)
    check("newest first despite a wrong clock", NewestProgress(entries).Join(","), "b,a")
    ApplyProgress(entries, { id: "a", position: 900, duration: 6000 }, 50, 3)
    check("watching again moves it up", NewestProgress(entries).Join(","), "a,b")
    ApplyProgress(entries, { id: "c", position: 99, duration: 6000 }, 200, 3)
    result = ApplyProgress(entries, { id: "d", position: 99, duration: 6000 }, 201, 3)
    check("oldest dropped when full", result.deleted.Join(","), "b")
    check("limit kept", entries.Count(), 3)
    result = ApplyProgress(entries, { id: "a", position: 5700, duration: 6000 }, 300, 3)
    check("finished is removed", result.deleted.Join(","), "a")
    result = ApplyProgress(entries, { id: "zz", position: 5, duration: 6000 }, 300, 3)
    check("barely started is ignored", result.deleted.Count() + Len(result.written), 0)
    check("to the end counts as finished", IsWatchedThrough({ position: 0, duration: 6000, isFinished: true }), true)
    check("so do the credits", IsWatchedThrough({ position: 5700, duration: 6000 }), true)
    check("halfway doesn't", IsWatchedThrough({ position: 3000, duration: 6000 }), false)
    check("nor does an unknown length", IsWatchedThrough({ position: 3000, duration: 0 }), false)
    check("nor a short clip", IsWatchedThrough({ position: 0, duration: 60, isFinished: true }), false)
    check("ends at, 12 hours", EndsAtText(21, 50, 3000, false), "Ends at 10:40 PM")
    check("ends after midnight", EndsAtText(23, 30, 3600, true), "Ends at 0:30")
    check("ends at noon", EndsAtText(11, 59, 30, false), "Ends at 12:00 PM")
    check("sleep names", SleepNames(60, 42).Join(","), "Off,30 minutes,60 minutes (42 left),90 minutes")
    clipItem = { clipPath: "", filePath: "ext1:/a.mkv", lengthSeconds: 1000, hdrText: "" }
    check("preview from the video", PreviewSource(clipItem).startAt, 200)
    clipItem.hdrText = "HDR10"
    check("never HDR", PreviewSource(clipItem).path, "")
    clipItem.clipPath = "ext1:/c.mp4"
    check("but its clip", PreviewSource(clipItem).path, "ext1:/c.mp4")
    films = [
        { title: "A", genreList: ["Drama"], lengthSeconds: 5000, releaseYear: 1985 }
        { title: "B", genreList: ["drama", "Comedy"], lengthSeconds: 6000, releaseYear: 1999 }
        { title: "C", genreList: [], lengthSeconds: 0, releaseYear: 0 }
    ]
    check("roulette genres", RouletteGenres(films).Join(","), "Any,Comedy,Drama")
    check("any matches all", RouletteMatches(films, "Any", "Any", "Any").Count(), 3)
    check("genre ignores case", RouletteMatches(films, "Drama", "Any", "Any").Count(), 2)
    check("short", RouletteMatches(films, "Any", "Under 1 h 30", "Any")[0].title, "A")
    check("long-ish", RouletteMatches(films, "Any", "1 h 30 to 2 h", "Any")[0].title, "B")
    check("unknown length only matches Any", RouletteMatches(films, "Any", "Over 2 h", "Any").Count(), 0)
    check("decade", RouletteMatches(films, "Any", "Any", "1990s")[0].title, "B")
    check("before 1990", RouletteMatches(films, "Any", "Any", "Before 1990")[0].title, "A")
    check("count text", RouletteCountText(1) + "|" + RouletteCountText(2), "1 movie matches|2 movies match")
    check("wheel slows to a stop", WheelProgress(0) = 0 and WheelProgress(1) = 1 and WheelProgress(0.5) > 0.8, true)
    stepAngle = 2 * 3.14159265 / 16
    check("top place", WheelPlaceAtTop(0), 0)
    check("after a clockwise spin", WheelPlaceAtTop(-55 * stepAngle), 9)
    check("finished before the collection", DecodeFinished("1700000000").count, 1)
    seen = DecodeFinished("1700000000,3,ab12cd34")
    check("finished entry", seen.count.ToStr() + seen.nameKey, "3ab12cd34")
    check("damaged finished entry", DecodeFinished("x") = invalid, true)
    check("seen again", EncodeFinished(AddFinish(seen, "", 5)), "1700000000,4,ab12cd34")
    check("first time", EncodeFinished(AddFinish(invalid, "k", 5)), "5,1,k")
    check("frames", CollectionFrame(1) + CollectionFrame(2) + CollectionFrame(10) + CollectionFrame(25) + CollectionFrame(50) + CollectionFrame(100), "bronzeplainsilvergoldneonplatinum")
    check("next frame", NextMilestoneText(0) + "|" + NextMilestoneText(3) + "|" + NextMilestoneText(100), "1 more for the bronze frame|7 more for the silver frame|Every frame collected")
    check("stars", CollectionStars(1) + CollectionStars(3) * 10 + CollectionStars(9) * 100, 520)
    shelf = [{ videoId: "a", nameKey: "ka", title: "A" }, { videoId: "b2", nameKey: "kb", title: "B" }, { videoId: "c", nameKey: "kc", title: "C" }]
    found = MatchCollection(shelf, { a: { time: 50, count: 1, nameKey: "ka" }, b1: { time: 10, count: 2, nameKey: "kb" }, x: { time: 5, count: 1, nameKey: "kx" } })
    check("in the order earned", found.collected[0].item.title + found.collected[1].item.title, "BA")
    check("numbered", found.collected[1].number, 2)
    check("a moved movie keeps its poster", found.moves[0].oldId + ">" + found.moves[0].newId, "b1>b2")
    check("still to watch", found.waiting.Count().ToStr() + found.waiting[0].title, "1C")
    check("count text", CollectionCountText(2, 18), "2 of 18 collected")
    check("logo at 5", LogoStyle(4) + LogoStyle(5), "nightmorning")
    check("logo at 11", LogoStyle(10) + LogoStyle(11), "morningday")
    check("logo at 17", LogoStyle(16) + LogoStyle(17), "dayevening")
    check("logo at 22", LogoStyle(21) + LogoStyle(22) + LogoStyle(0), "eveningnightnight")
    check("logo waits for the dark part", LogoIsDue(4.1, 6.2), false)
    check("then starts", LogoIsDue(4.3, 6.2), true)
    check("not without a length", LogoIsDue(4.3, 0), false)
    check("off by default", ShowBeforeMovie(invalid, "movies", 0), "")
    check("a movie from the start", ShowBeforeMovie("nova", "movies", 0), "nova")
    check("not when resuming", ShowBeforeMovie("nova", "movies", 600), "")
    check("not for episodes", ShowBeforeMovie("doors", "tv", 0), "")
    check("not without a section", ShowBeforeMovie("doors", invalid, 0), "")
    check("unknown choice is off", ShowBeforeMovie("thx", "movies", 0) + BeforeMovieName("thx"), "Off")
    check("choices go round", NextBeforeMovie("doors") + NextBeforeMovie("off") + NextBeforeMovie(invalid), "offlogologo")
    check("countdowns", IsCountdown("vintage") and not IsCountdown("doors"), true)
    check("short clip ignored", IsWorthKeeping(40, 60), false)
    check("drive pulled out", PlaybackProblem(true, false, "HEVC video", ""), "Playback stopped. Check that the drive is still connected. Press Back to return.")
    check("names the format", PlaybackProblem(false, true, "AV1 video and DTS audio", ""), "This video couldn't be played. It has AV1 video and DTS audio. The TV may not support that. Press Back to return.")
    check("unknown format", PlaybackProblem(false, false, "", ""), "This video couldn't be played. The TV may not support its format. Press Back to return.")
    check("damaged entry", DecodeProgress("12,x") = invalid, true)
    check("empty entry", DecodeProgress("") = invalid, true)
    check("minutes left", TimeLeftText({ position: 4500, duration: 7200 }), "45 min left")
    check("hours left", TimeLeftText({ position: 60, duration: 7200 }), "1h 59m left")

    found = SubtitlesFor("Film (2020)", ["Film (2020).srt", "film (2020).EN.srt", "Film (2020).fra.forced.vtt", "Film (2020) 2.srt"], "ext1:/M/", false)
    check("own subtitles only", found.Count(), 3)
    languages = []
    for each track in found
        languages.Push(track.Language + ":" + track.Description)
    end for
    languages.Sort()
    check("languages", languages.Join(","), "eng:Subtitle file,fre:forced,und:Subtitle file")
    found = SubtitlesFor("Film", ["English.srt"], "ext1:/M/", true)
    check("only video takes all", found[0].TrackName, "ext1:/M/English.srt")

    check("track language", TrackLabel("fra", "", 1), "French")
    check("track note", TrackLabel("eng", "Commentary", 1), "English - Commentary")
    check("track not repeated", TrackLabel("eng", "English (SDH)", 1), "English (SDH)")
    check("unknown track", TrackLabel("und", invalid, 3), "Track 3")
    check("missing language", TrackLabel(invalid, "Director", 3), "Director")

    check("clock", ClockText(4205), "1:10:05")
    check("short clock", ClockText(65), "1:05")
    check("clock never negative", ClockText(-3), "0:00")
    check("right", SkipStep("right", 0), 30)
    check("left", SkipStep("left", 5), -10)
    check("held left speeds up", SkipStep("left", 31), -120)
    check("fast forward starts faster", SkipStep("fastforward", 6), 60)
    check("other buttons don't skip", SkipStep("OK", 0), 0)
    check("not before the start", SkipTarget(4, -10, 100), 0)
    check("not past the end", SkipTarget(80, 30, 100), 90)
    check("near the end, forward stays", SkipTarget(95, 30, 100), 95)
    check("unknown length", SkipTarget(80, 30, 0), 110)
    print "FINISHED"
end sub

sub check(name as string, actual as dynamic, expected as dynamic)
    if actual = expected
        print "ok " + name
    else
        print "NOT OK " + name + ": got "; actual; " expected "; expected
    end if
end sub

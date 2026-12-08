' Tests titles, artwork and rows using made-up names. Started by scanner.test.mjs.
sub Main()
    name("Example.Film.2020.2160p.BluRay.x265-GRP", "Example Film", 2020, "4K")
    name("Example Film (2020)", "Example Film", 2020, "")
    name("Example Film (2020) [1080p]", "Example Film", 2020, "1080p")
    name("1917.2019.1080p.WEB-DL", "1917", 2019, "1080p")
    name("2012", "2012", 0, "")
    name("Runner 2049 (2017) 4K HDR", "Runner 2049", 2017, "4K")
    name("Runner.2049.2160p", "Runner 2049", 0, "4K")
    name("Mr. Example", "Mr. Example", 0, "")
    name("Charlotte's Web", "Charlotte's Web", 0, "")
    name("Some_Show_S01E02_720p", "Some Show S01E02", 0, "")
    name("1080p", "1080p", 0, "1080p")
    check("sort ignores The", SortKey("The Example"), "example")
    check("sort keeps Theory", SortKey("Theory"), "theory")

    movie = BuildFolder({
        path: "ext1:/Movies/Example Film (2020)/"
        videos: [{ name: "movie_final.mkv", size: 9, added: 50 }]
        images: ["Poster.JPG", "fanart.png", "extra.jpg"], subtitles: ["en.srt"]
    }, "ext1:/", { title: " Better Title ", year: "bad", description: 5 }, 2027)
    item = movie.videos[0]
    check("info title", item.title, "Better Title")
    check("year from folder", item.year, 2020)
    check("bad description ignored", item.description, "")
    check("poster", item.poster, "ext1:/Movies/Example Film (2020)/Poster.JPG")
    check("backdrop", item.backdrop, "ext1:/Movies/Example Film (2020)/fanart.png")
    check("subtitle file found", item.subtitles.Count(), 1)
    check("no album in Movies", movie.album = invalid, true)

    loose = BuildFolder({
        path: "ext1:/Movies/", images: ["poster.jpg", "One (2001).jpg"], subtitles: []
        videos: [{ name: "One (2001).mkv", size: 1, added: 10 }, { name: "The Two (2002).mkv", size: 1, added: 30 }]
    }, "ext1:/", invalid, 2027)
    check("own poster", loose.videos[0].poster, "ext1:/Movies/One (2001).jpg")
    check("shared poster not used", loose.videos[1].poster, "")

    trip = BuildFolder({
        path: "ext1:/Family Videos/2024/Beach_Trip/", images: ["b.jpg", "a.jpg", "clip1.jpg"], subtitles: []
        videos: [{ name: "clip1.mp4", size: 1, added: 20 }, { name: "clip2.mp4", size: 1, added: 0 }]
    }, "ext1:/", invalid, 2027)
    check("family caption", trip.videos[0].caption, "2024  /  Beach Trip")
    check("album skips artwork", trip.album.caption, "2 photos")
    check("album cover", trip.album.poster, "ext1:/Family Videos/2024/Beach_Trip/a.jpg")

    older = BuildFolder({
        path: "ext1:/Family Videos/2023/Park/", images: [], subtitles: [], videos: [{ name: "x.mp4", size: 1, added: 5 }]
    }, "ext1:/", invalid, 2027)
    atRoot = BuildFolder({ path: "ext1:/", images: ["z.jpg"], subtitles: [], videos: [{ name: "Loose.mkv", size: 1, added: 0 }] }, "ext1:/", invalid, 2027)
    check("root video", atRoot.videos[0].category, "movies")
    check("root album", atRoot.album.title, "Photos on this drive")

    videos = []
    videos.Append(movie.videos)
    videos.Append(loose.videos)
    videos.Append(older.videos)
    videos.Append(trip.videos)
    spot = BuildFolder({
        path: "ext1:/Files/Stuff/", images: [], subtitles: []
        videos: [
            { name: "Show.Name.S01E10.1080p.mkv", size: 1, added: 0 }, { name: "Show Name - s1e2.mp4", size: 1, added: 0 }
            { name: "Plain Film.mkv", size: 1, added: 0 }, { name: "Film.2011.720p.mp4", size: 1, added: 0 }
            { name: "Christmas 2019.mp4", size: 1, added: 0 }, { name: "2024-01-02 10-00-00.mkv", size: 1, added: 0 }
        ]
    }, "ext1:/", invalid, 2027).videos
    kinds = []
    for each item in spot
        kinds.Push(item.category)
    end for
    check("sorted by name outside folders", kinds.Join(","), "tv,tv,movies,movies,other,other")
    check("show title", spot[0].title, "Show Name")
    check("episode caption", spot[1].caption, "Season 1, Episode 2")
    shows = BuildRows([spot[0], spot[1]], []).rows[0]
    check("episodes in order", shows.items[0].caption, "Season 1, Episode 2")
    check("family clip keeps its name", trip.videos[0].title, "clip1")

    ' Changes made on the PC
    edits = EditsFrom("{""videos"":{""a"":{""title"":""New Name"",""year"":1999,""description"":""About it"",""section"":""movies""},""b"":{""hidden"":true},""c"":{""title"":5,""year"":""x"",""section"":""nowhere"",""hidden"":""yes""},""d"":7}}")
    changed = BuildFolder({
        path: "ext1:/Files/Stuff/", images: ["two.jpg"], subtitles: []
        videos: [{ id: "a", name: "one.mp4", size: 1, added: 0 }, { id: "b", name: "two.mp4", size: 1, added: 0 }, { id: "c", name: "three.mp4", size: 1, added: 0 }, { id: "d", name: "four.mp4", size: 1, added: 0 }]
    }, "ext1:/", invalid, 2027, edits)
    check("hidden video left out", changed.videos.Count(), 3)
    check("its poster is not a photo", changed.album = invalid, true)
    check("edited title", changed.videos[0].title, "New Name")
    check("edited year", changed.videos[0].year, 1999)
    check("edited description", changed.videos[0].description, "About it")
    check("moved to Movies", changed.videos[0].category, "movies")
    check("wrong types ignored", changed.videos[1].title + changed.videos[1].category, "threeother")
    moved = BuildFolder({
        path: "ext1:/Files/", images: [], subtitles: [], videos: [{ id: "e", name: "Christmas Film 2019.mp4", size: 1, added: 0 }]
    }, "ext1:/", { title: "From info" }, 2027, { e: { section: "movies", title: "From PC" } })
    check("the PC beats info.json", moved.videos[0].title, "From PC")
    check("read as a movie once moved", moved.videos[0].year, 2019)
    check("damaged file", EditsFrom("{""videos"":{") = invalid, true)
    check("wrong file", EditsFrom("[1]") = invalid, true)

    result = BuildRows(videos, [trip.album])
    rows = result.rows
    titles = []
    for each row in rows
        titles.Push(row.title)
    end for
    check("rows", titles.Join(","), "Movies,Family,Photos")
    check("newest first", result.recent[0].title, "Better Title")
    check("undated left out", result.recent.Count(), 5)
    check("movies A to Z", rows[0].items[2].title, "The Two")
    check("newest folder first", rows[1].items[0].title, "clip1")
    check("clips in order", rows[1].items[1].title, "clip2")
    check("nothing found", BuildRows([], []).rows.Count(), 0)
    print "FINISHED"
end sub

sub name(raw as string, title as string, year as integer, quality as string)
    parsed = ParseMovieName(raw, 2027)
    check(raw + " title", parsed.title, title)
    check(raw + " year", parsed.year, year)
    check(raw + " quality", parsed.quality, quality)
end sub

sub check(label as string, actual as dynamic, expected as dynamic)
    if actual = expected
        print "ok " + label
    else
        print "NOT OK " + label + ": got "; actual; " expected "; expected
    end if
end sub

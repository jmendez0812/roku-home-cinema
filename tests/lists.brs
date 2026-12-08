' Tests search, sorting, filters and details text using made-up titles. Started by scanner.test.mjs.
sub Main()
    check("search key", SearchKey("The Example's Film: Part 2"), " the examples film part 2")
    check("accents", SearchKey("Ni" + Chr(241) + "o " + Chr(201) + "l"), " nino el")
    items = [
        title("Zebra Film", 2001, 50, "4K", "HDR10", ["Drama"])
        title("The Apple", 2020, 10, "1080p", "", ["comedy", "Drama"])
        title("Blue Film", 2020, 90, "4K", "", [])
    ]
    check("finds by word start", names(FindTitles(items, "fi z")), "Zebra Film")
    check("not in the middle of words", names(FindTitles(items, "ilm")), "")
    check("finds several", names(FindTitles(items, "film")), "Zebra Film,Blue Film")
    check("nothing typed", names(FindTitles(items, " ")), "")

    check("standard", names(SortTitles(items, "Standard")), "Zebra Film,The Apple,Blue Film")
    check("a to z", names(SortTitles(items, "A to Z")), "The Apple,Blue Film,Zebra Film")
    check("recent", names(SortTitles(items, "Recently added")), "Blue Film,Zebra Film,The Apple")
    check("newest", names(SortTitles(items, "Newest first")), "The Apple,Blue Film,Zebra Film")

    entries = {}
    entries[items[1].videoId] = { position: 5 }
    check("filters", FilterNames(items, entries).Join(","), "Everything,Started,4K,HDR,Drama,comedy")
    check("no empty filters", FilterNames([items[1]], {}).Join(","), "Everything,Drama,comedy")
    check("started", names(FilterTitles(items, "Started", entries)), "The Apple")
    check("4k", names(FilterTitles(items, "4K", entries)), "Zebra Film,Blue Film")
    check("hdr", names(FilterTitles(items, "HDR", entries)), "Zebra Film")
    check("genre", names(FilterTitles(items, "Drama", entries)), "Zebra Film,The Apple")

    check("wide movie is 4K", QualityFor(3840, 1600), "4K")
    check("wide movie is 1080p", QualityFor(1920, 800), "1080p")
    check("upright phone video", QualityFor(1080, 1920), "1080p")
    noHdr = {}
    tv = { "HDR10": true, "HLG": true, "HDR10+": false, "Dolby Vision": false }
    for each one in [[5, 0, 16, "none"], [8, 1, 16, "HDR10"], [7, 6, 16, "HDR10"], [8, 4, 18, "HLG"], [9, 2, 1, "SDR"], [8, 0, 16, "HDR10"], [10, 0, 2, "none"]]
        picture = HdrFor({ dolby: { profile: one[0], match: one[1] }, curve: one[2], codec: "HEVC" }, "a.mkv")
        check("Dolby Vision " + one[0].ToStr() + "." + one[1].ToStr(), picture.base, one[3])
    end for
    check("Dolby Vision on this TV", PictureNote({ hdr: "Dolby Vision", base: "HDR10" }, tv), "This TV doesn't support Dolby Vision, so it should play in HDR10.")
    check("only Dolby Vision", Instr(1, PictureNote({ hdr: "Dolby Vision", base: "none" }, tv), "colours may look wrong") > 0, true)
    check("supported needs no note", PictureNote({ hdr: "HDR10", base: "SDR" }, tv), "")
    check("TV without HDR", PictureNote({ hdr: "HDR10", base: "SDR" }, noHdr), "This TV doesn't support HDR10, so it should play without HDR.")
    plain = { dolby: invalid, curve: 0, codec: "HEVC" }
    check("HDR only in the name", HdrFor(plain, "Film.2160p.HDR.x265.mkv").hdr, "HDR")
    check("unreadable file", HdrFor(invalid, "Film 2160p DoVi.mp4").hdr, "Dolby Vision")
    check("HDR10+ from the name", HdrFor({ dolby: invalid, curve: 16, codec: "HEVC" }, "Film.HDR10+.mkv").hdr, "HDR10+")
    check("the file beats the name", HdrFor({ dolby: invalid, curve: 1, codec: "HEVC" }, "Film HDR.mkv").hdr, "")
    check("H.264 is not HDR", HdrFor({ dolby: invalid, curve: 0, codec: "H.264" }, "Film HDR.mkv").hdr, "")
    check("HDRip is not HDR", HdrFor(plain, "Film.HDRip.mkv").hdr, "")
    check("long list", ShortList(["a", "b", "a", "c", "d", "e", "f", "g"]), "a, b, c, d, e + 2 more")
    check("length", LengthText(8040), "2 h 14 min")
    check("whole hour", LengthText(3600), "1 h")
    check("short", LengthText(20), "20 sec")

    info = { title: "", genres: ["Action", 5, " "], year: "x" }
    item = { title: "Kept", year: 0, genres: [] }
    ApplyInfo(item, info)
    check("genres from info.json", item.genres.Join(","), "Action")
    item = { id: "a1", poster: "folder.jpg", backdrop: "" }
    AddPictures(item, { "a1.jpg": "still", "a1.mp4": "old", "b2_poster": "other" })
    check("still fills a gap", item.backdrop, "still")
    check("folder poster stays", item.poster, "folder.jpg")
    check("older clip", item.clip, "old")
    AddPictures(item, { "a1.jpg": "still", "a1_wide": "mine", "a1_poster": "my poster", "a1.mp4": "old", "a1_clip.mp4": "new" })
    check("own background wins", item.backdrop, "mine")
    check("own poster wins", item.poster, "my poster")
    check("newer clip wins", item.clip, "new")
    print "FINISHED"
end sub

function title(name as string, year as integer, added as integer, quality as string, hdr as string, genres as object) as object
    return {
        title: name, releaseYear: year, addedAt: added, qualityText: quality, hdrText: hdr, genreList: genres
        videoId: LCase(name), sortTitle: SortKey(name), searchText: SearchKey(name)
    }
end function

function names(items as object) as string
    result = []
    for each item in items
        result.Push(item.title)
    end for
    return result.Join(",")
end function

sub check(name as string, actual as dynamic, expected as dynamic)
    if actual = expected
        print "ok " + name
    else
        print "NOT OK " + name + ": got "; actual; " expected "; expected
    end if
end sub

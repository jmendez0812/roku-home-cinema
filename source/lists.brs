' Searching, sorting and filtering titles. No screen code, so it can be tested on the PC.

' " charlottes web 2": lower case without accents or punctuation, and a space before every word.
function SearchKey(text as string) as string
    result = ""
    for i = 1 to Len(text)
        letter = Mid(text, i, 1)
        code = Asc(letter)
        if (code >= 48 and code <= 57) or (code >= 97 and code <= 122)
            result = result + letter
        else if code >= 65 and code <= 90
            result = result + Chr(code + 32)
        else if code >= 192 and code <= 255
            result = result + PlainLetter(code)
        else if code <> 39 and code <> 8217
            ' Anything but an apostrophe separates words.
            result = result + " "
        end if
    end for
    return " " + CreateObject("roRegex", " +", "").ReplaceAll(result, " ").Trim()
end function

' The keyboard has no accents, so "e" must also find an accented e.
function PlainLetter(code as integer) as string
    ' Capitals come 32 places before their small letters.
    if code < 224 then code = code + 32
    if code <= 229 then return "a"
    if code = 230 then return "ae"
    if code = 231 then return "c"
    if code <= 235 then return "e"
    if code <= 239 then return "i"
    if code = 241 then return "n"
    if code >= 242 and code <= 248 and code <> 247 then return "o"
    if code >= 249 and code <= 252 then return "u"
    if code = 253 or code = 255 then return "y"
    return " "
end function

' Every word typed must start a word in the title: "ex fi" finds "Example Film".
function FindTitles(items as object, query as string) as object
    words = SearchKey(query).Tokenize(" ")
    found = []
    if words.Count() = 0 then return found
    for each item in items
        text = item.searchText
        isMatch = true
        for each word in words
            if Instr(1, text, " " + word) = 0 then isMatch = false
        end for
        if isMatch then found.Push(item)
    end for
    return found
end function

' order: "Standard" (as the scanner left them), "A to Z", "Recently added" or "Newest first"
function SortTitles(items as object, order as string) as object
    if order = "Standard" then return items
    entries = []
    for each item in items
        value = 0
        if order = "Recently added" then value = item.addedAt
        if order = "Newest first" then value = item.releaseYear
        ' Ten digits that shrink as the value grows, so the highest comes first and equal ones stay alphabetical.
        entries.Push({ item: item, name: (9999999999& - value).ToStr() + item.sortTitle })
    end for
    entries.SortBy("name")
    result = []
    for each entry in entries
        result.Push(entry.item)
    end for
    return result
end function

' Only filters that would find something are offered.
function FilterNames(items as object, entries as object) as object
    present = {}
    genres = {}
    for each item in items
        if item.videoId <> "" and entries.DoesExist(item.videoId) then present["Started"] = true
        if item.qualityText = "4K" then present["4K"] = true
        if item.hdrText <> "" then present["HDR"] = true
        for each genre in item.genreList
            genres[LCase(genre)] = genre
        end for
    end for
    names = ["Everything"]
    for each name in ["Started", "4K", "HDR"]
        if present.DoesExist(name) then names.Push(name)
    end for
    genreNames = []
    for each key in genres
        genreNames.Push(genres[key])
    end for
    genreNames.Sort()
    names.Append(genreNames)
    return names
end function

function FilterTitles(items as object, name as string, entries as object) as object
    if name = "Everything" then return items
    result = []
    for each item in items
        isMatch = false
        if name = "Started"
            isMatch = (item.videoId <> "" and entries.DoesExist(item.videoId))
        else if name = "4K"
            isMatch = (item.qualityText = "4K")
        else if name = "HDR"
            isMatch = (item.hdrText <> "")
        else
            for each genre in item.genreList
                if LCase(genre) = LCase(name) then isMatch = true
            end for
        end if
        if isMatch then result.Push(item)
    end for
    return result
end function

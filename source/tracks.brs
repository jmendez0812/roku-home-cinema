' Subtitle files and track names. No screen code, so it can be tested on the PC.

' Finds subtitle files for a video: "Film.srt", "Film.en.srt", "Film.eng.forced.vtt".
' A folder with only one video gives it every subtitle file there.
function SubtitlesFor(base as string, names as object, folderPath as string, onlyVideo as boolean) as object
    result = []
    sorted = []
    sorted.Append(names)
    sorted.Sort("i")
    for each name in sorted
        text = BaseName(name)
        isMatch = (LCase(text) = LCase(base) or LCase(Left(text, Len(base) + 1)) = LCase(base) + ".")
        if isMatch or onlyVideo
            label = text
            if isMatch then label = Mid(text, Len(base) + 2)
            language = "und"
            notes = []
            for each part in label.Split(".")
                if language = "und" and isMatch and LanguageName(part) <> ""
                    language = ThreeLetterCode(part)
                else if part <> ""
                    notes.Push(part)
                end if
            end for
            description = notes.Join(" ")
            if description = "" then description = "Subtitle file"
            result.Push({ TrackName: folderPath + name, Language: language, Description: description })
        end if
    end for
    return result
end function

' "English", "English - Commentary", or "Track 3" when the file says nothing.
function TrackLabel(language as dynamic, description as dynamic, number as integer) as string
    name = ""
    if language <> invalid then name = LanguageName(language)
    if description = invalid then description = ""
    description = description.Trim()
    if name = "" and description = "" then return "Track " + number.ToStr()
    if name = "" then return description
    if description = "" or LCase(description) = LCase(name) then return name
    if LCase(description) = LCase(language) then return name
    ' "English (SDH)" already names its language.
    if Instr(1, LCase(description), LCase(name)) > 0 then return description
    return name + " - " + description
end function

' Gives "" for anything that isn't a known language code or name.
function LanguageName(code as string) as string
    key = LCase(code)
    for each row in LanguageTable()
        for each value in row
            if key = LCase(value) then return row[0]
        end for
    end for
    return ""
end function

function ThreeLetterCode(code as string) as string
    key = LCase(code)
    for each row in LanguageTable()
        for each value in row
            if key = LCase(value) then return row[1]
        end for
    end for
    return "und"
end function

' Name, then its codes. MKV files use both three-letter styles, such as "fre" and "fra".
function LanguageTable() as object
    return [
        ["English", "eng", "en"], ["Spanish", "spa", "es"], ["French", "fre", "fra", "fr"]
        ["Portuguese", "por", "pt"], ["German", "ger", "deu", "de"], ["Italian", "ita", "it"]
        ["Japanese", "jpn", "ja"], ["Korean", "kor", "ko"], ["Chinese", "chi", "zho", "zh"]
        ["Arabic", "ara", "ar"], ["Bulgarian", "bul", "bg"], ["Catalan", "cat", "ca"]
        ["Croatian", "hrv", "hr"], ["Czech", "cze", "ces", "cs"], ["Danish", "dan", "da"]
        ["Dutch", "dut", "nld", "nl"], ["Estonian", "est", "et"], ["Finnish", "fin", "fi"]
        ["Greek", "gre", "ell", "el"], ["Hebrew", "heb", "he"], ["Hindi", "hin", "hi"]
        ["Hungarian", "hun", "hu"], ["Icelandic", "ice", "isl", "is"], ["Indonesian", "ind", "id"]
        ["Latvian", "lav", "lv"], ["Lithuanian", "lit", "lt"], ["Malay", "may", "msa", "ms"]
        ["Norwegian", "nor", "nob", "no"], ["Polish", "pol", "pl"], ["Romanian", "rum", "ron", "ro"]
        ["Russian", "rus", "ru"], ["Serbian", "srp", "sr"], ["Slovak", "slo", "slk", "sk"]
        ["Slovenian", "slv", "sl"], ["Swedish", "swe", "sv"], ["Tamil", "tam", "ta"]
        ["Telugu", "tel", "te"], ["Thai", "tha", "th"], ["Turkish", "tur", "tr"]
        ["Ukrainian", "ukr", "uk"], ["Vietnamese", "vie", "vi"], ["Filipino", "fil", "tgl", "tl"]
    ]
end function

# Home Cinema: design and milestone plan

Status: approved 2026-12-07; milestones 1 to 4 tested on the TV. "Home Cinema" is a working name.

## What this is

A private, streaming-style app for one family TV. It plays videos and photos from an SSD
plugged into the TV. It is sideloaded in developer mode and never published.

- TV: TCL 65S41BR, 4K. Reported Roku OS 16.0 during milestone 1 (its settings screen showed 15.0 earlier)
- PC: Windows 11, with Node, ffmpeg and git already installed
- Library: mostly MKV movies, plus family videos and photos. Designed for about 1,000 videos;
  the first scan found 24 videos and 924 photos.

## Rules that never bend

1. The TV app makes no network calls: no analytics, no external APIs, no metadata lookups.
2. The TV app never writes to the SSD. Its state lives in the Roku registry.
3. The PC admin page is reachable only from the PC itself. It writes only inside `_TVApp` on the SSD
   and never changes, moves or deletes original media.
4. Scanning never blocks the interface.
5. Claude never reads the actual media. The owner runs the tools.

Deploying uses the home network between PC and TV. Roku OS itself still contacts Roku;
this app cannot control that.

## Approaches considered

| Approach | Trade-off |
|---|---|
| A. Admin on the TV only | No PC needed, but typing is slow and new images can't be added |
| B. Admin on the PC only | Easy editing, but every change means moving the SSD |
| **C. Both (chosen by the owner)** | Most to build, but the right tool for each job |

## How it fits together

```
PC admin page --writes--> SSD:/_TVApp/ --read by--> TV app --saves--> Roku registry
                          SSD:/your media --read by--> TV app           (progress, TV edits)
```

The TV app works without `_TVApp`. Titles then come from file names and tiles use a plain design.

### SSD layout

Videos are found anywhere on the drive. This layout is recommended, not required:

```
/Movies/Title (Year)/Title (Year).mkv     optional poster.jpg, backdrop.jpg, info.json, Title (Year).srt
/Family Videos/2024/Beach Trip/clip.mp4
/Photos/2024/Beach Trip/photo.jpg
/_TVApp/library.json                      titles, categories, hidden flags, HDR and audio details
/_TVApp/images/                           posters and backdrops
/_TVApp/photos/                           small photo previews
/_TVApp/bif/                              scrubbing thumbnails
/_TVApp/subs/                             subtitles converted for the TV
```

- Category comes from the top folder. Elsewhere, the file name decides: `S01E02` means TV Series; a release-style
  name, `Title (Year)` or an MKV means Movies; anything else goes to Other until assigned.
- Pictures inside installed programs (folders with `.dll` files, and everything below them) are not treated as photos.
- `_TVApp`, hidden folders and Windows system folders are skipped.
- `_TVApp` file names use short IDs without spaces, in case Roku's whitespace limit is real.
- A video is identified by its relative path and size. The PC page can relink edits after a move.

### TV app

| Part | Job |
|---|---|
| Scan task | Finds USB volumes, walks folders, reads `library.json`, sends results in batches |
| Library | Combines file names, `info.json`, `library.json` and TV edits into one list |
| Home screen | Category tabs, a large card for the focused title, one row of tiles, recently added |
| Details | Play, Resume, Start over, badges, audio and subtitle information |
| Player | Full-screen playback, resume, scrubbing, audio and subtitle choice |
| Photos | Album grid and slideshow |
| Admin | Edits made with the remote |
| State | The only code that touches the registry |

Order of precedence for each field: TV edit, `library.json`, `info.json`, then file name.
"Reset TV edits" returns a title to the PC version.

The registry holds 32 KB in total, so it stores compact progress for the 200 most recent videos,
TV edits and the last scan time. The oldest progress is dropped first; TV edits are never dropped
silently. A temporary scan cache may use `cachefs:`, which Roku can clear at any time.

### Home screen

Replaced by the [NOVA redesign](2026-12-08-nova-redesign.md). Kept for history.

Based on the owner's reference image, with speed put first.

```
+----+-------------------------------------------+-----------------+
| >  | (Movies)  TV Series  Family  Photos  Other | 24 videos       |
|    +-------------------------------------------+-----------------+
|    | 2021  4K                                  | Recently Added  |
|    | Movie Title              [ picture ]      | [pic] Title     |
| () | Description                               | [pic] Title     |
| *  +-------------------------------------------+ [pic] Title     |
|    | Movies   14                               | [pic] Title     |
|    | [poster] [poster] [poster] [poster] [...] | [pic] Title     |
+----+-------------------------------------------+-----------------+
```

- Empty tabs are hidden. Continue Watching sits above Recently Added when something has been started.
- The large card has Watch, or Resume and Start over. OK on a tile plays or resumes straight away.
- Movement follows the layout: tabs, card and tiles from top to bottom, with the icons left and the lists right.
  Coming back from a side returns to where you were. Back goes to the tabs, and Back on the tabs closes the app.
- Deep blue background, navy rounded panels, purple-to-coral accent for the active tab and focus.
- No live blur, masks or shadows. Panels are part of one background picture, and rounded corners are small
  overlays in the panel's colour. Only the open tab's tiles exist, and pictures load at display size.

### Admin on the PC

One command opens a local page. Choose the SSD, then:

- scan for new, moved and missing videos
- edit title, year, description, category and hidden flag
- drop in a poster or backdrop, or use a frame from the video
- create scrubbing thumbnails and photo previews
- see warnings for likely playback problems, such as TrueHD-only audio or Dolby Vision Profile 5

It uses Node and the installed ffmpeg. The server listens on `127.0.0.1` and rejects requests from other
sites. `library.json` is replaced safely, keeping one backup, so an interrupted save can't destroy it.

Built so far: pictures, title, year, description, section and hiding. Relinking after a move and playback warnings are not.

### Admin on the TV

Rename, hide or unhide, change category, choose an image already on the SSD, rescan, clear progress,
reset TV edits, and show registry space used. There is no PIN in this version.

### When things go wrong

| Situation | What happens |
|---|---|
| No SSD | "Connect your drive" screen that continues when a drive appears |
| SSD removed during playback | Playback stops, the last saved position is kept, and the connect screen appears |
| Damaged `library.json` | The app and the PC page use the copy from the save before, or file names without one. The PC page says so and keeps the damaged file |
| Unsupported video or audio | Clear message naming the likely cause, then back to Details |
| Missing image | Plain tile with the title |

## What still needs proof on the TV

| Question | What is known | If it fails |
|---|---|---|
| Spaces and brackets in paths | Roku's docs say whitespace is not allowed; possibly outdated | Provide a list of suggested renames for the owner to do; the tools never rename media |
| Video node playing `ext1:` files | USB paths are documented; this exact use is not confirmed | Stop and rethink before building further |
| BIF thumbnails from USB | Docs describe files on a server | Scrub with a time display only |
| Subtitles beside the video | SRT is documented for sideloaded captions; USB and VTT are unconfirmed | Use embedded tracks; convert VTT to SRT on the PC |
| HDR10 and HLG from USB | TCL lists both formats for this TV | Play in SDR where possible and explain |
| Dolby Vision | TCL does not list it for this TV | No DV output; HDR10 fallback where the file has it |
| File dates for Recently Added | To be checked in the listing test | Use dates recorded by the PC page |

Badges describe the file. If the TV can't show that format, Details says what will be used instead.
HDR information is read from inside the file on the TV, or from tags in the file name if that fails.

### Results on the TV, 2026-12-07

| Question | Result |
|---|---|
| MKV from `ext1:`, including jumping to 1:00 | Works |
| Spaces and brackets in names | Work with the plain path; no renaming or encoding needed |
| Audio track switching | Works |
| Subtitles inside the MKV, and separate SRT and VTT files | All work from USB |
| BIF scrubbing thumbnails from USB | Work |
| HDR10 and HLG from USB | Both show the TV's HDR notice |
| Display support reported by the TV | HDR10 and HLG yes; HDR10+ and Dolby Vision no |
| File dates | `ctime` and `mtime` are returned, though undocumented |
| File size | `size` overflows above 2 GB; undocumented `sizeex` is correct and is used instead |
| Scan speed | 0.5 seconds for 63 folders |
| Two of the owner's videos | Picture and sound work: HEVC with AC3, and HEVC with E-AC3 |

Because dates and `sizeex` are undocumented, the app must still work if a Roku update removes them.
One of the owner's videos has 27 subtitle tracks and took 5.7 seconds to start, so the player needs
a loading state and a scrollable subtitle list.

## Milestones

Each ends with a deploy, a short TV checklist and the owner's OK before the next begins.

| # | Build | Test on the TV |
|---|---|---|
| 1 | Project structure, icons, splash, git, `.env`, deploy script, README, hello screen | App installs with one command, opens, and its log appears on the PC |
| 2 | USB detection, background file listing, and a test screen for the unknowns above | SSD is found, file count looks right, and each test shows pass or fail |
| 3 | Home screen with rows, posters and backdrops | Moving around stays smooth while a scan runs |
| 4 | Player, resume, subtitles and audio tracks | Stop halfway, reopen, resume; switch audio and subtitles |
| 5 | PC admin page | Add a poster and rename a movie on the PC, then see both on the TV |
| 6 | TV admin menu | Rename and hide a title, restart the app, confirm both stayed |
| 7 | Photo grid and slideshow | Open a large album and run a slideshow |
| 8 | HDR detection, badges and fallback messages | Play SDR, HDR10 and HLG samples and compare with the TV's own HDR notice |
| 9 | Animations, focus states, final theme, large-library check | Full walkthrough with the whole family library |

Automated checks on the PC cover file-name cleanup, library merging, path safety and the admin server.
Remote control use, playback and HDR can only be proven on the TV.

## Not included

Streaming over the network, phone apps, profiles, PIN lock, online posters or descriptions,
converting movies, and publishing to the Roku store.

## Choices made by Claude, open to change

- One shared Continue Watching row
- Guessing Movies and TV Series from file names outside the known folders
- Videos count as finished at 95% and then leave Continue Watching
- Playback position is saved every 30 seconds, and on pause and exit
- Positions under 30 seconds and videos under 2 minutes are not remembered
- Roku has one caption setting for the whole TV, so turning subtitles on or off also affects other apps
- Playback comes before the admin pages, so the app is useful sooner

# MENDEZ

A private Roku app that plays movies, family videos and photos from an SSD plugged into the TV.
It is sideloaded for one family and makes no network calls.

Status: milestones 1 to 4 of 9 are done, and the [redesign](docs/superpowers/specs/2026-12-08-nova-redesign.md) is
complete. Milestone 5 (PC admin page) is mostly done, and milestone 7 (photos) is done. See also the [first design and milestones](docs/superpowers/specs/2026-12-07-home-cinema-design.md).
Now in progress: the [cinema features](docs/superpowers/specs/2026-12-08-cinema-features-design.md), round 1 of 5.

## First-time setup

### 1. Turn on developer mode

1. On the TV remote, press Home three times, Up twice, then Right, Left, Right, Left, Right.
2. Follow the prompts and set a password. The TV restarts.

### 2. Add your TV's details

Copy `.env.example` to `.env`, then fill in:

```
ROKU_IP=your TV's IP address
ROKU_PASSWORD=the password you just set
```

`.env` is ignored by git. If the TV's IP changes, update it here. Reserving the address in your router prevents that.

## Deploy

From this folder in PowerShell:

| Command | What it does |
|---|---|
| `.\deploy` | Build, install and open the app |
| `.\deploy -Logs` | Same, then show the TV's log |
| `.\deploy -LogsOnly` | Show the log without installing |
| `.\deploy -BuildOnly` | Only create `dist\home-cinema.zip` |

A Roku holds one sideloaded app at a time, so this replaces any other.

## Debug console

`.\deploy -LogsOnly` reads the TV's console on port 8085. Press Ctrl+C to stop.
Our messages start with `[HomeCinema]`.

To type debugger commands after a crash, use a telnet program such as PuTTY: host = your TV's IP,
port = 8085, connection type = Telnet. Close the log window first.

## SSD tests

1. Run `npm run test-media` once. It creates small synthetic clips in `dist\ssd\_TVApp` using ffmpeg.
2. Copy that `_TVApp` folder to the top level of the SSD, then eject the SSD and plug it into the TV.
3. Run `.\deploy -Logs`, open Settings, choose SSD tests, and work down the list.

Our own log messages never include the names of your files. Roku OS can add its own warnings that do, so check a
log before sharing it.

## How the SSD is read

- The top folder decides the category: `Movies`, `TV Series`, `Family Videos` or `Photos`.
- Videos anywhere else are sorted by name: `S01E02` goes to TV Series; release-style names, `Title (Year)` and MKVs
  go to Movies; the rest go to Other.
- Pictures inside installed programs are ignored.
- For a movie in its own folder, add `poster.jpg` (tall, such as 600x900) and `backdrop.jpg` (wide, such as 1920x1080).
  If several movies share a folder, name each picture after its movie: `Title (Year).jpg` and `Title (Year)-backdrop.jpg`.
- An optional `info.json` beside a single movie can hold `{"title": "...", "year": 2020, "description": "...", "genres": ["Drama"]}`.
  Genres become filters in Movies, TV Shows and Library.
- Length, resolution, HDR and audio are read from inside MKV, MP4 and MOV files, and subtitles from MKV files. An MP4 or MOV
  larger than 2 GB can keep this at its end, where the TV can't reach it. Then only HDR in the file name is shown.

- Subtitle files beside a video are offered in the player: `Title (Year).srt`, or with a language such as
  `Title (Year).en.srt`. Subtitles inside the video need nothing extra.

## HDR

The details screen has badges such as 4K and HDR10. If a video uses a format the TV doesn't have, it says what to expect:

| In the file | On a TV with only HDR10 and HLG |
|---|---|
| HDR10, HLG | Plays in that format |
| HDR10+ | Should play in HDR10. HDR10+ is only recognised by the file name |
| Dolby Vision with an HDR10 or HLG version inside | Should play in that version |
| Dolby Vision alone (profile 5) | The colours may look wrong |

`npm run test-media` also makes a folder `dist\ssd\HDR Test` with five clips. Copy it to the SSD to check this on the TV, then
delete it. Samples 3 and 4 are HDR10 clips labelled as Dolby Vision, so they test the app's messages, not real Dolby Vision.

## Pictures and previews

With the SSD plugged into this PC, run `.\pictures E`, using its letter from File Explorer. For each video this makes a
still and a 20-second silent clip in `_TVApp\pictures` on the SSD. It needs ffmpeg and stays on this PC. Videos are only
read, never changed. You can stop it and run it again: finished videos are skipped. Run it again after adding,
moving or renaming videos or photos. A video moved to another folder, or renamed after a change on the admin page, gets
its pictures, clip and changes back instead of new ones; `.\admin` does the same when it opens.

It also makes two copies of each photo in `_TVApp\photos`: a small one for the grid and one the size of the screen. They
load faster than the originals, and sideways phone photos are turned upright. Copies of photos you deleted are removed.
Your own photos are never changed. Photos without copies still open, but more slowly and perhaps on their side.

Rest on a title for a moment to see its preview. Its details screen plays the clip too, unless you already
started the video: then it gets Resume ready instead. Without a clip, the TV plays part of the video itself, which starts more
slowly. It doesn't do that for HDR movies, because the whole TV could change its picture mode. Those need the clip.

## Entrance

The app can open with a short clip of your theater, followed by the MENDEZ logo. Any button skips it.

1. Run `.\entrance "C:\Users\you\Downloads\clip.mp4"` with your own clip, 2 to 10 seconds long. It is cropped to fill the screen, its
   ends are faded, and the result goes in `videos\entrance.mp4`. Your clip isn't changed. A silent clip gets a sound made by
   `scripts\entrance-sound.mjs`, and is slowed down a little if it is shorter than 5.5 seconds.
2. Run `.\deploy`.

To go back to the logo alone, delete `videos\entrance.mp4` and deploy again. The logo's animation depends on the TV's clock:
morning from 5, day from 11, evening from 17 and night from 22.

## Before the movie

In Settings, **Before the movie** chooses a short show for movies that start from the beginning: Off, Logo and sound, a
countdown (modern, vintage film, luxury theater or NOVA) or Theater doors. OK changes it. The movie loads during the show, so it
starts straight after. Resume, TV episodes, family videos and photos never get a show. Any button skips it; Back leaves the movie.

The pictures are drawn by `scripts\make-images.ps1` and the sounds made by `node scripts\make-sounds.mjs`. Both are original and
only need running again when the look or the sound changes.

## Roulette

Can't decide? **Roulette** in the sidebar spins a wheel of your movies and picks one. Before spinning, OK on a filter steps
through its choices: Genre (once some movies have genres), Length and Year. The line under them says how many movies match.
When the wheel stops, choose Play, More Info or Spin again. Movies whose length or year isn't known only show up with Any.

## Gallery

When the remote is left alone on the app's screens, a gallery of your movies' pictures opens, with a large clock and quiet
music. OK opens the movie on screen, Play turns the music on or off, and any other button goes back. In Settings, **Gallery
when idle** chooses after how long: 2 minutes (the start), 5 or 10, or Off. It never opens over a video or photos. Roku's own
screensaver can't be held back by apps, so if the TV's screensaver is set to a shorter time, it comes first.

The music is original, made by `node scripts\make-sounds.mjs` along with the roulette's sound.

## Collection

Each movie you watch to the end (95%, or until it stops by itself) earns its poster. When the movie closes, the poster flies
in with its number. Any button goes on. **Collection** in the sidebar shows your posters in the order you earned them, with
the date, then the movies still to watch, dimmed. Your 1st, 10th, 25th, 50th and 100th posters get bronze, silver, gold,
neon blue and platinum frames, with a fanfare. Each time you watch a movie to the end again, its poster gets a star.
Only the Movies section counts. The collection is kept on the TV, and a movie moved or renamed on the drive keeps its poster.

## Admin page: pictures, titles and sections

With the SSD plugged into this PC, run `.\admin E`. A page opens in your browser with every video on the SSD.

- **Pictures:** each video has a Poster (tall, for the cards) and a Background (wide, for the large picture). Click a box to
  choose a picture, drop one on it, or copy a picture, point at the box and press Ctrl+V. It is cropped to fit.
- **Title, year, genres and description:** type, then click elsewhere to save. A red box wasn't saved. Separate genres
  with commas, such as `Action, Comedy`. They replace the genres from `info.json` and are used by the Movies filters and
  the roulette.
- **Section on the TV:** puts the video in Movies, TV Shows, Family or Other.
- **Hide on the TV:** leaves the video out everywhere in the app. Choose Hidden at the top of the page to find it again.
  Other apps on the TV can still see the file.
- **Undo** goes back to what the app works out by itself.

Press Ctrl+C in PowerShell when you're done, then eject the SSD.

The page only works on this PC and never goes online. Your video files are never changed, renamed or moved. Pictures are
saved in `_TVApp\pictures` and the rest in `_TVApp\library.json`, with the save before it in `library.backup.json`. If the
file is ever damaged, that copy is used. Your changes come before `info.json` and the file name. They belong to a video's
place, name and size, so moving, renaming or replacing the video means making them again.

## Remote control

| Where | Button | What it does |
|---|---|---|
| Entrance | Any button | Skip it |
| Show before a movie | Any button / Back | Skip it / Leave the movie |
| Anywhere | Left from the first item | Open the sidebar |
| Sidebar | OK or Right | Open that screen |
| Continue Watching | OK | Resume at once |
| Other titles | OK or * | Open the details, with Play, Resume and Start over |
| Any title | Play | Watch, or resume where you stopped |
| Any row | Hold an arrow | Keep moving |
| Any title | Wait a moment | Show a preview. In Continue Watching, load the video instead |
| Home screen's large title | Wait a moment | Play its clip in place of its picture, then go on to the next title. Moving between its buttons keeps the clip playing |
| Movies, TV Shows, Library | Up from the first row | Sorting and filters. OK goes to the next choice |
| Search keyboard | Instant Replay | Delete a letter |
| Home screen | Back | Go to the top, then the sidebar, then close the app |
| Other screens | Back | Go back |
| Photo grid | OK | Open the photo |
| Photo grid | Play | Start a slideshow from that photo |
| Photo | Left, Right | Previous or next photo |
| Photo | Play or OK | Start or pause the slideshow, 6 seconds per photo |
| Video | OK or Play | Pause or continue. While choosing a place, go there at once |
| Video | Left or Instant Replay, Right | Back 10 seconds, forward 30. Presses add up. Hold to go faster |
| Video | Rewind, Fast Forward | Back or forward a minute. Hold to go faster |
| Video | Down or Up | Audio, subtitles and the sleep timer |
| Roulette | OK on a filter / Spin | Change the filter / Spin the wheel. Play also spins, or plays the winner |
| Gallery | OK / Play / any other button | Open the movie shown / Music on or off / Go back |
| Collection | OK / Play | Details / Play the movie |
| New poster | Any button | Go on |
| Paused video | Wait 5 seconds | The pause screen: the title and when it would end. OK goes on; other buttons bring back the bar |
| Sleep timer warning | Any button | Keep watching and turn the timer off |
| Video | Back | Save your place and return. While choosing a place, stay where you were |

**Sleep timer:** in the Down menu, choose 30, 60 or 90 minutes. A minute before the end a notice gives you the chance to
keep watching; otherwise your place is saved and the video closes. The timer ends with the video it was set in.

**Previews** play the clip made by `.\pictures` if there is one, or else a part of the video itself, never HDR, which
could switch the TV's picture mode. They are silent, and stop as soon as you move, so the TV is free for the movie.

Roku doesn't let apps hold back the TV's screensaver, so it can interrupt a long slideshow. The TV's own settings decide
how long it waits.

Your place in each video is saved on the TV, never on the SSD. Uninstalling the app erases it.

## Checks on the PC

Run `npm install` once, then `npm test`. It validates the Roku code and tests the scanner on a pretend drive.
It also runs the real screens without drawing them, and presses remote buttons to check what gets highlighted.

## Troubleshooting

| Problem | Try |
|---|---|
| Can't reach the TV | Turn the TV on, check both devices are on the same network, and check the IP |
| Password rejected | Fix `ROKU_PASSWORD`, or repeat the remote sequence to set a new one |
| Install failure | Run `.\deploy -Logs` and look for the first error |

## Project layout

```
manifest       app name, version, icons
source/        start-up code
components/    screens
images/        icons and splash screens
videos/        the entrance clip, if you added one
sounds/        the sounds of the shows before a movie, the roulette and the collection, and the gallery's music
scripts/       deploy.ps1, make-images.ps1 (artwork), make-pictures.mjs (stills and clips), make-photos.mjs (photo copies),
               entrance.mjs and entrance-sound.mjs (entrance clip), make-sounds.mjs (sounds and music), admin.mjs (admin page), edits.mjs (its changes), names.mjs (automatic titles),
               make-test-media.mjs (test clips)
tests/         checks that run on the PC
docs/          design and milestones
```

Only `manifest`, `source`, `components`, `images`, `sounds` and `videos` are sent to the TV.

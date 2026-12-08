# Home Cinema

A private Roku app that plays movies, family videos and photos from an SSD plugged into the TV.
It is sideloaded for one family and makes no network calls.

Status: milestone 4 of 9 (player). See the
[design and milestones](docs/superpowers/specs/2026-12-07-home-cinema-design.md).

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
3. Run `.\deploy -Logs`, press * on the home screen, and work down the list.

Our own log messages never include the names of your files. Roku OS can add its own warnings that do, so check a
log before sharing it.

## How the SSD is read

- The top folder decides the tab: `Movies`, `TV Series`, `Family Videos` or `Photos`.
- Videos anywhere else are sorted by name: `S01E02` goes to TV Series; release-style names, `Title (Year)` and MKVs
  go to Movies; the rest go to Other.
- Pictures inside installed programs are ignored.
- For a movie in its own folder, add `poster.jpg` (tall, such as 600x900) and `backdrop.jpg` (wide, such as 1920x1080).
  If several movies share a folder, name each picture after its movie: `Title (Year).jpg` and `Title (Year)-backdrop.jpg`.
- An optional `info.json` beside a single movie can hold `{"title": "...", "year": 2020, "description": "..."}`.

- Subtitle files beside a video are offered in the player: `Title (Year).srt`, or with a language such as
  `Title (Year).en.srt`. Subtitles inside the video need nothing extra.

## Remote control

| Where | Button | What it does |
|---|---|---|
| Home screen | OK or Play on a title | Watch, or resume where you stopped |
| Home screen | Up from the tiles | Watch, Resume and Start over |
| Home screen | Back | Go to the tabs; from the tabs, close the app |
| Video | Play, Left, Right, Rewind, Fast Forward | Roku's normal playback controls |
| Video | Down | Audio and subtitles |
| Video | Back | Save your place and return |

Your place in each video is saved on the TV, never on the SSD. Uninstalling the app erases it.

## Checks on the PC

Run `npm install` once, then `npm test`. It validates the Roku code and tests the scanner on a pretend drive.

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
scripts/       deploy.ps1, make-images.ps1 (artwork), make-test-media.mjs (test clips)
tests/         checks that run on the PC
docs/          design and milestones
```

Only `manifest`, `source`, `components` and `images` are sent to the TV.

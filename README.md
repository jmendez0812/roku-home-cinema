# Home Cinema

A private Roku app that plays movies, family videos and photos from an SSD plugged into the TV.
It is sideloaded for one family and makes no network calls.

Status: milestone 1 of 9 (hello-world sideload). See the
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
scripts/       deploy.ps1, and make-images.ps1 to redraw the artwork
docs/          design and milestones
```

Only `manifest`, `source`, `components` and `images` are sent to the TV.

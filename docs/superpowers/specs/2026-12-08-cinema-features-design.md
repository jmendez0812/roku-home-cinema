# Cinema features

Twelve ideas from the owner, built in five rounds with a check on the TV after each. Speed comes first: nothing here may
slow down moving around or starting a movie. Editing stays on the PC.

| Round | What |
|---|---|
| 1 | MENDEZ entrance video, animated logo by time of day, remembering finished videos |
| 2 | "Before the movie": Off, Logo and sound, Countdown (four styles) or Theater doors. The movie loads behind it |
| 3 | Pause screen, sleep timer, moving home banner |
| 4 | Movie roulette, and a gallery with clock and music when nobody touches the remote |
| 5 | Collectible posters for finished movies |

## What the TV allows

- One video loads at a time. So the pre-movie shows in round 2 are animated pictures with WAV sound (`SoundEffect`), not videos.
- Apps may not replace or hold back Roku's screensaver. The gallery is a screen of the app that opens before Roku's starts.
- Genres only exist where `info.json` gives them. Roulette needs a genre box on the PC page.

## Round 1

**Approaches for the entrance.** An AI video made by the owner: the most realistic. An animation drawn on the PC: free, with exact
lettering, but stylized. The owner chose the AI video. AI tools often misspell lettering, so the app adds its own logo on top of the
dark end of the clip.

- `.\entrance "clip.mp4"` fits any clip to the screen, fades its ends and stores it as `videos/entrance.mp4` inside the app. Then it
  plays before the drive is even found.
- The entrance covers the screen at every start of the app. The library loads behind it. It replaces the text with the number of videos.
- Any button skips it. Without a clip, or if the clip fails, only the animated logo plays.
- If the library isn't ready when the show ends, the logo stays. If no drive is connected, the usual message appears.

**Logo styles**, by the TV's clock: morning (5 to 11) a sunrise along the arc, day (11 to 17) a light that switches on the letters,
evening (17 to 22) a marquee flickering on, night a slow moonrise.

**Finished videos** are kept in the TV's registry, apart from progress: the ID and when it was first finished. That is 95% watched or
played to the end, and at least two minutes long. Nothing shows this until round 5.

## Round 2

**One setting, "Before the movie"**, in Settings. OK steps through: Off, Logo and sound, Countdown: modern, Countdown: vintage
film, Countdown: luxury theater, Countdown: NOVA, Theater doors. It starts at Off, so nothing gets slower until it is chosen. The
background task that keeps progress saves it in the registry section `settings`.

**When a show plays:** only for titles in the Movies section, and only when they start from the beginning (Play on a new title,
or Start over). Resume, TV episodes, family videos and photos start at once. Any button skips the show; Back leaves the video.

**The movie loads during the show** (Roku's prebuffer). When the show ends it starts at once if it is ready. If the file can't be
loaded, the show still ends, and the usual message explains it.

**The shows** are pictures drawn by `scripts/make-images.ps1`, animated on the TV, with an original sound made by
`scripts/make-sounds.mjs` (WAV, played with `SoundEffect`). No recordings and no copied sounds.

- Logo and sound, about 5.5 s: black, the MENDEZ logo builds in the style of the hour, a blue light spreads under it, then fades.
  The sound grows from a low rumble to a warm chord that blooms when the logo is complete.
- Countdown, about 5.6 s: 5 to 1, one second each, with a hand that sweeps the ring every second.
  Modern: thin white numbers, a fine ring and a small blue light circling it, soft ticks.
  Vintage film: sepia film leader with crosshair, a dark sweeping hand, flicker and scratches, projector clatter and beeps.
  Luxury theater: gold numbers on red velvet, a gold art deco ring, a bell for each number and a warm chord at the end.
  NOVA: neon blue numbers and ring on near-black with glow, synth blips and a rising sweep.
- Theater doors, about 4.8 s: dark art deco doors with gold trim fill the screen, the latch clicks, they swing open towards you
  into blue light, then black.

My calls: Movies only (a countdown before every episode or family clip would get old); Back leaves the video instead of only
skipping, because that is what Back does everywhere else in the player.

## Round 3

**Pause screen.** After 5 seconds paused, the bar gives way to a calm screen over the frozen picture: it darkens, the title, year,
length and description appear on the left with "Ends at" the time the movie would finish, the poster (if the PC gave one) floats
gently on the right, and a soft blue light drifts slowly across. OK or Play resumes; Back leaves as usual; any other button brings
back the bar, and the screen returns after 5 more quiet seconds. It never appears while skipping or in the menu.

**Sleep timer.** A third column in the Down menu, next to Audio and Subtitles: Off, 30, 60 or 90 minutes, showing the minutes
left. One minute before the end a notice says the movie will stop, and any button cancels the timer. Otherwise the place is saved
and the player closes, back to where it was opened. The timer belongs to the video it was set in.

**Moving home banner.** When the home screen's large title is highlighted and left alone, its clip plays in place of the picture,
muted, and gives way to the picture again at the end. The clip is the one made by `.\pictures`, or else a part of the video itself, as
for card previews (never HDR). It stops as soon as the highlight leaves the banner, because the TV plays one video at a time.
It also starts when the app opens. The title doesn't change while it plays.

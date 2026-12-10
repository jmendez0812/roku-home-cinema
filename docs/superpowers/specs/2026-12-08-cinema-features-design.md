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

## Round 4

**Roulette.** A new sidebar entry, Roulette, between Library and Settings. It picks from Movies.

- Filters at the top, each a pill that OK steps through: Genre (only genres that some movie has; hidden if none), Length
  (Any, Under 1 h 30, 1 h 30 to 2 h, Over 2 h; a movie of unknown length only matches Any) and Year (Any, before 1990,
  then each decade). Under them, how many movies match, and a Spin button.
- The wheel: a large neon ring of 16 posters whose top part shows on screen, under a blue pointer. Spin turns it for about
  6 seconds, slowing to a stop. The posters stay upright. A ticking sound slows with it and ends in a chime.
- The winner is chosen before the spin, and the wheel always turns by the same amount, so the ticks match the posters going
  past. The other 15 places show random movies from the filtered list (repeats when it is short).
- Then the poster glows and grows, with the title and facts, and three buttons: Play, More Info and Spin again.
- Approaches: a slot-machine reel of posters is simpler, but the owner asked for a wheel. Posters along a circle that stays
  upright gives the wheel without sideways posters.

**Genres on the PC page.** A Genres box (comma-separated) next to the title. It replaces the genres from `info.json`. The TV
already offers genres in the Movies filters, and now the roulette's.

**Gallery.** After the TV has been left alone on the app's screens (not during a video, photos or the entrance), a full-screen
gallery of the movies' wide pictures (posters if there aren't enough, the app's own scenes if there are none) changes every
12 seconds with a slow zoom and drift and a soft fade. A large clock and the date sit at the bottom left, with the title and
year of the movie shown. OK opens that movie's details, Play turns the music on or off (remembered), any other button goes back.

- Settings gets a row, "Gallery when idle": Off, After 2 minutes (the default), After 5 minutes or After 10 minutes.
- Roku's own screensaver can't be held back, so with a shorter Roku setting it covers the gallery.
- Music: an original ambient loop made on the PC (`make-sounds.mjs`, encoded to MP3 with ffmpeg), played by an `Audio` node
  with `loop` on. It starts quiet and fades in with the gallery. No video plays while the gallery is open.

## Round 5

The owner's idea: "Earn digital poster editions when completing movies, with special frames for milestones." The owner approved
this design as proposed.

- **What counts:** a movie in the Movies section watched to 95% or to its end (the round 1 rule). Family videos and episodes
  are remembered but not collected.
- **The moment:** when a movie is collected, after the player closes, its poster flies in with "Added to your collection" and
  its number. Any button closes it, and it closes by itself after 10 seconds. Watching it again adds a star instead, shown
  in a short notice.
- **Collection** in the sidebar, between Roulette and Settings: the collected posters in the order they were earned, each
  with its number, the date and its stars, then the movies still to watch, dimmed. A line says "7 of 18 collected" and how
  many more until the next frame. OK opens a movie's details, Play plays it.
- **Frames:** posters 1, 10, 25, 50 and 100 get bronze, silver, gold, neon blue and platinum frames, with a fanfare when
  earned. Other posters get a plain neon frame and a short chime.
- **Moving files:** the registry keeps, for each finished video, when it was first finished, how many times, and a short key
  made from its file name and size. A movie that was moved or renamed on the drive keeps its poster when its key matches.
  About 33 bytes each, 300 at most, so the registry stays well under its 32 KB.

My calls: the collection reuses the library's rows and cards, so it scrolls as fast as the rest of the app. Numbers follow the
order movies were first finished, among the movies still on the drive. No previews play on the collection screen.

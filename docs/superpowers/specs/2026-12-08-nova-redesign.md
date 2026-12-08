# NOVA redesign

The app was renamed MENDEZ afterwards. NOVA was the name in the reference image.

Requested by the owner on 2026-12-08, with a written brief and a reference image. It replaces the look and the
navigation from the first design. Scanning, the library rules, saved progress and playback stay as they are.

## Direction

Ultra minimal, cinematic, slightly futuristic. The artwork is the star. Blue marks focus and state, nothing else.

| Use | Colour |
|---|---|
| Background / secondary | `#050608` / `#0A0D12` |
| Cards / sidebar | `#111722` / `#080B10` |
| Text / secondary text | `#FFFFFF` / `#9CA3AF` |
| Accent | `#00A8FF` |
| Borders | white at 8% |

## What changes

| Before | After |
|---|---|
| Panels, tabs and two side lists | Sidebar, one full-width featured banner, rows below |
| Roku's RowList and MarkupList | Our own rows, so no press is lost while a list is sliding |
| OK on a title plays it | OK opens details; Continue Watching and the Play button start at once |
| One open category at a time | Rows on Home, poster grids for Movies, TV Shows and Library |

## Components

| Component | Job |
|---|---|
| HomeScene | Receives every remote press, repeats held arrows, switches screens |
| Sidebar | Home, Search, Movies, TV Shows, Library, Settings |
| HomeView | FeaturedBanner above a RowsView |
| LibraryView | Poster grid, also a RowsView, with sorting and filters |
| SearchView, LetterBoard | Our own keyboard above matching titles |
| PreviewWindow | Silent preview over a card after resting on it for 0.7 s |
| RowsView, MediaRow, MediaCard | Rows of cards. Only cards near the screen exist, and they are reused |
| DetailsView | Full-screen backdrop, poster, facts, Play |
| PillButton | Every button, with one focused look |
| AlbumView | Grid of an album's photos. 36 tiles are reused, however many photos there are |
| PhotoViewer | Full-screen photos and slideshow. Only three photos are in memory: this one and both neighbours |
| PlayerView | Playback, skipping and the remote during a video |
| PlayerControls, TrackList | The playback bar, and a column of the audio and subtitles menu |
| SettingsView | Scan again, SSD tests |

Only one thing on screen is ever highlighted. Up and Down go to the nearest card above or below. Holding an arrow
repeats, but never jumps from the content into the sidebar.

## Stages

1. Home, sidebar, remote handling, basic library, details and settings
2. Search, sorting and filters; runtime, resolution, HDR, audio and subtitles read from the file for Details
3. Player controls in the same style
4. Artwork: the PC page adds posters and backdrops, and can take stills from the owner's own videos

Stage 2 also gained previews, requested by the owner on 2026-12-07. The TV can't save a picture from a video, so the
`pictures` command on the PC makes stills and clips. They are found by the same ID as saved progress.

In stage 3 the bar has no buttons to move between: each action has its own button on the remote. Quick presses become
one jump, because each jump makes the TV load again.

## Limits

- The TV jumps to the nearest key frame before the chosen time, so it can land some seconds early.
- The playback bar has no preview pictures yet. They would have to be made on the PC.

- The TV loads one video at a time. A preview stops before anything else loads, and Continue Watching loads the real
  video instead of a preview.
- The details screen plays the clip first and loads the movie ahead when the clip ends. Pressing Play during the clip
  works, but starts without that head start. Titles without a clip, and titles already started, load ahead at once.
- The owner's own posters, backgrounds, titles, years, descriptions and sections are added on the PC with the `admin`
  command. It can also hide videos.
- The TV can only jump within the first 2 GB of a file, which is enough for the details at the start of an MKV.

- Rows, highlights and screens change at once, without sliding or fading: the owner tested shorter and shorter
  animations and still wanted more speed. `SlideSeconds` in `source/rows.brs` brings the slide back.
- No live blur. Glass, glows and fades are pre-drawn pictures, because speed comes first.
- No constantly moving background, which would make the TV redraw the whole screen all the time.
- The app is offline, so genres, descriptions and posters only appear if they are on the SSD. Titles without artwork
  get one of six drawn landscapes.
- No profiles and no Wi-Fi symbol: the app has neither.
- "Trending" needs the internet, so Recently Added takes its place.

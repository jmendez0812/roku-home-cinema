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
| Sidebar | Home, Movies, TV Shows, Library, Settings |
| HomeView | FeaturedBanner above a RowsView |
| LibraryView | Poster grid, also a RowsView |
| RowsView, MediaRow, MediaCard | Rows of cards. Only cards near the screen exist, and they are reused |
| DetailsView | Full-screen backdrop, poster, facts, Play |
| PillButton | Every button, with one focused look |
| SettingsView | Scan again, SSD tests |

Only one thing on screen is ever highlighted. Up and Down go to the nearest card above or below. Holding an arrow
repeats, but never jumps from the content into the sidebar.

## Stages

1. Home, sidebar, remote handling, basic library, details and settings
2. Search, sorting and filters; runtime, resolution, HDR, audio and subtitles read from the file for Details
3. Player controls in the same style
4. Artwork: the PC page adds posters and backdrops, and can take stills from the owner's own videos

## Limits

- Rows, highlights and screens change at once, without sliding or fading: the owner tested shorter and shorter
  animations and still wanted more speed. `SlideSeconds` in `source/rows.brs` brings the slide back.
- No live blur. Glass, glows and fades are pre-drawn pictures, because speed comes first.
- No constantly moving background, which would make the TV redraw the whole screen all the time.
- The app is offline, so genres, descriptions and posters only appear if they are on the SSD. Titles without artwork
  get one of six drawn landscapes.
- No profiles and no Wi-Fi symbol: the app has neither.
- "Trending" needs the internet, so Recently Added takes its place.

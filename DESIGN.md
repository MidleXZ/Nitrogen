# Nitrogen design

| Rule | Check |
| --- | --- |
| Feel | A listener can find the playing track and the next action in one glance. |
| Surface | Keep pages open. Let the scene show through everywhere text allows. Frost the full-width transport and right rail. Raise popovers, then dialogs. |
| Shape | Use 8 px for small artwork, 12 for controls, 18 for covers and 24 for bars. Chips and play controls are round. |
| Colour | Blue light and jade playback on ink. Leave the pixels of every cover alone. |
| Type | Bundle Manrope. Give one title display weight and set all changing numbers with tabular figures. |
| Motion | Feedback takes 120 ms, transitions 220 ms and page changes 380 ms. Reduced motion uses still scenes and short fades. |
| Signature | Light through a dot matrix. One lattice covers the window. Scenes, cover echoes, genre prints and empty states are all light passing through it. |
| Never | No page frame, cover tint, noise under labels, orange highlights or invented release matches. |

## Tokens and layout

Use [Theme.qml](qml/Theme.qml) for shared values. The old UI used 12 px spacing 96 times, 8 px 82 times and secondary text 75 times. Keep that density within groups and give sections more air.

- Ink #07122A, deep #0B1B3A, raised #12264C, blue #3B82F6, jade #00A86B, light jade #5EEAD4 and text #EAF4FF. Blend a small amount of the listener’s tint into surfaces. Keep a dark reading floor even with the ice preset. Use 72% for secondary labels and reserve 52% for low-priority detail on dark areas.
- Display 44/48 bold, title 32/38, section 22/28, item 15/20, body 14/20 and caption 12/16. Keep lyrics at 28–32 px. Space in steps of 4, 8, 12, 16, 24, 32, 48 and 64 px.
- Use the same outer inset for title, player and content. Reserve a centered rail gutter. Add columns as the window grows. Keep text to a readable measure. Fade 24 px at scroll edges with more content. Allow space after the last item.
- Build every dialog on [Sheet.qml](qml/Sheet.qml).
- Use Solar icons: outline by default, bold (files ending in `-on`) for what is on, playing or the main action. [Act.qml](qml/Act.qml) picks the style. Give controls at least 32 px and a keyboard ring. Show tips only on unlabeled icons after 500 ms. Keep sticky controls and a bottom-center Undo within reach.
- Snap ordered 8×8 Bayer samples to device pixels. Keep movement slow around text, brightest at the open side of a composition. Pause hidden animation and reuse cached frosting. Allow interruption of every transition.

## The lattice

- `win.pitch` is the dot spacing in device pixels. Every large dotted surface starts from the window origin, so patterns line up where they meet and stay sharp at 100, 125, 150 and 200% scaling.
- [scene.frag](shaders/scene.frag) composes each background at one sample per dot. [field.frag](shaders/field.frag) turns those samples into round dots, so a full window costs little more than a thumbnail.
- [Echo.qml](qml/Echo.qml) projects the hero’s cover through the lattice beside it. The cover itself stays untouched. Dim the echo behind rows and let it fade before small text.
- [DotGlyph.qml](qml/DotGlyph.qml) redraws an icon from the set in lit dots. [StateMessage.qml](qml/StateMessage.qml) uses it for every empty or failed view, with one title, one sentence and one action.
- [Skeleton.qml](qml/Skeleton.qml) stands in for anything still loading. One band of light crosses the window through all of them: a record for songs and albums, rings for artists, plain lines for text. Give a placeholder the size of what replaces it. [Loading.qml](qml/Loading.qml) covers artwork that takes longer than 60 ms and dissolves in dither order. Never use a spinner.
- [Spectrum.qml](qml/Spectrum.qml) mirrors the bands around the play controls, lets peaks fall and rests on a quiet curve.
- [Wordmark.qml](qml/Wordmark.qml) sets the name of the app, the clock of the idle screen and the Recap total in round dots from blue through light jade to jade. The title bar draws [word.png](icons/logo/word.png), one pixel for each dot, at two device pixels a dot. Keep it small. It signs the window and never competes with a page title. [Intro.qml](qml/Intro.qml) gathers the same word from loose dots and docks it in the title bar.
- [HeartCovers.qml](qml/HeartCovers.qml) opens Liked Songs with a heart made of the listener’s own covers, filled from the middle. One beat moves the covers and sends light through the dots behind them, away from the title. Only this page uses a 64/72 title.
- Animate with dots that belong to what they sit on: rings leave the play button on strong beats, covers dissolve in dither order, a heart breaks into its dots and a wave crosses the window between pages.
- [Visualizer.qml](qml/Visualizer.qml) gives the music the whole window. Its controls leave after three seconds without a touch.
- [Share.qml](qml/Share.qml) builds pictures at 1080×1350 from the same parts: the cover in dots, one large thing to read and the name of the app. Keep them to one message.
- The Album art scene uses the echo at full window size and forms over six seconds. Now Playing already has its own echo, so the scene steps aside there.
- Each page dims the scene to suit its reading load. Set the level in [Main.qml](qml/Main.qml).

## Baseline review and direction

| Screen | Problem in the running app | Direction |
| --- | --- | --- |
| Window and mini player | Title controls are tiny. The rail hangs from the player. Paused bars disappear into a dotted floor. | Center the rail, expand search on focus and let a resting spectrum hold the song area together. |
| Home | A vertical slab of dither cuts into the lead artwork. The same recommendation appears twice. Every shelf has the same pace. | Pair an untouched cover with its own echo in dots. Follow with quick returns, recommendations, saved stacks, a heart strip, genre prints, editorial discoveries and compact history. |
| Library | Two identical release covers stand for different playlists. Grid and list selection is faint. | Give likes a heart print, playlists a mosaic and albums a saved fraction. Keep the active view obvious. |
| Album | The back row is empty until scroll. Every track repeats the same artwork and commands. | Put actions beside a large sleeve. Keep the collapse controls sticky and number the tracks. Open saved selections first and unfold verified release order on request. |
| Playlist and Liked Songs | Small text headers leave a lot of unused space. | Carry their artwork into a shared collection header and keep reorder controls contextual. |
| Queue, artist and genre | Repeated play buttons compete with one flat wall of actions. | Use one row pattern with current playback, persistent saved states and contextual actions. |
| Search | A boxed first result repeats its label. Finding an album means scrolling past every song. | Use an open spotlight, result filters, predictable keyboard paths and a query-aware suggestions menu. |
| Now Playing and Lyrics | Two separate lyric routes compete. Manual scrolling immediately resets. | Merge them into one listening view with tabs, the cover’s echo behind the open side, temporary manual reading, a return action and an idle focus mode. |
| Settings | Custom colour controls occupied an extra row, the bottom names fell below the fold and a cover sampler lived at the window origin. | Lead with a panorama of the live scene. Put Appearance, Background, Motion, Playback, Sound, Desktop and Library in tabs. Use one colour row that ends in a custom swatch with its own picker, sliders with values and reset, and a named gallery of all fifteen scenes. |
| Background scenes | Each scene was a variation of the same glow. | Fifteen composed scenes with their own subject, depth and motion: Sunrise, Horizon, Beam, Band, Sun, Aurora, Tide, Dunes, Orbit, Ripple, Constellation, Rain, Ridgeline, Nebula and Bloom. |

## Guardrails

Keep anything that reaches outside the window off until the listener turns it on. The tray icon is the one exception. Never show YouTube's own player. It only carries sound.

Keep preview captures isolated from the listener’s library. Check 1000×700 and 1920×1080 after each phase, then 1280×860 and 2560×1440. Inspect consecutive motion frames and exercise real album selection, expansion and return. Unverified tracks stay separate with a reason. Likes and playlists remain independent of Alb.

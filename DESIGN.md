# Nitrogen design

| Rule | Check |
| --- | --- |
| Feel | Search results, the queue and transport controls are easy to scan while music plays. |
| Surface | Three levels: live dither background under a soft shade, frosted glass panels and raised cards. Page content sits directly on the background with no page panel; cards, the search bar, the player capsule and the right rail remain surfaces. Panels and cards use soft shadows and no straight top highlight line. |
| Shape | 24 px panels, 16 px cards, 12 px buttons and full pills for chips. Nested corners stay concentric (24 − 8 = 16, 16 − 4 = 12). |
| Colour | Blue and jade on deep navy. Cover art never colours the interface orange or muddy; at most a faint blue-jade glow sits behind the Now Playing cover. |
| Type | One bundled family, Manrope. 32 px bold page titles, 22 px section titles, 14 px body, tabular digits for times. |
| Motion | 150 ms hover, 250–350 ms page slide and fade. Springy presses, shared-element cover flights, staggered card entrance, sliding rail and tab highlights, play/pause morph, heart pop and Undo toasts. Only transform and opacity animate. Reduced motion turns movement off. |
| Signature | A live 32-band blue-to-jade spectrum and a choice of 15 live dither backgrounds. |
| Never | Keep active dither behind the panels and keep a visible keyboard focus ring on every control. |

## Tokens

All values live in `qml/Theme.qml`; pages do not hardcode them.

| Role | Value |
| --- | --- |
| Background navy | `#0B1B3A` |
| Interaction blue | `#3B82F6` (primary buttons `#2563CF` for AA contrast) |
| Playback jade | `#00A86B` |
| Spectrum highlight | `#5EEAD4` |
| Primary text | `#EAF4FF` |
| Muted text | `#B7CBE1` |
| Spacing | 4, 8, 12, 16, 24, 32, 48 px |
| Radius | 24 panels, 16 cards, 12 buttons, full pills for chips |
| Shadows | 36 px blur, 12 px lift on panels; 20 px blur, 8 px lift on cards |
| Motion | 150 ms hover, 300 ms pages, 420 ms slow colour blends |

Keep token values in `Theme.qml`. Give desktop controls a minimum 32 px target, hover, pressed, focused and disabled states, and accessible names for icon-only actions. Use text or icons alongside colour to show selection and playback state. Give long track names an ellipsis and expose the full title in a tooltip. Text must meet WCAG AA on every background; primary buttons use the deeper blue so bold labels clear 4.5:1. Keyboard focus reaches the player cover, recently played tiles, genre tiles and library rows, and Space activates the focused control instead of toggling playback. Custom window edges resize the frameless window from every side and corner.

## Player

The title bar is about 40 px tall with the small logo and name on the left, search in the true centre of the window and window buttons on the right. Search is 30 px tall, at most 420 px wide, fully rounded, with a 16 px icon and 13 px text; it narrows before touching the logo or window buttons, and a 30 px settings button sits just to its right. Only empty title bar space drags the window, double-clicks to maximize or snaps on Windows; search and settings stay clickable. Suggestions drop below the title bar, above the player and pages, and Ctrl+K / Ctrl+F focus search.

The player is a floating capsule about 80 px tall that spans the window between the side gaps, aligned with the page and rail, with three aligned columns: cover, title, artist and a blue-to-jade spectrum on the left; transport, seek bar and time on the centre; like, Alb, mini player, lyrics, queue and volume on the right, with volume on the same line as the seek bar. All controls keep click targets of at least 32 px and nothing overlaps or gets cut off at 1000×700. The seek bar thickens on hover and shows a time bubble while hovering or dragging. Clicking the cover expands it into Now Playing. The mini player is a small always-on-top window mirroring playback. Starting a single song fills the queue from its saved album, likes, other saved albums, recents and current search results so Next and Shuffle keep going; the playing queue row shows Pause.

Backgrounds keep their own character: Band is a wide horizontal ribbon with woven vertical stripes and a companion line, while Sunrise and Horizon use a bold sun, sky and reflection, or cloud bands and bright water shimmer.

## Home

Home opens with a time-of-day greeting and a large hero card for the top recommendation: big artwork with a dithered fade, the title, artist, album and a short reason line, plus Play, Alb and queue actions. Below it sit compact recently played tiles, three horizontal shelves (Songs you may like, Your Alb's, Liked Songs) with drag, wheel, trackpad and arrow scrolling and faded edges, a bento grid of music genres with their own blue and jade dot-pattern art, and larger Hidden Gems editorial cards with a short reason line drawn from real data. Like, Alb, add and play actions appear on hover or keyboard focus only so the resting view stays clean; the play control rises over the cover.

## Now Playing

Now Playing pairs a large rounded cover on the left, with the title, artist, album and track actions directly beneath it, and a Lyrics and Queue tab on the right. Lyrics are large, left-aligned and unbordered: the active line is bright and larger, the others are dimmed, the view follows playback and clicking a line seeks to it. The Queue tab lists the full queue with the playing row marked by animated bars and a pause control. There is a single seek bar in the player capsule and no separate Lyrics button.

## Search

Ctrl+K or Ctrl+F focuses the search bar and opens a suggestion panel beneath it. The panel lists recent searches (kept across sessions, with a Clear action) and live suggestions grouped by kind — song, artist and album — derived from the current results. Up and Down move the highlight, Enter opens the highlighted item or runs the search, and Esc closes the panel. The results page keeps its header fixed and shows a top result card, then Songs, Artists and Albums sections. Loading shows a skeleton, a failed search offers Retry, and no matches offer Search again. The typed query is preserved through loading, empty and error states.

## Library and albums

The Library keeps its title and controls fixed above the scrollable sections: filter chips for All, Playlists, Alb's and Liked, a sort menu (custom order, name, artist, most songs) and a grid/list view toggle. Grid cards reveal their actions on hover or keyboard focus and the cover play control rises on hover. The album page opens with a large header — big cover, title, artist and saved count — that shrinks and fades as the list scrolls, while a compact title fades in on the fixed top bar beside a clear Show all songs button that switches to Saved songs once expanded.

## Content states

Preserve search text through loading and errors. Show a lyric skeleton while lyrics are being looked up, and keep retry available only when lyrics are actually unavailable. Give an empty queue or library a direct route back to search. Allow retry after a network failure. Keep library, likes and playlists distinct in both navigation and track actions. Keep the player available while browsing search results, recommendations and genres. Keep page headers fixed and fade scrolling content out at the top and bottom before it reaches the player bar, with no hard box behind the page. Like, Alb and queue actions show a toast with Undo. The full Queue page offers Clear queue, and Undo restores the queue, current track position and playback state.

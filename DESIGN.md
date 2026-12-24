# Nitrogen design

| Rule | Check |
| --- | --- |
| Feel | Search results, the queue and transport controls are easy to scan while music plays. |
| Surface | Three levels: live dither background, frosted glass panels and raised cards. Panels use a soft blur, a wide soft shadow and a 1 px light top edge instead of hard borders. |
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

Keep token values in `Theme.qml`. Give desktop controls a minimum 32 px target, hover, pressed, focused and disabled states, and accessible names for icon-only actions. Use text or icons alongside colour to show selection and playback state. Give long track names an ellipsis and expose the full title in a tooltip. Text must meet WCAG AA on every background; primary buttons use the deeper blue so bold labels clear 4.5:1.

## Player

The player is a floating capsule with three aligned columns: cover, title, artist and a blue-to-jade spectrum on the left; transport, seek bar and time on the centre; like, Alb, mini player, lyrics, queue and volume on the right, with volume on the same line as the seek bar. The seek bar thickens on hover and shows a time bubble while hovering or dragging. Clicking the cover expands it into Now Playing. The mini player is a small always-on-top window mirroring playback.

## Content states

Preserve search text through loading and errors. Give an empty queue or library a direct route back to search. Allow retry after a network failure. Keep library, likes and playlists distinct in both navigation and track actions. Keep the player available while browsing search results, recommendations and genres. Keep page headers fixed and fade the top and bottom scroll edges so content never looks cut off. Like, Alb and queue actions show a toast with Undo.

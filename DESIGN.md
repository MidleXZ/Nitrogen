# Nitrogen design

| Rule | Check |
| --- | --- |
| Feel | Search results, the queue and transport controls are easy to scan while music plays. |
| Surface | Float dark translucent panels above a blue-jade background. Keep primary text over stable fills. |
| Shape | Use an 18 px radius on panels and round the play control and slider thumbs. |
| Colour | Use ice for text, blue for navigation and interaction, jade for playback and spectrum accents, and the sampled cover colours for the accent and Now Playing wash. |
| Type | Use the platform sans-serif at 12, 14, 16, 20 and 28 px. Use tabular digits for times. |
| Motion | Slide and fade pages for 300 ms with ease-out. Springy buttons, a sliding rail highlight, an expanding cover, a heart pop on like and smooth cover-colour crossfades between songs. Reduced motion removes all of it and keeps a static background. |
| Signature | A live 32-band spectrum and a choice of 15 live dither backgrounds. |
| Never | Keep active dither behind the panels and retain a visible keyboard focus ring on every control. |

## Tokens

| Role | Value |
| --- | --- |
| Background navy | `#0B1B3A` |
| Interaction blue | `#3B82F6` |
| Playback jade | `#00A86B` |
| Spectrum highlight | `#5EEAD4` |
| Primary text | `#EAF4FF` |
| Spacing | 4, 8, 12, 16, 24 and 32 px |
| Panel radius | 18 px |
| Panel transition | 300 ms, ease-out |

Keep token values in the QML theme. Give desktop controls a minimum 32 px target, a visible keyboard focus state and accessible names for icon-only actions. Use text or icons alongside colour to show selection and playback state. Give long track names an ellipsis and expose the full title in a tooltip.

## Content states

Preserve search text through loading and errors. Give an empty queue or library a direct route back to search. Allow retry after a network failure. Keep library, likes and playlists distinct in both navigation and track actions. Keep the player available while browsing search results, recommendations and genres.

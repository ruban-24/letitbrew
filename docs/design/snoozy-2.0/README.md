# Snoozy 2.0 design references

The approved designs for the Snoozy rebrand. When a change says "match the
mockups", it means these files. The hosted mockup page is private, so this copy
is the reference.

## Masters

| File | What it is |
| --- | --- |
| `snoozy-logo-night-1024.png` | Logo and app icon master: the 3D Night sky Nightcap (asleep, with stars and a moon on navy), 1024 px on white. |
| `snoozy-logo-night-1024-transparent.png` | The same render cut out on a transparent background. The app icon is built from this file. |
| `dmg-background-night-1320x800.png` | Night sky art for the install window, without text or arrow. `scripts/assets/render-dmg-background.swift` composites the arrow and caption onto it to make the 2× install-window background. |

## Mockup page (`mockups/`)

Open `mockups/index.html` in a browser. It shows every approved surface at real
size, light beside dark: the robots, the app icon options, the menu, the notch,
the Welcome flow, phone alerts, the Appearance picker and the install window.
The robots and UI on the page are drawn in code. The images are:

| File | What it is |
| --- | --- |
| `index.html` | The mockup page. |
| `logo-night.png` | The chosen Night sky logo at 256 px, used in the page's Dock, header and install-window previews. |
| `logo-1-night.jpg` … `logo-6-graphite.jpg` | The six 3D logo candidates (Night sky, Violet, Sunrise, Night light, Cream, Graphite). Night sky was chosen. |
| `a-night.jpg`, `b-sunrise.jpg`, `c-butter.jpg`, `d-graphite.jpg` | Earlier app-icon renders in four colourways, shown under "Rendered with Codex". |
| `dmg-night.jpg` | The chosen Night sky install-window art, as previewed on the page. |
| `dmg-bedtime.jpg` | The illustrated install-window option that was not chosen. |
| `claude.png`, `codex.png`, `cursor.png`, `gemini.png` | 48 px agent logos used in the page's menu and Welcome flow rows. |
| `1-tvbot.png` … `6-bearbot.png` | Early character sheets (TV-head, Capsule, Cat-bot, Nightcap, Orb, Bear-bot) in a few poses. Not shown on the page; they informed the four code-drawn robots. |

## Codex renders (`codex-renders/`)

Full-resolution originals from the Codex image tool, behind the page's JPEGs.

| File | What it is |
| --- | --- |
| `1-night.png` | Night sky logo, 1024 px. Same image as `snoozy-logo-night-1024.png`. |
| `1-night-cutout.png` | Night sky logo, transparent. Same image as `snoozy-logo-night-1024-transparent.png`. |
| `2-violet.png` … `6-graphite.png` | The other five logo candidates, 1024 px. |
| `a-night.png`, `b-sunrise.png`, `c-butter.png`, `d-graphite.png` | The four earlier app-icon colourways, 1024 px. |
| `dmg-night.png` | Night sky install-window art, 1320 × 800. Same image as `dmg-background-night-1320x800.png`. |
| `dmg-bedtime.png` | The illustrated install-window art that was not chosen, 1320 × 800. |

## App icon

`Sources/LetItBrewApp/Assets.xcassets/AppIcon.appiconset` is built from
`snoozy-logo-night-1024-transparent.png`. The 64 px and larger files are straight
resizes. The full scene is mush at 16 and 32 px, so those three files (16 pt
@1x and @2x, 32 pt @1x) use a simplified version of the same render: zoomed in
on the head and hat, inside the same tile shape.
The files keep their `letitbrew-*.png` names until the README that links one is updated.

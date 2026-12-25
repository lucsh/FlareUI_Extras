# FlareUI Extras

<img src="docs/icon.png" width="128" alt="A blue gem in a gold ring">

An addon for World of Warcraft: Forever that builds on [FlareUI](https://github.com/malkkav/FlareUI), which it needs.

Adds three Frame Styles to FlareUI's settings. FlareUI still fills, colours and lays out the frames.
- **Runic**: gold ring and health bar, stone power bar and a gem. Its art is included (`Runic/`).
- **Gemstone**: Runic without a power bar. Your portrait is a big gem that fills with your power; other
  frames keep the portrait and get a small gem.
- **Azerite**: AzeriteUI's look. Needs `AzeriteUI6` or `TSFrames` in `Interface/AddOns` (it can stay
  disabled): AzeriteUI's licence forbids sharing its art, so none is included here.

Also adds an **Auto Fade** page to FlareUI's settings: pick what fades while you are out of combat with no
target. FlareUI's own fader does it; its Edit Mode choices are kept and come back when Auto Fade is off.
The idea is from the addon Conceal; none of its code is used.

## Install
Copy this folder to `Interface/AddOns/FlareUI_Extras` (a GitHub download is called `FlareUI_Extras-main`: rename it), restart the game, pick the style under Frame Style
in FlareUI's Unit Frames settings and reload. `/fuix crystal` swaps Azerite's mana orb for a crystal.

## Good to know
- All three share FlareUI Style's saved setup (sizes, texts, positions).
- Raid frames keep FlareUI's look, and its first-run tour still shows three styles.
- Runic's gem shows your power; combo points for rogues, and for druids with energy. Gemstone shows both.

## Work on it
- `python3 tools/art.py <folder with 1.jpeg ... 10.jpeg>` cuts Runic's art again, and `python3 tools/icon.py` makes the icon from it (both need `Pillow`).
- `python3 tests/run.py <FlareUI git clone>` runs the tests (needs `lupa`).

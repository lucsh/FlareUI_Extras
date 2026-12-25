# FlareUI Extras

<img src="docs/icon.png" width="128" alt="A blue gem in a gold ring">

An addon for World of Warcraft: Forever that builds on [FlareUI](https://github.com/malkkav/FlareUI), which it needs.

Adds two Frame Styles to FlareUI's settings. FlareUI still fills, colours and lays out the frames.
- **Runic**: gold ring and health bar, stone power bar and a gem. Its art is included (`Runic/`).
- **Gemstone**: Runic without a power bar. Your portrait is a big gem that fills with your power; other
  frames keep the portrait and get a small gem.
- The target frame has no gem in either style, so Gemstone shows no power for your target.

**Gem Combo Points** (FlareUI's Nameplates page, beside Combo Points; off until you tick it) draws the combo
points on nameplates as small gems in stone frames, only the ones you have.

**Pull Distance** (FlareUI's Nameplates page, Threat & Icons tab; off until you pick when) shows, beside enemies
that haven't noticed you, about how many yards you can still go before they attack. It is an estimate from its level
and yours, in steps of 5 yards: the game doesn't tell addons the exact distance to an enemy.

Also adds an **Auto Fade** page to FlareUI's settings: pick what fades while you are out of combat with no
target. FlareUI's own fader does it; its Edit Mode choices are kept and come back when Auto Fade is off.
The idea is from the addon Conceal; none of its code is used.

## Install
Copy this folder to `Interface/AddOns/FlareUI_Extras` (a GitHub download is called `FlareUI_Extras-main`: rename it), restart the game, pick the style under Frame Style
in FlareUI's Unit Frames settings and reload.

## Good to know
- Both styles share FlareUI Style's saved setup (sizes, texts, positions).
- Raid frames keep FlareUI's look, and its first-run tour still shows three styles.
- Runic's gem shows your power; combo points for rogues, and for druids with energy. Gemstone shows both.

## Work on it
- `python3 tools/art.py <folder with 1.jpeg ... 10.jpeg>` cuts Runic's art again, and `python3 tools/icon.py` makes the icon from it (both need `Pillow`).
- `python3 tests/run.py <FlareUI git clone>` runs the tests (needs `lupa`).

## Licence
The code is under the [MIT licence](LICENSE).

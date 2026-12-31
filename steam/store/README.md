# Steam store art — Runemoire (formerly Grimoire)

Version 0.9.6: same layout as before, every game scene captured again with the new body light and foot shadows.

The capsules, the hero and the background come from `tools/store_caps.py`; the screenshots come from `tools/shot_store.lua`. Don't edit the PNGs by hand: change the script and run it again.

| File | Size | Steamworks field |
|---|---|---|
| `header_capsule_920x430.png` | 920×430 | Store Assets → **Header Capsule** |
| `small_capsule_462x174.png` | 462×174 | Store Assets → **Small Capsule** |
| `main_capsule_1232x706.png` | 1232×706 | Store Assets → **Main Capsule** |
| `vertical_capsule_748x896.png` | 748×896 | Store Assets → **Vertical Capsule** |
| `page_background_1438x810.png` | 1438×810 | Store Assets → **Page Background** (optional) |
| `library_capsule_600x900.png` | 600×900 | Library Assets → **Library Capsule** |
| `library_header_920x430.png` | 920×430 | Library Assets → **Library Header** |
| `library_hero_3840x1240.png` | 3840×1240 | Library Assets → **Library Hero** (no text; Steam places the logo over it) |
| `library_logo_1280x720.png` | 1280×720, transparent | Library Assets → **Library Logo** (in the logo editor, position it bottom-left over the hero) |
| `community_icon_184x184.png` | 184×184 | Community → **Community Icon** |
| `screenshots/en/*.png`, `screenshots/pt_BR/*.png` | 1920×1080 | Store Assets → **Screenshots** (one set per language) |

Each file is well under Steam's size limits. The largest is the hero at about 3 MB.

## How the art is made

- **Scene of every capsule:** the game's own world, rendered by the engine with no HUD (`tools/screenshot_loja_base.lua`). The portrait capsules are rendered wide and then cropped in the middle.
- **Boss in the foreground:** drawn by the game itself inside that scene (`LOJA_HERO`), with the 0.9.6 body light, its aura and its foot shadow. It is not a pasted sprite and has no tint added afterwards. The library hero has no boss.
- **Logo "RUNEMOIRE":** drawn pixel by pixel from the game font's native 8px glyphs (`assets/fonts/pixel.ttf`). Each glyph is stretched 3:2 vertically, then gets a gold metal bevel (the UI's aged gold), a double ink and dried-blood outline and a drop shadow, and is scaled up by a whole number. No vector text and no smoothing. The small capsule is composed at 2x and reduced by nearest neighbour, so the logo stays readable at its real size.
- **Community icon:** the logo's initial "R" over the UI's wax seal (`assets/sprites/ui/seal_common.png`).
- There are no review quotes, awards or extra text anywhere, as Steam's rules require.

## Screenshots (captured from the real game, 1920×1080)

1. Road fork
2. Act map
3. Card collection
4. Road battle
5. Shop
6. Class selection
7. Main menu
8. Fire boss

All eight come from `tools/shot_store.lua`, which plays the game to each scene and shoots it through the real `love.draw`: CRT on ("normal" level, default tube), with its border and curvature, and shadows on the ground. It runs headless with its own save, in the language set by `TOOL_LOCALE`. Clean frames: no cursor, toasts, tutorial tips or cheat tab, and no drifting mist or smoke patches in the boss room.

## Regenerating

```bash
python tools/store_caps.py capture   # renders the scenes with the boss (about 1 min in all)
python tools/store_caps.py build     # composes capsules, hero, logo and icon
```

`CAPS_OUT` picks another output folder.

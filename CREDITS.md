# ShadowShift credits and asset provenance

## Pixel art

Selected characters and dungeon art by **CraftPix** from the user's local library:

- `D:/Game Assets/2D Assets/CraftPixLibrary/packs/free-top-down-roguelike-game-kit-pixel-art/`
- `D:/Game Assets/2D Assets/CraftPixLibrary/packs/free-2d-top-down-pixel-dungeon-asset-pack/`

Manor art pass (characters and Blackglass Manor visuals), imported by `tools/prepare_manor_art.py`:

- `nobles-manor-pixel-top-down-tileset-asset-pack` — floors, walls, props, fountain, gargoyle
- `free-swordsman-1-3-level-pixel-top-down-sprite-character-pack` — guards (level 3)
- `archer-1-3-level-pixel-top-down-sprite-character` — watchmen (level 2)
- `king-and-queen-pixel-art-character-sprite-pack` — Lord Oswald (the King, halved and given hurt/death frames by `tools/import_king.py`)

- `simplified-medieval-gothic-pixel-font-for-video-games` — `Simplified Gothic` font file (no longer used in the UI)

## Fonts

[Cinzel](https://github.com/NDISCOVER/Cinzel) Bold by The Cinzel Project Authors, SIL Open Font License 1.1 (`game/assets/licenses/cinzel-OFL.txt`): titles, buttons, headings and speaker names.

Menu, intro-card and dialogue-bar patterns adapted from the user's own Dead Man's Switch project; its Pixolde font is not used here.

The current build no longer uses any art from the two earlier packs above; doors are custom-drawn. Their files remain in `game/assets/` but are unreferenced.

Original bundled license files are retained under `game/assets/licenses/`. They point to [CraftPix file licenses](https://craftpix.net/file-licenses/). `game/assets/manifest.json` records the exact archive member and SHA-256 of each extracted file. The assets are used in the game rather than redistributed as a standalone asset pack.

## Design and code assistance

Original ShadowShift GDD supplied by the user. Hybrid combat amendments approved in `docs/superpowers/specs/2026-11-23-shadowshift-hybrid-design.md`.

Godot code and project assembly assisted by Codex and Claude Code. Local Qwen summarized the GDD.

## Engine

Made with [Godot Engine](https://godotengine.org/), MIT license. Engine third-party notices accompany exported builds where required.

## Player character

The assassin (Ruby Azazel) is the user's own character design, generated as pixel art with [PixelLab](https://pixellab.ai) (character `307c6325-822c-4f57-af48-c82906f8aec8`: pro rotations; idle, walk, hurt and death templates; custom dagger-slash animation) and converted to game strips by `tools/import_pixellab_character.py`.

The shadow dash icon (`game/assets/ui/dash_icon.png`) was generated with PixelLab in the game's UI palette. Player animations were regenerated in PixelLab's skeleton mode; the import script builds the idle from the still pose and snaps every frame to its colours so the face stays consistent.

## Cover art

The cover and title-screen art (`press/cover_art_main.png`, `game/assets/ui/cover_art.png`) was created and designed by the developer. `tools/make_cover.py` adds the title lettering for the itch.io cover.

## Pixel effects

Five effect atlases exported from the user's `D:/Pixelfx` checkout (Patch Pixel / pixelfx): sword slash, poof recolored for shifting, bullet impact, shadow flames and torch. Source ids, recolor options and local inspection sheets are recorded in `game/assets/fx/manifest.json`. The MIT license and upstream notices, including Hugo Duprez / Sprite Fusion attribution for adapted effects, are retained in `game/assets/licenses/pixelfx-LICENSE` and `pixelfx-NOTICE.md`. Stock actors are excluded from the exported atlases. Game playback deliberately accelerates some cosmetic effects to match the approved combat timing; gameplay hitboxes remain independent.

## Music

The looping background track (`game/assets/music/stealth.ogg`) is `Stealth.mp3` from the developer's music library (`D:/Game Assets/Music/`), re-encoded to Ogg Vorbis. It plays through `game/core/music.gd` and carries on across restarts.

## Sound and custom drawing

The nine short sound cues are original deterministic synthesis created for this project with `tools/make_audio.py`. (Its sixteen-second ambient pad, `ambience.wav`, is no longer played.) UI, landmark shapes, shadow rings, danger indicators and map composition are custom code-assisted work.

# ShadowShift

Made for the Game Off 2026 game jam (theme: Shift).

A complete, replayable top-down stealth and one-hit sword mission in Blackglass Manor. Slip in through the kitchen garden and servants' hall, ride guards' shadows, extinguish the study lamp and assassinate Lord Oswald, the target marked with a red arrow. Detection starts combat and a timed escape alarm.

## Play

Download the Windows and web builds from [GitHub Releases](https://github.com/KaneDoan/Shadow-Shifter/releases/latest). See the [changelog](CHANGELOG.md) for what's new.

Windows: open `builds/windows/ShadowShift.exe`. The executable includes the game data. No Godot installation is needed.

Web: run `python -m http.server 8765 --directory builds/web` from this folder and visit `http://localhost:8765`. Serve the files over HTTP; opening index.html directly will not work. The single-threaded build does not require cross-origin isolation headers.

Source: import `game/project.godot` in Godot 4.7, then press F6 on main.tscn or F5.

## Controls

| Input | Action |
|---|---|
| WASD / arrows | Move while physical, in 8 directions (hold two keys for diagonals) |
| Mouse | Aim; the arrow at the assassin's feet shows where she faces and strikes |
| Shift + left click | Shadow dash to a shadow with bright brackets (2 s cooldown, shown top right) |
| E | Emerge, interact with the lamp or unlock the gate with its key |
| Left click / Space | Sword strike; assassinate the enemy whose shadow you ride |
| R | Restart immediately |
| Esc | Pause / resume |
| F1 | Controls and rules |
| M | Mute / unmute (sound and music) |

Purple rings mark shadows. Bright brackets show where you can dash, and dim brackets show reachable shadows while the dash recharges. Walls and closed doors block shifts. Hidden riders are safe. Exposed characters die from one valid hit. Watch enemy wind-ups, emerge behind them and strike. The gatekeeper carries a key if you choose a lethal approach. Dead route carriers have alternate walking paths. Ranked results distinguish Ghost, Silent Blade and Messy Success; best times save locally.

## Story and dialogue

`game/data/dialogue.json` holds the intro cards (shown once per session after Start) and three short cutscenes: `mission_start`, `study` (reaching Lord Oswald unseen) and `alarm` (Oswald orders the guards to attack as he flees; your reply is dropped if you already said it in the study). A cutscene plays once per run and freezes play, so neither you nor the guards move until it ends. Click, Space or Enter advances a line and Esc skips. Triggers live in `game/ui/game_ui.gd`.

## Verify and rebuild

From this folder, using the installed engine:

```powershell
& D:/Godot/Godot_v4.7-stable_win64_console.exe --headless --path game --script tests/test_runner.gd -- --suite=all
& D:/Godot/Godot_v4.7-stable_win64_console.exe --headless --path game --export-release 'Windows Desktop'
& D:/Godot/Godot_v4.7-stable_win64_console.exe --headless --path game --export-release Web
```

For a visual start-to-finish run (title, intro, cutscenes, ghost route, win, pause, both failure endings) with a screenshot per stage, run windowed: `& D:/Godot/Godot_v4.7-stable_win64_console.exe --path game --script tests/playtest.gd -- --out=<folder>`.

The 159 checks exercise geometry, real physics, dash markers, riding/emergence, combat, alarm, complete ghost/key routes, reset, pause, hit-stop, keyboard/mouse delivery and guard navigation. Test saves are isolated from player progress.

Windows release was launch-tested and rendered on the local NVIDIA GPU. Web release was tested in headless Chrome with actual canvas mouse/keyboard events. Captures are in `captures/`. The unavailable native desktop-control pipe prevented automated testing of OS window focus; engine input and browser input were tested instead. Mobile/touch and gamepads are outside this prototype's scope.

See `CREDITS.md` for assets and licenses and `docs/IMPLEMENTATION.md` for design decisions. Original Word design document is preserved.

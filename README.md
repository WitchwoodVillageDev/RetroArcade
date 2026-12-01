# Retro Arcade

Nineteen small retro games made with Godot 4.6, each its own project in this folder, plus `Rustwake/`, the side-scrolling shooter that came first, and a launcher for all twenty. All art is from PixelLab: sprites from Pixen, seamless tiles from Tiles Pro, and the shared pixel font from its font tool. Sound and music are chiptune, synthesised in code.

Open any game folder in Godot 4.6 (or run `godot --path <Game>`) and press Play. Every game can be played with mouse and keyboard or with a controller.

## Launcher

`Launcher/` is a menu of all nineteen games plus Rustwake. Open it in Godot and press Play (or run `godot --path Launcher`), then pick a game with the mouse, arrows or stick and click, Space or A to start it. Each game opens in its own window; the launcher stays open behind it. Esc or B quits.

It finds the games by relative path, in the folders beside it (Rustwake included). It starts them with the same Godot it is running in. Thumbnails are in `Launcher/assets/thumbs/` (`<Game>.png` for the preview, `<Game>_small.png` for the grid); the list of games, genres and blurbs is `GAMES` in `Launcher/main.gd`.

## Windows executables

The executables aren't in the repository (about 2 GB): download them from the [Releases page](https://github.com/WitchwoodVillageDev/RetroArcade/releases), or build them with the command below. `Export/` holds everything built for Windows: `Retro Arcade.exe` (the launcher) and one `<Game>.exe` per game, Rustwake included. Each is a single file with its data embedded, about 105 MB, almost all of it the Godot engine. Keep them in one folder: the exported launcher starts the game `.exe` files beside it. Any game `.exe` also runs on its own.

To rebuild: `python _kit/export_all.py` (all of them) or `python _kit/export_all.py Hopscale Launcher` (some). It adds a "Windows Desktop" preset (`export_presets.cfg`, ignored by git) to any project without one, and needs the Godot 4.6.1 export templates installed.

Each `.exe` has its own icon, cut from its launcher thumbnail (the launcher's is a 2x2 of four games). `python _kit/make_icons.py` rebuilds them into `_kit/icons/<Game>.ico`; the crop for each game is `CROPS` in that script. The export presets point at those files by absolute path, so after moving the `RetroArcade` folder, run `export_all.py` again (it rewrites the path).

## The games

| Game | Genre | Goal |
| --- | --- | --- |
| Hopscale | Platformer | Cross four generated stages, stomp slimes and bats, reach the flag |
| Cryptdelver | Dungeon crawler | Clear rooms, find the stairs, beat the demon lord on floor 3 |
| Gemfall | Match-three puzzle | Reach each level's goal score before your moves run out |
| TurboDust | Top-down racer | Win a three-lap race against three rivals |
| OrbitSmash | Brick breaker | Clear five sectors; catch capsules for power-ups |
| StarfieldSiege | Fixed shooter | Hold off endless alien waves behind crumbling bunkers |
| BastionPath | Tower defence | Survive fifteen waves with arrow, cannon and frost towers |
| SerpentGarden | Snake | Grow as long as you can; golden apples are worth five |
| RockDrift | Asteroid shooter | Split rocks down to dust in a wrap-around field; dodge saucers |
| NeonPit | Twin-stick shooter | Survive endless swarms; quick kills raise the multiplier |
| IronFists | Fighting | Beat three rivals, best of three rounds each |
| RooftopDash | Endless runner | Run, double-jump and slide across the rooftops |
| SapperField | Mine sweeper | Clear three minefields |
| EmberQuest | Turn-based RPG | Lead three heroes through five battles to the dragon |
| CrateKeeper | Crate pushing | Solve ten warehouses (each checked solvable) |
| HopAcross | Road and river crossing | Fill all five lily-pad homes, level after level |
| GlowMaze | Maze chase | Eat every dot while four lantern spirits hunt you |
| PixelPutt | Mini golf | Nine holes; fewest strokes wins |
| BeatLanes | Rhythm | Hit the arrows on the beat through three songs |

Each game's title screen lists its exact controls.

## Common controls

| Action | Keyboard | Mouse | Controller |
| --- | --- | --- | --- |
| Move / steer / cursor | WASD or arrows | (per game) | Left stick or d-pad |
| Main action | Space, Enter, Z or J | Left click | A |
| Second action | X, K or Shift | Right click | B |
| Third / fourth action | C or L / V or I | | X / Y |
| Shoulders | Q / E | | LB / RB (and triggers) |
| Aim (shooters) | | Mouse pointer | Right stick |
| Pause | Esc or P | | Start |

Menus work with any of these: arrows or stick to choose, Space or A to confirm, or point and click.

## How it's built

Each game folder holds:

- `main.gd`: the whole game, a script that extends `RetroGame`
- `main.tscn`: the main scene (one node with `main.gd`)
- `assets/`: its PixelLab art
- `kit/`: a copy of the shared kit (don't edit it here; edit `_kit/kit` and copy it out)

The shared kit, in `_kit/kit/`:

- `pad.gd` (autoload `Pad`): the input map for keyboard, mouse and controller, plus helpers for analog movement, grid steps with key repeat, twin-stick aiming and rumble
- `retro_game.gd` (`RetroGame`): title screen, pause menu, game over, HUD, high score (saved per game), screen shake and banners. Each game overrides `_setup`, `_game_start`, `_game_update` and `hud_text`.
- `sfx.gd` (autoload `Sfx`): synthesised sound effects and looping chiptune music
- `fx.gd` (`Fx`): particle bursts, floating text, flashes, sprites and tiled textures
- `font.ttf`: the PixelLab pixel font
- `smoke.gd` / `smoke.tscn`: a headless test that plays the game with random input

Tools in `_kit/`:

- `make_projects.py`: sets up (or refreshes) every game folder as a project and copies the kit in, including the launcher's copy. It never touches `main.gd` or `assets/`.
- `smoke_all.sh`: imports and smoke-tests games headless: `sh _kit/smoke_all.sh [Game ...]`
- `shots.sh`: saves a title and a gameplay screenshot of each game (opens a window briefly): `sh _kit/shots.sh OUTDIR Game ...`

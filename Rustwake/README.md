# Rustwake

A futuristic dystopian side-scrolling shooter made with Godot 4.6. All art was generated with PixelLab.

## Controls

| Action | Keyboard | Controller |
| --- | --- | --- |
| Move | WASD (8 directions) | Left stick (360°) |
| Fire | Space | A |
| Bomb | E | X |

## How it plays

- **Start** flies your ship in from the left, then a 3‑2‑1 START! countdown begins the level.
- Enemies come in from the right: drones, homing kamikazes, gunships that shoot back, and heavy cruisers that fire spreads.
- You have 4 lives. When a ship is destroyed, a new one appears a few seconds later, flashing, with 1 second of immunity.
- Defeated enemies sometimes drop items: a **bomb** (single use, clears most of the screen), a **shield** (absorbs 3 hits), **triple shot** and **auto-fire** (12 seconds each; hold fire).
- Every level ends with the War Engine boss, which uses ring, spiral, aimed-fan and bullet-wall attacks and gets faster below half health.
- Between levels, spend your score in the shop on hull (health), thrusters (speed) and gun caliber (damage). There are 3 levels.

## Project layout

- `scenes/`: title, level and shop scenes (each is a root node plus a script; the scripts build their own child nodes)
- `scripts/`: game logic; `game.gd` is the `Game` autoload, which holds score, lives, upgrades and the input map
- `assets/sprites/`: PixelLab sprites
- `tests/smoke.tscn`: a headless playthrough check. Run it with `godot --headless --path . res://tests/smoke.tscn`

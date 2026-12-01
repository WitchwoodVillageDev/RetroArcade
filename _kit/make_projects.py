"""Set up (or refresh) every game folder as a Godot 4.6 project sharing the kit.
Copies _kit/kit into each game's kit/ and writes project.godot and main.tscn.
Never touches a game's main.gd or assets/.
Usage: python make_projects.py [Game ...]"""
import os, shutil, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
KIT = os.path.join(ROOT, '_kit', 'kit')

GAMES = {
    'Hopscale': 'A side-scrolling platformer.',
    'Cryptdelver': 'A top-down dungeon crawler.',
    'Gemfall': 'A gem-swapping match-three puzzle.',
    'TurboDust': 'A top-down racer.',
    'OrbitSmash': 'A brick-breaking paddle game.',
    'StarfieldSiege': 'A fixed shooter against descending alien waves.',
    'BastionPath': 'A tower defence game.',
    'SerpentGarden': 'A snake game.',
    'RockDrift': 'An asteroid-blasting space shooter.',
    'NeonPit': 'A twin-stick arena shooter.',
    'IronFists': 'A one-on-one fighting game.',
    'RooftopDash': 'An endless runner.',
    'SapperField': 'A mine-sweeping logic puzzle.',
    'EmberQuest': 'A turn-based RPG battle game.',
    'CrateKeeper': 'A crate-pushing puzzle.',
    'HopAcross': 'A road and river crossing game.',
    'GlowMaze': 'A maze chase game.',
    'PixelPutt': 'A mini golf game.',
    'BeatLanes': 'A four-lane rhythm game.',
}

PROJECT = '''; Engine configuration file.
config_version=5

[application]

config/name="{name}"
config/description="{desc}"
run/main_scene="res://main.tscn"
config/features=PackedStringArray("4.6", "GL Compatibility")
config/icon="res://assets/{icon}.png"

[autoload]

Pad="*res://kit/pad.gd"
Sfx="*res://kit/sfx.gd"

[display]

window/size/viewport_width=640
window/size/viewport_height=360
window/size/window_width_override=1280
window/size/window_height_override=720
window/stretch/mode="canvas_items"
window/stretch/scale_mode="integer"

[gui]

theme/custom_font="res://kit/font.ttf"
theme/default_font_antialiasing=0

[input_devices]

pointing/emulate_mouse_from_touch=true

[rendering]

renderer/rendering_method="gl_compatibility"
renderer/rendering_method.mobile="gl_compatibility"
textures/canvas_textures/default_texture_filter=0
2d/snap/snap_2d_transforms_to_pixel=true
'''

SCENE = '''[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://main.gd" id="1"]

[node name="Main" type="Node2D"]
script = ExtResource("1")
'''

STUB = '''extends RetroGame


func _setup() -> void:
	game_title = "{name}"
'''


def make(name):
    d = os.path.join(ROOT, name)
    os.makedirs(os.path.join(d, 'assets'), exist_ok=True)
    kit = os.path.join(d, 'kit')
    if os.path.exists(kit):
        shutil.rmtree(kit)
    shutil.copytree(KIT, kit)
    assets = sorted(f[:-4] for f in os.listdir(os.path.join(d, 'assets')) if f.endswith('.png'))
    icon = next((a for a in ('player', 'hero', 'runner', 'ship', 'a_idle', 'car_red', 'worker', 'tower_arrow', 'head', 'gem_red', 'ball', 'dancer', 'mine', 'warrior', 'paddle') if a in assets), assets[0] if assets else 'icon')
    with open(os.path.join(d, 'project.godot'), 'w', newline='\n') as f:
        f.write(PROJECT.format(name=name, desc=GAMES[name], icon=icon))
    with open(os.path.join(d, 'main.tscn'), 'w', newline='\n') as f:
        f.write(SCENE)
    main = os.path.join(d, 'main.gd')
    if not os.path.exists(main):
        with open(main, 'w', newline='\n') as f:
            f.write(STUB.format(name=name))


def refresh_launcher():
    """Copy the kit pieces the launcher uses (it has no RetroGame or smoke test)."""
    kit = os.path.join(ROOT, 'Launcher', 'kit')
    if not os.path.isdir(kit):
        return
    for f in ('pad.gd', 'sfx.gd', 'fx.gd', 'font.ttf', 'outline.gdshader'):
        shutil.copy2(os.path.join(KIT, f), os.path.join(kit, f))


if __name__ == '__main__':
    for g in sys.argv[1:] or GAMES:
        make(g)
        print('ready', g)
    refresh_launcher()

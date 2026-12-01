"""Export the launcher, every Retro Arcade game and Rustwake as Windows executables.

Everything lands in RetroArcade/Export/: "Retro Arcade.exe" (the launcher) plus <Game>.exe
for each game, each a single file with its data embedded. The launcher finds the games
there by name, so keep them together.

Writes a "Windows Desktop" preset (export_presets.cfg) into any project that lacks one, and
points each preset at its icon, _kit/icons/<Key>.ico (made by make_icons.py).
Usage: python export_all.py [Game ...]"""
import os, subprocess, sys

GODOT = r'C:/Users/jippt/Downloads/Godot_v4.6.1-stable_win64.exe/Godot_v4.6.1-stable_win64_console.exe'
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, 'Export')
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_projects import GAMES  # noqa: E402

PRESET = '''[preset.0]

name="Windows Desktop"
platform="Windows Desktop"
runnable=true
dedicated_server=false
custom_features=""
export_filter="all_resources"
include_filter=""
exclude_filter=""
export_path=""
script_export_mode=2

[preset.0.options]

custom_template/debug=""
custom_template/release=""
debug/export_console_wrapper=0
binary_format/embed_pck=true
texture_format/s3tc_bptc=true
texture_format/etc2_astc=false
binary_format/architecture="x86_64"
codesign/enable=false
application/modify_resources=true
application/icon="{icon}"
application/product_name="{name}"
application/export_angle=0
application/export_d3d12=0
'''


def targets():
    out = [('Launcher', os.path.join(ROOT, 'Launcher'), 'Retro Arcade'),
           ('Rustwake', os.path.join(os.path.dirname(ROOT), 'Rustwake'), 'Rustwake')]
    out += [(g, os.path.join(ROOT, g), g) for g in GAMES]
    return out


def set_icon(preset, icon):
    """Turn on resource editing and point an existing preset at the icon."""
    with open(preset) as f:
        lines = [l for l in f.read().split('\n') if not l.startswith(('application/icon=', 'application/modify_resources='))]
    i = lines.index('[preset.0.options]') + 1
    lines[i:i] = ['application/modify_resources=true', f'application/icon="{icon}"']
    with open(preset, 'w', newline='\n') as f:
        f.write('\n'.join(lines))


def export(key, path, exe_name):
    preset = os.path.join(path, 'export_presets.cfg')
    icon = os.path.join(ROOT, '_kit', 'icons', key + '.ico').replace('\\', '/')
    if not os.path.exists(preset):
        with open(preset, 'w', newline='\n') as f:
            f.write(PRESET.format(name=exe_name, icon=icon))
    else:
        set_icon(preset, icon)
    subprocess.run([GODOT, '--headless', '--path', path, '--import'], capture_output=True)
    target = os.path.join(OUT, exe_name + '.exe')
    r = subprocess.run([GODOT, '--headless', '--path', path, '--export-release', 'Windows Desktop', target],
                       capture_output=True, text=True, errors='replace')
    ok = os.path.exists(target) and r.returncode == 0
    errors = [l for l in (r.stdout + r.stderr).splitlines() if 'ERROR' in l]
    size = os.path.getsize(target) / 1e6 if os.path.exists(target) else 0
    print(('OK  ' if ok else 'FAIL') + f' {key:15s} {size:6.1f} MB', flush=True)
    for l in errors[:5]:
        print('     ' + l, flush=True)
    return ok


if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    want = set(sys.argv[1:])
    results = [export(*t) for t in targets() if not want or t[0] in want]
    print(f'{sum(results)}/{len(results)} exported to {OUT}')

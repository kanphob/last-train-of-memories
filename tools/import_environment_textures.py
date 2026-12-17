"""Copy the user's environment texture library for local Godot previews."""
import json
from pathlib import Path, PurePosixPath
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / 'assets/library/var/source/ZRSX.Texture_library.6.var'
OUTPUT = ROOT / 'assets/world/addon_library/local'
SELECTED = {
    'plaster': 'Stone/Painted_plaster/PaintedPlaster016_2K_Color.jpg',
    'concrete': 'Stone/concrete_0010/concrete_0010_base_color_2k.jpg',
    'brick': 'Stone/White_brick/Seamless_White_Brick_Texture.jpg',
    'wood': 'Wood/wood_022/wood_0022_basecolor_2k.jpg',
    'bark': 'Wood/Bark_230/pattern_230_diffuse.jpg',
    'paving': 'Ground/Tiles/pattern_33_diffus.jpg',
    'tiles': 'Ground/Tiles/pattern_189_diffuse.jpg',
    'soil': 'Ground/Dirt/Ground_Dirt_007_basecolor.jpg',
    'stone': 'Stone/Stone_Wall/Stone_Wall_016_BaseColor.jpg',
}

def install():
    OUTPUT.mkdir(parents=True, exist_ok=True)
    (OUTPUT/'.gdignore').touch()
    files = []
    with ZipFile(SOURCE) as archive:
        for entry in archive.namelist():
            if not entry.startswith('Custom/Textures/') or PurePosixPath(entry).suffix.lower() not in ('.png', '.jpg', '.jpeg'):
                continue
            relative = 'textures/'+entry.removeprefix('Custom/Textures/')
            path = OUTPUT/relative
            path.parent.mkdir(parents=True, exist_ok=True)
            if not path.is_file():
                path.write_bytes(archive.read(entry))
            files.append(relative)
    active = {}
    for role, path in SELECTED.items():
        relative = 'textures/Pack/'+path
        if not (OUTPUT/relative).is_file():
            raise ValueError('Missing selected map '+relative)
        active[role] = relative
    (OUTPUT/'textures.json').write_text(json.dumps({'package': SOURCE.name, 'license':'FC', 'files':files, 'active':active},indent=2)+'\n')
    print('ENVIRONMENT_TEXTURES_IMPORTED', len(files), 'active material sets', len(active))

if __name__ == '__main__':
    install()

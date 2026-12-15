"""Check actual exported morph bounds; catches accidental cumulative shape keys."""
import json
import math
import struct
from pathlib import Path


def verify():
    root = Path(__file__).resolve().parents[1]
    data = (root/'assets/characters/custom_student/heroine_skinned.glb').read_bytes()
    length = struct.unpack_from('<I', data, 12)[0]
    document = json.loads(data[20:20+length])
    mesh = next(m for m in document['meshes'] if m.get('extras', {}).get('targetNames') == ['Talk', 'Smile', 'Curious', 'Concern'])
    limits = {'Talk': .0061, 'Smile': .0042, 'Curious': .0021, 'Concern': .0019}
    measured = {}
    for index, name in enumerate(mesh['extras']['targetNames']):
        extent = 0.0
        for primitive in mesh['primitives']:
            accessor = document['accessors'][primitive['targets'][index]['POSITION']]
            values = accessor['min'] + accessor['max']
            assert all(math.isfinite(value) for value in values), name+' contains nonfinite offsets'
            extent = max(extent, *(abs(value) for value in values))
        assert .0005 < extent <= limits[name], name+' is empty or accumulated another expression: '+str(extent)
        measured[name] = extent
    print('STUDENT_FACE_EXPORT_VERIFIED', json.dumps(measured))


if __name__ == '__main__':
    verify()

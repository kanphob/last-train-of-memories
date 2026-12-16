"""Keep a student's geometry/rig/morphs in GLB; bind external maps in Godot.

Usage: python tools/compact_student_glb.py input.glb output.glb
No mesh simplification, coordinate conversion or DCC dependencies.
"""
import argparse
import json
import struct
from pathlib import Path


def compact(source: Path, destination: Path):
    raw = source.read_bytes()
    assert struct.unpack_from('<III', raw) == (0x46546C67, 2, len(raw))
    size, kind = struct.unpack_from('<II', raw, 12)
    assert kind == 0x4E4F534A
    data = json.loads(raw[20:20+size])
    bin_size, bin_kind = struct.unpack_from('<II', raw, 20+size)
    assert bin_kind == 0x004E4942 and len(data['buffers']) == 1
    binary = raw[28+size:28+size+bin_size]
    for key in ['images', 'textures', 'samplers']:
        data.pop(key, None)

    def remove_textures(value):
        if isinstance(value, dict):
            for key in list(value):
                if key.endswith('Texture'):
                    del value[key]
                else:
                    remove_textures(value[key])
        elif isinstance(value, list):
            for item in value:
                remove_textures(item)
    remove_textures(data.get('materials', []))
    used = set()

    def visit(value, remap=None):
        if isinstance(value, dict):
            for key, child in value.items():
                if key == 'bufferView':
                    if remap is None:
                        used.add(child)
                    else:
                        value[key] = remap[child]
                else:
                    visit(child, remap)
        elif isinstance(value, list):
            for child in value:
                visit(child, remap)
    visit(data)
    output = bytearray()
    views, mapping = [], {}
    for old_index in sorted(used):
        view = data['bufferViews'][old_index].copy()
        assert view['buffer'] == 0
        offset, length = view.get('byteOffset', 0), view['byteLength']
        assert offset+length <= len(binary)
        output += bytes((-len(output)) % 4)
        view['byteOffset'] = len(output)
        output += binary[offset:offset+length]
        mapping[old_index] = len(views)
        views.append(view)
    visit(data, mapping)
    data['bufferViews'] = views
    data['buffers'] = [{'byteLength': len(output)}]
    output += bytes((-len(output)) % 4)
    document = json.dumps(data, separators=(',', ':')).encode()
    document += b' '*((-len(document)) % 4)
    packed = struct.pack('<III', 0x46546C67, 2, 28+len(document)+len(output))
    packed += struct.pack('<II', len(document), 0x4E4F534A)+document
    packed += struct.pack('<II', len(output), 0x004E4942)+output
    destination.write_bytes(packed)
    print(f'COMPACT_STUDENT {destination} bytes={len(packed)} meshes={len(data["meshes"])} joints={len(data["skins"][0]["joints"])}')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source', type=Path)
    parser.add_argument('destination', type=Path)
    args = parser.parse_args()
    compact(args.source, args.destination)

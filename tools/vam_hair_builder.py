"""Convert extracted VaM .vab hair guides into skinned ribbons with SpringHair chains."""
import bpy, math
from mathutils import Vector


def _ear_distance(p):
    if abs(p.x) < 0.058:
        return 1.0
    return ((p.y - 0.014) / 0.029) ** 2 + ((p.z - 1.653) / 0.038) ** 2 - 1.0


def _hairline_distance(point):
    y = point.y
    if y < -0.055:
        floor = 1.721
    elif y < -0.012:
        floor = 1.721 - 0.027 * (y + 0.055) / 0.043
    elif y < 0.043:
        floor = 1.694
    else:
        floor = 1.694 - 0.083 * min(1.0, (y - 0.043) / 0.042)
    side = min(1.0, max(0.0, (abs(point.x) - 0.050) / 0.012))
    if y < -0.060:
        side_floor = 1.721
    elif y < -0.025:
        side_floor = 1.721 - 0.086 * (y + 0.060) / 0.035
    elif y < 0.002:
        side_floor = 1.635 + 0.051 * (y + 0.025) / 0.027
    elif y < 0.030:
        side_floor = 1.686
    elif y < 0.065:
        side_floor = 1.686 - 0.080 * (y - 0.030) / 0.035
    else:
        side_floor = 1.606
    return point.z - (floor * (1.0 - side) + side_floor * side)


def _clip_polygon(samples, fn):
    clipped = []
    for previous, current in zip(samples[-1:] + samples[:-1], samples):
        dp = fn(previous[0])
        dc = fn(current[0])
        if (dp >= 0) != (dc >= 0):
            t = dp / (dp - dc)
            clipped.append((
                previous[0].lerp(current[0], t),
                previous[1].lerp(current[1], t).normalized(),
                previous[2] + (current[2] - previous[2]) * t,
            ))
        if dc >= 0:
            clipped.append(current)
    return clipped


def _resample(pts, steps):
    if len(pts) == steps:
        return [p.copy() for p in pts]
    arc = [0.0]
    for a, b in zip(pts, pts[1:]):
        arc.append(arc[-1] + (b - a).length)
    total = arc[-1]
    if total < 1e-6:
        return [pts[0].copy() for _ in range(steps)]
    out = []
    idx = 0
    for i in range(steps):
        target = total * i / (steps - 1)
        while idx + 1 < len(arc) - 1 and arc[idx + 1] < target:
            idx += 1
        span = arc[idx + 1] - arc[idx]
        t = (target - arc[idx]) / span if span > 1e-7 else 0.0
        out.append(pts[idx].lerp(pts[idx + 1], t))
    return out


def _convert_strand(raw_strand, feet, transform_fn):
    pts = [transform_fn(Vector((-x, -z, y - feet))) for x, y, z in raw_strand]
    if not pts or pts[0].z < 1.56:
        return None
    if any(p.y < -0.22 or p.y > 0.25 or p.z > 1.88 or p.z < 1.22 for p in pts):
        return None
    length = sum((b - a).length for a, b in zip(pts, pts[1:]))
    if length < 0.015:
        return None
    return pts


def _deflect_ear(pts):
    out = []
    for p in pts:
        q = p.copy()
        if abs(q.x) >= 0.064:
            d = _ear_distance(q)
            if d < 0.15:
                # Keep strands from cutting across the outer ear pinna.
                dy = (q.y - 0.014) / 0.029
                dz = (q.z - 1.653) / 0.038
                rad = math.sqrt(dy * dy + dz * dz)
                if rad < 1.07:
                    if rad < 0.01:
                        dy, dz, rad = -1.0, 0.0, 1.0
                    scale = 1.07 / rad
                    q.y = 0.014 + dy * scale * 0.029
                    q.z = 1.653 + dz * scale * 0.038
        out.append(q)
    return out


def _classify_nanako(guides, feet, transform_fn):
    static_strands = []
    groups = {
        'Fringe0': [], 'Fringe1': [], 'Fringe2': [],
        'Side-1': [], 'Side1': [],
        'Tail0': [], 'Tail1': [], 'Tail2': [], 'Tail3': [],
        'Nape-1': [], 'Nape1': [],
    }
    moving_items = []
    nape_paths = []
    tail_roots = []
    for guide in guides:
        if 'MW_02' in guide['source_id']:
            for raw_strand in guide['strands']:
                strand = _convert_strand(raw_strand, feet, transform_fn)
                if strand is not None and strand[0].y > 0.025:
                    tail_roots.append(strand[0])
    for g in guides:
        sid = g['source_id']
        raw = g['strands']
        if 'Lateral horsetail' in sid:
            for s in raw:
                pts = _convert_strand(s, feet, transform_fn)
                if pts is None:
                    continue
                # Bend source strands around the ear instead of dropping an
                # entire lock and leaving a visible hole behind the temple.
                static_strands.append((_resample(_deflect_ear(pts), 12), 0.0052))
        elif 'Bangs_029' in sid or 'Bangs_030' in sid:
            for s in raw:
                pts = _convert_strand(s, feet, transform_fn)
                if pts is None:
                    continue
                mid_x = pts[len(pts) // 2].x
                cid = 'Fringe0' if mid_x < -0.02 else ('Fringe2' if mid_x > 0.02 else 'Fringe1')
                groups[cid].append(pts)
                moving_items.append((_resample(pts, 10), 0.0042, cid))
        elif 'Corrine' in sid or 'BF-01' in sid or 'WB_03' in sid:
            for s in raw:
                pts = _convert_strand(s, feet, transform_fn)
                if pts is None:
                    continue
                pts = _deflect_ear(pts)
                cid = 'Side1' if pts[0].x >= 0 else 'Side-1'
                groups[cid].append(pts)
                moving_items.append((_resample(pts, 12), 0.0060, cid))
                side = 1.0 if pts[0].x >= 0 else -1.0
                layered = [p + Vector((side * 0.004 * i / max(1, len(pts) - 1),
                                       0.002 * i / max(1, len(pts) - 1), 0.0))
                           for i, p in enumerate(pts)]
                moving_items.append((_resample(layered, 12), 0.0046, cid))
        elif 'Excess hair' in sid:
            for s in raw:
                pts = _convert_strand(s, feet, transform_fn)
                if pts is None:
                    continue
                tip = pts[-1]
                edge = 1.52 + 0.022 * min(1.0, abs(tip.x) / 0.078)
                if tip.z > edge:
                    end = Vector((tip.x + (tip.x - pts[0].x) * 0.18,
                                  max(tip.y, 0.07) + 0.008, edge))
                    pts = pts + [tip.lerp(end, t) for t in (0.33, 0.66, 1.0)]
                cid = 'Nape1' if pts[0].x >= 0 else 'Nape-1'
                groups[cid].append(pts)
                source_path = _resample(pts, 16)
                nape_paths.append(source_path)
                moving_items.append((source_path, 0.0054, cid))
                # Keep layered depth around the longer source-derived bob.
                for side in (-1.0, 1.0):
                    layered = [p + Vector((side * 0.003 * (i / max(1, len(pts) - 1)),
                                           0.002 * (i / max(1, len(pts) - 1)),
                                           -0.004 * (i / max(1, len(pts) - 1)) ** 2))
                               for i, p in enumerate(pts)]
                    moving_items.append((_resample(layered, 16), 0.0045, cid))
        elif 'MW_02' in sid:
            for s in raw:
                pts = _convert_strand(s, feet, transform_fn)
                if pts is None:
                    continue
                # Split the side ponytail into 4 angular lobes around its centroid.
                mid = pts[len(pts) // 2]
                ang = math.atan2(mid.y - 0.055, mid.x - 0.095)
                bucket = int(((ang + math.pi) / math.tau) * 4.0) % 4
                cid = f'Tail{bucket}'
                groups[cid].append(pts)
                moving_items.append((_resample(pts, 15), 0.0080, cid))
                for side in (-1.0, 1.0):
                    layered = [p + Vector((side * 0.014 * i / max(1, len(pts) - 1),
                                           0.002 * i / max(1, len(pts) - 1), 0.0))
                               for i, p in enumerate(pts)]
                    moving_items.append((_resample(layered, 15), 0.0055, cid))
        else:
            for s in raw:
                pts = _convert_strand(s, feet, transform_fn)
                if pts is None:
                    continue
                static_strands.append((_resample(_deflect_ear(pts), 12), 0.0046))
    # Interpolate only between real source nape paths where their tips leave a
    # visible gap. This closes the central rear split without a new hair cap.
    nape_paths.sort(key=lambda path: path[-1].x)
    for left, right in zip(nape_paths, nape_paths[1:]):
        gap = right[-1].x - left[-1].x
        count = max(0, min(4, math.ceil(gap / 0.006) - 1))
        for step in range(1, count + 1):
            fraction = step / (count + 1)
            joined = [a.lerp(b, fraction) for a, b in zip(left, right)]
            cid = 'Nape1' if joined[0].x >= 0 else 'Nape-1'
            groups[cid].append(joined)
            moving_items.append((joined, 0.0048, cid))
    if tail_roots and nape_paths:
        # Three straight source-anchored locks cover the remaining lower slit
        # beside the side ponytail without a dense knot of crossing ribbons.
        for target_x in (0.05, 0.06, 0.07):
            path = min(nape_paths, key=lambda candidate: abs(candidate[0].x - target_x)
                       if candidate[0].x > 0.0 else 100.0)
            root = min(tail_roots, key=lambda candidate: (candidate - path[0]).length_squared)
            edge_x = max(root.x, path[0].x) + 0.004
            edge_y = max(root.y, path[0].y) + 0.012
            lock = [root, Vector((edge_x, edge_y, 1.64)),
                    Vector((edge_x + 0.001, edge_y + 0.005, 1.59)),
                    path[-1] + Vector((0.008, 0.012, 0.0))]
            moving_items.append((_resample(lock, 15), 0.0085, 'Nape1'))
            static_strands.append((_resample(lock[:3], 9), 0.0070))
    return static_strands, moving_items, groups


def _classify_mengmeng(guides, feet, transform_fn):
    static_strands = []
    groups = {
        'Fringe0': [], 'Fringe1': [], 'Fringe2': [],
        'Side-1': [], 'Side1': [],
        'Tail0': [], 'Tail1': [], 'Tail2': [], 'Tail3': [],
        'Nape-1': [], 'Nape1': [],
    }
    moving_items = []
    for g in guides:
        sid = g['source_id']
        raw = g['strands']
        if 'Bangs_0141' in sid:
            for i, s in enumerate(raw):
                pts = _convert_strand(s, feet, transform_fn)
                if pts is None:
                    continue
                # Lower rear/nape strands go to Nape chains; crown/side go to static base.
                if pts[-1].z < 1.60 and abs(pts[-1].x) < 0.09 and pts[-1].y > 0.01:
                    cid = 'Nape1' if pts[-1].x >= 0 else 'Nape-1'
                    groups[cid].append(pts)
                    moving_items.append((_resample(pts, 14), 0.0034, cid))
                    if i % 2 == 0:
                        # Keep a short crown layer attached to the scalp while
                        # the lower portion follows the spring chain. Without
                        # it, nearly this entire groom becomes a thin moving
                        # curtain and the rear head shows through.
                        crown = pts[:max(4, int(len(pts) * 0.55))]
                        crown = [p + (p-Vector((0.0, 0.01, 1.68))).normalized() * 0.0012 for p in crown]
                        static_strands.append((_resample(crown, 10), 0.0031))
                else:
                    if any(abs(p.x) > 0.072 and _ear_distance(p) < 0.0 for p in pts[1:]):
                        pts = _deflect_ear(pts)
                    static_strands.append((_resample(pts, 15), 0.0038))
        elif 'bangs_02' in sid or 'bangs_03' in sid:
            for s in raw:
                pts = _convert_strand(s, feet, transform_fn)
                if pts is None:
                    continue
                pts = _deflect_ear(pts)
                root_p = pts[0]
                tip_p = pts[-1]
                # Long cheek/temple locks vs forehead bangs.
                if abs(tip_p.x) > 0.056 and tip_p.z < 1.62:
                    cid = 'Side1' if tip_p.x >= 0 else 'Side-1'
                else:
                    mid_x = pts[len(pts) // 2].x
                    cid = 'Fringe0' if mid_x < -0.02 else ('Fringe2' if mid_x > 0.02 else 'Fringe1')
                groups[cid].append(pts)
                moving_items.append((_resample(pts, 15), 0.0036, cid))
        elif 'Bangs_0165' in sid:
            for s in raw:
                pts = _convert_strand(s, feet, transform_fn)
                if pts is None:
                    continue
                pts = _deflect_ear(pts)
                tip = pts[-1]
                # Left twin tail (+X -> Tail0/Tail1), Right twin tail (-X -> Tail2/Tail3).
                if tip.x >= 0:
                    cid = 'Tail0' if tip.y >= 0.11 else 'Tail1'
                else:
                    cid = 'Tail2' if tip.y >= 0.11 else 'Tail3'
                groups[cid].append(pts)
                moving_items.append((_resample(pts, 17), 0.0052, cid))
        else:
            for s in raw[::2]:
                pts = _convert_strand(s, feet, transform_fn)
                if pts is None:
                    continue
                static_strands.append((_resample(pts, 14), 0.0038))
    return static_strands, moving_items, groups


def create_vam_hair(body, rig, mapping, bind, guides, feet, transform_fn, primary_hair_id=''):
    head_center = Vector((0.0, 0.01, 1.68))
    is_mengmeng = any('Bangs_0165' in g['source_id'] or 'bangs_02' in g['source_id'] for g in guides)
    static_verts, static_faces, static_uvs, static_weights, static_seeds = [], [], [], [], []
    moving_verts, moving_faces, moving_uvs, moving_weights, moving_seeds = [], [], [], [], []

    # 1. Build clean scalp cap strictly from Head-/Face- polygons, excluding ears.
    def cap_hairline(point):
        distance = _hairline_distance(point)
        if not is_mengmeng:
            # Nanako's rear nape shows skin through the seam between the cap
            # and imported locks. Extend the cap only at the measured rear
            # side band; the forehead and excluded ear stay untouched.
            rear = max(0.0, min(1.0, (point.y - 0.005) / 0.020))
            rear = rear * rear * (3.0 - 2.0 * rear)
            side = max(0.0, min(1.0, (abs(point.x) - 0.010) / 0.015))
            side *= 1.0 - max(0.0, min(1.0, (abs(point.x) - 0.080) / 0.020))
            distance += 0.105 * rear * side
        return distance

    used = {}
    for polygon in body.data.polygons:
        mat_name = body.data.materials[polygon.material_index].name
        if not mat_name.startswith(('Head-', 'Face-')):
            continue
        samples = [(body.data.vertices[i].co.copy(), body.data.vertices[i].normal.copy(), 0.22) for i in polygon.vertices]
        clipped = _clip_polygon(samples, cap_hairline)
        if len(clipped) < 3:
            continue
        clipped = _clip_polygon(clipped, _ear_distance)
        if len(clipped) < 3:
            continue
        face = []
        for pos, nrm, uvy in clipped:
            p = pos + nrm * 0.0018
            if not is_mengmeng:
                # Widen the existing rear scalp surface into the side-tail
                # attachment. The smooth falloffs keep the ear and crown shape.
                side = max(0.0, min(1.0, (p.x - 0.025) / 0.030))
                side *= 1.0 - max(0.0, min(1.0, (p.x - 0.090) / 0.020))
                rear = max(0.0, min(1.0, (p.y - 0.020) / 0.035))
                lower = max(0.0, min(1.0, (p.z - 1.55) / 0.055))
                upper = 1.0 - max(0.0, min(1.0, (p.z - 1.66) / 0.060))
                p += Vector((0.030, 0.005, 0.0)) * side * rear * lower * upper
            key = tuple(round(v, 7) for v in p)
            if key not in used:
                used[key] = len(static_verts)
                static_verts.append(p)
                static_uvs.append((0.5, uvy))
                static_weights.append({mapping['head']: 1.0})
                static_seeds.append(0.0)
            face.append(used[key])
        static_faces.append(face)

    # 2. Classify strands into static base vs SpringHair-driven moving locks.
    if is_mengmeng:
        static_strands, moving_items, groups = _classify_mengmeng(guides, feet, transform_fn)
    else:
        static_strands, moving_items, groups = _classify_nanako(guides, feet, transform_fn)

    # 3. Create 11 SpringHair bone chains fitted to actual strand cluster centroids.
    chain_specs = [
        ('Fringe0', 'fringe', 2, [Vector((-0.045, -0.08, 1.76)), Vector((-0.045, -0.095, 1.72)), Vector((-0.045, -0.09, 1.67))]),
        ('Fringe1', 'fringe', 2, [Vector((0.0, -0.08, 1.76)), Vector((0.0, -0.095, 1.72)), Vector((0.0, -0.09, 1.67))]),
        ('Fringe2', 'fringe', 2, [Vector((0.045, -0.08, 1.76)), Vector((0.045, -0.095, 1.72)), Vector((0.045, -0.09, 1.67))]),
        ('Side-1', 'side', 3, [Vector((-0.072, -0.02, 1.72)), Vector((-0.082, -0.03, 1.66)), Vector((-0.082, -0.03, 1.60)), Vector((-0.075, -0.025, 1.55))]),
        ('Side1', 'side', 3, [Vector((0.072, -0.02, 1.72)), Vector((0.082, -0.03, 1.66)), Vector((0.082, -0.03, 1.60)), Vector((0.075, -0.025, 1.55))]),
        ('Tail0', 'tail', 4, [Vector((0.075, 0.06, 1.71)), Vector((0.10, 0.07, 1.64)), Vector((0.11, 0.075, 1.56)), Vector((0.115, 0.075, 1.49)), Vector((0.115, 0.075, 1.44))]),
        ('Tail1', 'tail', 4, [Vector((0.075, 0.06, 1.71)), Vector((0.10, 0.07, 1.64)), Vector((0.11, 0.075, 1.56)), Vector((0.115, 0.075, 1.49)), Vector((0.115, 0.075, 1.44))]),
        ('Tail2', 'tail', 4, [Vector((-0.075, 0.06, 1.71)), Vector((-0.10, 0.07, 1.64)), Vector((-0.11, 0.075, 1.56)), Vector((-0.115, 0.075, 1.49)), Vector((-0.115, 0.075, 1.44))]),
        ('Tail3', 'tail', 4, [Vector((-0.075, 0.06, 1.71)), Vector((-0.10, 0.07, 1.64)), Vector((-0.11, 0.075, 1.56)), Vector((-0.115, 0.075, 1.49)), Vector((-0.115, 0.075, 1.44))]),
        ('Nape-1', 'nape', 2, [Vector((-0.055, 0.08, 1.67)), Vector((-0.065, 0.09, 1.62)), Vector((-0.065, 0.09, 1.57))]),
        ('Nape1', 'nape', 2, [Vector((0.055, 0.08, 1.67)), Vector((0.065, 0.09, 1.62)), Vector((0.065, 0.09, 1.57))]),
    ]
    chains = []
    chain_bones = {}
    bpy.context.view_layer.objects.active = rig
    rig.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT')
    for label, kind, segments, fallback in chain_specs:
        bucket = groups.get(label, [])
        if bucket:
            resampled = [_resample(s, segments + 1) for s in bucket]
            sampled = [sum((r[i] for r in resampled), Vector()) / len(resampled) for i in range(segments + 1)]
        else:
            sampled = fallback
        names = []
        for i, point in enumerate(sampled):
            name = 'Student_Hair_' + label + '_' + str(i)
            bone = rig.data.edit_bones.new(name)
            bone.head = point
            bone.tail = sampled[i + 1] if i < segments else point + (point - sampled[i - 1]).normalized() * 0.008
            bone.parent = rig.data.edit_bones[names[-1] if names else mapping['head']]
            names.append(name)
        chains.append({'id': label, 'bones': names, 'kind': kind})
        chain_bones[label] = names
    bpy.ops.object.mode_set(mode='OBJECT')
    rig.select_set(False)

    # 4. Loft smooth 3-point V-profile ribbons for strands.
    def add_ribbon(target, pts, base_width, strand_seed, bones=None):
        verts, faces, uvs, weights, seeds = target
        start = len(verts)
        steps = len(pts)
        for i, p in enumerate(pts):
            t = i / (steps - 1)
            tangent = (pts[min(i + 1, steps - 1)] - pts[max(0, i - 1)]).normalized()
            radial = (p - head_center).normalized()
            sideways = tangent.cross(radial).normalized()
            if sideways.length < 0.1:
                sideways = Vector((1.0, 0.0, 0.0))
            outward = sideways.cross(tangent).normalized()
            if outward.dot(radial) < 0:
                outward = -outward
            width = base_width * (0.88 + 0.12 * math.sin(min(1.0, t / 0.25) * math.pi * 0.5)) * (1.0 - 0.92 * (t ** 2.2))
            ridge = width * 0.16
            blend = {mapping['head']: 1.0}
            if bones:
                f = t * (len(bones) - 1)
                low = min(len(bones) - 2, int(f))
                frac = min(1.0, f - low)
                blend = {bones[low]: 1.0 - frac, bones[min(low + 1, len(bones) - 2)]: frac}
                if low == len(bones) - 2:
                    blend = {bones[low]: 1.0}
                if f < 0.5:
                    blend = {name: w * (0.35 + 1.3 * f) for name, w in blend.items()}
                    blend[mapping['head']] = max(0.0, 0.65 - 1.3 * f)
            verts.extend([p - sideways * width, p + outward * ridge, p + sideways * width])
            uvs.extend([(0.0, t), (0.5, t), (1.0, t)])
            weights.extend([blend.copy(), blend.copy(), blend.copy()])
            seeds.extend([strand_seed, strand_seed, strand_seed])
            if i:
                a = start + (i - 1) * 3
                b = start + i * 3
                faces.extend([(a, b, b + 1, a + 1), (a + 1, b + 1, b + 2, a + 2)])

    static_target = (static_verts, static_faces, static_uvs, static_weights, static_seeds)
    moving_target = (moving_verts, moving_faces, moving_uvs, moving_weights, moving_seeds)
    for i, (pts, width) in enumerate(static_strands):
        add_ribbon(static_target, pts, width, (i * 0.61803398875) % 1.0, bones=None)
    for i, (pts, width, cid) in enumerate(moving_items):
        add_ribbon(moving_target, pts, width, ((i + len(static_strands)) * 0.61803398875) % 1.0, bones=chain_bones[cid])

    def build_obj(name, data):
        verts, faces, uvs, weights, seeds = data
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(verts, [], faces)
        mesh.update()
        uv = mesh.uv_layers.new(name='UVMap')
        detail_uv = mesh.uv_layers.new(name='StrandDetail')
        for loop in mesh.loops:
            uv.data[loop.index].uv = uvs[loop.vertex_index]
            detail_uv.data[loop.index].uv = (seeds[loop.vertex_index], 0.0)
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.collection.objects.link(obj)
        material = bpy.data.materials.new('StudentHair_Volume_' + name)
        material.use_nodes = True
        material.use_backface_culling = False
        material.node_tree.nodes.get('Principled BSDF').inputs['Base Color'].default_value = (0.85, 0.60, 0.62, 1.0) if is_mengmeng else (0.012, 0.009, 0.016, 1.0)
        material.node_tree.nodes.get('Principled BSDF').inputs['Roughness'].default_value = 0.6
        mesh.materials.append(material)
        for polygon in mesh.polygons:
            polygon.use_smooth = True
        groups_map = {n: obj.vertex_groups.new(name=n) for n in set(n for w in weights for n in w)}
        for i, blend in enumerate(weights):
            total = sum(blend.values())
            for n, w in blend.items():
                if w > 0:
                    groups_map[n].add([i], w / total, 'REPLACE')
        obj.parent = rig
        modifier = obj.modifiers.new('HumanoidSkin', 'ARMATURE')
        modifier.object = rig
        return obj

    guide_obj = build_obj('NewGuideHair', static_target)
    loose_obj = build_obj('NewLooseHair', moving_target)
    info = {
        'chains': chains,
        'static_lobes': len(static_strands),
        'moving_strands': len(moving_items),
        'primary_hair_id': primary_hair_id or (guides[0]['source_id'] if guides else ''),
        'design': 'converted VaM VAB hair guides with fitted SpringHair chains',
        'forehead_clearance_m': 0.008,
        'fringe_max_inset_m': 0.0,
    }
    return guide_obj, loose_obj, info

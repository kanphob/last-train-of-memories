"""Small student facial shapes, kept independent of skeletal animation clips."""
import math


def add_face_shapes(body):
    # Read the neutral mesh once. Blender's active shape may otherwise become
    # the source of a later key and accidentally accumulate mouth/smile offsets.
    rest = [vertex.co.copy() for vertex in body.data.vertices]
    body.shape_key_add(name='Basis')
    for name in ['Talk', 'Smile', 'Curious', 'Concern']:
        key = body.shape_key_add(name=name, from_mix=False)
        for index, position in enumerate(rest):
            x, y, z = position
            if y > -.040 or z < 1.56 or z > 1.72:
                continue
            mouth = math.exp(-((x/.025)**4 + ((z-1.606)/.020)**4))
            front = max(0, min(1, (-y-.040)/.025))
            corners = math.exp(-((abs(x)-.018)/.010)**2-((z-1.606)/.012)**2)*front
            brow = math.exp(-((abs(x)-.026)/.019)**2-((z-1.681)/.009)**2)*front
            point = key.data[index].co
            if name == 'Talk':
                lower = max(-1, min(1, (z-1.606)/.003))
                point.z += mouth*front*(.0020 if lower > 0 else -.0060)*abs(lower)
            elif name == 'Smile':
                cheek = math.exp(-((abs(x)-.034)/.020)**2-((z-1.637)/.014)**2)*front
                point.z += .0040*corners + .0016*cheek
                point.x += math.copysign(.0015*corners, x)
            elif name == 'Curious':
                point.z += .0020*brow*(.45+.55*max(0,1-abs(x)/.05))
            elif name == 'Concern':
                point.z += .0018*brow*max(0,1-abs(x)/.04)-.0012*corners
    return ['Talk', 'Smile', 'Curious', 'Concern']

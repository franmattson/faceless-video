"""Blocky game-style world builder for Blender (bpy). Original assets only."""
import bpy, math, random
from mathutils import Vector

R = random.Random(4)
MATS = {}


def mat(name, rgb, rough=0.5, emit=0.0):
    if name in MATS: return MATS[name]
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*rgb, 1); b.inputs["Roughness"].default_value = rough
    if emit:
        b.inputs["Emission Color"].default_value = (*rgb, 1); b.inputs["Emission Strength"].default_value = emit
    MATS[name] = m
    return m


_CUBE = {}


def _cube(bevel):
    if bevel in _CUBE: return _CUBE[bevel]
    import bmesh
    me = bpy.data.meshes.new("cube_b" if bevel else "cube")
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0)
    if bevel:
        bmesh.ops.bevel(bm, geom=bm.edges[:] + bm.verts[:], offset=0.04, segments=2, affect="EDGES")
    bm.to_mesh(me); bm.free()
    me.materials.append(None)
    _CUBE[bevel] = me
    return me


def box(loc, size, m, parent=None, bevel=True):
    big = max(size) > 6
    o = bpy.data.objects.new("box", _cube(bevel and not big))
    bpy.context.collection.objects.link(o)
    o.location = loc; o.scale = size
    o.material_slots[0].link = "OBJECT"; o.material_slots[0].material = m
    if parent: setp(o, parent)
    return o


def setp(child, parent):
    """parent without moving; assumes parent chain is unrotated/unscaled at build time"""
    from mathutils import Matrix
    off = Vector((0, 0, 0)); p = parent
    while p is not None:
        off += p.location; p = p.parent
    child.parent = parent; child.matrix_parent_inverse = Matrix.Translation(-off)


def prism_roof(x, y, z, w, d, h, m, axis="y"):
    """gable roof: base rectangle w (x) by d (y) at height z, ridge along axis"""
    me = bpy.data.meshes.new("roof")
    if axis == "y":
        v = [(-w / 2, -d / 2, 0), (w / 2, -d / 2, 0), (0, -d / 2, h), (-w / 2, d / 2, 0), (w / 2, d / 2, 0), (0, d / 2, h)]
    else:
        v = [(-w / 2, -d / 2, 0), (-w / 2, d / 2, 0), (-w / 2, 0, h), (w / 2, -d / 2, 0), (w / 2, d / 2, 0), (w / 2, 0, h)]
    f = [(0, 1, 2), (3, 5, 4), (0, 3, 4, 1), (1, 4, 5, 2), (0, 2, 5, 3)]
    me.from_pydata(v, [], f); me.update()
    o = bpy.data.objects.new("roof", me); bpy.context.collection.objects.link(o)
    o.location = (x, y, z); o.data.materials.append(m)
    return o


def empty(name, loc=(0, 0, 0), parent=None):
    o = bpy.data.objects.new(name, None); bpy.context.collection.objects.link(o); o.location = loc
    if parent: o.parent = parent
    return o


# ---------------- palette ----------------
def palette():
    P = {}
    P["grass"] = mat("grass", (0.22, 0.62, 0.18)); P["road"] = mat("road", (0.16, 0.16, 0.18)); P["walk"] = mat("walk", (0.72, 0.72, 0.7))
    P["line"] = mat("line", (0.95, 0.85, 0.2))
    P["walls"] = [mat(f"w{i}", c) for i, c in enumerate([(0.95, 0.88, 0.7), (0.5, 0.72, 0.95), (0.98, 0.55, 0.5), (0.7, 0.92, 0.6), (0.97, 0.95, 0.97), (0.8, 0.62, 0.95), (0.98, 0.78, 0.4)])]
    P["roofs"] = [mat(f"r{i}", c) for i, c in enumerate([(0.7, 0.18, 0.12), (0.18, 0.25, 0.5), (0.25, 0.25, 0.28), (0.5, 0.3, 0.18)])]
    P["win"] = mat("win", (0.55, 0.8, 1.0), 0.05); P["winlit"] = mat("winlit", (1.0, 0.75, 0.4), 0.3, 4.0)
    P["door"] = mat("door", (0.45, 0.26, 0.14)); P["leaf"] = mat("leaf", (0.13, 0.48, 0.13)); P["trunk"] = mat("trunk", (0.4, 0.26, 0.14))
    P["grey"] = mat("grey", (0.42, 0.42, 0.44)); P["curtain"] = mat("curtain", (0.9, 0.12, 0.08), 0.6, 3.0)
    P["lamp"] = mat("lamp", (1.0, 0.85, 0.55), 0.2, 12.0); P["pole"] = mat("pole", (0.2, 0.2, 0.22))
    P["stone"] = mat("stone", (0.55, 0.55, 0.58)); P["floor"] = mat("floor", (0.55, 0.38, 0.22)); P["wall_in"] = mat("wall_in", (0.92, 0.88, 0.8))
    P["desk"] = mat("desk", (0.75, 0.55, 0.3)); P["board"] = mat("board", (0.1, 0.3, 0.2)); P["cab"] = mat("cab", (0.5, 0.78, 0.72))
    P["counter"] = mat("counter", (0.95, 0.95, 0.92)); P["sofa"] = mat("sofa", (0.35, 0.2, 0.2)); P["dimwall"] = mat("dimwall", (0.5, 0.45, 0.4))
    return P


# ---------------- character ----------------
SKIN = (1.0, 0.82, 0.25)


def person(name, loc, shirt, pants, face_rot=0.0, hair=None, scale=1.0, skin=SKIN):
    root = empty(name, (0, 0, 0))
    sk = mat("skin_%d_%d_%d" % tuple(int(c * 99) for c in skin), skin); sh = mat("sh_%s" % name, shirt); pa = mat("pa_%s" % name, pants)
    eye = mat("eye", (0.02, 0.02, 0.02)); mouth = mat("mouth", (0.15, 0.05, 0.05))
    x, y, z = 0, 0, 0
    torso = box((0, 0, 1.6), (0.8, 0.42, 0.8), sh); setp(torso, root)
    head = empty(name + "_head", (0, 0, 2.0), root)
    for o in [box((0, 0, 2.32), (0.62, 0.62, 0.62), sk), box((-0.13, -0.32, 2.4), (0.08, 0.02, 0.13), eye, bevel=False),
              box((0.13, -0.32, 2.4), (0.08, 0.02, 0.13), eye, bevel=False), box((0, -0.32, 2.2), (0.2, 0.02, 0.04), mouth, bevel=False)]:
        o.location = (o.location[0], o.location[1], o.location[2]); setp(o, head)
    if hair:
        hm = mat("hair_%s" % name, hair)
        setp(box((0, 0.04, 2.66), (0.66, 0.68, 0.14), hm), head); setp(box((0, 0.3, 2.4), (0.66, 0.1, 0.5), hm), head)
    limbs = {}
    for side, sx in (("L", -1), ("R", 1)):
        leg = empty(f"{name}_leg{side}", (sx * 0.2, 0, 1.2), root)
        setp(box((sx * 0.2, 0, 0.6), (0.38, 0.4, 1.2), pa), leg)
        arm = empty(f"{name}_arm{side}", (sx * 0.6, 0, 1.95), root)
        setp(box((sx * 0.6, 0, 1.6), (0.36, 0.38, 0.8), sk), arm)
        limbs["leg" + side] = leg; limbs["arm" + side] = arm
    # parent empties were created at absolute positions relative to root origin; shift children under root
    root.location = loc; root.rotation_euler[2] = face_rot; root.scale = (scale,) * 3
    return root, head, limbs


def walk_cycle(limbs, f0, f1, period=10, amp=0.6):
    for f in range(f0, f1 + 1, period // 2):
        ph = 1 if ((f - f0) // (period // 2)) % 2 == 0 else -1
        for k, s in (("legL", 1), ("legR", -1), ("armL", -1), ("armR", 1)):
            limbs[k].rotation_euler[0] = ph * s * amp
            limbs[k].keyframe_insert("rotation_euler", index=0, frame=f)


def move(obj, a, b, f0, f1):
    obj.location = a; obj.keyframe_insert("location", frame=f0)
    obj.location = b; obj.keyframe_insert("location", frame=f1)
    for fc in obj.animation_data.action.fcurves if hasattr(obj.animation_data.action, "fcurves") else []:
        for kp in fc.keyframe_points: kp.interpolation = "LINEAR"


# ---------------- town ----------------
BLOCK = 16


def house(x, y, P, face=0, wall=None, rf=None, h=None, lit=False, grey=False):
    h = h or R.choice([3.2, 3.2, 5.6])
    wall = wall or (P["grey"] if grey else R.choice(P["walls"])); rf = rf or (P["roofs"][2] if grey else R.choice(P["roofs"]))
    box((x, y, h / 2), (4.4, 4.4, h), wall)
    prism_roof(x, y, h, 5.0, 5.0, 1.8, rf, axis="x" if face % 2 else "y")
    s = -1 if face == 0 else 1
    wm = P["curtain"] if grey else (P["winlit"] if lit and R.random() < 0.7 else P["win"])
    box((x, y + s * 2.22, 1.0), (1.0, 0.06, 2.0), P["door"], bevel=False)
    for wx in (-1.35, 1.35):
        box((x + wx, y + s * 2.22, 1.6), (0.9, 0.06, 0.9), wm, bevel=False)
        if h > 4: box((x + wx, y + s * 2.22, 4.2), (0.9, 0.06, 0.9), wm, bevel=False)


def build_town(P, n=4, lit=False, skip=()):
    box((0, 0, -0.05), (BLOCK * (2 * n + 2) + 60, BLOCK * (2 * n + 2) + 60, 0.1), P["grass"], bevel=False)
    span = BLOCK * (2 * n + 1)
    for i in range(-n, n + 1):
        box((i * BLOCK, 0, 0.005), (5, span, 0.02), P["road"], bevel=False)
        box((0, i * BLOCK, 0.008), (span, 5, 0.02), P["road"], bevel=False)
        for k in range(-n * 4, n * 4):
            box((i * BLOCK, k * 4 + 2, 0.02), (0.15, 1.6, 0.01), P["line"], bevel=False)
    for gx in range(-n, n):
        for gy in range(-n, n):
            cx, cy = gx * BLOCK + BLOCK / 2, gy * BLOCK + BLOCK / 2
            box((cx, cy, 0.05), (BLOCK - 5.2, BLOCK - 5.2, 0.1), P["walk"], bevel=False)
            box((cx, cy, 0.08), (BLOCK - 7, BLOCK - 7, 0.1), P["grass"], bevel=False)
            for (dx, dy, face) in [(-2.7, -2.7, 0), (2.7, -2.7, 0), (-2.7, 2.7, 1), (2.7, 2.7, 1)]:
                if (gx, gy, dx, dy) in skip: continue
                house(cx + dx, cy + dy, P, face, lit=lit)
    for gx in range(-n, n):
        for gy in range(-n, n):
            if R.random() < 0.8:
                tx, ty = gx * BLOCK + BLOCK / 2 + R.choice([-6.2, 6.2]), gy * BLOCK + BLOCK / 2 + R.uniform(-5, 5)
                box((tx, ty, 0.8), (0.45, 0.45, 1.6), P["trunk"]); box((tx, ty, 2.3), (2.0, 2.0, 2.0), P["leaf"])


def streetlight(x, y, P):
    box((x, y, 2.5), (0.18, 0.18, 5), P["pole"]); box((x, y, 5.05), (0.7, 0.7, 0.25), P["lamp"])
    ld = bpy.data.lights.new("Point", "POINT"); l = bpy.data.objects.new("Point", ld); bpy.context.collection.objects.link(l); l.location = (x, y, 4.6)
    l.data.energy = 600; l.data.color = (1, 0.8, 0.5); l.data.shadow_soft_size = 0.4
    return l


def town_people(P, count, f_total):
    cols = [(0.9, 0.2, 0.2), (0.2, 0.5, 0.9), (0.2, 0.75, 0.3), (0.95, 0.7, 0.1), (0.6, 0.3, 0.8), (0.95, 0.95, 0.95)]
    out = []
    for k in range(count):
        road = R.randint(-3, 3) * BLOCK + R.choice([-3.1, 3.1])
        horiz = R.random() < 0.5
        a0 = R.uniform(-60, 60); speed = R.uniform(1.1, 1.6) * R.choice([-1, 1])
        a1 = a0 + speed * f_total / 12
        if horiz:
            A, B, rot = (a0, road, 0), (a1, road, 0), (math.pi / 2 if speed > 0 else -math.pi / 2)
        else:
            A, B, rot = (road, a0, 0), (road, a1, 0), (math.pi if speed > 0 else 0)
        root, head, limbs = person(f"p{k}", A, R.choice(cols), R.choice([(0.15, 0.25, 0.6), (0.2, 0.2, 0.22), (0.4, 0.3, 0.2)]), rot,
                                   hair=R.choice([None, (0.3, 0.18, 0.08), (0.1, 0.08, 0.06), (0.95, 0.8, 0.3)]))
        move(root, A, B, 1, f_total)
        walk_cycle(limbs, 1, f_total)
        out.append(root)
    return out


# ---------------- lighting ----------------
def lighting(preset):
    sc = bpy.context.scene
    sun = bpy.data.objects.get("SUN")
    if not sun:
        bpy.ops.object.light_add(type="SUN"); sun = bpy.context.object; sun.name = "SUN"
    w = sc.world or bpy.data.worlds.new("W"); sc.world = w; w.use_nodes = True
    bg = w.node_tree.nodes["Background"]
    L = {
        "day": ((50, 0, 35), 4.5, (1, 0.93, 0.8), (0.45, 0.68, 1.0), 1.0, 0),
        "golden": ((72, 0, 60), 4.0, (1, 0.7, 0.45), (0.95, 0.65, 0.5), 0.8, 0),
        "dusk": ((84, 0, 70), 1.2, (1, 0.45, 0.35), (0.25, 0.2, 0.45), 0.5, 1),
        "night": ((60, 0, -40), 0.15, (0.6, 0.7, 1), (0.02, 0.03, 0.08), 0.35, 1),
        "indoor": ((55, 0, 20), 2.5, (1, 0.9, 0.8), (0.9, 0.85, 0.8), 0.6, 0),
        "indoor_dim": ((60, 0, 20), 0.2, (1, 0.7, 0.5), (0.05, 0.04, 0.04), 0.2, 1),
    }[preset]
    rot, energy, col, sky, skyst, lamps = L
    sun.rotation_euler = tuple(math.radians(a) for a in rot); sun.data.energy = energy; sun.data.color = col; sun.data.angle = math.radians(4)
    bg.inputs[0].default_value = (*sky, 1); bg.inputs[1].default_value = skyst
    for o in bpy.data.objects:
        if o.type == "LIGHT" and o.name.startswith("Point"):
            o.hide_render = not lamps

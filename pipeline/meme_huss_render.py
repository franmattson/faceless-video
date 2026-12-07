"""Original 'everybody goes out partying except me' blocky scene. usage: bvenv python meme_huss_render.py outdir seconds"""
import bpy, sys, math, os
sys.path.insert(0, "/tmp/work")
import blk_world as B
OUT = sys.argv[1]; SEC = float(sys.argv[2]); FPS = 10
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"; sc.cycles.samples = 6; sc.cycles.use_denoising = True
sc.cycles.max_bounces = 2; sc.render.use_persistent_data = True
sc.render.resolution_x, sc.render.resolution_y = 360, 640
sc.view_settings.view_transform = "Standard"
sc.render.image_settings.file_format = "JPEG"; sc.render.image_settings.quality = 92
P = B.palette()
B.box((0, 0, -0.05), (200, 200, 0.1), P["grass"], bevel=False)
B.box((0, 0, 0.01), (14, 9, 0.04), B.mat("court", (0.75, 0.35, 0.15)), bevel=False)
for x in (-7, 7): B.box((x, 0, 0.04), (0.1, 9, 0.02), B.mat("cline", (0.95, 0.95, 0.95)), bevel=False)
B.box((-6.5, 0, 2), (0.2, 0.2, 4), P["pole"]); B.box((-6.3, 0, 3.8), (0.1, 1.8, 1.2), B.mat("board", (0.95, 0.95, 0.95)))
bpy.ops.mesh.primitive_torus_add(location=(-5.8, 0, 3.3), major_radius=0.45, minor_radius=0.05)
bpy.context.object.data.materials.append(B.mat("rim", (0.9, 0.3, 0.1)))
B.streetlight(-8, 5, P); B.streetlight(8, -5, P)
# party house behind
B.house(2, 16, P, face=0, wall=P["walls"][1], h=5.6)
PARTY = []
for k, col in enumerate([(1, 0.1, 0.6), (0.1, 0.6, 1), (0.6, 1, 0.1), (1, 0.8, 0.1)]):
    m = B.mat(f"party{k}", col, 0.3, 6.0); PARTY.append(m)
for i, (wx, wz) in enumerate([(-1.35, 1.6), (1.35, 1.6), (-1.35, 4.2), (1.35, 4.2)]):
    B.box((2 + wx, 13.75, wz), (0.95, 0.08, 0.95), PARTY[i % 4], bevel=False)
lights = []
for i, col in enumerate([(1, 0.1, 0.6), (0.1, 0.6, 1), (0.6, 1, 0.1)]):
    ld = bpy.data.lights.new("Party", "POINT"); o = bpy.data.objects.new("Party", ld); bpy.context.collection.objects.link(o)
    o.location = (-1 + i * 3, 12, 2.5); ld.color = col; ld.energy = 0
    lights.append(o)
F = int(SEC * FPS) + 2
for f in range(1, F + 1, 2):
    for i, o in enumerate(lights):
        o.data.energy = 900 if ((f // 2 + i) % 3 == 0) else 150; o.data.keyframe_insert("energy", frame=f)
dancers = []
cols = [(0.9, 0.2, 0.2), (0.2, 0.5, 0.9), (0.95, 0.7, 0.1), (0.6, 0.3, 0.8), (0.2, 0.75, 0.3), (1, 1, 1)]
for k in range(8):
    x, y = -3 + (k % 4) * 2.2, 11.6 + (k // 4) * 1.0
    r, h, l = B.person(f"d{k}", (x, y, 0), cols[k % 6], (0.2, 0.2, 0.25), math.pi * (0.9 + 0.2 * (k % 2)), hair=[None, (0.3, 0.18, 0.08)][k % 2])
    for f in range(1, F + 1, 3):
        up = ((f // 3 + k) % 2)
        r.location = (x, y, 0.35 * up); r.keyframe_insert("location", frame=f)
        l["armL"].rotation_euler[0] = -2.6 if up else -1.6; l["armR"].rotation_euler[0] = -1.6 if up else -2.6
        l["armL"].keyframe_insert("rotation_euler", index=0, frame=f); l["armR"].keyframe_insert("rotation_euler", index=0, frame=f)
# lonely hero dribbling + running
hero, hh, hl = B.person("hero", (-1, 0, 0), (0.15, 0.15, 0.18), (0.15, 0.15, 0.18), math.pi / 2, hair=(0.1, 0.08, 0.06))
bpy.ops.mesh.primitive_uv_sphere_add(radius=0.3, location=(0, 0, 0.3)); ball = bpy.context.object
ball.data.materials.append(B.mat("ball", (0.95, 0.45, 0.1)))
for f in range(1, F + 1):
    t = f / FPS
    x = -3 + 6 * (0.5 - 0.5 * math.cos(t * 0.9))
    hero.location = (x, 0, 0); hero.rotation_euler[2] = math.pi / 2 if math.sin(t * 0.9) >= 0 else -math.pi / 2
    hero.keyframe_insert("location", frame=f); hero.keyframe_insert("rotation_euler", index=2, frame=f)
    ph = math.sin(t * 9)
    for k, s in (("legL", 1), ("legR", -1), ("armL", -1)):
        hl[k].rotation_euler[0] = ph * s * 0.7; hl[k].keyframe_insert("rotation_euler", index=0, frame=f)
    hl["armR"].rotation_euler[0] = -0.6 - 0.4 * abs(ph); hl["armR"].keyframe_insert("rotation_euler", index=0, frame=f)
    side = 0.6 if hero.rotation_euler[2] > 0 else -0.6
    ball.location = (x + side * 0.3, -0.75, 0.3 + 1.1 * abs(math.sin(t * 6))); ball.keyframe_insert("location", frame=f)
B.lighting("night")
T = B.empty("t"); bpy.ops.object.camera_add(); cam = bpy.context.object; sc.camera = cam
c = cam.constraints.new("TRACK_TO"); c.target = T; c.track_axis = "TRACK_NEGATIVE_Z"; c.up_axis = "UP_Y"
shots = [(0, 0.40, (2, 2, 3), (2, 5, 3.2), (2, 13, 2), (1, 13, 2.2), 26),
         (0.40, 0.555, (6, -8, 3), (4, -7, 2.6), (0, 0, 1.5), (0, 0, 1.5), 28),
         (0.555, 1.0, (0, -5, 2), (0, -4.2, 1.9), (0, 0, 1.6), (0, 0, 1.6), 32)]
os.makedirs(OUT, exist_ok=True)
for i, (a, b, ca, cb, ta, tb, lens) in enumerate(shots):
    f0, f1 = int(a * SEC * FPS) + 1, int(b * SEC * FPS) + 1
    cam.animation_data_clear(); T.animation_data_clear(); cam.data.lens = lens
    cam.location = ca; cam.keyframe_insert("location", frame=f0); cam.location = cb; cam.keyframe_insert("location", frame=f1)
    T.location = ta; T.keyframe_insert("location", frame=f0); T.location = tb; T.keyframe_insert("location", frame=f1)
    if i == 2:  # follow hero
        cam.animation_data_clear(); T.animation_data_clear()
        for f in range(f0, f1 + 1):
            sc.frame_set(f); hx = hero.matrix_world.translation.x
            cam.location = (hx, -4.6, 1.9); cam.keyframe_insert("location", frame=f)
            T.location = (hx, 0, 1.6); T.keyframe_insert("location", frame=f)
    sc.frame_start, sc.frame_end = f0, f1
    os.makedirs(f"{OUT}/{i}", exist_ok=True); sc.render.filepath = f"{OUT}/{i}/f_"
    bpy.ops.render.render(animation=True); print("SHOT", i, flush=True)

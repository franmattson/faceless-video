"""Render blocky 3D shots for story2 with Blender. usage: bvenv python render_story2.py timing.json outdir [only_shot_ids]"""
import bpy, sys, os, json, math, time
sys.path.insert(0, "/tmp/work")
import blk_world as B
from mathutils import Vector

TIM = json.load(open(sys.argv[1])); OUT = sys.argv[2]
ONLY = set(sys.argv[3].split(",")) if len(sys.argv) > 3 and sys.argv[3] not in ("", "all") else None
FPS = 10
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"; sc.cycles.samples = 5; sc.cycles.use_denoising = True
sc.cycles.max_bounces = 2; sc.render.use_persistent_data = True
sc.render.resolution_x, sc.render.resolution_y = 360, 640
sc.view_settings.view_transform = "Standard"; sc.view_settings.look = "None"
sc.render.image_settings.file_format = "JPEG"; sc.render.image_settings.quality = 92
P = B.palette()
TOTAL = int(TIM["dur"] * FPS) + 20

# ---------- town ----------
MAPLE = (26.7, 21.3); HOME = (26.7, 10.7)
B.build_town(P, n=4, skip={(1, 1, 2.7, -2.7), (1, 0, 2.7, 2.7)})
B.house(*MAPLE, P, face=0, grey=True, h=5.6)
B.house(*HOME, P, face=1, wall=P["walls"][6], h=5.6, lit=True)
for x in range(-56, 64, 16):
    for y in (13.4, 18.6, -2.6, 2.6):
        if (x + 4, y) in ((28, 18.6), (28, 13.4)): continue
        B.streetlight(x + 4, y, P)
B.town_people(P, 30, TOTAL)
crowd = []
for k in range(10):
    r, _, _ = B.person(f"crowd{k}", (22.5 + (k % 5) * 1.6 + (k // 5) * 0.8, 14.4 + (k // 5) * 1.3, 0), (0.35, 0.35, 0.38), (0.2, 0.2, 0.22), 0,
                       skin=(0.85, 0.82, 0.75))
    crowd.append(r)
# ---------- wrist set ----------
WX = 1000
B.box((WX, 0, -0.5), (40, 40, 1), B.mat("dark", (0.03, 0.03, 0.05)), bevel=False)
B.box((WX, 0, 0.6), (6, 1.3, 1.1), B.mat("arm", B.SKIN)); B.box((WX + 3.6, 0, 0.6), (1.4, 1.5, 1.0), B.mat("arm", B.SKIN))
B.box((WX - 0.4, 0, 0.62), (2.6, 1.36, 1.14), B.mat("band", (0.05, 0.15, 0.25), 0.3, 0.0))
bpy.ops.object.text_add(location=(WX - 0.4, -0.05, 1.2)); TXT = bpy.context.object
TXT.data.body = "100"; TXT.data.size = 0.95; TXT.data.extrude = 0.02; TXT.data.align_x = "CENTER"; TXT.data.align_y = "CENTER"
TXTM = B.mat("num", (0.3, 0.85, 1.0), 0.2, 3.0); TXT.data.materials.append(TXTM)
bpy.ops.object.light_add(type="AREA", location=(WX, -3, 6)); WL = bpy.context.object; WL.data.energy = 900; WL.data.size = 5
WL.rotation_euler = (math.radians(30), 0, 0)

# ---------- classroom ----------
CX = 600
B.box((CX, 0, -0.05), (16, 14, 0.1), P["floor"], bevel=False)
B.box((CX, 7, 2.5), (16, 0.3, 5), P["wall_in"], bevel=False); B.box((CX - 8, 0, 2.5), (0.3, 14, 5), P["wall_in"], bevel=False)
B.box((CX + 8, 0, 2.5), (0.3, 14, 5), P["wall_in"], bevel=False)
B.box((CX, 6.8, 2.6), (7, 0.1, 2.4), P["board"], bevel=False)
kids = []
for r_ in range(3):
    for c in range(4):
        x, y = CX - 4.5 + c * 3, 1.5 - r_ * 3
        B.box((x, y + 0.7, 1.0), (1.8, 1.0, 0.15), P["desk"])
        k, h, l = B.person(f"kid{r_}{c}", (x, y, -0.3), [(0.2, 0.5, 0.9), (0.9, 0.3, 0.3), (0.3, 0.8, 0.4), (0.95, 0.75, 0.2)][c], (0.2, 0.2, 0.25), math.pi,
                           hair=[(0.3, 0.18, 0.08), None, (0.1, 0.08, 0.06)][r_], scale=0.8)
        kids.append((k, h, l))
teacher, th, tl = B.person("teacher", (CX + 3, 5.2, 0), (0.6, 0.3, 0.7), (0.2, 0.2, 0.25), 0, hair=(0.5, 0.5, 0.5))
# ---------- cemetery ----------
GX = -600
B.box((GX, 0, -1), (60, 60, 2), P["grass"])
for i in range(-3, 4):
    for j in range(0, 3):
        B.box((GX + i * 3.5, j * 4 + 2, 0.7), (1.4, 0.4, 1.4 + (i == 0 and j == 0) * 0.3), P["stone"])
B.box((GX, 0.8, 0.15), (2.2, 1.4, 0.3), B.mat("flow", (0.95, 0.4, 0.6))); B.box((GX + 6, 6, 1.5), (0.6, 0.6, 3), P["trunk"]); B.box((GX + 6, 6, 3.8), (3, 3, 2.4), P["leaf"])
# ---------- kitchen ----------
KX, KY = 600, 200
B.box((KX, KY, -0.05), (14, 12, 0.1), B.mat("tile", (0.9, 0.9, 0.85)), bevel=False)
B.box((KX, KY + 6, 2.5), (14, 0.3, 5), B.mat("kwall", (0.98, 0.9, 0.7)), bevel=False); B.box((KX - 7, KY, 2.5), (0.3, 12, 5), B.mat("kwall", (0.98, 0.9, 0.7)), bevel=False)
B.box((KX, KY + 5.2, 0.9), (12, 1.4, 1.8), P["cab"]); B.box((KX, KY + 5.2, 1.85), (12.2, 1.6, 0.12), P["counter"]); B.box((KX, KY + 5.7, 3.6), (12, 0.8, 1.4), P["cab"])
B.box((KX - 3, KY + 5.86, 3.0), (2.4, 0.1, 1.6), P["win"])
maya, mh, ml = B.person("maya", (KX - 1.2, KY + 1.0, 0), (0.98, 0.8, 0.15), (0.2, 0.35, 0.75), -math.pi * 0.35, hair=(0.45, 0.25, 0.1))
mom, mmh, mml = B.person("mom", (KX + 1.4, KY + 2.2, 0), (0.25, 0.6, 0.35), (0.25, 0.22, 0.3), math.pi * 0.7, hair=(0.3, 0.18, 0.1), scale=1.08)
# ---------- zeros living room ----------
ZX, ZY = 600, 400
dm = P["dimwall"]
B.box((ZX, ZY, -0.05), (14, 12, 0.1), B.mat("rug", (0.3, 0.12, 0.1)), bevel=False)
B.box((ZX, ZY + 6, 2.5), (14, 0.3, 5), dm, bevel=False); B.box((ZX - 7, ZY, 2.5), (0.3, 12, 5), dm, bevel=False); B.box((ZX + 7, ZY, 2.5), (0.3, 12, 5), dm, bevel=False)
B.box((ZX + 6.84, ZY, 2.4), (0.05, 3, 2.4), P["curtain"], bevel=False)
for k, (x, y, rot) in enumerate([(-2.5, 2.5, math.pi), (0, 2.5, math.pi), (2.5, 2.5, math.pi), (-3.5, -0.5, -math.pi / 2), (3.5, -0.5, math.pi / 2)]):
    B.box((ZX + x, ZY + y + (0.5 if rot == math.pi else 0), 0.5), (2.0, 1.6, 1.0), P["sofa"])
    z, zh, zl = B.person(f"zero{k}", (ZX + x, ZY + y, -0.2), (0.4, 0.4, 0.42), (0.25, 0.25, 0.28), rot, skin=(0.85, 0.82, 0.75))
bpy.ops.object.light_add(type="POINT", location=(ZX - 4, ZY + 4, 2.5)); ZL = bpy.context.object; ZL.data.energy = 900; ZL.data.color = (1, 0.7, 0.4)
ZL.name = "ZLAMP"
# ---------- front door ----------
DX, DY = 600, 600
B.box((DX, DY, -0.05), (8, 8, 0.1), P["floor"], bevel=False)
B.box((DX, DY + 3, 2.5), (8, 0.3, 5), B.mat("hall", (0.75, 0.7, 0.62)), bevel=False)
DOOR = B.box((DX, DY + 2.8, 1.6), (1.8, 0.2, 3.2), P["door"]); B.box((DX + 0.6, DY + 2.65, 1.6), (0.18, 0.12, 0.18), B.mat("knob", (0.85, 0.7, 0.3), 0.2))
B.box((DX, DY + 2.7, 2.9), (0.8, 0.05, 0.4), B.mat("doorglass", (0.6, 0.75, 1.0), 0.1, 1.5))

CAM_T = B.empty("camtarget")
bpy.ops.object.camera_add(); CAM = bpy.context.object; sc.camera = CAM
con = CAM.constraints.new("TRACK_TO"); con.target = CAM_T; con.track_axis = "TRACK_NEGATIVE_Z"; con.up_axis = "UP_Y"


def keycam(f0, f1, a, b, ta, tb, lens):
    CAM.animation_data_clear(); CAM_T.animation_data_clear()
    CAM.data.lens = lens
    CAM.location = a; CAM.keyframe_insert("location", frame=f0); CAM.location = b; CAM.keyframe_insert("location", frame=f1)
    CAM_T.location = ta; CAM_T.keyframe_insert("location", frame=f0); CAM_T.location = tb; CAM_T.keyframe_insert("location", frame=f1)


# shot: (sentence index, light, number, cam a, cam b, target a, target b, lens)
def V(*a): return a
T = V
import importlib
STORYMOD = importlib.import_module(sys.argv[4])
import random as _r
_rng = _r.Random(hash(sys.argv[4]) % 10000)
def auto_shot(tag):
    j = lambda v, s=1.0: v + _rng.uniform(-s, s)
    wr = lambda n, near: ("wrist", n, ((WX - 0.6, -2.6, 2.4) if near else (WX - 2.5, -4.5, 3.2)), ((WX - 0.4, -2.2, 2.3) if near else (WX - 1.4, -3.3, 2.6)), (WX - 0.4, 0, 1.2), (WX - 0.4, 0, 1.2), 50 if near else 42)
    if tag.startswith("wrist:"): return wr(tag[6:], _rng.random() < 0.5)
    kind, _, light = tag.partition("_"); light = light or "day"
    if kind == "aerial":
        cx, cy = _rng.uniform(-30, 30), _rng.uniform(-30, 30); ang = _rng.uniform(0, 6.28); r = _rng.uniform(45, 70); h = _rng.uniform(35, 55)
        a = (cx + r * math.cos(ang), cy + r * math.sin(ang), h); b = (cx + r * math.cos(ang + 0.25), cy + r * math.sin(ang + 0.25), h - 3)
        return (light, None, a, b, (cx, cy, 0), (cx, cy, 0), _rng.choice([24, 28, 32]))
    if kind == "street":
        k = _rng.choice([-2, -1, 1, 2]) * 16 + _rng.choice([-1.6, 1.6]); x0 = _rng.uniform(-40, 10); d = _rng.choice([1, -1])
        if _rng.random() < 0.5:
            return (light, None, (x0, k, j(2.0, .3)), (x0 + 8 * d, k, 2.1), (x0 + 40 * d, k, 1.5), (x0 + 48 * d, k, 1.5), 28)
        return (light, None, (k, x0, j(2.0, .3)), (k, x0 + 8 * d, 2.1), (k, x0 + 40 * d, 1.5), (k, x0 + 48 * d, 1.5), 28)
    if kind == "house":  # the yellow family home from the street
        return (light, None, (j(24, 2), 15.5, 2.2), (j(26, 1), 15.8, 2.4), (26.7, 10.7, 3), (26.7, 10.7, 3.2), 26)
    if kind == "maple":
        return (light, None, (j(26.7, 1.5), 14.8, 2), (26.7, 15.8, 2.4), (26.7, 21, 3), (26.7, 21, 3.4), 30)
    if kind == "crowd":
        return ("night", None, (26.7, 13.0, 4.6), (26.7, 13.0, 4.2), (26.7, 19, 1.0), (26.7, 19, 1.4), 20)
    if kind == "class":
        return ("indoor", None, (CX + j(0, 5), -6, 4.5), (CX + j(0, 3), -5, 4), (CX, 2, 1.3), (CX, 2, 1.3), 26)
    if kind == "kitchen":
        return ("indoor" if light == "day" else "night_in", None, (KX - 5, KY - 5, 3), (KX - 4, KY - 4, 2.8), (KX, KY + 1.6, 1.8), (KX, KY + 1.6, 1.8), 30)
    if kind == "mom":
        return ("indoor" if light == "day" else "night_in", None, (KX - 1, KY - 3, 2.2), (KX - 0.6, KY - 2.2, 2.3), (KX + 1.4, KY + 2.2, 2.3), (KX + 1.4, KY + 2.2, 2.3), 45)
    if kind == "zeros":
        return ("indoor_dim", None, (ZX, ZY - 5.5, 3.2), (ZX, ZY - 3.8, 2.8), (ZX, ZY + 1.5, 1.6), (ZX, ZY + 1.5, 1.6), 26)
    if kind == "door":
        return ("door", None, (DX, DY - 3, 1.8), (DX, DY - 1.4, 1.8), (DX, DY + 2.8, 1.8), (DX, DY + 2.8, 1.9), 30)
    if kind == "grave":
        return ("golden", None, (GX - 8, -10, 3), (GX + 4, -10, 3.5), (GX, 2, 0.8), (GX, 2, 0.8), 30)
    raise ValueError(tag)
if hasattr(STORYMOD, "shots"):
    SHOTS = STORYMOD.shots(WX=WX, CX=CX, GX=GX, KX=KX, KY=KY, ZX=ZX, ZY=ZY, DX=DX, DY=DY)
else:
    SHOTS = {i: [auto_shot(tg) for tg in st[1]] for i, st in enumerate(STORYMOD.STORY)}
CROWD_FROM = getattr(STORYMOD, 'CROWD_FROM', 999)
CROWD_TO = getattr(STORYMOD, 'CROWD_TO', 999)
OPEN_FROM = getattr(STORYMOD, 'OPEN_FROM', 999)
segs = TIM["segs"]
plan = []
for sg in segs:
    i = sg["i"]; start = 0 if i == 0 else sg["s0"] - 0.0; end = segs[i + 1]["s0"] if i + 1 < len(segs) else TIM["dur"]
    shots = SHOTS[i]; n = len(shots)
    for k, s in enumerate(shots):
        a = start + (end - start) * k / n; b = start + (end - start) * (k + 1) / n
        plan.append((f"{i:02d}{k}", a, b, s))
plan[0] = (plan[0][0], 0.0, plan[0][2], plan[0][3])
json.dump([(p[0], p[1], p[2]) for p in plan], open(f"{OUT}/plan.json", "w"))
curtain_bsdf = P["curtain"].node_tree.nodes["Principled BSDF"]

for sid, a, b, (light, num, ca, cb, ta, tb, lens) in plan:
    if ONLY and sid not in ONLY: continue
    f0 = int(a * FPS) + 1; f1 = max(f0 + 1, int(b * FPS) + 1)
    if light == "wrist":
        B.lighting("night"); TXT.data.body = num
        col = (1.0, 0.15, 0.1) if num in ("0", "1") else (0.3, 0.85, 1.0)
        TXTM.node_tree.nodes["Principled BSDF"].inputs["Emission Color"].default_value = (*col, 1)
        TXTM.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (*col, 1)
    elif light == "night_in":
        B.lighting("indoor_dim")
    elif light == "door":
        B.lighting("indoor_dim")
    else:
        B.lighting(light)
    ZL.hide_render = False
    # grey house: curtains open (warm white) only in shot 25+
    c = (1.0, 0.9, 0.7) if int(sid[:2]) >= OPEN_FROM else (0.9, 0.12, 0.08)
    curtain_bsdf.inputs["Emission Color"].default_value = (*c, 1); curtain_bsdf.inputs["Base Color"].default_value = (*c, 1)
    for r in crowd:
        for o in [r] + list(r.children_recursive): o.hide_render = not (CROWD_FROM <= int(sid[:2]) < CROWD_TO)
    keycam(f0, f1, ca, cb, ta, tb, lens)
    sc.frame_start, sc.frame_end = f0, f1
    os.makedirs(f"{OUT}/{sid}", exist_ok=True)
    sc.render.filepath = f"{OUT}/{sid}/f_"
    t = time.time(); bpy.ops.render.render(animation=True)
    print("SHOT", sid, f1 - f0 + 1, "frames", round(time.time() - t, 1), "s", flush=True)

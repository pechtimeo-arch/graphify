# Modèles 3D des avions de "Avion en papier".
# Convention : le nez pointe vers +Y, le haut est +Z, 1 unité Blender = 1 stud Roblox.
# Chaque objet s'appelle "<Avion>__<Piece>" pour que le jeu sache quelle couleur lui donner.
import bpy, bmesh, math, sys, os
from mathutils import Vector, Matrix

OUT = os.path.dirname(os.path.abspath(__file__))

# --- nettoyage -------------------------------------------------------------
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

def rgb(r, g, b):
    return (r / 255, g / 255, b / 255, 1)

_mats = {}
def mat(color, glass=False, neon=False):
    key = (tuple(round(c, 3) for c in color), glass, neon)
    if key in _mats:
        return _mats[key]
    m = bpy.data.materials.new("M%d" % len(_mats))
    m.diffuse_color = color
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = color
        bsdf.inputs["Roughness"].default_value = 0.1 if glass else 0.7
        if neon:
            bsdf.inputs["Emission Color"].default_value = color
            bsdf.inputs["Emission Strength"].default_value = 2.0
        if glass:
            bsdf.inputs["Alpha"].default_value = 0.55
    _mats[key] = m
    return m

PLANE_X = {}
current = {"name": None, "off": 0.0}

def start(name, offset):
    current["name"] = name
    current["off"] = offset
    PLANE_X[name] = offset

def make_obj(part, bm, color, smooth=False, glass=False, neon=False):
    name = "%s__%s" % (current["name"], part)
    me = bpy.data.meshes.new(name)
    bm.normal_update()
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = smooth
    ob = bpy.data.objects.new(name, me)
    scene.collection.objects.link(ob)
    me.materials.append(mat(color, glass, neon))
    ob.location.x = current["off"]
    return ob

def poly(part, verts, faces, color, thick=0.0, mirror=False, bevel=0.0, smooth=False, neon=False):
    bm = bmesh.new()
    vs = [bm.verts.new(Vector(v)) for v in verts]
    for f in faces:
        bm.faces.new([vs[i] for i in f])
    ob = make_obj(part, bm, color, smooth=smooth, neon=neon)
    if thick > 0:
        s = ob.modifiers.new("epaisseur", "SOLIDIFY")
        s.thickness = thick
        s.offset = 0
    if mirror:
        m = ob.modifiers.new("miroir", "MIRROR")
        m.use_axis[0] = True
        m.use_clip = False
        m.use_mirror_merge = False
    if bevel > 0:
        b = ob.modifiers.new("arrondi", "BEVEL")
        b.width = bevel
        b.segments = 2
        b.limit_method = "ANGLE"
    return ob

def revolve(part, profile, color, segs=24, axis="Y", smooth=True, glass=False, neon=False, center=(0, 0, 0)):
    """profile = liste de (rayon, position le long de l'axe). Rayon 0 = pointe."""
    bm = bmesh.new()
    rings = []
    cx, cy, cz = center
    for (r, a) in profile:
        if r <= 1e-6:
            if axis == "Y":
                rings.append([bm.verts.new((cx, cy + a, cz))])
            else:
                rings.append([bm.verts.new((cx, cy, cz + a))])
            continue
        ring = []
        for i in range(segs):
            t = 2 * math.pi * i / segs
            if axis == "Y":
                ring.append(bm.verts.new((cx + r * math.cos(t), cy + a, cz + r * math.sin(t))))
            else:
                ring.append(bm.verts.new((cx + r * math.cos(t), cy + r * math.sin(t), cz + a)))
        rings.append(ring)
    for i in range(len(rings) - 1):
        A, B = rings[i], rings[i + 1]
        if len(A) == 1 and len(B) == 1:
            continue
        if len(A) == 1:
            for j in range(segs):
                bm.faces.new([A[0], B[(j + 1) % segs], B[j]])
        elif len(B) == 1:
            for j in range(segs):
                bm.faces.new([A[j], A[(j + 1) % segs], B[0]])
        else:
            for j in range(segs):
                bm.faces.new([A[j], A[(j + 1) % segs], B[(j + 1) % segs], B[j]])
    # bouchons si les bouts ne sont pas des pointes
    if len(rings[0]) > 1:
        bm.faces.new(list(reversed(rings[0])))
    if len(rings[-1]) > 1:
        bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return make_obj(part, bm, color, smooth=smooth, glass=glass, neon=neon)

def ellipsoid(part, center, radii, color, segs=20, rings=12, glass=False, neon=False, smooth=True):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=1.0)
    bmesh.ops.scale(bm, vec=Vector(radii), verts=bm.verts)
    bmesh.ops.translate(bm, vec=Vector(center), verts=bm.verts)
    return make_obj(part, bm, color, smooth=smooth, glass=glass, neon=neon)

def lerp(a, b, t):
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))

def add(a, b):
    return tuple(a[i] + b[i] for i in range(3))

# --- AVION EN PAPIER (dart) ------------------------------------------------
def dart(nose, tail, span, tipz, keel, c_wing, c_stripe, c_keel, c_winglet, stripe_neon=False, winglet_neon=False):
    N = (0.0, nose, 0.0)
    R = (0.0, tail, 0.0)
    M = (span * 0.38, tail, 0.12)
    T = (span, tail + 0.3, tipz)
    # aile droite en 2 facettes (pli), miroir pour la gauche
    poly("Aile", [N, R, M, T], [(0, 1, 2), (0, 2, 3)], c_wing, thick=0.07, mirror=True)
    # bande colorée le long du bord d'attaque
    def edge(t):
        return lerp(N, T, t)
    def inner(t):
        return lerp(N, M, t)
    p1, p2 = edge(0.42), edge(0.86)
    q1 = lerp(p1, inner(0.42), 0.28)
    q2 = lerp(p2, inner(0.86), 0.28)
    up = (0, 0, 0.06)
    poly("Bande", [add(p1, up), add(p2, up), add(q2, up), add(q1, up)], [(0, 1, 2, 3)], c_stripe, thick=0.03, mirror=True, neon=stripe_neon)
    # quille (le "corps" plié sous l'avion)
    K1 = (0.06, nose * 0.55, -keel * 0.35)
    K2 = (0.22, tail + 0.35, -keel)
    poly("Corps", [N, K1, K2, R], [(0, 1, 2, 3)], c_keel, thick=0.06, mirror=True)
    # winglets relevés au bout des ailes
    W1 = T
    W2 = lerp(N, T, 0.8)
    W3 = add(T, (0.12, -0.1, 0.75 * (span / 3.6) ** 0.5))
    poly("Winglet", [W1, W2, W3], [(0, 1, 2)], c_winglet, thick=0.06, mirror=True, neon=winglet_neon)

def star(part, center, r1, r2, depth, color, neon=True):
    verts = []
    for i in range(10):
        a = math.pi / 2 + i * math.pi / 5
        r = r1 if i % 2 == 0 else r2
        verts.append((center[0] + r * math.cos(a), center[1], center[2] + r * math.sin(a)))
    ob = poly(part, verts, [tuple(range(10))], color, thick=depth, neon=neon)
    ob.modifiers.new("arrondi", "BEVEL").width = 0.04
    return ob

# 1) Classique
start("Classique", 0)
dart(3.4, -3.3, 3.6, 0.5, 1.0, rgb(252, 252, 248), rgb(255, 120, 60), rgb(225, 228, 235), rgb(255, 120, 60))

# 2) Flèche (fine et longue)
start("Fleche", 12)
dart(4.2, -3.8, 1.55, 0.25, 1.15, rgb(230, 55, 60), rgb(255, 250, 245), rgb(150, 30, 40), rgb(255, 250, 245))

# 3) Comète (flèche cosmique + étoile)
start("Comete", 24)
dart(4.3, -3.9, 1.6, 0.3, 1.15, rgb(40, 60, 150), rgb(255, 210, 70), rgb(30, 40, 110), rgb(120, 220, 255), stripe_neon=True, winglet_neon=True)
star("Etoile", (0, -3.6, 0.9), 0.75, 0.32, 0.18, rgb(255, 240, 150))

# 4) Planeur
start("Planeur", 36)
revolve("Corps", [(0, 3.75), (0.22, 3.6), (0.4, 3.15), (0.47, 2.4), (0.45, 1.2), (0.36, 0.0), (0.24, -1.6), (0.15, -3.3), (0.11, -4.0), (0, -4.1)], rgb(250, 250, 255))
ellipsoid("Cockpit", (0, 2.15, 0.3), (0.3, 0.95, 0.3), rgb(120, 200, 255), glass=True)
# aile droite : effilée, avec dièdre
wing = [(0.25, 1.45, 0.18), (0.25, 0.15, 0.18), (4.6, 0.35, 0.55), (4.6, 0.95, 0.55)]
poly("Aile", wing, [(0, 1, 2, 3)], rgb(250, 250, 255), thick=0.14, mirror=True, bevel=0.04)
poly("Bout", [(4.6, 0.95, 0.55), (4.6, 0.35, 0.55), (4.95, 0.5, 0.95), (4.95, 0.85, 1.0)], [(0, 1, 2, 3)], rgb(130, 190, 255), thick=0.1, mirror=True, bevel=0.03)
poly("Stab", [(0.1, -3.45, 0.1), (0.1, -4.0, 0.1), (1.55, -3.95, 0.18), (1.55, -3.65, 0.18)], [(0, 1, 2, 3)], rgb(130, 190, 255), thick=0.1, mirror=True, bevel=0.03)
poly("Derive", [(0, -3.0, 0.2), (0, -4.05, 0.15), (0, -4.25, 1.45), (0, -3.85, 1.45)], [(0, 1, 2, 3)], rgb(80, 120, 200), thick=0.12, bevel=0.04)

# 5) Grue en origami
start("Grue", 48)
pink, pink2, dark = rgb(255, 140, 185), rgb(255, 200, 225), rgb(220, 90, 140)
body = [(0, 1.1, 0.0), (0, -1.1, 0.0), (0.55, 0, 0.05), (-0.55, 0, 0.05), (0, 0, 0.75), (0, 0, -0.55)]
poly("Corps", body, [(0, 2, 4), (2, 1, 4), (1, 3, 4), (3, 0, 4), (0, 5, 2), (2, 5, 1), (1, 5, 3), (3, 5, 0)], pink)
# cou + tête pliée
poly("Cou", [(0.12, 0.7, -0.15), (-0.12, 0.7, -0.15), (0, 0.95, 0.15), (0, 3.05, 1.75)], [(0, 1, 3), (1, 2, 3), (2, 0, 3), (0, 2, 1)], pink)
poly("Tete", [(0.08, 3.0, 1.6), (-0.08, 3.0, 1.6), (0, 3.15, 1.85), (0, 3.75, 1.3)], [(0, 1, 3), (1, 2, 3), (2, 0, 3), (0, 2, 1)], dark)
poly("Queue", [(0.12, -0.7, -0.15), (-0.12, -0.7, -0.15), (0, -0.95, 0.15), (0, -3.6, 1.95)], [(0, 3, 1), (1, 3, 2), (2, 3, 0), (0, 1, 2)], pink)
# ailes : grand triangle plié en deux facettes
poly("Aile", [(0.05, 0.95, 0.55), (0.05, -0.95, 0.55), (1.8, -0.15, 1.05), (3.5, -0.75, 1.55)], [(0, 1, 2), (0, 2, 3)], pink2, thick=0.06, mirror=True)
poly("Pli", [(1.8, -0.15, 1.1), (3.5, -0.75, 1.6), (2.4, -0.75, 1.3)], [(0, 1, 2)], rgb(235, 150, 190), thick=0.03, mirror=True)

# 6) Avion à hélice
start("Helice", 60)
revolve("Fuselage", [(0, 2.75), (0.62, 2.75), (0.7, 2.2), (0.72, 1.2), (0.62, 0.0), (0.45, -1.3), (0.28, -2.5), (0.18, -3.2), (0, -3.3)], rgb(190, 140, 90), segs=20)
revolve("Nez", [(0.62, 2.7), (0.74, 2.75), (0.74, 3.05), (0.5, 3.15), (0, 3.15)], rgb(110, 80, 50), segs=20)
revolve("Moyeu", [(0.32, 3.1), (0.3, 3.35), (0.18, 3.6), (0, 3.7)], rgb(230, 80, 60), segs=16)
for i, ang in enumerate((0, math.pi)):
    # pale vrillée : on part d'une pale verticale
    bm = bmesh.new()
    pts = []
    for k in range(6):
        h = 0.25 + k * 0.25
        w = 0.2 * (1 - (k / 6) ** 2) + 0.06
        tw = math.radians(25 - k * 4)
        pts.append((h, w, tw))
    verts = []
    for (h, w, tw) in pts:
        a = (-w * math.cos(tw), -w * math.sin(tw))
        b = (w * math.cos(tw), w * math.sin(tw))
        verts.append(((a[0], 3.42 + a[1] * 0.3, h), (b[0], 3.42 + b[1] * 0.3, h)))
    vv = [(bm.verts.new(v[0]), bm.verts.new(v[1])) for v in verts]
    for k in range(len(vv) - 1):
        bm.faces.new([vv[k][0], vv[k][1], vv[k + 1][1], vv[k + 1][0]])
    rot = Matrix.Rotation(ang, 4, "Y")
    bmesh.ops.rotate(bm, verts=bm.verts, cent=(0, 3.42, 0), matrix=rot)
    ob = make_obj("Helice%d" % (i + 1), bm, rgb(240, 235, 220), smooth=True)
    s = ob.modifiers.new("epaisseur", "SOLIDIFY")
    s.thickness = 0.06
ellipsoid("Cockpit", (0, 0.75, 0.62), (0.42, 0.75, 0.38), rgb(120, 200, 255), glass=True)
wing = [(0.5, 1.55, -0.2), (0.5, 0.3, -0.2), (3.7, 0.45, 0.12), (4.15, 0.65, 0.15), (4.2, 1.05, 0.15), (3.8, 1.4, 0.12)]
poly("Aile", wing, [(0, 1, 2, 3, 4, 5)], rgb(255, 205, 60), thick=0.18, mirror=True, bevel=0.06)
poly("Stab", [(0.1, -2.55, 0.0), (0.1, -3.2, 0.0), (1.4, -3.1, 0.05), (1.55, -2.8, 0.05), (1.35, -2.55, 0.05)], [(0, 1, 2, 3, 4)], rgb(255, 205, 60), thick=0.12, mirror=True, bevel=0.04)
poly("Derive", [(0, -2.2, 0.2), (0, -3.25, 0.1), (0, -3.25, 1.2), (0, -2.95, 1.35)], [(0, 1, 2, 3)], rgb(230, 80, 60), thick=0.12, bevel=0.05)

# 7) Fusée
start("Fusee", 72)
revolve("Corps", [(0.92, 2.0), (1.0, 1.2), (1.02, 0.0), (1.0, -2.4), (0.86, -3.05)], rgb(250, 248, 240), segs=28)
revolve("Nez", [(0.93, 1.95), (0.93, 2.05), (0.82, 2.9), (0.58, 3.6), (0.28, 4.05), (0, 4.25)], rgb(230, 60, 60), segs=28)
revolve("Bande", [(1.04, -1.55), (1.04, -1.95)], rgb(230, 60, 60), segs=28)
revolve("Tuyere", [(0.5, -3.0), (0.62, -3.35), (0.78, -3.75), (0.58, -3.7), (0.42, -3.2)], rgb(80, 80, 90), segs=20)
# hublot
revolve("Hublot", [(0.4, 0.95), (0.4, 1.06), (0, 1.07)], rgb(80, 160, 255), segs=20, axis="Z", center=(0, 0.6, 0), neon=True)
revolve("Cadre", [(0.5, 0.92), (0.5, 1.02), (0.38, 1.06), (0.38, 0.95)], rgb(230, 60, 60), segs=20, axis="Z", center=(0, 0.6, 0))
for k in range(4):
    a = math.radians(45 + 90 * k)
    pts = [(0.85, -1.1), (2.05, -2.55), (2.05, -3.35), (0.85, -3.0)]
    verts = [(r * math.cos(a), y, r * math.sin(a)) for (r, y) in pts]
    poly("Aileron", verts, [(0, 1, 2, 3)], rgb(230, 60, 60), thick=0.16, bevel=0.05)

# 8) OVNI (couché, axe vertical)
start("Ovni", 84)
revolve("Disque", [(0, 0.38), (1.5, 0.34), (3.0, 0.14), (4.05, 0.0)], rgb(225, 230, 240), segs=40, axis="Z")
revolve("Rebord", [(4.05, 0.02), (4.12, -0.06), (4.05, -0.16)], rgb(170, 175, 195), segs=40, axis="Z")
revolve("Dessous", [(4.05, -0.16), (3.1, -0.45), (1.4, -0.7), (0, -0.78)], rgb(150, 155, 175), segs=40, axis="Z")
ellipsoid("Dome", (0, 0, 0.32), (1.55, 1.55, 1.25), rgb(150, 230, 255), segs=28, rings=14, glass=True)
ellipsoid("Alien", (0, 0, 0.75), (0.42, 0.42, 0.55), rgb(90, 255, 140), segs=16, rings=10)
ellipsoid("Oeil", (0.17, 0.36, 0.92), (0.12, 0.06, 0.16), rgb(20, 20, 30), segs=10, rings=6)
ellipsoid("Oeil", (-0.17, 0.36, 0.92), (0.12, 0.06, 0.16), rgb(20, 20, 30), segs=10, rings=6)
for k in range(10):
    a = 2 * math.pi * k / 10
    part = "LumiereA" if k % 2 == 0 else "LumiereB"
    col = rgb(90, 255, 140) if k % 2 == 0 else rgb(255, 230, 90)
    ellipsoid(part, (3.7 * math.cos(a), 3.7 * math.sin(a), 0.02), (0.26, 0.26, 0.2), col, segs=10, rings=6, neon=True)

# --- regroupe les objets de même nom (ex. 2 yeux) --------------------------
def join_same():
    groups = {}
    for ob in list(scene.objects):
        groups.setdefault(ob.name.split(".")[0], []).append(ob)
    for key, obs in groups.items():
        if len(obs) < 2:
            continue
        for o in obs:
            for m in list(o.modifiers):
                bpy.context.view_layer.objects.active = o
                bpy.ops.object.modifier_apply(modifier=m.name)
        bpy.ops.object.select_all(action="DESELECT")
        for o in obs:
            o.select_set(True)
        bpy.context.view_layer.objects.active = obs[0]
        bpy.ops.object.join()
        obs[0].name = key
join_same()

# --- export ---------------------------------------------------------------
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "avions.blend"))
bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.fbx(
    filepath=os.path.join(OUT, "avions_3d.fbx"),
    use_selection=False,
    apply_scale_options="FBX_SCALE_UNITS",
    use_mesh_modifiers=True,
    mesh_smooth_type="FACE",
    axis_forward="-Z",
    axis_up="Y",
)

# --- image d'aperçu ---------------------------------------------------------
cam_data = bpy.data.cameras.new("cam")
cam_data.type = "ORTHO"
cam_data.ortho_scale = 100
cam = bpy.data.objects.new("cam", cam_data)
scene.collection.objects.link(cam)
cam.location = (42, -55, 45)
cam.rotation_euler = (math.radians(55), 0, math.radians(0))
scene.camera = cam
sun = bpy.data.lights.new("soleil", "SUN")
sun.energy = 4
sun_ob = bpy.data.objects.new("soleil", sun)
sun_ob.rotation_euler = (math.radians(40), math.radians(15), math.radians(30))
scene.collection.objects.link(sun_ob)
scene.render.engine = "BLENDER_WORKBENCH"
scene.display.shading.light = "STUDIO"
scene.display.shading.color_type = "MATERIAL"
scene.display.shading.show_shadows = True
scene.display.shading.show_cavity = True
scene.render.resolution_x = 1800
scene.render.resolution_y = 700
scene.render.film_transparent = False
world = bpy.data.worlds.new("monde")
scene.world = world
scene.render.filepath = os.path.join(OUT, "apercu_avions.png")
bpy.ops.render.render(write_still=True)

print("OBJETS:", sorted(o.name for o in scene.objects if o.type == "MESH"))

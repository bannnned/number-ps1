# -*- coding: utf-8 -*-
# Генерация персонажей PS1-стиля v2 -> GLB для Godot (проект «НОМЕР»).
# Улучшенная анатомия: многогранная голова с лицом (глаза/брови/рот/нос/уши),
# шея, трапеция-торс с воротником и молнией, двусегментные руки/ноги, обувь.
# Окраска: ВЕРШИННЫЕ ЦВЕТА как МНОЖИТЕЛИ (база 1,1,1) поверх Godot-палитры
# npc.gd (материал каждой детали белый — палитра игры не затемняется).
# Запуск: blender --background --python gen_characters_v2.py
import bpy
import bmesh
import os
import math
from mathutils import Vector, Matrix, Euler

OUT_DIR = r"C:\Users\BANNED\Documents\Проект по умолчанию\nomer\game\assets\characters"
PREVIEW_DIR = r"C:\Users\BANNED\AppData\Local\Temp\opencode\char_previews"
DO_PREVIEW = True

# Палитры npc.gd (копия для расчёта превью и отладки; в игре умножаются шейдером).
PAL = {
    "guy": {"skin": (0.78, 0.64, 0.53), "hair": (0.17, 0.13, 0.09),
            "torso": (0.23, 0.27, 0.38), "arm": (0.23, 0.27, 0.38),
            "hand": (0.78, 0.64, 0.53), "hips": (0.17, 0.18, 0.23),
            "leg": (0.17, 0.18, 0.23), "foot": (0.10, 0.10, 0.10)},
    "girl": {"skin": (0.83, 0.69, 0.58), "hair": (0.29, 0.17, 0.10),
             "torso": (0.54, 0.23, 0.29), "arm": (0.54, 0.23, 0.29),
             "hand": (0.83, 0.69, 0.58), "hips": (0.20, 0.21, 0.24),
             "leg": (0.20, 0.21, 0.24), "foot": (0.11, 0.11, 0.12)},
    "friend": {"skin": (0.72, 0.59, 0.47), "hair": (0.11, 0.10, 0.09),
               "torso": (0.18, 0.26, 0.20), "arm": (0.18, 0.26, 0.20),
               "hand": (0.72, 0.59, 0.47), "hips": (0.15, 0.16, 0.17),
               "leg": (0.15, 0.16, 0.17), "foot": (0.06, 0.06, 0.06)},
    "npc": {"skin": (0.75, 0.63, 0.52), "hair": (0.20, 0.15, 0.11),
            "torso": (0.33, 0.31, 0.29), "arm": (0.33, 0.31, 0.29),
            "hand": (0.75, 0.63, 0.52), "hips": (0.24, 0.24, 0.25),
            "leg": (0.24, 0.24, 0.25), "foot": (0.08, 0.08, 0.08)},
}
PAL_ORDER = ["skin", "hair", "torso", "arm", "hand", "hips", "leg", "foot"]


def pal_for(mesh_name):
    key = mesh_name.lower()
    v = VARIANT_NOW
    for part in PAL_ORDER:
        if key.startswith(part):
            return PAL[v][part]
    return (0.8, 0.8, 0.8)


VARIANT_NOW = "guy"

# --- Утилиты ----------------------------------------------------------------


def clear_scene():
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for block in (bpy.data.meshes, bpy.data.materials, bpy.data.cameras):
        for b in list(block):
            if b.users == 0:
                block.remove(b)


def make_mat_white():
    m = bpy.data.materials.get("white")
    if m is None:
        m = bpy.data.materials.new("white")
        m.use_nodes = True
        nt = m.node_tree
        bsdf = nt.nodes.get("Principled BSDF")
        if bsdf is None:
            bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
        # Нода Color Attribute: экспортёр пишет реальные цвета как COLOR_0.
        vcol = nt.nodes.new("ShaderNodeVertexColor")
        vcol.layer_name = "col"
        nt.links.new(vcol.outputs["Color"], bsdf.inputs["Base Color"])
        if "Roughness" in bsdf.inputs:
            bsdf.inputs["Roughness"].default_value = 1.0
        if "Specular IOR Level" in bsdf.inputs:
            bsdf.inputs["Specular IOR Level"].default_value = 0.0
    return m


def box_geo(bm, center, size, rot=(0.0, 0.0, 0.0)):
    """Бокс: center/size в локальных координатах меша, rot в радианах XYZ."""
    M = (Matrix.Translation(Vector(center))
         @ Euler(rot, "XYZ").to_matrix().to_4x4()
         @ Matrix.Diagonal(Vector(size).to_4d()))
    bmesh.ops.create_cube(bm, size=1.0, matrix=M)


def paint(bm, painters):
    """painters: список (pred(v, c, n), color). Последний совпавший побеждает.
    v — координата вершины лупа, c — центр грани, n — нормаль грани."""
    bm.faces.ensure_lookup_table()
    layer = bm.loops.layers.color.verify()
    for f in bm.faces:
        c = f.calc_center_median()
        n = f.normal
        for lp in f.loops:
            col = (1.0, 1.0, 1.0, 1.0)
            for pred, color in painters:
                if pred(lp.vert.co, c, n):
                    col = (color[0], color[1], color[2], 1.0)
            lp[layer] = col


def lin2srgb(c):
    return c / 12.92 if c <= 0.0031308 else 1.055 * (c ** (1.0 / 2.4)) - 0.055


def to_object(name, bm, origin, parent=None):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    # BYTE_COLOR -> FLOAT_COLOR: иначе glTF-экспортёр дублирует слой (COLOR_0+COLOR_1).
    # Имя всегда "col": общий материал ссылается на него нодой Color Attribute,
    # тогда реальные цвета экспортируются как COLOR_0.
    # Компенсация sRGB: экспортёр конвертирует атрибут как display-цвет
    # (srgb_to_linear), поэтому пишем lin2srgb(V), чтобы в glTF осталось V.
    if me.color_attributes and me.color_attributes[0].data_type != "FLOAT_COLOR":
        old = me.color_attributes[0]
        new_attr = me.color_attributes.new("col", type="FLOAT_COLOR", domain="CORNER")
        for i in range(min(len(new_attr.data), len(old.data))):
            r, g, b, a = old.data[i].color
            new_attr.data[i].color = (lin2srgb(r), lin2srgb(g), lin2srgb(b), a)
        me.color_attributes.remove(old)
    elif me.color_attributes and me.color_attributes[0].name != "col":
        me.color_attributes[0].name = "col"
    me.validate(verbose=False)
    obj = bpy.data.objects.new(name, me)
    obj.location = origin
    me.materials.append(make_mat_white())
    if parent is not None:
        obj.parent = parent
    bpy.context.scene.collection.objects.link(obj)
    return obj


def mesh_object(name, origin, build, painters, parent=None):
    bm = bmesh.new()
    build(bm)
    paint(bm, painters)
    return to_object(name, bm, origin, parent)


def tris_of(obj):
    me = obj.data
    return sum(len(p.vertices) - 2 for p in me.polygons)


# --- Геометрия персонажа ----------------------------------------------------
# Система координат Blender: Z вверх, +Y — лицо (вперёд), +X — правая рука.
# Происхождения мешей = точки вращения анимацией npc.gd:
#   ArmL/R — плечо, LegL/R — середина ноги (проверено на walk-цикле v1),
#   Head (empty) — шея.


def build_head(variant):
    def build(bm):
        box_geo(bm, (0, 0, 0.075), (0.21, 0.225, 0.20))
        # Сетка лица: 6x6 ячеек на передней грани.
        front = [f for f in bm.faces if f.normal.y > 0.9]
        edges = []
        for f in front:
            edges.extend(f.edges)
        before = len(bm.faces)
        bmesh.ops.subdivide_edges(bm, edges=edges, cuts=5, use_grid_fill=True)
        cells = len([f for f in bm.faces if f.normal.y > 0.9])
        assert cells == 36, "face grid broken: %d" % cells
        # Подбородок: низ уже и глубже внутрь.
        for v in bm.verts:
            if abs(v.co.z + 0.025) < 1e-5:
                v.co.x *= 0.70
                v.co.y *= 0.82
        # Черепная коробка: верх чуть уже (яйцо).
        for v in bm.verts:
            if abs(v.co.z - 0.175) < 1e-5:
                v.co.x *= 0.90
                v.co.y *= 0.93
        # Нос — выступ-бокс (между ртом и глазами).
        box_geo(bm, (0, 0.116, 0.055), (0.032, 0.026, 0.03))
        # Уши.
        if variant["ears"]:
            for sx in (-1.0, 1.0):
                box_geo(bm, (sx * 0.111, -0.005, 0.06), (0.014, 0.032, 0.05))
    return build


def head_painters(variant):
    P = []
    row = 0.03333
    xcol = 0.035
    # Щетина: градиентная зона ниже z=0.02 (низ лица, челюсть, затылок).
    if variant.get("stubble"):
        st = variant["stubble"]
        P.append((lambda v, c, n: v.z < 0.02, st))
    # Брови: ряд 4, над глазами (колонки 1 и 4).
    P.append((lambda v, c, n: n.y > 0.7 and 0.1083 < c.z < 0.1417
              and (-0.071 < c.x < -0.034 or 0.034 < c.x < 0.071), variant["brow"]))
    # Глаза: ряд 3, колонки 1 и 4.
    P.append((lambda v, c, n: n.y > 0.7 and 0.075 < c.z < 0.1083
              and (-0.071 < c.x < -0.034 or 0.034 < c.x < 0.071),
              variant["eye"]))
    # Рот: ряд 1, центральные колонки.
    P.append((lambda v, c, n: n.y > 0.7 and 0.0083 < c.z < 0.0417
              and -0.036 < c.x < 0.036, variant["mouth"]))
    # Тень под носом и на нижней плоскости подбородка.
    P.append((lambda v, c, n: n.z < -0.5, (0.72, 0.68, 0.66)))
    return P


def build_torso(variant):
    def build(bm):
        box_geo(bm, (0, 0, 0), (0.34, 0.22, 0.42))
        for v in bm.verts:
            if v.co.z > 0.2099:
                v.co.x *= variant["shoulder"]
                v.co.y *= 1.05
            elif v.co.z < -0.2099:
                v.co.x *= variant["waist"]
                v.co.y *= 0.97
        # Молния — тонкий тёмный бокс по центру груди.
        box_geo(bm, (0, 0.112, -0.01), (0.016, 0.012, 0.34))
        # Воротник.
        box_geo(bm, (0, -0.002, 0.2225), (0.26, 0.235, 0.055))
    return build


def torso_painters(variant):
    side = variant.get("side_tint", (0.88, 0.88, 0.90))
    return [
        # Бока/спина куртки чуть темнее -> читается «расстёгнутая куртка поверх».
        (lambda v, c, n: n.y < 0.35 and c.z < 0.19, side),
        # Молния.
        (lambda v, c, n: abs(v.x) < 0.01 and v.y > 0.105 and -0.19 < v.z < 0.17,
         (0.14, 0.14, 0.16)),
        # Воротник.
        (lambda v, c, n: 0.215 < c.z < 0.26 and abs(c.x) < 0.14,
         (0.80, 0.80, 0.82)),
    ]


def build_arm(side_sign, variant):
    s = variant["bulk"]
    def build(bm):
        box_geo(bm, (0, 0, -0.155), (0.105 * s, 0.115 * s, 0.33))
        box_geo(bm, (0, 0.002, -0.335), (0.10 * s, 0.11 * s, 0.10))
        box_geo(bm, (0, 0.014, -0.495), (0.09 * s, 0.10 * s, 0.28), rot=(0.13, 0, 0))
        box_geo(bm, (0, 0.028, -0.615), (0.095 * s, 0.105 * s, 0.055), rot=(0.13, 0, 0))
    return build


def arm_painters(variant):
    return [
        (lambda v, c, n: -0.39 < c.z < -0.28, (0.90, 0.90, 0.92)),   # локоть
        (lambda v, c, n: c.z < -0.59, (0.70, 0.70, 0.72)),           # манжета
    ]


def build_hand(side_sign, variant):
    s = variant["bulk"]
    tx = -side_sign * 0.046
    def build(bm):
        box_geo(bm, (0, 0.02, 0), (0.085 * s, 0.095 * s, 0.11))
        box_geo(bm, (tx, 0.02, -0.01), (0.032 * s, 0.034 * s, 0.05))
    return build


def build_leg(side_sign, variant):
    s = variant["bulk"]
    def build(bm):
        box_geo(bm, (0, 0, 0.21), (0.13 * s, 0.145 * s, 0.46))       # бедро
        box_geo(bm, (0, 0.004, -0.075), (0.125 * s, 0.14 * s, 0.10))  # колено
        box_geo(bm, (0, 0.012, -0.24), (0.115 * s, 0.13 * s, 0.40))   # голень
    return build


def leg_painters(variant):
    return [
        (lambda v, c, n: -0.52 < c.z < -0.40, (0.86, 0.86, 0.88)),   # колено
        (lambda v, c, n: c.z < -0.52, (0.93, 0.93, 0.95)),           # голень
    ]


def build_foot(side_sign, variant):
    s = variant["bulk"]
    def build(bm):
        box_geo(bm, (0, 0.035, -0.0775), (0.165 * s, 0.29, 0.045))   # подошва
        box_geo(bm, (0, 0.03, 0.005), (0.15 * s, 0.27, 0.10))        # верх ботинка
    return build


def foot_painters(variant):
    return [
        (lambda v, c, n: c.z < -0.05, (0.42, 0.42, 0.45)),           # подошва
    ]


def build_lace(side_sign, variant):
    def build(bm):
        box_geo(bm, (0, 0.028, 0), (0.10, 0.026, 0.014))
        box_geo(bm, (0, 0.078, 0), (0.10, 0.026, 0.014))
    return build


def build_hips(variant):
    hw, hd, hh = variant["hips"]
    def build(bm):
        box_geo(bm, (0, 0, 0), (hw, hd, hh))
        box_geo(bm, (0, 0, 0.058), (hw + 0.012, hd + 0.005, 0.04))   # ремень
    return build


def hips_painters(variant):
    return [
        (lambda v, c, n: 0.030 < c.z < 0.079, (0.45, 0.45, 0.48)),   # ремень
    ]


def build_neck(variant):
    def build(bm):
        box_geo(bm, (0, 0, 0), (0.095, 0.105, 0.10))
    return build


# Волосы: 4 силуэта.
def build_hair(variant):
    style = variant["hair"]
    def build(bm):
        if style == "short":      # guy: короткая стрижка
            box_geo(bm, (0, 0.005, 0), (0.245, 0.25, 0.045))
        elif style == "bob":      # girl: каре
            box_geo(bm, (0, 0, 0.095), (0.25, 0.25, 0.05))
            for sx in (-1.0, 1.0):
                box_geo(bm, (sx * 0.125, 0, 0.02), (0.05, 0.24, 0.16))
        elif style == "cap":      # friend: кепка
            box_geo(bm, (0, 0.005, 0), (0.25, 0.26, 0.05))
            box_geo(bm, (0, 0.155, -0.025), (0.21, 0.13, 0.015))   # козырёк
            box_geo(bm, (0, 0.148, 0), (0.252, 0.02, 0.045))       # передняя планка
        elif style == "bald":     # npc: лысина с ободком
            box_geo(bm, (0, -0.062, 0), (0.24, 0.11, 0.085))
            for sx in (-1.0, 1.0):
                box_geo(bm, (sx * 0.121, 0.002, 0), (0.032, 0.215, 0.085))
    return build


def hair_painters(variant):
    style = variant["hair"]
    P = []
    if style == "cap":
        P.append((lambda v, c, n: v.y > 0.09, (0.75, 0.75, 0.78)))            # козырёк
        P.append((lambda v, c, n: 0.135 < v.y < 0.16, (0.62, 0.62, 0.66)))    # планка
    if style == "bald":
        P.append((lambda v, c, n: True, (0.85, 0.85, 0.88)))                  # седой ободок
    return P


def build_hair_back(variant):
    style = variant["hair"]
    def build(bm):
        if style == "short":
            box_geo(bm, (0, -0.064, 0), (0.24, 0.105, 0.13))
        elif style == "bob":
            box_geo(bm, (0, -0.064, 0), (0.24, 0.105, 0.19))
        elif style == "cap":
            box_geo(bm, (0, -0.064, 0), (0.24, 0.09, 0.10))
    return build


def build_hair_tail(variant):
    def build(bm):
        box_geo(bm, (0, -0.135, 0.015), (0.065, 0.075, 0.16), rot=(-0.40, 0, 0))
        box_geo(bm, (0, -0.19, -0.135), (0.055, 0.065, 0.15), rot=(-0.55, 0, 0))
    return build


def hair_tail_painters(variant):
    return [
        (lambda v, c, n: v.z > 0.06, (0.60, 0.60, 0.62)),   # резинка хвоста
    ]


# --- Варианты ---------------------------------------------------------------

VARIANTS = {
    "guy": dict(
        shoulder=1.16, waist=0.92, bulk=1.0, hips=(0.30, 0.20, 0.16),
        arm_x=0.24, ears=True, stubble=(0.50, 0.45, 0.42), hair="short",
        eye=(0.06, 0.055, 0.06), brow=(0.30, 0.26, 0.24), mouth=(0.32, 0.22, 0.20),
        side_tint=(0.88, 0.88, 0.90),
    ),
    "girl": dict(
        shoulder=1.06, waist=0.88, bulk=0.88, hips=(0.315, 0.205, 0.155),
        arm_x=0.225, ears=False, stubble=None, hair="bob",
        eye=(0.07, 0.06, 0.065), brow=(0.36, 0.29, 0.25), mouth=(0.55, 0.27, 0.28),
        side_tint=(0.80, 0.80, 0.82),
    ),
    "friend": dict(
        shoulder=1.12, waist=0.93, bulk=1.05, hips=(0.305, 0.205, 0.16),
        arm_x=0.245, ears=True, stubble=(0.55, 0.50, 0.47), hair="cap",
        eye=(0.06, 0.055, 0.06), brow=(0.32, 0.28, 0.25), mouth=(0.34, 0.23, 0.21),
        side_tint=(0.90, 0.90, 0.92),
    ),
    "npc": dict(
        shoulder=1.10, waist=0.94, bulk=1.0, hips=(0.30, 0.20, 0.16),
        arm_x=0.235, ears=True, stubble=(0.62, 0.58, 0.55), hair="bald",
        eye=(0.065, 0.058, 0.06), brow=(0.35, 0.31, 0.28), mouth=(0.36, 0.26, 0.23),
        side_tint=(0.90, 0.90, 0.92),
    ),
}


def build_character(name):
    global VARIANT_NOW
    VARIANT_NOW = name
    clear_scene()
    v = VARIANTS[name]
    meshes = []

    def M(nm, origin, build, painters, parent=None):
        o = mesh_object(nm, origin, build, painters, parent)
        meshes.append(o)
        return o

    # Голова: empty-пивот на шее + меш с skin-префиксом (палитра «skin»).
    empty = bpy.data.objects.new("Head", None)
    bpy.context.scene.collection.objects.link(empty)
    empty.location = (0, 0, 1.40)
    head = M("SkinHead", (0, 0, 0), build_head(v), head_painters(v), parent=empty)
    head.location = (0, 0, 0)

    M("Hair", (0, 0, {"short": 1.5725, "bob": 1.47, "cap": 1.57, "bald": 1.495}[v["hair"]]),
      build_hair(v), hair_painters(v))
    if v["hair"] in ("short", "bob", "cap"):
        back_z = {"short": 1.47, "bob": 1.45, "cap": 1.485}[v["hair"]]
        M("HairBack", (0, 0, back_z), build_hair_back(v), [])
    if v["hair"] == "bob":
        M("HairTail", (0, 0, 1.40), build_hair_tail(v), hair_tail_painters(v))

    M("SkinNeck", (0, 0, 1.37), build_neck(v), [])
    M("Torso", (0, 0, 1.11), build_torso(v), torso_painters(v))
    M("Hips", (0, 0, 0.82), build_hips(v), hips_painters(v))

    for sgn, tag in ((-1.0, "L"), (1.0, "R")):
        M("Arm" + tag, (v["arm_x"] * sgn, 0, 1.30), build_arm(sgn, v), arm_painters(v))
        M("Hand" + tag, (v["arm_x"] * sgn - 0.005 * sgn, 0, 0.615),
          build_hand(sgn, v), [])
        M("Leg" + tag, (0.09 * sgn, 0, 0.46), build_leg(sgn, v), leg_painters(v))
        M("Foot" + tag, (0.09 * sgn, 0, 0.10), build_foot(sgn, v), foot_painters(v))
        M("SkinLace" + tag, (0.09 * sgn, 0, 0.158), build_lace(sgn, v), [])

    # Статистика.
    total = 0
    print("== %s ==" % name)
    for o in meshes:
        t = tris_of(o)
        total += t
        ca = o.data.color_attributes
        info = "%s/%s" % (ca[0].domain, ca[0].data_type) if ca else "NONE"
        print("   %-10s tris=%-4d color=%s" % (o.name, t, info))
    print("   TOTAL tris=%d (budget 600)%s" % (total, "  !! OVER" if total > 600 else ""))

    path = os.path.join(OUT_DIR, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True)
    print("EXPORTED:", path, os.path.getsize(path), "bytes")
    return meshes


# --- Превью (workbench, VERTEX-цвета x палитра) -----------------------------


def multiply_colors_for_preview(meshes):
    for o in meshes:
        pal = pal_for(o.name)
        attr = o.data.color_attributes[0]
        for d in attr.data:
            r, g, b, a = d.color
            d.color = (r * pal[0], g * pal[1], b * pal[2], a)


def render_preview(out_png, azim_deg, elev_deg, dist, target, res, lens=50.0):
    sc = bpy.context.scene
    cam_data = bpy.data.cameras.new("PrevCam")
    cam_data.lens = lens
    cam = bpy.data.objects.new("PrevCam", cam_data)
    sc.collection.objects.link(cam)
    a = math.radians(azim_deg)
    e = math.radians(elev_deg)
    d = Vector((math.sin(a) * math.cos(e), math.cos(a) * math.cos(e), math.sin(e)))
    tgt = Vector(target)
    cam.location = tgt + d * dist
    direction = tgt - cam.location
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    sc.camera = cam
    sc.render.resolution_x = res[0]
    sc.render.resolution_y = res[1]
    sc.render.filepath = out_png
    sc.render.image_settings.file_format = "PNG"
    ok = False
    try:
        sc.render.engine = "BLENDER_WORKBENCH"
        sc.display.shading.light = "STUDIO"
        sc.display.shading.color_type = "VERTEX"
        sc.display.shading.show_cavity = True
        sc.display.shading.cavity_type = "WORLD"
        bpy.ops.render.render(write_still=True)
        ok = os.path.isfile(out_png) and os.path.getsize(out_png) > 1000
    except Exception as ex:
        print("WORKBENCH render failed:", ex)
    if not ok:
        print("fallback to CYCLES for", out_png)
        sc.render.engine = "CYCLES"
        sc.cycles.device = "CPU"
        sc.cycles.samples = 24
        sc.cycles.use_denoising = True
        if sc.world is None:
            sc.world = bpy.data.worlds.new("W")
        sc.world.use_nodes = True
        bg = sc.world.node_tree.nodes.get("Background")
        if bg:
            bg.inputs[0].default_value = (0.25, 0.25, 0.27, 1.0)
            bg.inputs[1].default_value = 1.4
        sun_data = bpy.data.lights.new("Sun", type="SUN")
        sun_data.energy = 2.5
        sun = bpy.data.objects.new("Sun", sun_data)
        sc.collection.objects.link(sun)
        sun.rotation_euler = Euler((math.radians(50), 0, math.radians(-30)), "XYZ")
        bpy.ops.render.render(write_still=True)


# --- Main -------------------------------------------------------------------

out_root = OUT_DIR
if not os.path.isdir(out_root):
    os.makedirs(out_root)
if DO_PREVIEW and not os.path.isdir(PREVIEW_DIR):
    os.makedirs(PREVIEW_DIR)

for cname in ("guy", "girl", "friend", "npc"):
    meshes = build_character(cname)
    if DO_PREVIEW:
        multiply_colors_for_preview(meshes)
        render_preview(os.path.join(PREVIEW_DIR, cname + "_full.png"),
                       azim_deg=28, elev_deg=9, dist=2.7, target=(0, 0, 0.95),
                       res=(512, 640))
        render_preview(os.path.join(PREVIEW_DIR, cname + "_face.png"),
                       azim_deg=14, elev_deg=4, dist=0.62, target=(0, 0, 1.46),
                       res=(480, 480), lens=60)

print("ALL DONE v2")

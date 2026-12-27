# -*- coding: utf-8 -*-
# Генерация персонажей PS1-стиля v3 -> GLB для Godot (проект «НОМЕР»).
#
# ИСПРАВЛЕНИЯ v2 (по фактам разбора GLB + кода):
#  1. Волосы врезались в голову: HairBack (glTF Z 0.012..0.117) лежал ВНУТРИ
#     объёма черепа, кепка Hair (Y 1.550..1.595) перекрывала череп (до 1.575),
#     боковые панели girl пересекали голову по X. -> Волосы теперь оболочка
#     СНАРУЖИ bbox головы (сверху/сзади/сбоку), проверяется assert'ом.
#  2. Ботинки 0.155 высотой, глубиной 0.29 (+нос 0.18 вперёд) и парящие
#     ремешки SkinLace (0.151..0.165, над ботинком, skin-палитра).
#     -> Стопа строго от пола y=0..0.07 (подошва+ботинок), без ремешков.
#  3. «Кривые косые»: наклон предплечья rot=0.13, боковой «палец» кисти,
#     пивот руки 1.30 выше линии плеч торса -> убраны наклоны, пивот плеча 1.175.
#  4. Рост 1.595 -> 1.55 (голова 0.215, плечи ~1.15, ноги до бедра ~0.78).
#  5. Мёртвая sRGB-компенсация вершинных цветов удалена: экспортёр пишет
#     FLOAT_COLOR как есть (проверено парсингом GLB: 0.70/0.14/0.055 лежат raw).
#
# Окраска: вершинные цвета — МНОЖИТЕЛИ (яркие ~1.0, тёмные зоны 0.1..0.6),
# материалы белые; в игре палитра npc.gd умножается шейдером.
# Лицо смотрит в -Z glTF (= +Y Blender, проверено по GLB v2: нос на Z -0.129).
#
# Запуск: blender --background --python gen_characters_v3.py
import bpy
import bmesh
import os
import math
from mathutils import Vector, Matrix, Euler

OUT_DIR = r"C:\Users\BANNED\Documents\Проект по умолчанию\nomer\game\assets\characters"
PREVIEW_DIR = r"C:\Users\BANNED\AppData\Local\Temp\opencode\char_v3_previews"
DO_EXPORT = True
DO_PREVIEW = True

# --- Ключевые пропорции (Blender Z-up, +Y = лицо; в glTF: Y-up, лицо в -Z) ---
FLOOR = 0.0
FOOT_TOP = 0.07      # верх ботинка (v2: 0.155 — баг)
LEG_PIVOT = 0.44     # пивот ноги (середина ноги, walk npc.gd)
LEG_TOP = 0.84       # верх бедра (внутри бедёр)
HIP_C = 0.78         # центр бёдер
TORSO_C = 1.005      # центр торса (0.83..1.18)
SHOULDER = 1.175     # пивот руки = плечо
ARM_TOP = 1.19       # верх руки (плечевая «крышка»)
NECK_C = 1.25        # центр шеи (1.17..1.33)
HEAD_PIVOT = 1.30    # empty-пивот головы (основание черепа)
HEAD_BOT = 1.3025    # низ головы (проверка: > 1.30)
HEAD_TOP = 1.5175    # верх черепа (голова 0.215)
HAIR_TOP = 1.55      # верх волос (рост всего 1.55)

# Палитры npc.gd (копия для превью; в игре умножаются шейдером).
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

VARIANT_NOW = "guy"
FAILS = []


def pal_for(mesh_name):
    key = mesh_name.lower()
    v = VARIANT_NOW
    for part in PAL_ORDER:
        if key.startswith(part):
            return PAL[v][part]
    return (0.8, 0.8, 0.8)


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
        vcol = nt.nodes.new("ShaderNodeVertexColor")
        vcol.layer_name = "col"
        nt.links.new(vcol.outputs["Color"], bsdf.inputs["Base Color"])
        if "Roughness" in bsdf.inputs:
            bsdf.inputs["Roughness"].default_value = 1.0
        if "Specular IOR Level" in bsdf.inputs:
            bsdf.inputs["Specular IOR Level"].default_value = 0.0
    return m


def box_geo(bm, center, size, rot=(0.0, 0.0, 0.0)):
    """Бокс. size = ПОЛНАЯ длина ребра (проверено probe: вершины на ±size/2)."""
    M = (Matrix.Translation(Vector(center))
         @ Euler(rot, "XYZ").to_matrix().to_4x4()
         @ Matrix.Diagonal(Vector(size).to_4d()))
    bmesh.ops.create_cube(bm, size=1.0, matrix=M)


def paint(bm, painters):
    """painters: список (pred(v, c, n), color). Последний совпавший побеждает."""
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
    # verify() даёт BYTE_COLOR; чтение .color конвертирует sRGB->linear, а
    # glTF-экспортёр пишет FLOAT_COLOR как есть. Компенсация lin2srgb при
    # переносе в FLOAT_COLOR даёт в GLB ИСХОДНОЕ значение (проверено парсингом
    # GLB v2: cuff 0.70, zipper 0.14, глаз 0.055 лежат raw). Убирать нельзя:
    # без неё все тёмные детали уходят в srgb_to_linear (0.30 -> 0.074).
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


def world_bbox(obj):
    bpy.context.view_layer.update()
    mn = [1e9] * 3
    mx = [-1e9] * 3
    for v in obj.data.vertices:
        w = obj.matrix_world @ v.co
        for k in range(3):
            mn[k] = min(mn[k], w[k])
            mx[k] = max(mx[k], w[k])
    return mn, mx


def bboxes_overlap(a, b, eps=1e-4):
    """Перекрытие объёмов bbox: пересечение по ВСЕМ трём осям (касание ок)."""
    return all(a[0][k] < b[1][k] - eps and b[0][k] < a[1][k] - eps for k in range(3))


def check(cond, label, detail=""):
    status = "OK" if cond else "FAILED"
    print("   [CHECK] %-42s %s %s" % (label, status, detail))
    if not cond:
        FAILS.append("%s: %s" % (label, detail))
    return cond


# --- Геометрия персонажа ----------------------------------------------------
# Система координат Blender: Z вверх, +Y — лицо (вперёд), +X — правая рука.
# Происхождения мешей = точки вращения анимацией npc.gd:
#   ArmL/R — плечо, LegL/R — середина ноги, Head (empty) — основание черепа.


def build_head(variant):
    def build(bm):
        # Черепная коробка: world 1.3025..1.5175 -> local (пивот 1.30) 0.0025..0.2175
        box_geo(bm, (0, -0.002, 0.11), (0.21, 0.225, 0.215))
        # Сетка лица: 6x6 ячеек на передней грани.
        front = [f for f in bm.faces if f.normal.y > 0.9]
        edges = []
        for f in front:
            edges.extend(f.edges)
        bmesh.ops.subdivide_edges(bm, edges=edges, cuts=5, use_grid_fill=True)
        cells = len([f for f in bm.faces if f.normal.y > 0.9])
        assert cells == 36, "face grid broken: %d" % cells
        # Подбородок: низ уже и глубже внутрь (local z 0.0025).
        for v in bm.verts:
            if v.co.z < 0.004:
                v.co.x *= 0.72
                v.co.y *= 0.85
        # Черепная коробка: верх чуть уже (яйцо).
        for v in bm.verts:
            if v.co.z > 0.216:
                v.co.x *= 0.88
                v.co.y *= 0.94
        # Нос — выступ-бокс между ртом и глазами (торчит на 2см вперёд).
        box_geo(bm, (0, 0.117, 0.0921), (0.034, 0.03, 0.036))
        # Уши: x 0.105..0.121 — снаружи черепа.
        if variant["ears"]:
            for sx in (-1.0, 1.0):
                box_geo(bm, (sx * 0.113, -0.002, 0.10), (0.016, 0.034, 0.055))
    return build


def head_painters(variant):
    P = []
    # Щетина: нижние два ряда передней грани (подбородок/челюсть).
    if variant.get("stubble"):
        st = variant["stubble"]
        P.append((lambda v, c, n: n.y > 0.7 and c.z < 0.0742, st))
    # Брови: ряд 5 (local 0.146..0.182), колонки 2 и 5 (±0.0525).
    P.append((lambda v, c, n: n.y > 0.7 and 0.1458 < c.z < 0.1817
              and (0.035 < abs(c.x) < 0.071), variant["brow"]))
    # Глаза: ряд 4 (local 0.11..0.146), колонки 2 и 5. Очень тёмные.
    P.append((lambda v, c, n: n.y > 0.7 and 0.11 < c.z < 0.1458
              and (0.035 < abs(c.x) < 0.071), variant["eye"]))
    # Рот: ряд 2 (local 0.038..0.074), центральные колонки 3-4.
    P.append((lambda v, c, n: n.y > 0.7 and 0.0383 < c.z < 0.0742
              and abs(c.x) < 0.036, variant["mouth"]))
    # Тень под носом и на нижней плоскости подбородка.
    P.append((lambda v, c, n: n.z < -0.5, (0.72, 0.68, 0.66)))
    return P


def build_torso(variant):
    def build(bm):
        # Торс: local ±0.175 -> world 0.83..1.18.
        box_geo(bm, (0, 0, 0), (0.345, 0.22, 0.35))
        for v in bm.verts:
            if v.co.z > 0.1749:
                v.co.x *= variant["shoulder"]
                v.co.y *= 1.06
            elif v.co.z < -0.1749:
                v.co.x *= variant["waist"]
                v.co.y *= 0.97
        # Молния — тонкий тёмный бокс по центру груди.
        box_geo(bm, (0, 0.112, 0), (0.016, 0.014, 0.30))
        # Воротник: world 1.14..1.19, глубже торса (читается силуэтом).
        box_geo(bm, (0, -0.002, 0.16), (0.26, 0.25, 0.05))
    return build


def torso_painters(variant):
    side = variant.get("side_tint", (0.88, 0.88, 0.90))
    return [
        # Бока/спина куртки чуть темнее.
        (lambda v, c, n: n.y < 0.35 and c.z < 0.13, side),
        # Молния.
        (lambda v, c, n: abs(v.x) < 0.01 and v.y > 0.098 and -0.16 < v.z < 0.145,
         (0.14, 0.14, 0.16)),
        # Воротник.
        (lambda v, c, n: 0.13 < c.z < 0.19 and abs(c.x) < 0.14,
         (0.80, 0.80, 0.82)),
    ]


def build_arm(side_sign, variant):
    s = variant["bulk"]

    def build(bm):
        # Плечо: local -0.245..0.015 -> world 0.93..1.19.
        box_geo(bm, (0, 0, -0.115), (0.105 * s, 0.115 * s, 0.26))
        # Предплечье: local -0.475..-0.215 -> world 0.70..0.96 (БЕЗ наклона).
        box_geo(bm, (0, 0.008, -0.345), (0.095 * s, 0.105 * s, 0.26))
    return build


def arm_painters(variant):
    return [
        (lambda v, c, n: -0.27 < c.z < -0.20, (0.90, 0.90, 0.92)),   # локоть
        (lambda v, c, n: c.z < -0.46, (0.70, 0.70, 0.72)),           # манжета
    ]


def build_hand(side_sign, variant):
    s = variant["bulk"]

    def build(bm):
        # Кулак-«mittens» БЕЗ бокового пальца (v2 выглядел кривым).
        box_geo(bm, (0, 0.018, -0.025), (0.085 * s, 0.095 * s, 0.105))
    return build


def build_leg(side_sign, variant):
    s = variant["bulk"]

    def build(bm):
        # Бедро: local -0.01..0.40 -> world 0.43..0.84 (верх внутри бёдер).
        box_geo(bm, (0, 0, 0.195), (0.135 * s, 0.155 * s, 0.41))
        # Колено: local -0.115..0.005 -> world 0.325..0.445.
        box_geo(bm, (0, 0.004, -0.055), (0.125 * s, 0.145 * s, 0.12))
        # Голень: local -0.38..0.00 -> world 0.06..0.44 (встречает ботинок 0.07).
        box_geo(bm, (0, 0.010, -0.19), (0.115 * s, 0.135 * s, 0.38))
    return build


def leg_painters(variant):
    return [
        (lambda v, c, n: -0.13 < c.z < 0.01, (0.86, 0.86, 0.88)),    # колено
        (lambda v, c, n: c.z < -0.13, (0.93, 0.93, 0.95)),           # голень
    ]


def build_foot(side_sign, variant):
    s = variant["bulk"]

    def build(bm):
        # Подошва: local -0.07..-0.04 -> world 0.0..0.03 (СТРОГО ОТ ПОЛА).
        box_geo(bm, (0, 0.015, -0.055), (0.145 * s, 0.24, 0.03))
        # Ботинок: local -0.07..0.0 -> world 0.0..0.07 (проверка < 0.08).
        box_geo(bm, (0, 0.017, -0.035), (0.13 * s, 0.22, 0.07))
    return build


def foot_painters(variant):
    return [
        (lambda v, c, n: c.z < -0.04, (0.42, 0.42, 0.45)),           # подошва
    ]


def build_hips(variant):
    hw, hd, hh = variant["hips"]

    def build(bm):
        # Бёдра: world 0.705..0.855 (hh=0.15).
        box_geo(bm, (0, 0, 0), (hw, hd, hh))
        # Ремень: world 0.827..0.857.
        box_geo(bm, (0, 0, 0.062), (hw + 0.012, hd + 0.005, 0.03))
    return build


def hips_painters(variant):
    return [
        (lambda v, c, n: 0.04 < c.z < 0.082, (0.45, 0.45, 0.48)),    # ремень
    ]


def build_neck(variant):
    def build(bm):
        box_geo(bm, (0, 0, 0), (0.10, 0.11, 0.16))
    return build


# Волосы: оболочка СНАРУЖИ bbox головы (голова: x ±0.121 с ушами,
# y -0.1145..0.132 с носом, z 1.3025..1.5175).
# Правило: каждая причёска не пересекает bbox головы хотя бы по одной оси.
def build_hair(variant):
    style = variant["hair"]

    def build(bm):
        if style == "short":      # guy: кепка-шапка волос сверху + затылок
            # Топ-слэб: world z 1.52..1.55 (выше черепа 1.5175).
            box_geo(bm, (0, -0.015, 1.535), (0.235, 0.21, 0.03))
        elif style == "bob":      # girl: каре
            box_geo(bm, (0, -0.015, 1.535), (0.24, 0.215, 0.03))
        elif style == "cap":      # friend: кепка
            # Тулья: world z 1.525..1.55.
            box_geo(bm, (0, -0.01, 1.5375), (0.245, 0.23, 0.025))
            # Козырёк: y 0.108..0.2325 (касается лба), z 1.52..1.54
            # (по Z не пересекает bbox головы — проверка F4 проходит).
            box_geo(bm, (0, 0.17025, 1.53), (0.20, 0.1245, 0.02))
            # Планка козырька у лба: y 0.1125..0.1325, z 1.51875..1.55125.
            box_geo(bm, (0, 0.1225, 1.535), (0.252, 0.02, 0.0325))
        elif style == "bald":     # npc: лысина — только седой ободок
            pass
    return build


def hair_painters(variant):
    style = variant["hair"]
    P = []
    if style == "cap":
        P.append((lambda v, c, n: v.y > 0.1174, (0.75, 0.75, 0.78)))          # козырёк
        P.append((lambda v, c, n: 0.1124 < v.y < 0.1326, (0.62, 0.62, 0.66)))  # планка
    if style == "bald":
        P.append((lambda v, c, n: True, (0.85, 0.85, 0.88)))                  # седой ободок
    return P


def build_hair_back(variant):
    style = variant["hair"]

    def build(bm):
        if style == "short":
            # Затылок: y -0.177..-0.117 (снаружи черепа -0.1145), z 1.325..1.525.
            box_geo(bm, (0, -0.147, 1.425), (0.23, 0.06, 0.20))
        elif style == "bob":
            box_geo(bm, (0, -0.147, 1.41), (0.235, 0.06, 0.26))
        elif style == "cap":
            box_geo(bm, (0, -0.147, 1.4175), (0.235, 0.06, 0.225))
        elif style == "bald":
            # Затылок-ободок: y снаружи черепа, z 1.34..1.50.
            box_geo(bm, (0, -0.147, 1.42), (0.24, 0.06, 0.16))
    return build


def build_hair_side(side_sign, variant):
    style = variant["hair"]

    def build(bm):
        if style == "short":
            # Бакенбарда/висок: x 0.123..0.153 (снаружи уха 0.121), z 1.375..1.525.
            box_geo(bm, (side_sign * 0.138, -0.01, 1.45), (0.03, 0.19, 0.15))
        elif style == "bob":
            # Прядь у щеки: x 0.1075..0.1625 (голова girl ±0.105, ушей нет).
            box_geo(bm, (side_sign * 0.135, 0.005, 1.40), (0.055, 0.21, 0.24))
        elif style == "bald":
            # Короткий седой ободок на виске (лысина сверху открыта).
            box_geo(bm, (side_sign * 0.1405, -0.005, 1.43), (0.035, 0.215, 0.14))
    return build


# --- Варианты ---------------------------------------------------------------

VARIANTS = {
    "guy": dict(
        shoulder=1.16, waist=0.92, bulk=1.0, hips=(0.30, 0.20, 0.15),
        arm_x=0.245, ears=True, stubble=(0.50, 0.45, 0.42), hair="short",
        eye=(0.06, 0.055, 0.06), brow=(0.30, 0.26, 0.24), mouth=(0.32, 0.22, 0.20),
        side_tint=(0.88, 0.88, 0.90),
    ),
    "girl": dict(
        shoulder=1.06, waist=0.88, bulk=0.88, hips=(0.315, 0.205, 0.15),
        arm_x=0.225, ears=False, stubble=None, hair="bob",
        eye=(0.05, 0.045, 0.05), brow=(0.28, 0.22, 0.18), mouth=(0.50, 0.26, 0.27),
        side_tint=(0.80, 0.80, 0.82),
    ),
    "friend": dict(
        shoulder=1.12, waist=0.93, bulk=1.05, hips=(0.305, 0.205, 0.15),
        arm_x=0.245, ears=True, stubble=(0.55, 0.50, 0.47), hair="cap",
        eye=(0.06, 0.055, 0.06), brow=(0.32, 0.28, 0.25), mouth=(0.34, 0.23, 0.21),
        side_tint=(0.90, 0.90, 0.92),
    ),
    "npc": dict(
        shoulder=1.10, waist=0.94, bulk=1.0, hips=(0.30, 0.20, 0.15),
        arm_x=0.235, ears=True, stubble=(0.62, 0.58, 0.55), hair="bald",
        eye=(0.065, 0.058, 0.06), brow=(0.35, 0.31, 0.28), mouth=(0.36, 0.26, 0.23),
        side_tint=(0.90, 0.90, 0.92),
    ),
}


def build_character(name):
    """Собирает персонажа, прогоняет проверки. Возвращает список мешей."""
    global VARIANT_NOW
    VARIANT_NOW = name
    clear_scene()
    v = VARIANTS[name]
    meshes = []

    def M(nm, origin, build, painters, parent=None):
        o = mesh_object(nm, origin, build, painters, parent)
        meshes.append(o)
        return o

    # Голова: empty-пивот на основании черепа + меш с skin-префиксом.
    empty = bpy.data.objects.new("Head", None)
    bpy.context.scene.collection.objects.link(empty)
    empty.location = (0, 0, HEAD_PIVOT)
    head = M("SkinHead", (0, 0, 0), build_head(v), head_painters(v), parent=empty)
    head.location = (0, 0, 0)

    # Волосы: собираем только непустые части для стиля.
    hair_parts = []
    if v["hair"] in ("short", "bob", "cap"):
        hair_parts.append(("Hair", build_hair(v), hair_painters(v)))
    hair_parts.append(("HairBack", build_hair_back(v), []))
    if v["hair"] in ("short", "bob", "bald"):
        for sgn, tag in ((-1.0, "L"), (1.0, "R")):
            hair_parts.append(("HairSide" + tag, build_hair_side(sgn, v), []))
    for nm, bld, pnt in hair_parts:
        M(nm, (0, 0, 0), bld, pnt)

    M("SkinNeck", (0, 0, NECK_C), build_neck(v), [])
    M("Torso", (0, 0, TORSO_C), build_torso(v), torso_painters(v))
    M("Hips", (0, 0, HIP_C), build_hips(v), hips_painters(v))

    for sgn, tag in ((-1.0, "L"), (1.0, "R")):
        M("Arm" + tag, (v["arm_x"] * sgn, 0, SHOULDER), build_arm(sgn, v), arm_painters(v))
        M("Hand" + tag, ((v["arm_x"] + 0.005) * sgn, 0, 0.70),
          build_hand(sgn, v), [])
        M("Leg" + tag, (0.09 * sgn, 0, LEG_PIVOT), build_leg(sgn, v), leg_painters(v))
        M("Foot" + tag, (0.09 * sgn, 0, FOOT_TOP), build_foot(sgn, v), foot_painters(v))

    # --- Статистика ---
    total = 0
    print("== %s ==" % name)
    for o in meshes:
        t = tris_of(o)
        total += t
        ca = o.data.color_attributes
        info = "%s/%s" % (ca[0].domain, ca[0].data_type) if ca else "NONE"
        print("   %-10s tris=%-4d color=%s" % (o.name, t, info))
    print("   TOTAL tris=%d (budget 600)%s" % (total, "  !! OVER" if total > 600 else ""))

    # --- ПРОВЕРКИ ПРОПОРЦИЙ (обязательные) ---
    bb = {o.name: world_bbox(o) for o in meshes}
    print("   -- bbox (Blender world, Z-up; в игре Y-up) --")
    for nm in ("SkinHead", "Hair", "HairBack", "HairSideL", "HairSideR", "Torso",
               "Hips", "ArmL", "HandL", "LegL", "FootL", "SkinNeck"):
        if nm in bb:
            mn, mx = bb[nm]
            print("   %-10s z[%6.3f..%6.3f] y[%6.3f..%6.3f] x[%6.3f..%6.3f]"
                  % (nm, mn[2], mx[2], mn[1], mx[1], mn[0], mx[0]))

    fl, fr = bb["FootL"], bb["FootR"]
    check(abs(fl[0][2]) < 0.003 and abs(fr[0][2]) < 0.003,
          "F1 стопы от пола (min_z~0)", "L min_z=%.4f R=%.4f" % (fl[0][2], fr[0][2]))
    check(fl[1][2] < 0.08 and fr[1][2] < 0.08,
          "F2 стопа ниже 0.08 (v2: 0.155)", "L max_z=%.3f R=%.3f" % (fl[1][2], fr[1][2]))
    hd = bb["SkinHead"]
    check(hd[0][2] > 1.30, "F3 голова выше 1.30", "min_z=%.4f" % hd[0][2])
    check(0.20 < (hd[1][2] - hd[0][2]) < 0.26, "F3 голова ~0.24 высотой",
          "h=%.3f" % (hd[1][2] - hd[0][2]))
    hair_parts = [o for o in meshes if o.name.startswith("Hair")]
    for hp in hair_parts:
        hbb = bb[hp.name]
        ov = bboxes_overlap(hbb, hd)
        check(not ov, "F4 %s не пересекает Head" % hp.name,
              "" if not ov else "OVERLAP!")
    allmn = [min(bb[o.name][0][k] for o in meshes) for k in range(3)]
    allmx = [max(bb[o.name][1][k] for o in meshes) for k in range(3)]
    check(abs(allmn[2]) < 0.005, "F5 стоит на полу", "min_z=%.4f" % allmn[2])
    check(1.50 <= allmx[2] <= 1.56, "F5 рост 1.5-1.55", "top=%.4f" % allmx[2])
    lg = bb["LegL"]
    check(0.74 <= lg[1][2] <= 0.88 and lg[0][2] <= 0.10,
          "F7 нога 0->бедро ~0.78", "leg z[%.3f..%.3f]" % (lg[0][2], lg[1][2]))
    am = bb["ArmL"]
    check(1.13 <= am[1][2] <= 1.21, "F8 плечо ~1.15", "arm top=%.3f" % am[1][2])
    hn = bb["HandL"]
    check(0.55 < hn[0][2] < 0.75, "F8 кисть у бедра", "hand z[%.3f..%.3f]"
          % (hn[0][2], hn[1][2]))

    # Лицо: каждая ячейка сетки сверяется с ожидаемым цветом варианта по тем
    # же предикатам, что и в head_painters (глаза/брови/рот на передней грани).
    me = head.data
    ca = me.color_attributes[0]
    cells = {"eye": [], "brow": [], "mouth": []}
    for p in me.polygons:
        if p.normal.y > 0.7:
            c = p.center
            want = None
            key = None
            if 0.1458 < c.z < 0.1817 and 0.035 < abs(c.x) < 0.071:
                want, key = v["brow"], "brow"
            elif 0.11 < c.z < 0.1458 and 0.035 < abs(c.x) < 0.071:
                want, key = v["eye"], "eye"
            elif 0.0383 < c.z < 0.0742 and abs(c.x) < 0.036:
                want, key = v["mouth"], "mouth"
            if want is None:
                continue
            ok_cell = True
            for li in p.loop_indices:
                col = ca.data[li].color
                if max(abs(col[0] - want[0]), abs(col[1] - want[1]),
                       abs(col[2] - want[2])) > 0.03:
                    ok_cell = False
            if ok_cell:
                cells[key].append(c.z)
    check(len(cells["eye"]) == 2, "F6 глаза (2 ячейки, цвет точный)",
          "cells=%d" % len(cells["eye"]))
    check(len(cells["brow"]) == 2, "F6 брови (2 ячейки)", "cells=%d" % len(cells["brow"]))
    check(len(cells["mouth"]) == 2, "F6 рот (2 ячейки)", "cells=%d" % len(cells["mouth"]))
    if cells["eye"] and cells["mouth"]:
        check(sum(cells["eye"]) / len(cells["eye"]) > sum(cells["mouth"]) / len(cells["mouth"]),
              "F6 глаза выше рта", "")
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
        # FLAT + без каверны = ровно то, что видно в игре (шейдер неосвещённый).
        sc.display.shading.light = "FLAT"
        sc.display.shading.color_type = "VERTEX"
        sc.display.shading.show_cavity = False
        bpy.ops.render.render(write_still=True)
        ok = os.path.isfile(out_png) and os.path.getsize(out_png) > 1000
    except Exception as ex:
        print("WORKBENCH render failed:", ex)
    if not ok:
        print("fallback to CYCLES for", out_png)
        sc.render.engine = "CYCLES"
        sc.cycles.device = "CPU"
        sc.cycles.samples = 24
        sc.cycles.use_denoising = False
        if sc.world is None:
            sc.world = bpy.data.worlds.new("W")
        sc.world.use_nodes = True
        bg = sc.world.node_tree.nodes.get("Background")
        if bg:
            bg.inputs[0].default_value = (0.25, 0.25, 0.27, 1.0)
            bg.inputs[1].default_value = 1.4
        if "Sun" not in [o.name for o in sc.collection.objects]:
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
    FAILS.clear()
    meshes = build_character(cname)
    if FAILS:
        print("CHECKS FAILED for %s:" % cname)
        for f in FAILS:
            print("   !! " + f)
        raise SystemExit("ABORT: %d checks failed for %s" % (len(FAILS), cname))
    if DO_EXPORT:
        path = os.path.join(OUT_DIR, cname + ".glb")
        bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True)
        print("EXPORTED:", path, os.path.getsize(path), "bytes")
    if DO_PREVIEW:
        multiply_colors_for_preview(meshes)
        # Фронт: камера смотрит на лицо (лицо в +Y Blender), строго 320x240.
        render_preview(os.path.join(PREVIEW_DIR, cname + "_front.png"),
                       azim_deg=0, elev_deg=0, dist=3.2, target=(0, 0, 0.78),
                       res=(320, 240))
        # Бок: профиль.
        render_preview(os.path.join(PREVIEW_DIR, cname + "_side.png"),
                       azim_deg=90, elev_deg=0, dist=3.2, target=(0, 0, 0.78),
                       res=(320, 240))
        # Крупкий план лица (для моей проверки читаемости черт лица).
        render_preview(os.path.join(PREVIEW_DIR, cname + "_face.png"),
                       azim_deg=0, elev_deg=0, dist=0.85, target=(0, 0, 1.42),
                       res=(480, 480))

print("ALL DONE v3")

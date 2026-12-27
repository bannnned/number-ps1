# -*- coding: utf-8 -*-
# Генерация low-poly пропсов PS1-хоррора «НОМЕР» (сцена «Тусовка») -> GLB для Godot.
# Запуск: blender --background --python gen_props.py
#
# Правила ТЗ:
#  - масштаб 1.0 = 1 м; origin в основании объекта (z=0 в Blender), по центру;
#  - фронт объекта смотрит в +Y Blender (при export_yup это -Z в glTF/Godot);
#  - каждая деталь = отдельный меш со СВОИМ материалом (base_color в LINEAR);
#  - детали с именами на led_/bulb_/exit_ — под эмиссию при сборке в Godot;
#  - плоские нормали, 50-300 треугольников на объект.
import bpy
import os
import math

try:
    SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
except NameError:
    SCRIPT_DIR = r"C:\Users\BANNED\Documents\Проект по умолчанию\nomer\game\scripts"
OUT_DIR = os.path.normpath(os.path.join(SCRIPT_DIR, "..", "assets", "props"))


def srgb_to_linear(c):
    if c <= 0.04045:
        return c / 12.92
    return ((c + 0.055) / 1.055) ** 2.4


def lin(r, g, b):
    """sRGB (0..1) -> линейный RGBA для Base Color (как в gen_characters.py)."""
    return (srgb_to_linear(r), srgb_to_linear(g), srgb_to_linear(b), 1.0)


def clear_scene():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    for block in (bpy.data.meshes, bpy.data.materials):
        for b in list(block):
            if b.users == 0:
                block.remove(b)


def M(name, color, rough=1.0):
    m = bpy.data.materials.get(name)
    if m is None:
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        bsdf = m.node_tree.nodes.get("Principled BSDF")
        if bsdf is None:
            bsdf = m.node_tree.nodes.new("ShaderNodeBsdfPrincipled")
        bsdf.inputs["Base Color"].default_value = color
        if "Roughness" in bsdf.inputs:
            bsdf.inputs["Roughness"].default_value = rough
        if "Specular IOR Level" in bsdf.inputs:
            bsdf.inputs["Specular IOR Level"].default_value = 0.0
    return m


def _apply(obj):
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)


def _setmat(obj, mat_name, color, rough):
    obj.data.materials.clear()
    obj.data.materials.append(M(mat_name, color, rough))


def box(name, size, loc, mat_name, color, rough=1.0, rot=(0.0, 0.0, 0.0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = size
    if rot != (0.0, 0.0, 0.0):
        obj.rotation_euler = rot
    _apply(obj)
    _setmat(obj, mat_name, color, rough)
    return obj


def cyl(name, r, depth, loc, mat_name, color, rough=1.0, verts=8, rot=(0.0, 0.0, 0.0)):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=depth, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    if rot != (0.0, 0.0, 0.0):
        obj.rotation_euler = rot
    _apply(obj)
    _setmat(obj, mat_name, color, rough)
    return obj


def cone(name, r_bottom, r_top, depth, loc, mat_name, color, rough=1.0, verts=10, rot=(0.0, 0.0, 0.0)):
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r_bottom, radius2=r_top,
                                    depth=depth, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    if rot != (0.0, 0.0, 0.0):
        obj.rotation_euler = rot
    _apply(obj)
    _setmat(obj, mat_name, color, rough)
    return obj


def icosphere(name, subdiv, scale, loc, mat_name, color, rough=1.0):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=subdiv, radius=1.0, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    _apply(obj)
    _setmat(obj, mat_name, color, rough)
    return obj


def join(objs, name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    obj = bpy.context.active_object
    obj.name = name
    return obj


def shade_flat_all():
    bpy.ops.object.select_all(action="SELECT")
    if bpy.context.selected_objects:
        bpy.ops.object.shade_flat()


# ---------------------------------------------------------------------------
# Пропсы. Ось X — ширина, Y — глубина (фронт +Y), Z — высота от 0.
# ---------------------------------------------------------------------------

def build_sofa():
    # 2.2 x 0.85 x 0.95
    o = []
    legs = []
    for sx in (-1, 1):
        for sy in (-1, 1):
            legs.append(box("sofa_leg", (0.08, 0.08, 0.115), (sx * 1.0, sy * 0.30, 0.0525),
                            "sofa_legs", lin(0.20, 0.15, 0.10)))
    o.append(join(legs, "sofa_legs"))
    # каркас: сиденье + спинка (наклон 8° назад)
    seat = box("sofa_body", (1.80, 0.80, 0.38), (0, 0.01, 0.29), "sofa_body", lin(0.30, 0.20, 0.18))
    back = box("sofa_body", (1.80, 0.22, 0.47), (0, -0.285, 0.70), "sofa_body", lin(0.30, 0.20, 0.18),
               rot=(math.radians(8), 0, 0))
    o.append(join([seat, back], "sofa_body"))
    # подлокотники-валики (цилиндры поперёк)
    arms = []
    for sx in (-1, 1):
        arms.append(cyl("sofa_arm", 0.15, 0.80, (sx * 0.945, 0, 0.55), "sofa_arms",
                        lin(0.26, 0.17, 0.16), verts=10, rot=(math.radians(90), 0, 0)))
    o.append(join(arms, "sofa_arms"))
    # 2 подушки
    pil = []
    for sx in (-1, 1):
        pil.append(box("sofa_pillow", (0.86, 0.56, 0.14), (sx * 0.45, 0.02, 0.545),
                       "sofa_pillow", lin(0.34, 0.23, 0.20)))
    o.append(join(pil, "sofa_pillow"))
    return o


def build_table_coffee():
    # 0.9 x 0.45 x 0.5
    o = []
    o.append(box("table_top", (0.90, 0.45, 0.05), (0, 0, 0.475), "table_top", lin(0.24, 0.20, 0.16)))
    legs = []
    for sx in (-1, 1):
        for sy in (-1, 1):
            legs.append(box("table_leg", (0.05, 0.05, 0.46), (sx * 0.40, sy * 0.175, 0.225),
                            "table_leg", lin(0.20, 0.16, 0.13)))
    o.append(join(legs, "table_leg"))
    o.append(box("table_shelf", (0.80, 0.36, 0.03), (0, 0, 0.145), "table_shelf", lin(0.20, 0.16, 0.13)))
    return o


def build_table_kitchen():
    # 1.8 x 0.75 x 0.75
    o = []
    o.append(box("table_top", (1.80, 0.75, 0.05), (0, 0, 0.725), "table_top", lin(0.72, 0.71, 0.67)))
    legs = []
    for sx in (-1, 1):
        for sy in (-1, 1):
            legs.append(box("table_leg", (0.06, 0.06, 0.715), (sx * 0.84, sy * 0.33, 0.3525),
                            "table_frame", lin(0.35, 0.35, 0.37)))
    o.append(join(legs, "table_leg"))
    # X-перекладины на торцах
    a = math.radians(46.0)
    braces = []
    for sx in (-1, 1):
        for sign in (-1, 1):
            braces.append(box("table_brace", (0.05, 0.05, 0.834), (sx * 0.84, 0, 0.35),
                              "table_frame", lin(0.35, 0.35, 0.37), rot=(sign * a, 0, 0)))
    o.append(join(braces, "table_brace"))
    rails = []
    for sy in (-1, 1):
        rails.append(box("table_rail", (1.64, 0.05, 0.05), (0, sy * 0.33, 0.35),
                         "table_frame", lin(0.35, 0.35, 0.37)))
    o.append(join(rails, "table_rail"))
    return o


def build_fridge():
    # 0.65 x 1.75 x 0.65 (без бутылок; бутылки сверху по ТЗ отдельной деталью)
    o = []
    o.append(box("fridge_plinth", (0.65, 0.65, 0.10), (0, 0, 0.05), "fridge_plinth", lin(0.35, 0.20, 0.12)))
    o.append(box("fridge_body", (0.65, 0.61, 1.60), (0, -0.01, 0.90), "fridge_body", lin(0.70, 0.70, 0.66)))
    # дверь со швом (две створки с зазором 0.04)
    o.append(box("fridge_door_top", (0.60, 0.04, 0.86), (0, 0.305, 1.17), "fridge_door", lin(0.70, 0.70, 0.66)))
    o.append(box("fridge_door_bottom", (0.60, 0.04, 0.56), (0, 0.305, 0.42), "fridge_door", lin(0.70, 0.70, 0.66)))
    handles = []
    for z in (1.15, 0.40):
        handles.append(box("fridge_handle", (0.035, 0.035, 0.42), (0.24, 0.335, z),
                           "fridge_handle", lin(0.30, 0.30, 0.30)))
    o.append(join(handles, "fridge_handle"))
    # 2 бутылки сверху (зелёная + тёмная)
    b = cyl("fridge_bottle_a", 0.035, 0.20, (-0.12, 0.02, 1.798), "fridge_bottle_a", lin(0.20, 0.35, 0.22), verts=8)
    n = cyl("fridge_bottle_a", 0.014, 0.06, (-0.12, 0.02, 1.915), "fridge_bottle_a", lin(0.20, 0.35, 0.22), verts=6)
    o.append(join([b, n], "fridge_bottle_a"))
    o.append(cyl("fridge_bottle_cap_a", 0.017, 0.03, (-0.12, 0.02, 1.955), "fridge_bottle_cap_a", lin(0.85, 0.85, 0.85), verts=6))
    b = cyl("fridge_bottle_b", 0.035, 0.17, (0.10, -0.04, 1.783), "fridge_bottle_b", lin(0.12, 0.15, 0.12), verts=8)
    n = cyl("fridge_bottle_b", 0.014, 0.055, (0.10, -0.04, 1.8905), "fridge_bottle_b", lin(0.12, 0.15, 0.12), verts=6)
    o.append(join([b, n], "fridge_bottle_b"))
    o.append(cyl("fridge_bottle_cap_b", 0.017, 0.028, (0.10, -0.04, 1.930), "fridge_bottle_cap_b", lin(0.85, 0.85, 0.85), verts=6))
    return o


def build_speaker():
    # 0.55 x 1.1 x 0.45
    o = []
    o.append(box("speaker_body", (0.55, 0.45, 1.10), (0, 0, 0.55), "speaker_body", lin(0.09, 0.09, 0.10)))
    # гриль-рамка (открытый центр, чтобы динамики читались как вдавленные)
    frame = []
    frame.append(box("speaker_grille", (0.45, 0.03, 0.06), (0, 0.23, 0.92), "speaker_grille", lin(0.13, 0.13, 0.14)))
    frame.append(box("speaker_grille", (0.45, 0.03, 0.06), (0, 0.23, 0.12), "speaker_grille", lin(0.13, 0.13, 0.14)))
    frame.append(box("speaker_grille", (0.05, 0.03, 0.74), (-0.20, 0.23, 0.52), "speaker_grille", lin(0.13, 0.13, 0.14)))
    frame.append(box("speaker_grille", (0.05, 0.03, 0.74), (0.20, 0.23, 0.52), "speaker_grille", lin(0.13, 0.13, 0.14)))
    o.append(join(frame, "speaker_grille"))
    o.append(cyl("speaker_woofer", 0.13, 0.03, (0, 0.215, 0.30), "speaker_woofer", lin(0.05, 0.05, 0.05),
                 verts=10, rot=(math.radians(90), 0, 0)))
    o.append(cyl("speaker_tweeter", 0.07, 0.03, (0, 0.215, 0.72), "speaker_tweeter", lin(0.05, 0.05, 0.05),
                 verts=8, rot=(math.radians(90), 0, 0)))
    o.append(box("led_red", (0.03, 0.02, 0.02), (0.16, 0.228, 1.00), "led_red", lin(0.80, 0.10, 0.10)))
    return o


def build_bottle(body_col):
    # Ø0.07 x 0.24
    o = []
    o.append(cyl("bottle_body", 0.035, 0.16, (0, 0, 0.08), "bottle_body", body_col, verts=8))
    shoulder = cone("bottle_neck", 0.035, 0.014, 0.035, (0, 0, 0.1755), "bottle_neck", body_col, verts=8)
    neck = cyl("bottle_neck", 0.014, 0.035, (0, 0, 0.2075), "bottle_neck", body_col, verts=6)
    o.append(join([shoulder, neck], "bottle_neck"))
    o.append(cyl("bottle_cap", 0.016, 0.015, (0, 0, 0.2315), "bottle_cap", lin(0.85, 0.85, 0.85), verts=6))
    o.append(cyl("bottle_label", 0.0365, 0.06, (0, 0, 0.085), "bottle_label", lin(0.75, 0.72, 0.66), verts=8))
    return o


def build_toilet():
    # чаша 0.45x0.4x0.6 + бачок 0.5x0.65x0.2
    o = []
    ped = box("toilet_bowl", (0.30, 0.30, 0.42), (0, 0.12, 0.21), "toilet_bowl", lin(0.62, 0.63, 0.58))
    rim = box("toilet_bowl", (0.45, 0.42, 0.09), (0, 0.08, 0.445), "toilet_bowl", lin(0.62, 0.63, 0.58))
    o.append(join([ped, rim], "toilet_bowl"))
    o.append(box("toilet_seat", (0.47, 0.42, 0.035), (0, 0.08, 0.505), "toilet_seat", lin(0.62, 0.63, 0.58)))
    o.append(box("toilet_hole", (0.28, 0.24, 0.02), (0, 0.02, 0.530), "toilet_hole", lin(0.15, 0.15, 0.13)))
    o.append(box("toilet_lid", (0.42, 0.035, 0.42), (0, -0.085, 0.74), "toilet_lid", lin(0.62, 0.63, 0.58),
                 rot=(math.radians(6), 0, 0)))
    tank = box("toilet_tank", (0.50, 0.20, 0.65), (0, -0.20, 0.825), "toilet_tank", lin(0.62, 0.63, 0.58))
    skirt = box("toilet_tank", (0.50, 0.04, 0.52), (0, -0.28, 0.26), "toilet_tank", lin(0.62, 0.63, 0.58))
    o.append(join([tank, skirt], "toilet_tank"))
    stains = []
    stains.append(box("toilet_stain", (0.05, 0.012, 0.22), (-0.07, 0.274, 0.26), "toilet_stain", lin(0.42, 0.34, 0.22)))
    stains.append(box("toilet_stain", (0.04, 0.012, 0.15), (0.06, 0.274, 0.30), "toilet_stain", lin(0.42, 0.34, 0.22)))
    o.append(join(stains, "toilet_stain"))
    return o


def build_door():
    # створка 1.3 x 2.05 x 0.05, фронт +Y
    o = []
    o.append(box("door_leaf", (1.30, 0.05, 2.05), (0, 0, 1.025), "door_leaf", lin(0.13, 0.22, 0.17)))
    panels = []
    for z in (0.60, 1.45):
        panels.append(box("door_panel", (0.90, 0.025, 0.75), (0, 0.0325, z), "door_panel", lin(0.16, 0.26, 0.20)))
    o.append(join(panels, "door_panel"))
    # облупившаяся краска — пятна грунта
    peel = []
    for (x, z) in ((-0.45, 1.10), (0.30, 0.50), (0.05, 1.90)):
        peel.append(box("door_peel", (0.14, 0.008, 0.20), (x, 0.027, z), "door_peel", lin(0.55, 0.53, 0.48)))
    o.append(join(peel, "door_peel"))
    # ручка-скоба
    h1 = box("door_handle", (0.03, 0.04, 0.03), (0.39, 0.041, 1.02), "door_handle", lin(0.40, 0.40, 0.42))
    h2 = box("door_handle", (0.03, 0.04, 0.03), (0.51, 0.041, 1.02), "door_handle", lin(0.40, 0.40, 0.42))
    h3 = box("door_handle", (0.18, 0.035, 0.035), (0.45, 0.0625, 1.02), "door_handle", lin(0.40, 0.40, 0.42))
    o.append(join([h1, h2, h3], "door_handle"))
    return o


def build_lamp():
    # провод + конус-абажур Ø0.32 + bulb Ø0.06; origin внизу (низ колбы)
    o = []
    o.append(cyl("lamp_wire", 0.008, 0.87, (0, 0, 0.685), "lamp_wire", lin(0.10, 0.10, 0.10), verts=6))
    o.append(cone("lamp_shade", 0.16, 0.02, 0.17, (0, 0, 0.175), "lamp_shade", lin(0.15, 0.14, 0.13), verts=10))
    o.append(cyl("lamp_socket", 0.02, 0.04, (0, 0, 0.075), "lamp_socket", lin(0.20, 0.20, 0.20), verts=6))
    o.append(cyl("bulb", 0.03, 0.06, (0, 0, 0.03), "bulb", lin(1.0, 0.90, 0.70), verts=8))
    return o


def build_exit_sign():
    # 0.5 x 0.18 x 0.04
    o = []
    o.append(box("sign_frame", (0.50, 0.04, 0.18), (0, 0, 0.09), "sign_frame", lin(0.05, 0.05, 0.05)))
    o.append(box("exit_green", (0.44, 0.012, 0.12), (0, 0.023, 0.09), "exit_green", lin(0.15, 0.70, 0.35)))
    # буквы EXIT тёмным (не эмиссивные — имя без префикса exit_)
    letters = []

    def bar(x, z, w, h, ry=0.0):
        letters.append(box("sign_letters", (w, 0.008, h), (x, 0.032, z), "sign_letters",
                           lin(0.05, 0.05, 0.05), rot=(0, ry, 0)))

    # E
    bar(-0.135, 0.090, 0.012, 0.070)
    bar(-0.113, 0.119, 0.044, 0.012)
    bar(-0.111, 0.090, 0.040, 0.012)
    bar(-0.113, 0.061, 0.044, 0.012)
    # X
    bar(-0.062, 0.090, 0.056, 0.014, ry=0.62)
    bar(-0.062, 0.090, 0.056, 0.014, ry=-0.62)
    # I
    bar(-0.004, 0.090, 0.012, 0.070)
    # T
    bar(0.058, 0.119, 0.048, 0.012)
    bar(0.058, 0.084, 0.012, 0.058)
    o.append(join(letters, "sign_letters"))
    return o


def build_column():
    # 0.45 x 2.6 x 0.45
    o = []
    o.append(box("column_shaft", (0.45, 0.45, 2.30), (0, 0, 1.45), "column_shaft", lin(0.40, 0.38, 0.34)))
    # кирпичные ряды у основания (3 ряда со сдвигом)
    bricks = []
    for i, z in enumerate((0.0575, 0.15, 0.2425)):
        dx = 0.03 if i % 2 == 0 else -0.03
        dy = -0.03 if i % 2 == 0 else 0.03
        bricks.append(box("column_brick", (0.47, 0.03, 0.075), (dx, 0.2325, z), "column_brick", lin(0.30, 0.18, 0.14)))
        bricks.append(box("column_brick", (0.47, 0.03, 0.075), (dx, -0.2325, z), "column_brick", lin(0.30, 0.18, 0.14)))
        bricks.append(box("column_brick", (0.03, 0.47, 0.075), (0.2325, dy, z), "column_brick", lin(0.30, 0.18, 0.14)))
        bricks.append(box("column_brick", (0.03, 0.47, 0.075), (-0.2325, dy, z), "column_brick", lin(0.30, 0.18, 0.14)))
    o.append(join(bricks, "column_brick"))
    return o


def build_trashbag():
    # 0.55 x 0.6 x 0.5, чёрный глянец
    o = []
    o.append(icosphere("bag_body", 2, (0.275, 0.25, 0.26), (0, 0, 0.26), "bag_body", lin(0.03, 0.03, 0.03), rough=0.35))
    k1 = box("bag_knot", (0.18, 0.06, 0.05), (0, 0, 0.53), "bag_knot", lin(0.03, 0.03, 0.03), rough=0.35, rot=(0, 0, 0.7))
    k2 = box("bag_knot", (0.18, 0.06, 0.05), (0, 0, 0.53), "bag_knot", lin(0.03, 0.03, 0.03), rough=0.35, rot=(0, 0, -0.7))
    tail = box("bag_knot", (0.035, 0.02, 0.07), (0.03, 0.01, 0.575), "bag_knot", lin(0.03, 0.03, 0.03), rough=0.35, rot=(0.3, 0.2, 0))
    o.append(join([k1, k2, tail], "bag_knot"))
    return o


def build_vent():
    # 0.9 x 0.55 x 0.06
    o = []
    frame = []
    frame.append(box("vent_frame", (0.90, 0.06, 0.07), (0, 0, 0.515), "vent_frame", lin(0.25, 0.25, 0.26)))
    frame.append(box("vent_frame", (0.90, 0.06, 0.07), (0, 0, 0.035), "vent_frame", lin(0.25, 0.25, 0.26)))
    frame.append(box("vent_frame", (0.08, 0.06, 0.41), (-0.41, 0, 0.275), "vent_frame", lin(0.25, 0.25, 0.26)))
    frame.append(box("vent_frame", (0.08, 0.06, 0.41), (0.41, 0, 0.275), "vent_frame", lin(0.25, 0.25, 0.26)))
    o.append(join(frame, "vent_frame"))
    louvers = []
    for i in range(6):
        z = 0.11 + i * 0.064
        louvers.append(box("vent_louver", (0.78, 0.022, 0.045), (0, 0.012, z), "vent_louver",
                           lin(0.25, 0.25, 0.26), rot=(math.radians(-25), 0, 0)))
    o.append(join(louvers, "vent_louver"))
    return o


def build_can():
    # Ø0.06 x 0.13
    o = []
    o.append(cyl("can_body", 0.03, 0.12, (0, 0, 0.06), "can_body", lin(0.60, 0.60, 0.62), verts=8))
    o.append(cyl("can_stripe", 0.0315, 0.04, (0, 0, 0.055), "can_stripe", lin(0.70, 0.22, 0.18), verts=8))
    o.append(cyl("can_top", 0.0285, 0.012, (0, 0, 0.1235), "can_top", lin(0.55, 0.55, 0.57), verts=8))
    return o


PROPS = [
    ("l1_sofa", build_sofa),
    ("l1_table_coffee", build_table_coffee),
    ("l1_table_kitchen", build_table_kitchen),
    ("l1_fridge", build_fridge),
    ("l1_speaker", build_speaker),
    ("l1_bottle_green", lambda: build_bottle(lin(0.20, 0.35, 0.22))),
    ("l1_bottle_dark", lambda: build_bottle(lin(0.12, 0.15, 0.12))),
    ("l1_toilet", build_toilet),
    ("l1_door", build_door),
    ("l1_lamp", build_lamp),
    ("l1_exit_sign", build_exit_sign),
    ("l1_column", build_column),
    ("l1_trashbag", build_trashbag),
    ("l1_vent", build_vent),
    ("l1_can", build_can),
]

if not os.path.isdir(OUT_DIR):
    os.makedirs(OUT_DIR)

print("=" * 60)
for name, builder in PROPS:
    clear_scene()
    builder()
    shade_flat_all()
    objs = [ob for ob in bpy.data.objects if ob.type == "MESH"]
    tris = sum(sum(len(p.vertices) - 2 for p in ob.data.polygons) for ob in objs)
    parts = sorted(ob.name for ob in objs)
    path = os.path.join(OUT_DIR, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True)
    print("EXPORTED: %-20s tris=%4d parts=%s" % (name, tris, ",".join(parts)))
print("=" * 60)
print("ALL DONE ->", OUT_DIR)

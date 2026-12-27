# Генерация низкополигональных персонажей PS1-стиля -> GLB для Godot.
# Запуск: blender --background --python gen_characters.py
import bpy
import os
import math

OUT_DIR = os.path.join(os.path.dirname(bpy.data.filepath) or os.getcwd(), "out")

def srgb_to_linear(c):
    c = c / 255.0
    if c <= 0.04045:
        return c / 12.92
    return ((c + 0.055) / 1.055) ** 2.4

def hexcol(hexstr):
    h = hexstr.lstrip("#")
    return (srgb_to_linear(int(h[0:2], 16)), srgb_to_linear(int(h[2:4], 16)), srgb_to_linear(int(h[4:6], 16)), 1.0)

def clear_scene():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    for block in (bpy.data.meshes, bpy.data.materials):
        for b in list(block):
            if b.users == 0:
                block.remove(b)

def box(name, size, loc, mat):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    m = bpy.data.materials.get(mat)
    if m is None:
        m = bpy.data.materials.new(mat)
        m.use_nodes = True
        bsdf = m.node_tree.nodes.get("Principled BSDF")
        if bsdf is None:
            bsdf = m.node_tree.nodes.new("ShaderNodeBsdfPrincipled")
        bsdf.inputs["Base Color"].default_value = COLORS[mat]
        if "Roughness" in bsdf.inputs:
            bsdf.inputs["Roughness"].default_value = 1.0
        if "Specular IOR Level" in bsdf.inputs:
            bsdf.inputs["Specular IOR Level"].default_value = 0.0
    obj.data.materials.clear()
    obj.data.materials.append(m)
    return obj

COLORS = {}

def build(palette, path):
    clear_scene()
    global COLORS
    COLORS = palette
    box("LegL", (0.13, 0.14, 0.75), (-0.09, 0, 0.375), "pants")
    box("LegR", (0.13, 0.14, 0.75), (0.09, 0, 0.375), "pants")
    box("Hips", (0.3, 0.2, 0.16), (0, 0, 0.82), "pants")
    box("Torso", (0.34, 0.22, 0.42), (0, 0, 1.11), "torso")
    box("ArmL", (0.1, 0.12, 0.36), (-0.235, 0, 1.08), "torso")
    box("ArmR", (0.1, 0.12, 0.36), (0.235, 0, 1.08), "torso")
    box("HandL", (0.09, 0.1, 0.1), (-0.235, 0, 0.8), "skin")
    box("HandR", (0.09, 0.1, 0.1), (0.235, 0, 0.8), "skin")
    box("Head", (0.23, 0.24, 0.24), (0, 0, 1.46), "skin")
    box("Hair", (0.26, 0.27, 0.08), (0, 0.005, 1.52), "hair")
    box("HairBack", (0.25, 0.12, 0.14), (0, -0.07, 1.44), "hair")
    box("FootL", (0.16, 0.22, 0.06), (-0.09, 0.03, 0.03), "feet")
    box("FootR", (0.16, 0.22, 0.06), (0.09, 0.03, 0.03), "feet")
    if not os.path.isdir(os.path.dirname(path)):
        os.makedirs(os.path.dirname(path))
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True)
    print("EXPORTED:", path)

VARIANTS = {
    "guy": {
        "skin": hexcol("#c8a488"), "hair": hexcol("#2b2118"),
        "torso": hexcol("#3a4562"), "pants": hexcol("#2c2f3a"), "feet": hexcol("#191919"),
    },
    "girl": {
        "skin": hexcol("#d4b094"), "hair": hexcol("#4a2c1a"),
        "torso": hexcol("#8a3a4a"), "pants": hexcol("#33363e"), "feet": hexcol("#1c1c1e"),
    },
    "friend": {
        "skin": hexcol("#b89678"), "hair": hexcol("#1d1a16"),
        "torso": hexcol("#2e4234"), "pants": hexcol("#26282c"), "feet": hexcol("#101010"),
    },
    "npc": {
        "skin": hexcol("#c0a184"), "hair": hexcol("#33251c"),
        "torso": hexcol("#55504a"), "pants": hexcol("#3c3e40"), "feet": hexcol("#151515"),
    },
}

out_root = r"C:\Users\BANNED\Documents\Проект по умолчанию\nomer\game\assets\characters"
for name, pal in VARIANTS.items():
    COLORS = pal
    build(pal, os.path.join(out_root, name + ".glb"))

print("ALL DONE")

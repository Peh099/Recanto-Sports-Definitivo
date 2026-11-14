"""Reduces the reference athlete (game/avatar/atleta_experimental.glb) for real-time use.

Run (from the project root):
    blender --background --factory-startup --python tools/blender/reduce_atleta_referencia.py -- <in.glb> <out.glb> [target_tris]

Plain decimation is not enough: the source texture is an AI atlas cut into many
small UV islands, and collapsing triangles across those seams samples the black
gutter between islands (black specks all over the model). So this script bakes:

  1. decimates a copy of the mesh (bone weights and material ids survive),
  2. unwraps the copy into a new, clean UV atlas,
  3. bakes color, normal and roughness from the 1.5M-triangle original into it,
  4. splits the result by material so a part (hair, mouth) can be hidden later.

tools/normalize_atleta_chibi.gd rebuilds the rest pose afterwards.
Design record: design/atleta-chibi-plano.md.
"""

import math
import os
import sys
import tempfile

import bmesh
import bpy
from mathutils import Vector

TARGET_TRIS = 60000
BAKE_SIZE = 2048
BAKE_MARGIN = 8           # pixels of padding around each island
CAGE_EXTRUSION = 0.004    # meters; how far the bake rays start outside the low mesh
BAKE_SAMPLES = 4
WELD_DISTANCE = 0.0001    # meters; merges the duplicated vertices along UV seams


def triangles(obj):
    return sum(len(p.vertices) - 2 for p in obj.data.polygons)


def select_only(*objects, active=None):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = active or objects[-1]


def new_image(name, non_color=False):
    image = bpy.data.images.new(name, BAKE_SIZE, BAKE_SIZE, alpha=False, float_buffer=False)
    if non_color:
        image.colorspace_settings.name = "Non-Color"
    return image


def baked_materials(low, images):
    """Replaces the low mesh's materials with copies that read the baked maps.

    Material names are kept (Recanto_Skin, Recanto_Hair...) because the game
    picks parts by them. Each material's active node is the image being baked.
    """
    for index, old in enumerate(list(low.data.materials)):
        name = old.name if old else "Parte"
        if old:
            old.name = name + "_fonte"   # frees the name, so the copy keeps it exactly
        mat = bpy.data.materials.new(name)
        if mat.node_tree is None:
            mat.use_nodes = True
        nodes, links = mat.node_tree.nodes, mat.node_tree.links
        bsdf = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
        color = nodes.new("ShaderNodeTexImage")
        color.image = images["color"]
        links.new(color.outputs["Color"], bsdf.inputs["Base Color"])
        rough = nodes.new("ShaderNodeTexImage")
        rough.image = images["roughness"]
        links.new(rough.outputs["Color"], bsdf.inputs["Roughness"])
        normal_tex = nodes.new("ShaderNodeTexImage")
        normal_tex.image = images["normal"]
        normal_map = nodes.new("ShaderNodeNormalMap")
        links.new(normal_tex.outputs["Color"], normal_map.inputs["Color"])
        links.new(normal_map.outputs["Normal"], bsdf.inputs["Normal"])
        bsdf.inputs["Metallic"].default_value = 0.0
        low.data.materials[index] = mat
        mat["bake_nodes"] = {"color": color.name, "roughness": rough.name, "normal": normal_tex.name}


def set_bake_target(low, key):
    for mat in low.data.materials:
        node = mat.node_tree.nodes[mat["bake_nodes"][key]]
        mat.node_tree.nodes.active = node


HAIR_LUMA = 0.16           # head faces whose source texture is darker than this are hair (the afro's 95th percentile is 0.175, skin starts at 0.21)
SCALP_SHRINK = 0.94         # scalp cap radius vs. the hairline loop, so it stays under the skin
FACE_SMOOTH_STEPS = 25     # Laplacian passes that flatten the sculpted eyes, brows and mouth
HAIR_THICKNESS = 0.07      # skull top sits this far under the top of the sculpted hair
HAIR_SIDE_THICKNESS = 0.035  # and this far inside its sides, front and back
BROW_MARGIN = 0.012        # the sculpt's eye part already includes the brows; the hairline starts just above
SKULL_HEIGHT_RATIO = 1.115  # skull half-height over half-width (measured on the original hairline)


def world_center(face, mw):
    return mw @ face.calc_center_median()


def bbox(points):
    lo = Vector((min(p.x for p in points), min(p.y for p in points), min(p.z for p in points)))
    hi = Vector((max(p.x for p in points), max(p.y for p in points), max(p.z for p in points)))
    return lo, hi


def godot(p):
    """Blender world (Z up, -Y front) to Godot avatar space (Y up, +Z front)."""
    return (round(p.x, 4), round(p.z, 4), round(-p.y, 4))


def boundary_edges(bm, near):
    return [e for e in bm.edges if e.is_boundary and near(e)]


def boundary_loops(bm, keep):
    """Open borders grouped into connected loops (lists of edges)."""
    edges = [e for e in bm.edges if e.is_boundary and keep(e)]
    for e in bm.edges:
        e.tag = False
    for e in edges:
        e.tag = True
    loops = []
    for start in edges:
        if not start.tag:
            continue
        start.tag = False
        loop, stack = [], [start]
        while stack:
            e = stack.pop()
            loop.append(e)
            for v in e.verts:
                for n in v.link_edges:
                    if n.tag:
                        n.tag = False
                        stack.append(n)
        loops.append(loop)
    return loops


def source_luma(obj):
    """Luma of the source color texture as a 2D numpy array (rows from the bottom, like Blender)."""
    import numpy as np
    image = None
    for mat in obj.data.materials:
        if mat is None or mat.node_tree is None:
            continue
        for node in mat.node_tree.nodes:
            if node.type == "TEX_IMAGE" and node.image is not None and "normal" not in node.image.name and "rough" not in node.image.name:
                image = node.image
                break
        if image is not None:
            break
    w, h = image.size
    pixels = np.empty(w * h * 4, dtype=np.float32)
    image.pixels.foreach_get(pixels)
    rgba = pixels.reshape(h, w, 4)
    return rgba[:, :, 0] * 0.299 + rgba[:, :, 1] * 0.587 + rgba[:, :, 2] * 0.114


def face_luma(face, uv_layer, luma):
    """Mean source luma at a face's corners and center (UVs of the source atlas)."""
    h, w = luma.shape
    uvs = [l[uv_layer].uv for l in face.loops]
    center = sum((Vector((u.x, u.y)) for u in uvs), Vector((0.0, 0.0))) / len(uvs)
    samples = [Vector((u.x, u.y)) for u in uvs] + [center]
    total = 0.0
    for uv in samples:
        x = min(w - 1, max(0, int(uv.x % 1.0 * w)))
        y = min(h - 1, max(0, int(uv.y % 1.0 * h)))
        total += float(luma[y, x])
    return total / len(samples)


def prepare_head(low):
    """Hair becomes its own shell over a closed scalp; the sculpted face features
    are flattened into one plain face patch the game draws on.

    Prints the measured feature positions and the skull ellipsoid in Godot
    avatar space; the game's face shader and hair fit use them.
    """
    mw = low.matrix_world
    mw_inv = mw.inverted()
    names = [m.name for m in low.data.materials]
    idx = {n.split("_fonte")[0]: i for i, n in enumerate(names)}
    hair_i, eyes_i, mouth_i = idx["Recanto_Hair"], idx["Recanto_Eyes"], idx["Recanto_Mouth"]
    skin_i, scalp_i, face_i = idx["Recanto_Skin"], idx["Recanto_Couro"], idx["Recanto_Rosto"]
    bm = bmesh.new()
    bm.from_mesh(low.data)
    bm.faces.ensure_lookup_table()
    deform = bm.verts.layers.deform.verify()
    head_group = low.vertex_groups["Head"].index

    # Features as sculpted: measured before anything moves.
    eye_points = [mw @ v.co for f in bm.faces if f.material_index == eyes_i for v in f.verts]
    mouth_points = [mw @ v.co for f in bm.faces if f.material_index == mouth_i for v in f.verts]
    for label, pts in (("L", [p for p in eye_points if p.x < 0]), ("R", [p for p in eye_points if p.x > 0])):
        lo, hi = bbox(pts)
        print("REDUCE_FEATURE eye", label, "center", godot((lo + hi) * 0.5), "half_xz", (round((hi.x - lo.x) / 2, 4), round((hi.z - lo.z) / 2, 4)))
    mlo, mhi = bbox(mouth_points)
    print("REDUCE_FEATURE mouth center", godot((mlo + mhi) * 0.5), "half_xz", (round((mhi.x - mlo.x) / 2, 4), round((mhi.z - mlo.z) / 2, 4)))
    elo, ehi = bbox(eye_points)

    # Much of the sculpted afro's surface is stored under other materials
    # (mostly Material.001). Any head face whose source texture is dark hair
    # joins the hair, so the base head ends up bald and the hair is one piece.
    # The face area is left alone: its dark brows and lids are not hair.
    luma = source_luma(low)
    uv_layer = bm.loops.layers.uv.active
    neck_z = mlo.z - 0.05

    brow_top = ehi.z + BROW_MARGIN
    sculpt_hair = [mw @ v.co for f in bm.faces if f.material_index == hair_i for v in f.verts]
    head_mid_y = (min(p.y for p in sculpt_hair) + max(p.y for p in sculpt_hair)) * 0.5

    def in_face_area(p):
        return elo.x - 0.03 < p.x < ehi.x + 0.03 and mlo.z - 0.035 < p.z < brow_top and p.y < ehi.y + 0.04

    def above_brows_in_front(p):
        # The sculpt's hairline sits right over the brows: in front, everything
        # higher is hair, whatever its color (the fringe curls are mid-brown).
        # Front half of the head (the forehead curves back past the eyes).
        return p.z > brow_top and p.y < head_mid_y

    moved = 0
    for f in bm.faces:
        if f.material_index in (hair_i, eyes_i, mouth_i):
            continue
        c = world_center(f, mw)
        if c.z <= neck_z or in_face_area(c):
            continue
        if above_brows_in_front(c) or face_luma(f, uv_layer, luma) < HAIR_LUMA:
            f.material_index = hair_i
            moved += 1
    print("REDUCE_HAIR_BITS", moved)

    # Hair: keep a copy as its own shell, remove it from the body, close the scalp.
    hair_faces = [f for f in bm.faces if f.material_index == hair_i]
    hlo, hhi = bbox([mw @ v.co for f in hair_faces for v in f.verts])
    bmesh.ops.duplicate(bm, geom=hair_faces)
    bmesh.ops.delete(bm, geom=hair_faces, context="FACES")

    def body_edge(e):
        # The open rim of the hair shell is not a hole in the body.
        return all(f.material_index != hair_i for f in e.link_faces)

    # The skull, measured from the hair that wraps it: the sculpted hair is a
    # shell of near-constant thickness, so its bounds minus that thickness are
    # the head. (Fitting to the hairline loops failed once all the hair was
    # out: the opening reaches the narrow neck at the back.)
    center = Vector(((hlo.x + hhi.x) * 0.5, (hlo.y + hhi.y) * 0.5, 0.0))
    radii = Vector(((hhi.x - hlo.x) * 0.5 - HAIR_SIDE_THICKNESS, (hhi.y - hlo.y) * 0.5 - HAIR_SIDE_THICKNESS, 0.0))
    radii.z = radii.x * SKULL_HEIGHT_RATIO
    center.z = hhi.z - HAIR_THICKNESS - radii.z
    loops = boundary_loops(bm, body_edge)
    head_loops = [l for l in loops if max((mw @ v.co).z for e in l for v in e.verts) > neck_z]
    print("REDUCE_RING loops", len(head_loops), "sizes", sorted(len(l) for l in head_loops))
    # Scalp: a closed ellipsoid cap just inside the hairline. Filling the
    # 400-sided, uneven hairline loop proved fragile; a cap tucked under it
    # closes the head from every side, and every hair style covers the seam.
    cap = Vector((radii.x * SCALP_SHRINK, radii.y * SCALP_SHRINK, radii.z))
    ret = bmesh.ops.create_uvsphere(bm, u_segments=40, v_segments=24, radius=1.0)
    sphere = ret["verts"]
    drop = []
    for v in sphere:
        unit = v.co.copy()
        # Keep the upper half. Over the temples, ears and nape it reaches lower,
        # where the hairline drops; the front stays short to clear the face.
        if unit.y < -0.45:   # front: stays above the brows, a little lower at the temples
            floor = -0.25 if abs(unit.x) > 0.72 else (0.05 if abs(unit.x) > 0.55 else 0.30)
        else:                # sides drop over the ears, the back down to the nape
            floor = -0.50 if unit.y > 0.55 else -0.45
        if unit.z < floor:
            drop.append(v)
        p = center + Vector((unit.x * cap.x, unit.y * cap.y, unit.z * cap.z))
        v.co = mw_inv @ p
        v[deform].clear()
        v[deform][head_group] = 1.0
    bmesh.ops.delete(bm, geom=drop, context="VERTS")
    sphere_faces = {f for v in sphere if v.is_valid for f in v.link_faces}
    for f in sphere_faces:
        f.material_index = scalp_i
    print("REDUCE_SCALP cap_faces", len(sphere_faces), "ellipsoid_center", godot(center),
          "radii_xyz_godot", (round(cap.x, 4), round(cap.z, 4), round(cap.y, 4)))

    # Face: the sculpted eyes, brows and mouth are flattened in place (deleting
    # them opened holes); the whole area becomes one patch the game draws on.
    front_y = center.y - radii.y * 0.35
    face_lo = Vector((elo.x - 0.03, -10.0, mlo.z - 0.035))
    face_hi = Vector((ehi.x + 0.03, front_y, brow_top))

    def in_face(p):
        return face_lo.x < p.x < face_hi.x and p.y < face_hi.y and face_lo.z < p.z < face_hi.z

    for f in bm.faces:
        if f.material_index in (eyes_i, mouth_i):
            f.material_index = face_i
    face_faces = [f for f in bm.faces if f.material_index not in (hair_i, scalp_i) and in_face(world_center(f, mw))]
    for f in face_faces:
        for v in f.verts:
            v.tag = True
    face_verts = [v for v in bm.verts if v.tag]
    for v in face_verts:
        v.tag = False
    inner = [v for v in face_verts if all(in_face(mw @ n.co) for e in v.link_edges for n in e.verts)]
    for _ in range(FACE_SMOOTH_STEPS):
        bmesh.ops.smooth_vert(bm, verts=inner, factor=0.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    for f in face_faces:
        f.material_index = face_i
    print("REDUCE_FACE faces", len(face_faces), "box_godot", godot(face_lo), godot(face_hi))

    counts = {}
    for f in bm.faces:
        counts[names[f.material_index]] = counts.get(names[f.material_index], 0) + 1
    print("REDUCE_HEAD_FACES", counts)
    weightless = [v for v in bm.verts if sum(v[deform].values()) < 1e-4]
    print("REDUCE_WEIGHTLESS", len(weightless), "e.g.", [godot(mw @ v.co) for v in weightless[:4]])
    long_edges = [e for e in bm.edges if e.calc_length() > 0.08]
    print("REDUCE_LONG_EDGES", len(long_edges), "e.g.", [(godot(mw @ e.verts[0].co), godot(mw @ e.verts[1].co)) for e in long_edges[:3]])
    bm.to_mesh(low.data)
    bm.free()
    low.data.update()


def add_rest_uvs(obj):
    """Second UV layer = rest (x, height) in meters, as Godot will read it.

    Stored as 1 - v because the glTF exporter flips V. The face shader draws
    the eyes, brows and mouth from these coordinates.
    """
    mw = obj.matrix_world
    rest = obj.data.uv_layers.new(name="Rest")
    for loop in obj.data.loops:
        p = mw @ obj.data.vertices[loop.vertex_index].co
        rest.data[loop.index].uv = (p.x, 1.0 - p.z)


def main():
    args = sys.argv[sys.argv.index("--") + 1:]
    src, out = args[0], args[1]
    target = int(args[2]) if len(args) > 2 else TARGET_TRIS
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=src)

    # The source carries a stray, unskinned Icosphere with no material.
    for obj in [o for o in bpy.context.scene.objects if o.type == "MESH" and not o.data.materials]:
        print("REDUCE_DROPPED", obj.name)
        bpy.data.objects.remove(obj)
    high = next(o for o in bpy.context.scene.objects if o.type == "MESH")
    print("REDUCE_IN", high.name, triangles(high), "groups", len(high.vertex_groups))

    # 1. Decimated copy that keeps weights, material ids and the armature link.
    low = high.copy()
    low.data = high.data.copy()
    low.name = "Atleta_Reduzido"
    bpy.context.scene.collection.objects.link(low)
    select_only(low)
    # The glTF import carries custom split normals. Collapsing vertices
    # corrupts them and every bad one renders as a black speck, so drop them
    # and let the reduced mesh shade smooth from its own geometry.
    # The AI mesh is split at every UV seam (touching but unwelded borders);
    # decimating it pulls those borders apart into cracks. Weld them first:
    # the old UVs are thrown away anyway, the bake makes a new atlas.
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.remove_doubles(threshold=WELD_DISTANCE)
    bpy.ops.mesh.customdata_custom_splitnormals_clear()
    bpy.ops.object.mode_set(mode="OBJECT")
    print("REDUCE_WELDED vertices", len(low.data.vertices))
    low.data.polygons.foreach_set("use_smooth", [True] * len(low.data.polygons))
    dec = low.modifiers.new("Decimate", "DECIMATE")
    dec.decimate_type = "COLLAPSE"
    dec.ratio = min(1.0, target / triangles(high))
    dec.use_collapse_triangulate = True
    bpy.ops.object.modifier_move_to_index(modifier=dec.name, index=0)
    bpy.ops.object.modifier_apply(modifier=dec.name)
    print("REDUCE_LOW", triangles(low))

    # 1b. Customizable head: removable hair over a closed scalp, plain face patch.
    for name in ("Recanto_Couro", "Recanto_Rosto"):
        low.data.materials.append(bpy.data.materials.new(name))
    prepare_head(low)

    # 2. Fresh atlas for the low mesh, plus the rest position for the face shader.
    while low.data.uv_layers:
        low.data.uv_layers.remove(low.data.uv_layers[0])
    low.data.uv_layers.new(name="Bake")
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.004)
    bpy.ops.object.mode_set(mode="OBJECT")
    add_rest_uvs(low)

    # 3. Bake from the original. Both meshes sit in the same rest pose.
    images = {"color": new_image("atleta_cor"), "normal": new_image("atleta_normal", True),
              "roughness": new_image("atleta_rugosidade", True)}
    baked_materials(low, images)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = BAKE_SAMPLES
    bake = scene.render.bake
    bake.use_selected_to_active = True
    bake.cage_extrusion = CAGE_EXTRUSION
    bake.margin = BAKE_MARGIN
    select_only(high, low, active=low)
    for key, bake_type, extra in (("color", "DIFFUSE", {"pass_filter": {"COLOR"}}),
                                  ("normal", "NORMAL", {}),
                                  ("roughness", "ROUGHNESS", {})):
        set_bake_target(low, key)
        bpy.ops.object.bake(type=bake_type, **extra)
        print("REDUCE_BAKED", key)
    folder = tempfile.mkdtemp(prefix="atleta_bake_")
    for key, image in images.items():
        image.filepath_raw = os.path.join(folder, image.name + ".png")
        image.file_format = "PNG"
        image.save()
        image.pack()

    # 4. Drop the original and split the reduced mesh by material.
    bpy.data.objects.remove(high)
    select_only(low)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.separate(type="MATERIAL")
    bpy.ops.object.mode_set(mode="OBJECT")
    for obj in bpy.context.scene.objects:
        if obj.type == "MESH" and obj.data.materials:
            obj.name = obj.data.materials[0].name
            print("REDUCE_PART", obj.name, triangles(obj), "groups", len(obj.vertex_groups), "slots", [m.name for m in obj.data.materials])
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB")
    print("REDUCE_EXPORTED", out)


main()

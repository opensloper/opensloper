# OpenSloper - parametric sewing pattern drafting
# Copyright (C) 2026 The OpenSloper authors
#
# This program is free software: you can redistribute it and/or modify
# it under the terms of the GNU General Public License as published by
# the Free Software Foundation, either version 3 of the License, or
# (at your option) any later version.
#
# This program is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
# GNU General Public License for more details.
#
# You should have received a copy of the GNU General Public License
# along with this program.  If not, see <https://www.gnu.org/licenses/>.

"""Drapes an OpenSloper drape export in Blender's cloth simulation.

opensloper-cli drape writes this script beside the scene file it reads
(NAME.blender.py beside NAME.blender.json). Run it with Blender:

    blender --background --python NAME.blender.py

It imports the pieces and the body, joins each pattern's pieces into one cloth
object with a loose edge between every pair of vertices a seam sews, holds the
vertices of attached edges on the body (or where they are placed, without
one), pins the vertices of frozen copies where they start, sets up the cloth
and collisions, runs the simulation and saves
NAME.blend, at its last frame. A pattern whose copies are all frozen is a
collision object with no cloth, for another pattern to drape over. A curved piece, wrapped round the body or
re-draped from the last result, starts where its vertices are and rests flat, as its Flat shape key. With --result it also writes each object's
vertices at the last frame to NAME.result.json, for OpenSloper's fit maps.
The cloth keeps its fit maps as attributes, worked out as OpenSloper does:
A strengthened copy, interfaced or a stiff collar, has its fabric's stretch,
shear and bending stiffness that many times over.
Stretch and Ease to see (Viewport Shading, Solid, Color: Attribute), and
stretch, stretch_along and stretch_across the grain (percent, on faces) and
ease (mm, on points) to use in shaders.
Options go after "--":

    blender --background --python NAME.blender.py -- --frames 80 --output dress.blend

Written for Blender 5.2; other versions may differ.
"""

import argparse
import json
import math
import os
import sys

import bpy
from mathutils import Euler, Matrix, Vector
from mathutils.bvhtree import BVHTree

BLENDER_VERSION = (5, 2)
SCENE_FORMAT = "blender"
SCENE_VERSION = 1
SCRIPT_SUFFIX = ".blender.py"
SCENE_SUFFIX = ".blender.json"
# The draped vertices, written with --result, and the scene's hash they were
# drawn from, so OpenSloper never lays them on another export's meshes
RESULT_FORMAT = "blender-result"
RESULT_VERSION = 1
RESULT_SUFFIX = ".result.json"
# Decimals of a draped coordinate in mm
RESULT_DECIMALS = 2
# The export is in mm; Blender works in metres
METRES_PER_MM = 0.001
DEFAULT_FRAMES = 120
# The seams close with no gravity first, so the pieces do not fall before they
# are sewn round the body
SEWING_FRAMES = 40
# How close cloth comes to the body and to itself, in metres
COLLISION_DISTANCE = 0.003
SELF_COLLISION_DISTANCE = 0.002
BODY_THICKNESS = 0.004
BODY_FRICTION = 5
CLOTH_QUALITY = 5
COLLISION_QUALITY = 3
# Each fabric a material can take (OpenSloper's FABRIC_NAMES): Blender's mass
# per vertex in kg, and the stiffness of its stretch, shear and bending. From
# Blender's cloth presets, with shear a third of theirs as for cotton, which
# was tuned on the bodice block; jersey, wool and canvas lie between them.
DEFAULT_FABRIC = "cotton"
FABRICS = {
    "cotton": (0.3, 15, 5, 0.5),
    "silk": (0.15, 5, 1.7, 0.05),
    "jersey": (0.2, 6, 2, 0.2),
    "wool": (0.4, 20, 7, 2),
    "denim": (1, 40, 13, 10),
    "canvas": (0.8, 50, 17, 20),
    "leather": (0.4, 80, 27, 150),
}
# The most force a sewing edge pulls with; 0 has no limit
SEWING_FORCE = 5
BODY_COLOR = (0.89, 0.84, 0.77, 1)
# The vertex group of the vertices held to the body, or where they are placed
# when there is no body
ATTACHED_GROUP = "Attached"
# The cloth's pin group: the attached vertices and those of frozen copies,
# which keep their starting shape
PINNED_GROUP = "Pinned"
# The vertex groups that raise each stiffness from the cloth's least to its
# most, where fabrics or strengthening differ
STRETCH_GROUP = "Stretch"
SHEAR_GROUP = "Shear"
BENDING_GROUP = "Bending"
# How far off the body's surface the attached vertices are held, in metres
ATTACHED_OFFSET = COLLISION_DISTANCE + BODY_THICKNESS
PROGRESS_PREFIX = "OpenSloper:"
# The fit maps on the cloth: colours to see, on face corners and points as
# Blender shows them, and the values themselves
STRETCH_COLORS = "Stretch"
EASE_COLORS = "Ease"
STRETCH_VALUES = "stretch"
ALONG_VALUES = "stretch_along"
ACROSS_VALUES = "stretch_across"
EASE_VALUES = "ease"
# Stretch shows white as drafted, red at this strain or more, and blue at
# this much compression or more
STRETCH_RED = 0.2
COMPRESSION_BLUE = 0.1
# Ease, in mm, shows red at 0 or inside the body, yellow here and green from
# here on
EASE_YELLOW = 10
EASE_GREEN = 30
# A drafted triangle with less area than this, in square metres, has none
MIN_REST_AREA = 1e-12
# A curved copy starts where its vertices are, its Basis shape, and the cloth
# takes its flat piece, this shape key, as its rest shape
FLAT_SHAPE = "Flat"
# The modifier before the cloth that Blender needs to use a rest shape key
# (Blender bug #115321), and its node group, which passes the mesh through
REST_SHAPE_MODIFIER = "Rest Shape"
PASS_THROUGH_NODES = "Pass Through"


def report(text):
    """A line the drape app and the command line show as progress."""
    print(PROGRESS_PREFIX, text, flush=True)


def arguments():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    script = os.path.abspath(__file__)
    scene = script[: -len(SCRIPT_SUFFIX)] + SCENE_SUFFIX if script.endswith(SCRIPT_SUFFIX) else None
    parser = argparse.ArgumentParser(prog="blender --background --python " + os.path.basename(script) + " --")
    parser.add_argument("--scene", default=scene, help="the scene file (default: the one named like this script)")
    parser.add_argument("--frames", type=int, default=DEFAULT_FRAMES, help="frames to simulate")
    parser.add_argument("--mass", type=float, help="kg per vertex, in place of the fabrics'")
    parser.add_argument("--sewing-frames", type=int, help="frames sewn before gravity comes on (default: the scene's, else "
                        + str(SEWING_FRAMES) + ")")
    parser.add_argument("--quality", type=int, default=CLOTH_QUALITY, help="cloth steps per frame")
    parser.add_argument("--sewing-force", type=float, default=SEWING_FORCE, help="the most a sewing edge pulls with; 0 for no limit")
    parser.add_argument("--output", help="the .blend file to save (default: beside the scene file)")
    parser.add_argument("--no-simulate", action="store_true", help="set up the scene only")
    parser.add_argument("--result", action="store_true", help="write the vertices at the last frame beside the scene file")
    options = parser.parse_args(argv)
    if not options.scene:
        parser.error("give --scene")
    base = options.scene[: -len(SCENE_SUFFIX)] if options.scene.endswith(SCENE_SUFFIX) else os.path.splitext(options.scene)[0]
    if not options.output:
        options.output = base + ".blend"
    options.result_file = base + RESULT_SUFFIX
    return options


def read_scene(path):
    with open(path, encoding="utf-8") as file:
        scene = json.load(file)
    if scene.get("format") != SCENE_FORMAT:
        raise SystemExit(f"{path} is not an OpenSloper Blender scene")
    if scene.get("version", 0) > SCENE_VERSION:
        raise SystemExit(f"{path} is a newer version than this script reads; export the drape again")
    return scene


def beside(folder, name):
    """A file the scene names, always in the scene's own folder: a scene file
    from elsewhere cannot point the script at other files."""
    return os.path.join(folder, os.path.basename(name))


def import_obj(path):
    """The objects the OBJ file holds, by name, in mm with the drape's axes."""
    before = set(bpy.data.objects)
    bpy.ops.wm.obj_import(filepath=path, forward_axis="Y", up_axis="Z", use_split_objects=True)
    return {item.name: item for item in bpy.data.objects if item not in before}


def find_imported(imported, name):
    # Blender keeps names to 63 bytes
    found = imported.get(name)
    if found is None:
        short = name.encode("utf-8")[:63].decode("utf-8", "ignore")
        found = imported.get(short)
    if found is None:
        raise SystemExit(f"The pieces' OBJ file has no object {name}")
    return found


def material_for(name, color, cache):
    key = (name, color)
    if key not in cache:
        material = bpy.data.materials.new(name or "Fabric")
        rgb = [int(color[index:index + 2], 16) / 255 for index in (1, 3, 5)]
        linear = [channel / 12.92 if channel <= 0.04045 else ((channel + 0.055) / 1.055) ** 2.4 for channel in rgb]
        material.diffuse_color = (*linear, 1)
        if material.node_tree is not None:
            shader = material.node_tree.nodes.get("Principled BSDF")
            if shader is not None:
                shader.inputs["Base Color"].default_value = (*linear, 1)
                shader.inputs["Roughness"].default_value = 0.9
        cache[key] = material
    return cache[key]


def build_garment(name, indexes, scene, imported, materials):
    """One mesh of the pattern's pieces, as placed, with its seams' sewing edges."""
    vertices, faces, face_uvs, face_materials = [], [], [], []
    # Each curved vertex's flat position, by its index in the garment
    flat = {}
    starts = {}
    groups = []
    attached = []
    frozen = []
    fabrics = []
    # Each vertex's copy's stiffness factor
    strengths = []
    slots = []
    for index in indexes:
        entry = scene["objects"][index]
        piece = find_imported(imported, entry["name"]).data
        if len(piece.vertices) != entry["vertices"]:
            raise SystemExit(f"{entry['name']} has {len(piece.vertices)} vertices, not {entry['vertices']}: export the drape again")
        turn = Euler([math.radians(angle) for angle in entry["rotation"]], "XYZ").to_matrix()
        position = Vector(entry["position"])
        starts[index] = len(vertices)
        groups.append((entry["name"], range(len(vertices), len(vertices) + len(piece.vertices))))
        attached.extend(len(vertices) + vertex for vertex in entry.get("attached", []))
        if entry.get("frozen"):
            frozen.extend(range(len(vertices), len(vertices) + len(piece.vertices)))
        fabric = entry.get("fabric", DEFAULT_FABRIC)
        fabrics.extend([fabric if fabric in FABRICS else DEFAULT_FABRIC] * len(piece.vertices))
        strengths.extend([entry.get("strengthen", 1)] * len(piece.vertices))
        vertices.extend((turn @ vertex.co + position) * METRES_PER_MM for vertex in piece.vertices)
        material = material_for(entry.get("material", ""), entry["color"], materials)
        if material not in slots:
            slots.append(material)
        uv_layer = piece.uv_layers.active
        if entry.get("curved"):
            if uv_layer is None:
                raise SystemExit(f"{entry['name']} has no UVs: export the drape again")
            flat.update(flat_piece(piece, uv_layer, starts[index]))
        for polygon in piece.polygons:
            faces.append([starts[index] + vertex for vertex in polygon.vertices])
            face_uvs.append([uv_layer.data[loop].uv.copy() for loop in polygon.loop_indices] if uv_layer else None)
            face_materials.append(slots.index(material))
    edges = []
    for seam in scene["seams"]:
        for pair in seam["pairs"]:
            if pair["first"] in starts and pair["second"] in starts:
                edges.append((starts[pair["first"]] + pair["firstVertex"], starts[pair["second"]] + pair["secondVertex"]))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices, edges, faces)
    uv_layer = mesh.uv_layers.new(name="Fabric")
    for polygon, uvs in zip(mesh.polygons, face_uvs):
        polygon.use_smooth = True
        if uvs:
            for loop, uv in zip(polygon.loop_indices, uvs):
                uv_layer.data[loop].uv = uv
    for material in slots:
        mesh.materials.append(material)
    mesh.polygons.foreach_set("material_index", face_materials)
    mesh.update()
    garment = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(garment)
    for group_name, members in groups:
        group = garment.vertex_groups.new(name=group_name)
        group.add(list(members), 1.0, "REPLACE")
    if attached:
        garment.vertex_groups.new(name=ATTACHED_GROUP).add(attached, 1.0, "REPLACE")
    pinned = sorted(set(attached) | set(frozen))
    if pinned:
        garment.vertex_groups.new(name=PINNED_GROUP).add(pinned, 1.0, "REPLACE")
    if flat:
        add_flat_shape(garment, flat)
    return garment, starts, len(edges), len(attached), len(frozen), fabrics, strengths


def flat_piece(piece, uv_layer, start):
    """A curved piece's vertices flat, by their index in the garment from
    start: its UVs are the flat piece's frame, a mm to 0.001, so in metres,
    across and up with the right side facing -Y."""
    flat = {}
    for polygon in piece.polygons:
        for vertex, loop in zip(polygon.vertices, polygon.loop_indices):
            uv = uv_layer.data[loop].uv
            flat[start + vertex] = Vector((uv.x, 0, uv.y))
    return flat


def add_flat_shape(garment, flat):
    """The Flat shape key: the curved vertices flat, the others as placed."""
    garment.shape_key_add(name="Basis", from_mix=False)
    key = garment.shape_key_add(name=FLAT_SHAPE, from_mix=False)
    # Blender gives a new key full weight: the cloth starts from Basis
    key.value = 0
    for vertex, point in flat.items():
        key.data[vertex].co = point


def pass_through_nodes():
    group = bpy.data.node_groups.get(PASS_THROUGH_NODES)
    if group is None:
        group = bpy.data.node_groups.new(PASS_THROUGH_NODES, "GeometryNodeTree")
        group.interface.new_socket("Geometry", in_out="INPUT", socket_type="NodeSocketGeometry")
        group.interface.new_socket("Geometry", in_out="OUTPUT", socket_type="NodeSocketGeometry")
        given = group.nodes.new("NodeGroupInput")
        given.location = (-200, 0)
        out = group.nodes.new("NodeGroupOutput")
        out.location = (200, 0)
        group.links.new(given.outputs[0], out.inputs[0])
    return group


def flat_shape(garment):
    keys = garment.data.shape_keys
    return keys.key_blocks.get(FLAT_SHAPE) if keys is not None else None


def set_stiffness(garment, settings, name, values, group_setting, settings_pairs):
    """A stiffness from each vertex's fabric and strengthening: the least
    everywhere, and up to the most through a vertex group where they differ."""
    low, high = min(values), max(values)
    for low_setting, high_setting in settings_pairs:
        setattr(settings, low_setting, low)
        setattr(settings, high_setting, high)
    if high > low:
        group = garment.vertex_groups.new(name=name)
        by_weight = {}
        for vertex, value in enumerate(values):
            by_weight.setdefault((value - low) / (high - low), []).append(vertex)
        for weight, members in by_weight.items():
            group.add(members, weight, "REPLACE")
        setattr(settings, group_setting, name)


def add_cloth(garment, fabrics, options, others, body, strengths=None):
    attached = ATTACHED_GROUP in garment.vertex_groups
    flat = flat_shape(garment)
    # Blender bug #115321: the cloth ignores its rest shape key unless another
    # modifier comes first
    if flat is not None:
        garment.modifiers.new(REST_SHAPE_MODIFIER, "NODES").node_group = pass_through_nodes()
    # Attached vertices start on the body, where the shrinkwrap puts them, and
    # stay there: the cloth pins what the modifiers before it give
    if attached and body is not None:
        wrap = garment.modifiers.new("Attach", "SHRINKWRAP")
        wrap.target = body
        wrap.vertex_group = ATTACHED_GROUP
        wrap.wrap_method = "NEAREST_SURFACEPOINT"
        wrap.wrap_mode = "OUTSIDE_SURFACE"
        wrap.offset = ATTACHED_OFFSET
    cloth = garment.modifiers.new("Cloth", "CLOTH")
    settings = cloth.settings
    if PINNED_GROUP in garment.vertex_groups:
        settings.vertex_group_mass = PINNED_GROUP
    # Blender's mass is the cloth's, not each vertex's: the fabrics' average
    cloths = [FABRICS[fabric] for fabric in fabrics]
    settings.mass = options.mass if options.mass is not None else sum(cloth[0] for cloth in cloths) / len(cloths)
    settings.quality = options.quality
    if strengths is None:
        strengths = [1] * len(cloths)
    set_stiffness(garment, settings, STRETCH_GROUP, [cloth[1] * strength for cloth, strength in zip(cloths, strengths)],
                  "vertex_group_structural_stiffness",
                  [("tension_stiffness", "tension_stiffness_max"), ("compression_stiffness", "compression_stiffness_max")])
    set_stiffness(garment, settings, SHEAR_GROUP, [cloth[2] * strength for cloth, strength in zip(cloths, strengths)],
                  "vertex_group_shear_stiffness", [("shear_stiffness", "shear_stiffness_max")])
    set_stiffness(garment, settings, BENDING_GROUP, [cloth[3] * strength for cloth, strength in zip(cloths, strengths)],
                  "vertex_group_bending", [("bending_stiffness", "bending_stiffness_max")])
    # Lengths and bending angles at rest come from the flat pieces, so a
    # curved piece does not try to stay curved
    if flat is not None:
        settings.rest_shape_key = flat
    settings.use_sewing_springs = True
    settings.sewing_force_max = options.sewing_force
    collisions = cloth.collision_settings
    collisions.use_collision = True
    collisions.collision_quality = COLLISION_QUALITY
    collisions.distance_min = COLLISION_DISTANCE
    collisions.use_self_collision = True
    collisions.self_distance_min = SELF_COLLISION_DISTANCE
    weights = settings.effector_weights
    weights.gravity = 0
    weights.keyframe_insert("gravity", frame=1)
    weights.keyframe_insert("gravity", frame=max(1, options.sewing_frames))
    weights.gravity = 1
    weights.keyframe_insert("gravity", frame=options.sewing_frames + 1)
    cloth.point_cache.frame_start = 1
    cloth.point_cache.frame_end = options.frames
    # Several patterns, a top over a skirt, push each other away
    if others:
        garment.modifiers.new("Collision", "COLLISION")


def add_frozen(garment):
    """A pattern whose copies are all frozen: no cloth, only a collision object
    the other patterns drape over."""
    garment.modifiers.new("Collision", "COLLISION")


def add_body(path):
    imported = import_obj(path)
    body = next(iter(imported.values()))
    body.name = "Body"
    body.data.transform(Matrix.Scale(METRES_PER_MM, 4))
    for polygon in body.data.polygons:
        polygon.use_smooth = True
    material = bpy.data.materials.new("Body")
    material.diffuse_color = BODY_COLOR
    body.data.materials.append(material)
    body.modifiers.new("Collision", "COLLISION")
    body.collision.thickness_outer = BODY_THICKNESS
    body.collision.cloth_friction = BODY_FRICTION
    return body


def add_view():
    """A light and a camera in front, so the file opens on something to see."""
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    sun.rotation_euler = Euler((math.radians(50), 0, math.radians(-30)), "XYZ")
    bpy.context.scene.collection.objects.link(sun)
    camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
    camera.location = (0, -4.5, 1.1)
    camera.rotation_euler = Euler((math.radians(90), 0, 0), "XYZ")
    camera.data.lens = 50
    bpy.context.scene.collection.objects.link(camera)
    bpy.context.scene.camera = camera


def main():
    if bpy.app.version[:2] != BLENDER_VERSION:
        report(f"written for Blender {BLENDER_VERSION[0]}.{BLENDER_VERSION[1]}; this is {bpy.app.version_string}, so it may not work")
    options = arguments()
    scene = read_scene(options.scene)
    if options.sewing_frames is None:
        options.sewing_frames = scene.get("sewingFrames", SEWING_FRAMES)
    folder = os.path.dirname(os.path.abspath(options.scene))
    # A result from an earlier run must not outlive this one
    if options.result and os.path.exists(options.result_file):
        os.remove(options.result_file)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.unit_settings.length_unit = "MILLIMETERS"
    report("importing the pieces")
    imported = import_obj(beside(folder, scene["pieces"]))
    body = add_body(beside(folder, scene["body"])) if "body" in scene else None
    by_source = {}
    for index, entry in enumerate(scene["objects"]):
        by_source.setdefault(entry["source"], []).append(index)
    materials = {}
    garments = []
    # Each garment and where each of its objects' vertices start in it
    placed = []
    for indexes in by_source.values():
        name = scene["objects"][indexes[0]]["name"].rsplit(" ", 2)[0] if len(by_source) > 1 else scene.get("name") or "Garment"
        garment, starts, sewn, held, frozen, fabrics, strengths = build_garment(name, indexes, scene, imported, materials)
        report(f"{name}: {len(garment.data.vertices)} vertices, {sewn} sewing edges, {held} attached, {frozen} frozen, "
               + ", ".join(sorted(set(fabrics))))
        garments.append((garment, fabrics, strengths, frozen == len(garment.data.vertices)))
        placed.append((garment, starts))
    for item in imported.values():
        bpy.data.objects.remove(item)
    for garment, fabrics, strengths, all_frozen in garments:
        if all_frozen:
            add_frozen(garment)
            report(f"{garment.name}: every piece frozen, so a collision object without cloth")
        else:
            add_cloth(garment, fabrics, options, len(garments) > 1, body, strengths)
    garments = [garment for garment, _, _, _ in garments]
    add_view()
    target = bpy.context.scene
    target.frame_start = 1
    target.frame_end = options.frames
    if not options.no_simulate:
        for frame in range(1, options.frames + 1):
            target.frame_set(frame)
            report(f"frame {frame} of {options.frames}")
        if options.result:
            write_result(options.result_file, scene, placed, options.frames)
            report(f"wrote {os.path.abspath(options.result_file)}")
        maps = fit_maps(scene, placed, body)
        bake_from_memory(garments)
        # Once baked, so changing the meshes does not throw the frames away
        store_fit_maps(maps)
        report("stored the fit maps on the cloth")
    output = os.path.abspath(options.output)
    bpy.ops.wm.save_as_mainfile(filepath=output)
    report(f"saved {output}")


def write_result(path, scene, placed, frame):
    """Each object's vertices at this frame, in mm with Blender's axes, in the
    scene's order, which is the pieces' OBJ's, with the scene's hash. Written
    whole or not at all."""
    depsgraph = bpy.context.evaluated_depsgraph_get()
    objects = [None] * len(scene["objects"])
    for garment, starts in placed:
        evaluated = garment.evaluated_get(depsgraph)
        mesh = evaluated.to_mesh()
        try:
            world = evaluated.matrix_world
            for index, start in starts.items():
                entry = scene["objects"][index]
                vertices = []
                for vertex in range(start, start + entry["vertices"]):
                    point = world @ mesh.vertices[vertex].co
                    vertices.append([round(value / METRES_PER_MM, RESULT_DECIMALS) for value in point])
                objects[index] = {"name": entry["name"], "vertices": vertices}
        finally:
            evaluated.to_mesh_clear()
    result = {
        "format": RESULT_FORMAT,
        "version": RESULT_VERSION,
        "units": "mm",
        "hash": scene.get("hash", ""),
        "frame": frame,
        "objects": objects,
    }
    partial = path + ".part"
    with open(partial, "w", encoding="utf-8") as file:
        json.dump(result, file, separators=(",", ":"))
    os.replace(partial, path)


def principal_stretches(rest, draped, grain):
    """The largest and smallest stretch of a triangle, drafted at rest and
    draped at draped (three points each), and its stretch along grain and
    across it, as
    Sloper.Core.DrapeFit works them out: F = Ds Dm^-1, from the eigenvalues
    of FᵀF. The drafted triangle is laid flat in its own plane first."""
    first, second = rest[1] - rest[0], rest[2] - rest[0]
    normal = first.cross(second)
    if normal.length / 2 < MIN_REST_AREA:
        return 1.0, 1.0, 1.0, 1.0
    across = first.normalized()
    up = normal.cross(across).normalized()
    # The drafted edges and grain in the triangle's plane
    edge1 = (first.length, 0.0)
    edge2 = (second.dot(across), second.dot(up))
    flat_grain = Vector((grain.dot(across), grain.dot(up)))
    if flat_grain.length > 0:
        flat_grain.normalize()
    determinant = edge1[0] * edge2[1] - edge2[0] * edge1[1]
    draped1, draped2 = draped[1] - draped[0], draped[2] - draped[0]
    column_x = (draped1 * edge2[1] - draped2 * edge1[1]) / determinant
    column_y = (draped2 * edge1[0] - draped1 * edge2[0]) / determinant
    xx, yy, xy = column_x.dot(column_x), column_y.dot(column_y), column_x.dot(column_y)
    mean = (xx + yy) / 2
    spread = math.sqrt(((xx - yy) / 2) ** 2 + xy ** 2)
    along = (column_x * flat_grain.x + column_y * flat_grain.y).length
    across = (column_x * -flat_grain.y + column_y * flat_grain.x).length
    return math.sqrt(mean + spread), math.sqrt(max(mean - spread, 0)), along, across


def stretch_color(largest, smallest):
    """White as drafted, towards red as it stretches and blue as it bunches,
    whichever is further along its range."""
    strain = min(max(largest - 1, 0) / STRETCH_RED, 1)
    compression = min(max(1 - smallest, 0) / COMPRESSION_BLUE, 1)
    if compression > strain:
        return (1 - compression, 1 - compression, 1, 1)
    return (1, 1 - strain, 1 - strain, 1)


def ease_color(ease):
    """Red at 0 mm or inside the body, yellow at EASE_YELLOW, green from EASE_GREEN."""
    if ease <= 0:
        return (1, 0, 0, 1)
    if ease < EASE_YELLOW:
        return (1, ease / EASE_YELLOW, 0, 1)
    share = min((ease - EASE_YELLOW) / (EASE_GREEN - EASE_YELLOW), 1)
    return (1 - share, 1, 0, 1)


def fit_maps(scene, placed, body):
    """Each garment's stretch on its faces and ease on its vertices at this
    frame, before the frames are baked: [(garment, stretches, eases)], with
    eases None without a body."""
    depsgraph = bpy.context.evaluated_depsgraph_get()
    surface = None
    if body is not None:
        evaluated_body = body.evaluated_get(depsgraph)
        surface = BVHTree.FromObject(evaluated_body, depsgraph)
        body_world = evaluated_body.matrix_world
        body_local = body_world.inverted()
    maps = []
    for garment, starts in placed:
        # As drafted: the flat shape where curved copies have one
        flat = flat_shape(garment)
        rest = [garment.matrix_world @ point.co for point in (flat.data if flat is not None else garment.data.vertices)]
        # Each vertex's object, for the grain of the faces that start there
        grains = [None] * len(rest)
        for index, start in starts.items():
            entry = scene["objects"][index]
            turn = Euler([math.radians(angle) for angle in entry["rotation"]], "XYZ").to_matrix()
            grain = turn @ Vector(entry["grain"])
            for vertex in range(start, start + entry["vertices"]):
                grains[vertex] = grain
        evaluated = garment.evaluated_get(depsgraph)
        mesh = evaluated.to_mesh()
        try:
            draped = [evaluated.matrix_world @ vertex.co for vertex in mesh.vertices]
            stretches = []
            for polygon in mesh.polygons:
                corners = list(polygon.vertices)
                stretches.append(principal_stretches([rest[corner] for corner in corners],
                                                     [draped[corner] for corner in corners], grains[corners[0]]))
        finally:
            evaluated.to_mesh_clear()
        eases = None
        if surface is not None:
            eases = []
            for point in draped:
                local = body_local @ point
                nearest, normal, _, distance = surface.find_nearest(local)
                side = -1 if (local - nearest).dot(normal) < 0 else 1
                eases.append(side * distance / METRES_PER_MM)
        maps.append((garment, stretches, eases))
    return maps


def store_fit_maps(maps):
    """The fit maps as attributes on each garment, Stretch the colours shown."""
    for garment, stretches, eases in maps:
        mesh = garment.data
        for name, column in ((STRETCH_VALUES, 0), (ALONG_VALUES, 2), (ACROSS_VALUES, 3)):
            values = mesh.attributes.new(name, "FLOAT", "FACE")
            values.data.foreach_set("value", [(stretch[column] - 1) * 100 for stretch in stretches])
        colors = mesh.color_attributes.new(STRETCH_COLORS, "FLOAT_COLOR", "CORNER")
        corner_colors = []
        for polygon, (largest, smallest, _, _) in zip(mesh.polygons, stretches):
            corner_colors.extend([stretch_color(largest, smallest)] * polygon.loop_total)
        colors.data.foreach_set("color", [channel for color in corner_colors for channel in color])
        if eases is not None:
            values = mesh.attributes.new(EASE_VALUES, "FLOAT", "POINT")
            values.data.foreach_set("value", eases)
            colors = mesh.color_attributes.new(EASE_COLORS, "FLOAT_COLOR", "POINT")
            colors.data.foreach_set("color", [channel for ease in eases for channel in ease_color(ease)])
        mesh.color_attributes.active_color = mesh.color_attributes[STRETCH_COLORS]


def bake_from_memory(garments):
    """Keeps the frames simulated, so the saved file shows them without simulating again."""
    for garment in garments:
        # A frozen pattern has no cloth, and nothing to bake
        if "Cloth" not in garment.modifiers:
            continue
        cache = garment.modifiers["Cloth"].point_cache
        with bpy.context.temp_override(point_cache=cache):
            bpy.ops.ptcache.bake_from_cache()


if __name__ == "__main__":
    main()

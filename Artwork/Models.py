"""Bake the five additional Practice models. Run from the repository root.

blender -b --factory-startup --disable-autoexec --python-exit-code 1 -t 2 \
    -P Artwork/Models.py -- --model Mini2 --output build/Art --proof
The app renders the surfaces with Metal and never calls Blender at runtime.
"""
import argparse
import importlib
import math
import struct
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

# Millimetres to studio space. Keep the height of the taller clip-ons comparable
# to that of the compact square models in the same 240 by 192 point viewport.
models = {
    "Mini2": ("MiniSeries", .94),
    "Mini2S": ("MiniSeries", .94),
    "Mic": ("ClassicSeries", .60),
    "Mic2": ("ClassicSeries", .616),
    "Mic3": ("MicThree", .93),
}
parser = argparse.ArgumentParser()
parser.add_argument("--model", required=True, choices=models)
parser.add_argument("--output", type=Path, default=Path("build/Art"))
parser.add_argument("--device", choices=["CPU", "METAL", "CUDA", "OPTIX"], default="CPU")
parser.add_argument("--proof", action="store_true", help="Render a single three-quarter view.")
parser.add_argument("--scene", action="store_true", help="Also save an editable scene.")
parser.add_argument("--samples", type=int, default=16)
args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])
folder = args.output.resolve() / args.model
folder.mkdir(parents=True, exist_ok=True)
sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
bpy.ops.wm.read_factory_settings(use_empty=True)
import Studio as studio

scene = bpy.context.scene
scene.name = "Transmitter · " + args.model
scene.unit_settings.system = "METRIC"
scene.unit_settings.scale_length = .001
scene.unit_settings.length_unit = "MILLIMETERS"
scene.world = bpy.data.worlds.new("Cyclorama")
scene.world.use_nodes = True
world = scene.world.node_tree.nodes["Background"].inputs
world["Color"].default_value = (.49, .53, .61, 1.)
world["Strength"].default_value = .165
scene.render.engine = "CYCLES"
scene.render.resolution_percentage = 100
scene.render.use_persistent_data = True
scene.render.film_transparent = True
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGBA"
scene.render.image_settings.color_depth = "8"
scene.render.image_settings.compression = 75
scene.render.use_stamp_filename = False
scene.view_settings.view_transform = "AgX"
scene.view_settings.look = "AgX - Medium High Contrast"
scene.cycles.samples = args.samples
scene.cycles.use_adaptive_sampling = False
scene.cycles.max_bounces = 5
scene.cycles.diffuse_bounces = 2
scene.cycles.glossy_bounces = 3
scene.cycles.sample_clamp_indirect = 5
scene.cycles.seed = 3
scene.cycles.use_denoising = True
scene.cycles.denoiser = "OPENIMAGEDENOISE"
scene.cycles.denoising_quality = "HIGH"
if args.device != "CPU":
    settings = bpy.context.preferences.addons["cycles"].preferences
    settings.compute_device_type = args.device
    devices = settings.get_devices_for_type(args.device)
    if not any(g.type == args.device for g in devices):
        raise RuntimeError("Requested accelerator is unavailable")
    for device in settings.devices:
        device.use = device.type == args.device
    scene.cycles.device = "GPU"
    scene.cycles.denoising_use_gpu = True

studio.group("Transmitter")
module, scale = models[args.model]
importlib.import_module(module).build(studio, args.model)
bpy.context.view_layer.update()
for ob in scene.objects:
    if ob.parent is None:
        ob.matrix_world = Matrix.Scale(scale, 4) @ ob.matrix_world
bpy.context.view_layer.update()
controls = [(o, o.location.x) for o in scene.objects if o.get("moving")]
surfaces = [o for o in scene.objects if o.get("surface")]
assert len([o for o in surfaces if o.get("moving")]) == 1
assert len(surfaces) >= 2


def export_mesh():
    # Surface relief, printing and textures are in the views. Retain only
    # silhouettes, depth discontinuities and the independently moving key.
    stream = bytearray()
    graph = bpy.context.evaluated_depsgraph_get()
    for ob in surfaces:
        source = ob.evaluated_get(graph).data
        triangles = len(source.loop_triangles)
        target = 2300 if max(ob.dimensions) > 16 else 560
        reduction = None
        if triangles > target:
            reduction = ob.modifiers.new("Viewport", "DECIMATE")
            reduction.ratio = target / triangles
            graph.update()
        obj = ob.evaluated_get(graph)
        data = obj.data
        moving = int(ob.get("moving", False))
        coords = []
        for v in data.vertices:
            vertex = obj.matrix_world @ v.co
            coords.append(struct.pack("<hhhh", *(round(x * 32767 / 24) for x in vertex), moving))
        for tri in data.loop_triangles:
            for i in tri.vertices:
                stream.extend(coords[i])
        if reduction:
            ob.modifiers.remove(reduction)
    assert 0 < len(stream) <= 512 * 1024
    (folder / "Transmitter.mesh").write_bytes(stream)
    print("MESH", args.model, len(stream) // 24, "triangles", flush=True)


export_mesh()
rig = studio.group("Studio")
studio.lighting()
# Mirror the light rig with the camera. Keep lettering and key locations in
# object space so no model or insignia is ever mirrored.
for ob in rig.objects:
    ob.location.x = -ob.location.x
    ob.data.energy *= {"Softbox · key": .88, "Large overhead silk": .86,
                       "Fine right rim": 1.72, "Rear kicker · left": 1.15,
                       "Face softbox": 1.24, "Low bounce": .52}.get(ob.name, 1.)
    studio.point(ob, (0, 0, 0))
strip = studio.area("Brushed edge", (0, -41, 0), (5.6, 42), 1020, (.965, .984, 1.))
strip.visible_diffuse = False
lens = bpy.data.cameras.new("Product lens")
lens.lens = 103
lens.sensor_width = 36
camera = bpy.data.objects.new("Camera", lens)
rig.objects.link(camera)
scene.camera = camera


def render(name, u, width, depressed=False):
    yaw, pitch = math.radians(32.20576) * u, math.radians(15.4) * u
    eye = Vector((math.sin(yaw)*math.cos(pitch), -math.cos(yaw)*math.cos(pitch), math.sin(pitch)))
    focus = Vector((0, .28, .57 * u))
    camera.location = focus + eye * (48 * lens.lens / lens.sensor_width)
    studio.point(camera, focus)
    lens.shift_x, lens.shift_y = .026 * u, .006 * u
    strip.location = Vector((-4, -5.8, 0)) + Vector((-eye.x, eye.y, -eye.z)) * 37
    studio.point(strip, (0, 0, 0))
    for ob, x in controls:
        ob.location.x = x - .26 * depressed
    scene.render.resolution_x, scene.render.resolution_y = width, width * 4 // 5
    scene.render.filepath = str(folder / (name + ".png"))
    bpy.context.view_layer.update()
    if args.scene and name == "Rest":
        bpy.context.preferences.filepaths.save_version = 0
        bpy.ops.wm.save_as_mainfile(filepath=str(folder / (args.model + ".blend")))
    bpy.ops.render.render(write_still=True)


render("Rest", 1., 800)
if not args.proof:
    render("Down", 1., 800, True)
    for frame in (0, 8, 12, 15, 18, 21, 24, 27):
        t = frame / 35
        render("Turn" + str(frame), t**3 * (10 + t * (-15 + 6*t)), 480)

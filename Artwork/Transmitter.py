"""Model and light the application icon. Run in Blender's factory background mode.

The front of the transmitter faces -Y. One mesh unit is one millimetre.
Everything, including the keys, grille and terminal prompt, is geometry.
No images, fonts, add-ons, plug-ins, downloaded scenes or HDRIs are required.
"""
import argparse
import math
import sys
from pathlib import Path

import bpy
import bmesh
from mathutils import Vector

pi = math.pi
sin, cos = math.sin, math.cos
parser = argparse.ArgumentParser()
parser.add_argument("--output", default="build/Art/Transmitter")
parser.add_argument("--size", type=int, default=2048)
parser.add_argument("--samples", type=int, default=160)
parser.add_argument("--cpu", action="store_true")
parser.add_argument("--small", action="store_true")
parser.add_argument("--save", action="store_true")
args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
prefix = Path(args.output).resolve()
prefix.parent.mkdir(parents=True, exist_ok=True)

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.name = "Terminal · product studio"
scene.unit_settings.system = "METRIC"
scene.unit_settings.scale_length = .001
scene.unit_settings.length_unit = "MILLIMETERS"
scene.render.engine = "CYCLES"
if not args.cpu:
    devices = bpy.context.preferences.addons["cycles"].preferences
    metal = devices.get_devices_for_type("METAL")
    if any(d.type == "METAL" for d in metal):
        devices.compute_device_type = "METAL"
        for dev in devices.devices:
            dev.use = dev.type == "METAL"
        scene.cycles.device = "GPU"

scene.cycles.samples = args.samples
scene.cycles.use_adaptive_sampling = True
scene.cycles.adaptive_threshold = .006
scene.cycles.use_denoising = True
scene.cycles.max_bounces = 7
scene.cycles.diffuse_bounces = 3
scene.cycles.glossy_bounces = 5
scene.cycles.sample_clamp_indirect = 6
scene.render.resolution_x = scene.render.resolution_y = args.size
scene.render.resolution_percentage = 100
scene.render.film_transparent = True
scene.render.use_stamp = False
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGBA"
scene.render.image_settings.color_depth = "16"
scene.render.filepath = str(prefix) + ".png"
scene.view_settings.view_transform = "AgX"
scene.view_settings.look = "AgX - Medium High Contrast"
scene.view_settings.exposure = 0
scene.world = bpy.data.worlds.new("Studio surround")
scene.world.use_nodes = True
bg = scene.world.node_tree.nodes["Background"]
bg.inputs["Color"].default_value = (.49, .53, .61, 1)
bg.inputs["Strength"].default_value = .22


def group(name):
    collection = bpy.data.collections.new(name)
    scene.collection.children.link(collection)
    return collection


def shader(name, color, rough, metal=0, *, grain=0, strength=.12, coat=0,
           light=0, anisotropy=0, ior=1.46):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    mat.diffuse_color = (*color, 1)
    graph = mat.node_tree
    surface = graph.nodes["Principled BSDF"]
    surface.inputs["Base Color"].default_value = (*color, 1)
    surface.inputs["Roughness"].default_value = rough
    surface.inputs["Metallic"].default_value = metal
    surface.inputs["IOR"].default_value = ior
    surface.inputs["Coat Weight"].default_value = coat
    surface.inputs["Coat Roughness"].default_value = .25
    surface.inputs["Anisotropic"].default_value = anisotropy
    if light:
        surface.inputs["Emission Color"].default_value = (*color, 1)
        surface.inputs["Emission Strength"].default_value = light
    if grain and not args.small:
        coord = graph.nodes.new("ShaderNodeTexCoord")
        coord.location = (-1030, 20)
        noise = graph.nodes.new("ShaderNodeTexNoise")
        noise.location = (-780, 20)
        noise.inputs["Scale"].default_value = grain
        noise.inputs["Detail"].default_value = 2.5
        noise.inputs["Roughness"].default_value = .62
        graph.links.new(coord.outputs["Object"], noise.inputs["Vector"])
        bump = graph.nodes.new("ShaderNodeBump")
        bump.location = (-310, -230)
        bump.inputs["Strength"].default_value = strength
        bump.inputs["Distance"].default_value = .022
        graph.links.new(noise.outputs["Fac"], bump.inputs["Height"])
        graph.links.new(bump.outputs["Normal"], surface.inputs["Normal"])
        roughmap = graph.nodes.new("ShaderNodeMapRange")
        roughmap.location = (-310, 50)
        roughmap.inputs["To Min"].default_value = rough - .11
        roughmap.inputs["To Max"].default_value = rough + .11
        graph.links.new(noise.outputs["Fac"], roughmap.inputs["Value"])
        graph.links.new(roughmap.outputs["Result"], surface.inputs["Roughness"])
    return mat


housing = shader("Carbon · bead-blasted PC", (.034, .035, .0395), .395, grain=7.85, strength=.48, coat=.055)
cap = shader("Rear cover · graphite", (.022, .023, .028), .425, grain=9)
rubber = shader("Soft-touch key caps", (.043, .045, .053), .48, grain=11, strength=.2)
ink = shader("Warm white pad print", (.62, .649, .665), .48)
gasket = shader("Key wells · graphite elastomer", (.004, .004, .006), .62)
anodized = shader("Anodized black aluminium", (.052, .054, .063), .3, .75, grain=10)
grille = shader("Acoustic screen · gunmetal", (.108, .112, .126), .37, .7, grain=15, strength=.1)
foam = shader("Acoustic foam", (.003, .003, .004), .91, grain=11, strength=.58)
clip = shader("Spring clip · satin titanium", (.265, .277, .303), .315, .92, grain=13)
silver = shader("Prompt · milled silver", (.686, .756, .845), .16, .99, anisotropy=.33, coat=.09)
white = shader("Chevron · opal LED", (.88, .942, 1.), .255, coat=.25, light=1.65)
mint = shader("Cursor · mint enamel", (.002, .41, .152), .22, .06, coat=.55, light=1.45)
led = shader("Status light · green diffuser", (.001, .602, .016), .24, coat=.52, light=1.82)


def mesh(name, verts, faces, mat, smooth=True):
    data = bpy.data.meshes.new(name)
    data.from_pydata(verts, [], faces)
    data.update()
    ob = bpy.data.objects.new(name, data)
    collection.objects.link(ob)
    if mat:
        data.materials.append(mat)
    if smooth:
        data.polygons.foreach_set("use_smooth", [True] * len(data.polygons))
    return ob


def outline(w, h, radius, steps=18, edges=1):
    # CCW when viewed along the normal, with equal topology on every ring.
    r = min(w * .49999, h * .49999, radius)
    a, b = w/2-r, h/2-r
    points = []
    for i, (cx, cy) in enumerate([(a, b), (-a, b), (-a, -b), (a, -b)]):
        for j in range(steps + 1):
            t = (i + j / steps) * pi / 2
            points.append((cx + r * cos(t), cy + r * sin(t)))
        x0, y0 = points[-1]
        for k in range(1, edges):
            points.append((x0 - (2 * cx * k / edges if i % 2 == 0 else 0),
                           y0 - (2 * cy * k / edges if i % 2 else 0)))
    return points


def front(u, v, d):
    return u, -d, v


def left(u, v, d):
    return -d, -u, v


def top(u, v, d):
    return u, v, d


def rings(name, sections, mat, closed=False):
    n = len(sections[0])
    faces = []
    for j in range(len(sections) if closed else len(sections)-1):
        i, k = j * n, ((j+1) % len(sections)) * n
        for u in range(n):
            v = (u + 1) % n
            faces.append((i + u, i + v, k + v, k + u))
    if not closed:
        faces.append(tuple(reversed(range(n))))
        faces.append(tuple(range(k, k+n)))
    return mesh(name, [p for s in sections for p in s], faces, mat)


def plate(name, axes, loc, dims, radius, bevel, mat, steps=18):
    w, h, depth = dims
    u, v, center = loc
    r = min(bevel, depth*.499, radius*.95)
    layers = []
    for j in range(2):
        for i in range(7):
            angle = (-1 + j + i / 6) * pi/2
            delta = r * (1 - cos(angle))
            d = center + (depth/2-r) * (-1 + 2*j) + r*sin(angle)
            layers.append([axes(u+x, v+y, d) for x, y in outline(w-2*delta, h-2*delta, radius-delta, steps)])
    return rings(name, layers, mat)


def line(name, points, width, mat, cyclic=False):
    data = bpy.data.curves.new(name, "CURVE")
    data.dimensions = "3D"
    data.bevel_depth = width/2
    data.bevel_resolution = 5
    data.resolution_u = 12
    data.use_fill_caps = True
    spline = data.splines.new("POLY")
    spline.points.add(len(points)-1)
    for p, pos in zip(spline.points, points):
        p.co = (*pos, 1)
    spline.use_cyclic_u = cyclic
    ob = bpy.data.objects.new(name, data)
    collection.objects.link(ob)
    data.materials.append(mat)
    return ob

def cut(target, tool):
    bpy.context.view_layer.objects.active = target
    modifier = target.modifiers.new("Pocket", "BOOLEAN")
    modifier.object = tool
    modifier.operation = "DIFFERENCE"
    modifier.solver = "EXACT"
    bpy.ops.object.modifier_apply(modifier=modifier.name)
    bpy.data.objects.remove(tool, do_unlink=True)


def diffuser(material, strength):
    # Physical emission, strongest through the centre of a frosted light pipe.
    graph = material.node_tree
    surface = graph.nodes["Principled BSDF"]
    n = graph.nodes.new
    info = n("ShaderNodeTexCoord")
    info.location = (-1370, 460)
    split = n("ShaderNodeSeparateXYZ")
    split.location = (-1150, 460)
    graph.links.new(info.outputs["Generated"], split.inputs[0])
    ramp = n("ShaderNodeValToRGB")
    ramp.location = (-760, 460)
    graph.links.new(split.outputs["Z"], ramp.inputs[0])
    r = ramp.color_ramp
    r.interpolation = "EASE"
    r.elements[0].color = (0, .13, .025, 1.)
    r.elements[1].color = (0, .16, .058, 1.)
    for pos, shade in [(.18, (0.,.53,.136,1.)), (.5,(.001,1.,.281,1.)), (.83,(0.,.54,.172,1.))]:
        r.elements.new(pos).color = shade
    graph.links.new(ramp.outputs[0], surface.inputs["Emission Color"])
    surface.inputs["Emission Strength"].default_value = strength


diffuser(mint, 2.75)



def smooth_peak(x, y, r=.161):
    return max(x, y) + max(0., r - abs(x-y))**2 / (4*r)


def face_depth(x, z):
    # The two broad asymmetric facets meet just above the prompt. Unlike a
    # normal map, these faces change both the profile and reflected light.
    brow = (z-6.05) * .237
    flank = (-x-4.6 + .44*(z-6.05)) * .172
    return 5.72 - .0011*x*x - .0014*z*z - smooth_peak(smooth_peak(0., brow), flank)


collection = group("01  ·  Enclosure")
layers = []
def section(inset, d, blend=0):
    loop = outline(26.55-2*inset, 26.06-2*inset, 4.7-inset, 32, 46)
    layers.append([front(x, z, d + blend*(face_depth(x, z)-5.72)) for x, z in loop])


for i in range(7):
    angle = (i/6-1) * pi/2
    section(.22 * (1 - cos(angle)), -4.03 + .22*sin(angle))
section(0., -1.8)
section(.012, .2)
section(.04, 1., .2)
section(.1, 2.41, .72)
for i in range(26):
    angle = i/25 * pi/2
    section(.15 + 2.64*(1-cos(angle)), 3.08 + 2.64*sin(angle), 1)
# A fine interior grid keeps the front facet intersections smooth.
rim = layers[-1]
for i in range(1, 98):
    f = 1-i/98
    layers.append([front(x*f, z*f, face_depth(x*f, z*f)) for x, _, z in rim])
body = rings("Carbon housing · asymmetric crown", layers, housing)
plate("Parting seam", front, (0, 0, -4.278), (26.28, 25.79, .19), 4.57, .062, gasket)
plate("Rear housing", front, (0, 0, -4.895), (26.425, 25.935, 1.155), 4.65, .52, cap)

collection = group("02  ·  Clothing clip")
plate("Rear cushion", front, (0, 0, -5.53), (16.7, 23.3, .58), 4.1, .28, rubber)
for side in (-1, 1):
    plate("Hinge support", left, (-6.3, 2.95, side*6.8), (3.9, 5.04, 1.12), 1.46, .23, cap)
    plate("Steel knuckle", left, (-7.38, 2.95, side*7.44), (3.6, 3.3, .8), 1.63, .21, clip)
    plate("Pivot pin", left, (-7.38, 2.95, side*7.87), (1.75, 1.75, .32), .874, .12, anodized)
plate("Hinge axle", left, (-7.38, 2.95, 0), (1.21, 1.21, 15.9), .604, .16, clip)
spring = [(2.56*t-1.28, 7.38+1.04*math.cos(t*14*pi), 2.95+1.04*math.sin(t*14*pi)) for t in (i/300 for i in range(301))]
line("Wound spring", spring, .34, anodized)
back = plate("Bent steel clip", front, (0, 0, -8.94), (18.4, 25.35, 1.06), 3.55, .47, clip)
for pt in back.data.vertices:
    pt.co.y += .05*pt.co.z + .013*max(pt.co.z-6, 0)**2
plate("Spring pad", front, (0, -7., -7.), (14.9, 3.3, 2.67), 1.4, .91, rubber)

collection = group("03  ·  Controls")
u = -1.25
for name, z, height in [("Pair", 3.59, 7.4), ("Power", -5.4, 5.23)]:
    plate(name+" recess", left, (u, z, 13.241), (3.44, height, .31), 1.7, .141, gasket)
    plate(name+" boundary", left, (u, z, 13.357), (3.17, height-.33, .37), 1.56, .175, anodized)
    plate(name+" key", left, (u, z, 13.486), (2.98, height-.58, .48), 1.48, .21, rubber)
cut(body, plate("Window", left, (u, 10.14, 13.), (3.59, 1.49, 2.05), .74, .138, None))
plate("Diffuser recess", left, (u, 10.14, 12.44), (3.62, 1.55, .84), .765, .18, gasket)
plate("Status LED", left, (u, 10.14, 12.86), (3.31, 1.16, .395), .579, .193, led)
plate("Secondary diffuser", left, (u, 10.27, -13.04), (3.31, 1.16, .36), .575, .174, ink)


def print_line(name, coords, w):
    line(name, [left(u+x, z, 13.683) for x, z in coords], w, ink)
    for x, z in [coords[0], coords[-1]]:
        plate("Rounded ink end", left, (u+x, z, 13.683), (w, w, w), w/2, w/2, ink, 7)


arc = [(.974*cos(t), -5.41+.974*sin(t)) for t in (.30*pi-i*1.6*pi/48 for i in range(49))]
print_line("Standby", arc, .346)
print_line("Switch", [(0, -4.35), (0, -5.34)], .355)
for direction in [1,-1]:
    coords = [(-.735, .46)]
    coords += [(-.735*cos(i*pi/30),1.5+.735*sin(i*pi/30)) for i in range(31)]
    coords += [(.735, .74)]
    coords += [(.1+.635*cos(i*pi/30),.74-.635*sin(i*pi/30)) for i in range(1,16)]
    coords += [(-.105, .022), (-.30,-.072)]
    print_line("Link", [(direction*x, 3.59+direction*z) for x,z in coords], .37)

collection = group("04  ·  Acoustic screen")
cut(body, plate("Port", top, (0, .12, 13.02), (13.86, 3.97, 1.31), 1.965, .19, None))
plate("Foam under grille", top, (0, .12, 12.81), (13.68, 3.77, .19), 1.87, .087, foam)
border = [(13.82, 3.93, 12.95), (13.82, 3.93, 13.065), (13.64, 3.75, 13.055),
          (13.19, 3.30, 13.11), (13.09, 3.20, 12.98), (13.09, 3.20, 12.89)]
rings("Recessed grille lip", [[top(x, y+.12, height) for x,y in outline(w,h,h/2,48)]
                              for w,h,height in border], anodized, True)
# Each perforation has an actual open centre and bevelled wall. The foam
# under the metal remains visible at steep angles.
verts, faces = [], []
pitch = .432
for j in range(-4,5):
    for i in range(-16,17):
        x, y = (i + .5*(j%2))*pitch, j*pitch*math.sqrt(3)/2
        if math.hypot(max(0.,abs(x)-4.94),y) > 1.493:
            continue
        base = len(verts)
        count = 24
        for layer in range(4):
            for k in range(count):
                t = k*2*pi/count
                radius = [pitch*.502 / cos((t+pi/6)%(pi/3)-pi/6), .168, .149, .146][layer]
                h = [12.982, 13.102, 12.95, 12.91][layer]
                verts.append((x+radius*cos(t), y+.12+radius*sin(t), h))
        for layer in range(3):
            for k in range(count):
                a = base + layer*count + k
                b = base + layer*count + (k+1)%count
                faces.append((a,b,b+count,a+count))
mesh("Perforated steel grille", verts, faces, grille, False)

collection = group("05  ·  Terminal")
# A rounded chevron built from a single continuous milled outline.
def prompt_outline(radius):
    z = 3.55
    px = -1.21
    tx = px-z
    d = radius / math.sqrt(2)
    points = [(px-2*d, 0), (tx-d,z-d)]
    for i in range(1,41):
        a = 5*pi/4-i*pi/40
        points.append((tx+radius*cos(a), z+radius*sin(a)))
    for i in range(25):
        a = pi/4-i*pi/48
        points.append((px+radius*cos(a), radius*sin(a)))
    for i in range(41):
        a = -pi/4-i*pi/40
        points.append((tx+radius*cos(a), -z+radius*sin(a)))
    return points[::-1]


def emblem(name, profile, mat):
    scale = 1.22 if args.small else 1
    layers = []
    for i in range(17):
        a = (i-8)*pi/16
        r = (1.22 if args.small else .985) - .17*(1-cos(a))
        height = .145+.17*sin(a)
        coords = []
        for x,z in profile(r):
            x, z = x*scale, z*scale-.27
            coords.append(front(x, z, 5.69 + height))
        layers.append(coords)
    ob = rings(name, layers, mat)
    # Keep the polished face optically flat right up to its edge.
    for p in ob.data.polygons[-2:]:
        p.use_smooth = False
    if mat == silver:
        # A metal surround supports the opal diffuser. Only the inset face
        # emits white light. The thin curved edge reflects the softboxes.
        ob.data.materials.append(white)
        count = len(layers[0])
        for index in range(14*count, 16*count):
            ob.data.polygons[index].material_index = 1
        ob.data.polygons[-1].material_index = 1
        # Cut real cross sections before crowning the metal. The slight
        # curvature sweeps the studio strips across the polished face.
        bm = bmesh.new()
        bm.from_mesh(ob.data)
        for i in range(-67, 68):
            bmesh.ops.bisect_plane(bm, geom=list(bm.edges)+list(bm.faces), dist=.00001,
                                   plane_co=(0., 0., i*.0875), plane_no=(.23, 0., 1.))
        for vertex in bm.verts:
            p = vertex.co
            p.y += .0054 * (p.z+.23*p.x+.72)**2 - .019
        for face in bm.faces:
            face.smooth = True
        bm.normal_update()
        bm.to_mesh(ob.data)
        bm.free()
    return ob


emblem("Chevron · white LED in silver bezel", prompt_outline, silver)
emblem("Underscore · green LED", lambda r: [(x+3.48,z-3.55) for x,z in outline(4.3+2*r, 2*r, r, 22)], mint)

collection = group("06  ·  Studio")


def point(ob, target):
    ob.rotation_euler = (Vector(target)-ob.location).to_track_quat("-Z","Y").to_euler()


def area(name, loc, size, watts, color=(1., 1., 1.), target=(0,0,0), roll=0):
    lamp = bpy.data.lights.new(name, "AREA")
    lamp.shape = "RECTANGLE"
    lamp.size, lamp.size_y = size
    lamp.energy = watts
    lamp.color = color
    ob = bpy.data.objects.new(name, lamp)
    collection.objects.link(ob)
    ob.location = loc
    point(ob, target)
    ob.rotation_euler.rotate_axis("Z", math.radians(roll))
    return ob


area("Softbox · key", (-38, -32, 53), (55, 26), 27000, (1., .967, .929), roll=28)
area("Large overhead silk", (4, 8, 62), (66, 38), 18600, (.84,.915,1.))
area("Rear kicker · left", (-33, 18, 14), (9, 41), 9200, (.78,.867,1.))
area("Fine right rim", (42, 16, 17), (12, 58), 17600, (.9,.945,1.))
area("Face softbox", (38,-59,22), (27, 40), 12500, (.915,.964,1.))
area("Silver strip", (34, -54, -19), (42, 3.5), 1690, (1.,.96,.91), roll=-14)
area("Lower reflection strip", (39,-57,-35), (55,6), 1840, (.84,.91,1.), roll=-14)
area("Low bounce", (-15,-30,-48), (66,42), 4250, (.787,.886,1.))
# A narrow green source under the diffuser spills onto the housing.
cursor_light = area("LED · spill", (3.48, -6.88, -3.82), (4.75, 1.12), 32,
                    (.004, 1., .22), (3.48, -5.69, -3.82))
cursor_light.visible_glossy = False
cam = bpy.data.cameras.new("Studio lens")
camera = bpy.data.objects.new("Camera · installation icon", cam)
collection.objects.link(camera)
scene.camera = camera
cam.type = "PERSP"
cam.lens = 148
cam.clip_start = .1
cam.clip_end = 600
target = Vector((-.35, .77, -.24))
camera.location = target + Vector((-.67, -1., .475)).normalized() * (170 if args.small else 194)
point(camera, target)
# Lens diffusion uses only the real emission pass. Highlights on the metal
# stay crisp. The point spread scales with the output resolution.
scene.view_layers[0].use_pass_emit = True
comp = bpy.data.node_groups.new("Emitter bloom", "CompositorNodeTree")
scene.compositing_node_group = comp
comp.interface.new_socket(name="Image", in_out="OUTPUT", socket_type="NodeSocketColor")
result = comp.nodes.new("NodeGroupOutput")
result.location = (720, 300)
source = comp.nodes.new("CompositorNodeRLayers")
source.location = (-700, 250)
image = source.outputs["Image"]
for index, (spread, weight) in enumerate([(.027, .19), (.069, .165)]):
    blur = comp.nodes.new("CompositorNodeBlur")
    blur.location = (-320, -160-index*270)
    blur.inputs["Size"].default_value = (args.size*spread, args.size*spread)
    comp.links.new(source.outputs["Emission"], blur.inputs["Image"])
    mix = comp.nodes.new("ShaderNodeMix")
    mix.location = (-72+index*230, 300)
    mix.data_type = "RGBA"
    mix.blend_type = "ADD"
    mix.clamp_result = False
    mix.inputs[0].default_value = weight
    comp.links.new(image, mix.inputs[6])
    comp.links.new(blur.outputs[0], mix.inputs[7])
    image = mix.outputs[2]
alpha = comp.nodes.new("CompositorNodeSetAlpha")
alpha.location = (435, 300)
comp.links.new(image, alpha.inputs["Image"])
comp.links.new(source.outputs["Alpha"], alpha.inputs["Alpha"])
comp.links.new(alpha.outputs["Image"], result.inputs["Image"])
if args.save:
    bpy.context.preferences.filepaths.save_version = 0
    scene.render.filepath = "//" + prefix.name + ".png"
    bpy.ops.wm.save_as_mainfile(filepath=str(prefix) + ".blend", compress=True)
    scene.render.filepath = str(prefix) + ".png"
bpy.ops.render.render(write_still=True)

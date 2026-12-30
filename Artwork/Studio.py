"""Shared studio geometry and surface finishes. Blender lengths are in mm."""
import json
import math
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

pi = math.pi
sin, cos = math.sin, math.cos
collection = bpy.context.scene.collection


def group(name):
    global collection
    collection = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(collection)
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
    if grain:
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
silver = shader("Milled silver", (.686, .756, .845), .16, .99, anisotropy=.33, coat=.09)
led = shader("Bluetooth · blue diffuser", (.002, .088, .748), .24, coat=.52, light=1.82)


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


def lighting():
    area("Softbox · key", (-38, -32, 53), (55, 26), 27000, (1., .967, .929), roll=28)
    area("Large overhead silk", (4, 8, 62), (66, 38), 18600, (.84,.915,1.))
    area("Rear kicker · left", (-33, 18, 14), (9, 41), 9200, (.78,.867,1.))
    area("Fine right rim", (42, 16, 17), (12, 58), 17600, (.9,.945,1.))
    area("Face softbox", (38,-59,22), (27, 40), 12500, (.915,.964,1.))
    area("Silver strip", (34, -54, -19), (42, 3.5), 1690, (1.,.96,.91), roll=-14)
    area("Lower reflection strip", (39,-57,-35), (55,6), 1840, (.84,.91,1.), roll=-14)
    area("Low bounce", (-15,-30,-48), (66,42), 4250, (.787,.886,1.))


# The rest of the family carries the linking button on the right.
def right(u, v, d):
    return d, u, v


orange = shader("Vermilion insert", (.86, .127, .009), .34, .12, coat=.19)
green = shader("Receiver status diffuser", (.043, .68, .049), .24, coat=.4, light=1.55)


def solid(ob):
    """Include silhouette geometry in the live mesh. Fine features bake to the maps."""
    ob["surface"] = True
    return ob


def relief(name, data, axes, loc, mat):
    ob = bpy.data.objects.new(name, data)
    collection.objects.link(ob)
    data.materials.append(mat)
    basis = Matrix([axes(1, 0, 0), axes(0, 1, 0), axes(0, 0, 1)]).transposed()
    ob.rotation_euler = basis.to_euler()
    ob.location = axes(*loc)
    return ob


def label(text, axes, loc, size, mat):
    data = bpy.data.curves.new("Pad print", "FONT")
    data.body = text
    data.align_x, data.align_y = "CENTER", "CENTER"
    data.size = size
    data.extrude = .008
    return relief(text, data, axes, loc, mat)


def logo(d, width, z=0, x=0, material=None):
    contours = json.loads(Path(__file__).with_name("Inlay.json").read_text())
    scale = width / 10.61406908
    data = bpy.data.curves.new("Inlay", "CURVE")
    data.dimensions = "2D"
    data.fill_mode = "BOTH"
    data.bevel_depth = .012
    data.bevel_resolution = 3
    data.extrude = .095
    for ring in contours:
        stroke = data.splines.new("POLY")
        stroke.points.add(len(ring) - 1)
        stroke.use_cyclic_u = True
        for node, (u, v) in zip(stroke.points, ring):
            node.co = (u * scale, v * scale, 0, 1)
    return relief("Inlaid plate", data, front, (x, z, d + .065), material or silver)


def key(u, z, d, w, h, symbol="link", *, color=None):
    """A captive cap. All the markings move with it, but the gasket stays put."""
    if symbol not in {"link", "bare-link", "power", "record", "blank"}:
        raise ValueError(symbol)
    moving = symbol in {"link", "bare-link"}
    r = min(w, h) / 2
    plate("Key well", right, (u, z, d-.04), (w+.37, h+.37, .33), r+.17, .12, gasket)
    depth = .83 if h < 8 else 1.02
    button = solid(plate("Key cap " + symbol, right, (u, z, d+.23), (w, h, depth),
                         r, .25, color or rubber))
    button["moving"] = moving
    face = d+.23+depth/2
    if symbol == "record":
        plate("Recording inlay", right, (u, z, face+.005),
              (w*.27, h*.65, .072), w*.135, .033, orange)
    elif symbol in {"power", "link"}:
        def mark(coords, width):
            ob = line(symbol, [right(u+a, z+b, face) for a, b in coords], width, ink)
            ob.scale.x = .11
            ob.location.x = face * .89
            ob["moving"] = moving
        if symbol == "power":
            radius = min(w, h)*.302
            angles = [pi*(.31-i*1.62/56) for i in range(57)]
            mark([(radius*cos(t), radius*sin(t)) for t in angles], w*.103)
            mark([(0, radius*1.22), (0, .06)], w*.11)
        else:
            a = min(w*.239, h*.135)
            b = h*.35-a
            for side in (-1, 1):
                path = [(-a, h*.083)]
                path += [(-a*cos(t*pi/36), b+a*sin(t*pi/36)) for t in range(37)]
                path += [(.06*a + .94*a*cos(t*pi/36), .94*a*(1-sin(t*pi/36))) for t in range(19)]
                path += [(-.14*a, -.009*h), (-.36*a, -.025*h)]
                mark([(side*i, side*j) for i, j in path], min(w*.116, h*.067))
    return button

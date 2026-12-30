"""DJI Mic Mini 2 and Mini 2S transmitters with their magnetic front covers.

The two 28.58 × 28.04 × 13.52 mm bodies share a footprint. Model the cover
separately, including its two alignment magnets. The detachable clip is off.
"""
from math import copysign, cos, hypot, pi, sin, sqrt


def shell(s, ice):
    resin = s.shader("Frosted frame", (.49, .514, .548) if ice else (.216, .221, .239),
                     .365, grain=11, strength=.26, coat=.16)
    # The housing curves further around the back than the front. There is a
    # narrow shelf for the removable plate, rather than a symmetrical bevel.
    profile = [(4.52, -6.76), (3.56, -6.67), (2.58, -6.4), (1.61, -5.84),
               (.89, -5.05), (.36, -4.14), (.1, -3.26), (.01, -2.1),
               (0, -.2), (.04, 1.75), (.16, 2.82), (.42, 3.64),
               (.71, 4.26), (.97, 4.67), (1.15, 4.81), (1.27, 4.84)]
    loops = [[s.front(x, z, d) for x, z in s.outline(28.58-2*k, 28.04-2*k, 7.6-k)]
             for k, d in profile]
    s.solid(s.rings("Transmitter chassis", loops, resin))
    seam = s.shader("Plate shadow", (.138, .148, .17) if ice else (.022, .022, .026), .44)
    s.plate("Cover seat", s.front, (0, 0, 4.83), (26.19, 25.65, .22), 6.41, .083, seam)


def sound_port(s):
    # The two recesses flank the sound inlet and catch the windshield.
    for side in (-1, 1):
        s.plate("Windshield socket", s.top, (side*6.46, .22, 13.97),
                (1.01, 2.44, .17), .45, .08, s.anodized)
    s.solid(s.plate("Acoustic bezel", s.top, (0, .26, 13.98),
                    (10.97, 3.05, .25), 1.52, .12, s.anodized))
    s.plate("Acoustic screen", s.top, (0, .26, 14.09), (10.47, 2.62, .09),
            1.30, .04, s.grille)
    verts, faces = [], []
    for j in range(-3, 4):
        for i in range(-12, 13):
            x, y = (i+.5*(j%2))*.405, j*.35
            if hypot(max(0, abs(x)-3.9), y) > 1.145:
                continue
            offset = len(verts)
            for k in range(10):
                t = k*pi/5
                verts.append((x+.158*cos(t), y+.26+.158*sin(t), 14.138))
            faces.append(tuple(range(offset, offset+10)))
    s.mesh("Screen perforations", verts, faces, s.foam, False)


def facets(s):
    # Four facets per cell under the satin skin. Taper their relief toward
    # the radiused perimeter of the moulding and away from the two magnets.
    base = s.shader("Prismatic backing", (.77, .80, .85), .46, .065)
    verts, faces = [], []
    dx, dz = 2.42, 2.36
    # Fit the outer four corners to the same radius as the magnetic lid.
    def vertex(x, z, height):
        u, v = max(0., abs(x)-6.68), max(0., abs(z)-6.38)
        distance = hypot(u, v)
        if distance > 5.42:
            x -= copysign(u*(1-5.42/distance), x)
            z -= copysign(v*(1-5.42/distance), z)
        return s.front(x, z, 6.192+height)

    for j in range(-5, 5):
        for i in range(-5, 5):
            x, z = (i+.5)*dx, (j+.5)*dz
            edge = 5.42 - hypot(max(0., abs(x)-6.68), max(0., abs(z)-6.38))
            magnet = min(hypot(x-k*7.74, z-k*7.54) for k in [-1, 1])-2.12
            f = min(1, edge / 1.5, magnet / 1.6)
            if f <= 0:
                continue
            start = len(verts)
            for a, b in [(-1,-1), (1,-1), (1,1), (-1,1)]:
                verts.append(vertex(x+a*dx/2, z+b*dz/2, 0))
            verts.append(vertex(x, z, .141*f))
            for k in range(4):
                faces.append((start+k, start+(k+1)%4, start+4))
    s.mesh("Diamond relief", verts, faces, base, False)


def magnetic_cover(s, ice):
    face = s.shader("Opal backing" if ice else "Obsidian backing",
                    (.765, .799, .84) if ice else (.031, .029, .034),
                    .46, .065, grain=9, strength=.57)
    s.plate("Magnetic backplate", s.front, (0, 0, 5.495), (25.70, 25.16, 1.38),
            6.22, .594, face)
    if ice:
        facets(s)
    collar = s.shader("Magnet collars", (.508, .55, .62) if ice else (.021, .02, .024),
                      .31, .18, coat=.12)
    magnet = s.shader("Nickel discs", (.80, .755, .674) if ice else (.087, .074, .074),
                      .39, .185 if ice else .46, grain=7, strength=.08)
    for sign in (-1, 1):
        x, z = sign*7.74, sign*7.54
        s.plate("Captured magnet", s.front, (x, z, 6.20), (4.54, 4.54, .25),
                2.27, .12, collar)
        s.plate("Brushed pole", s.front, (x, z, 6.339), (3.88, 3.88, .092),
                1.94, .04, magnet)
        if ice:
            arc = [t*pi/100 for t in range(15, 66)]
            s.line("Magnet retainer", [s.front(x+sign*2.18*cos(t), z+sign*2.18*sin(t), 6.33)
                                      for t in arc], .273, face)
    # A thin diffusing finish lets the detail under the surface read without
    # the harsh reflections and lens distortion of a clear glass shell.
    skin = s.shader("Glacier" if ice else "Obsidian", (.73, .768, .812) if ice else (.06, .056, .066),
                    .312, grain=8 if ice else 3.9, strength=.17 if ice else .82, coat=.22)
    graph = skin.node_tree
    transparent = graph.nodes.new("ShaderNodeBsdfTransparent")
    mix = graph.nodes.new("ShaderNodeMixShader")
    # The wraparound lip is opaque, including along the silhouette where
    # the front catches the soft box against the transparent background.
    coords = graph.nodes.new("ShaderNodeTexCoord")
    separate = graph.nodes.new("ShaderNodeSeparateXYZ")
    fade = graph.nodes.new("ShaderNodeMapRange")
    fade.inputs["From Max"].default_value = .154
    fade.inputs["To Min"].default_value = .765 if ice else .59
    fade.inputs["To Max"].default_value = 0
    graph.links.new(coords.outputs["Generated"], separate.inputs[0])
    graph.links.new(separate.outputs["Y"], fade.inputs["Value"])
    graph.links.new(fade.outputs[0], mix.inputs[0])
    graph.links.new(graph.nodes["Principled BSDF"].outputs[0], mix.inputs[1])
    graph.links.new(transparent.outputs[0], mix.inputs[2])
    graph.links.new(mix.outputs[0], graph.nodes["Material Output"].inputs["Surface"])
    s.solid(s.plate("Frosted magnetic lid", s.front, (0, 0, 5.734), (25.99, 25.45, 1.756),
                    6.3, .848, skin))
    if ice:
        s.label("MINI", s.front, (5.58, -7.32, 6.30), 1.44, collar)
        s.label("2S", s.front, (7.89, -7.32, 6.30), 1.46, s.orange)
    metal = s.shader("Pearl emblem", (.897, .878, .854), .267, .35, anisotropy=.18,
                     coat=.19, light=.086)
    bezel = s.logo(6.512, 13.75, material=s.anodized)
    bezel.data.bevel_depth = .082
    s.logo(6.60, 13.75, material=metal)


def build(s, model):
    if model not in ("Mini2", "Mini2S"):
        raise ValueError(model)
    ice = model == "Mini2S"
    shell(s, ice)
    sound_port(s)
    magnetic_cover(s, ice)
    switch = s.shader("Elastomer buttons", (.057, .063, .072) if ice else (.121, .129, .145),
                      .396, grain=11, strength=.22)
    s.key(-.24, 3.23, 14.27, 4.08, 7.55, "record" if ice else "link", color=switch)
    s.key(-.24, -4.80, 14.27, 4.08, 5.04, "link" if ice else "power", color=switch)
    # Follow the arc of the upper shoulder so the light pipe sits flush.
    for side, mat in ((s.right, s.green), (s.left, s.ink)):
        ob = s.plate("Diffuser", side, (0, 10.49, 14.33), (3.33, 1.18, .28), .59, .134, mat)
        for v in ob.data.vertices:
            h = max(0., abs(v.co.z)-6.42)
            v.co.x -= (1 if side == s.right else -1)*(7.6-sqrt(7.6**2-h*h))

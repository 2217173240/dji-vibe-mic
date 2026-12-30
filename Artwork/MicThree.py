"""DJI Mic 3 transmitter, in mm. Reference envelope includes the rear magnet."""
from math import cos, pi, sin


def _cover(s):
    # A thin, non-refracting, satin skin. The slightly recessed shield, antenna
    # and fasteners behind it have real depth but don't double the refraction.
    skin = s.shader("Smoked polycarbonate", (.056, .056, .057), .387,
                    grain=13, strength=.76, coat=.175, ior=1.47)
    graph = skin.node_tree
    glass = graph.nodes.new("ShaderNodeBsdfTransparent")
    glass.inputs["Color"].default_value = (.9, .86, .82, 1)
    tint = graph.nodes.new("ShaderNodeMixShader")
    tint.inputs[0].default_value = .345
    graph.links.new(graph.nodes["Principled BSDF"].outputs[0], tint.inputs[1])
    graph.links.new(glass.outputs[0], tint.inputs[2])
    graph.links.new(tint.outputs[0], graph.nodes["Material Output"].inputs[0])

    # The brow stops well below the crown. Its upper corners have a smaller
    # radius than the bottom corners, and the lower edge wraps under the unit.
    def rim(inset, d):
        half = 14.06 - inset
        upper, lower = 10.12 - .09*inset, -14.17 + inset
        corners = [(1, upper, 4.74), (-1, upper, 4.74),
                   (-1, lower, 7.05), (1, lower, 7.05)]
        points = []
        for j, (side, height, radius) in enumerate(corners):
            r = radius - inset
            for i in range(25):
                a = (j + i/24) * pi/2
                x = side*(half-r) + r*cos(a)
                z = height + (-r if j < 2 else r) + r*sin(a)
                points.append(s.front(x, z, d))
        return points

    # Shadow gap with a narrow polished edge, then the continuous front lens.
    seam = rim(0, 2.58)
    s.line("Face seam", seam[49:] + seam[:1], .12, s.gasket)
    sections = []
    for i in range(17):
        a = i*pi/32
        sections.append(rim(3.58*(1-cos(a)), 2.58 + 3.58*sin(a)))
    lens = s.solid(s.rings("Smoked front", sections, skin))
    # Open the back of the lens so the electronics show through a single skin.
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(lens.data)
    bm.faces.ensure_lookup_table()
    bm.faces.remove(bm.faces[-2])
    bm.to_mesh(lens.data)
    bm.free()
    # Follow the fillet from the front brow into the side parting line.
    edge = []
    for i in range(81):
        t = i / 80
        a, b = t*pi/2, t**2.05*pi/2
        inset = 3.58*(1-cos(a))
        r = 4.74-inset
        edge.append(s.front(9.32 + r*cos(b), 10.12-.09*inset-r*(1-sin(b)), 2.58 + 3.58*sin(a)))
    s.line("Crown joint", edge + [(-x, y, z) for x, y, z in reversed(edge)], .105, s.gasket)
    s.logo(6.16, 13.54, z=-.42, material=s.shader(
        "Pearl inlay", (.907, .884, .833), .33, .26, anisotropy=.24, coat=.1, light=.18))


def _inside(s):
    # Low contrast through a frosted cover. Keep the RF shield and the four
    # inserts separate from the cover so they shift slightly during the turn.
    brass = s.shader("Brass ferrules", (.19, .146, .078), .43, .54)
    flex = s.shader("Amber flex", (.49, .126, .039), .5, .22)
    steel = s.shader("Shield rim", (.19, .189, .193), .42, .39)
    shield = s.shader("RF shield", (.027, .028, .031), .46, .26)
    for width, height, d, radius, material in [
        (14.54, 14.45, 5.75, 2.12, steel), (14.23, 14.14, 5.83, 1.96, shield),
        (6.7, 3.92, 5.75, 1.22, s.gasket), (6.31, 3.57, 5.83, 1.1, shield)
    ]:
        z = -.18 if width > 10 else -9.36
        s.plate("Shield", s.front, (0, z, d), (width, height, .12), radius, .05, material)
    for x, z, w, h, mat in [(1.2, 8.56, 6.75, 1.3, flex), (-6.02, 8.56, 3.07, .68, brass),
                            (6.2, 8.6, 2.71, .59, brass), (-8.58, 3.6, 1.75, 4.85, steel),
                            (8.71, -2.8, 1.65, 3.5, steel), (-4.62, -8.68, 1.6, .89, steel)]:
        s.plate("Internal flex", s.front, (x, z, 5.78), (w, h, .13), .26, .06, mat, 7)
    for x, z in [(7.49, -9), (-7.95, 7.6), (7.93, 7.6), (-7.49, -9)]:
        for w, d, mat in [(2.47, 5.75, s.gasket), (2.25, 5.8, brass), (1.61, 5.87, s.cap)]:
            s.plate("Fastener", s.front, (x, z, d), (w, w, .11), w/2, .045, mat, 10)


def _port(s, body):
    # The metal insert has five stagger-free rows with the four corners left
    # unpunched. Model each hole as a cell with a rolled lip over black foam.
    s.cut(body, s.plate("Socket", s.top, (0, -.11, 14.25), (10.1, 5.42, 1.1), 1.48, .1, None))
    s.plate("Acoustic well", s.top, (0, -.11, 13.962), (10, 5.32, .17), 1.43, .08, s.gasket)
    s.plate("Foam", s.top, (0, -.11, 14.054), (9.62, 4.97, .046), 1.27, .02, s.foam)
    vertices, faces = [], []
    for row in range(-2, 3):
        for col in range(10):
            if abs(row) == 2 and col in (0, 9):
                continue
            x, y = .918*(col-4.5), .906*row - .11
            start = len(vertices)
            for layer in range(3):
                for k in range(16):
                    a = k*pi/8
                    ra = [.46 / max(abs(cos(a)), abs(sin(a))), .235, .197][layer]
                    vertices.append((x + ra*cos(a), y + ra*sin(a), [14.107, 14.13, 14.073][layer]))
            for k in range(32):
                u, v = start+k, start+16*(k//16)+(k+1)%16
                faces.append((u, v, v+16, u+16))
    s.mesh("Perforated screen", vertices, faces, s.grille, smooth=False)
    for x in (-8.02, 8.02):
        s.cut(body, s.plate("Socket", s.top, (x, -.12, 14.2), (2.2, 3.98, 1.3), .6, .1, None))
        s.plate("Windscreen catch", s.top, (x, -.12, 13.68), (2.12, 3.89, .26), .54, .1, s.gasket)
        s.plate("Recess", s.top, (x, -.12, 13.82), (1.62, 3.44, .045), .44, .02, s.foam)


def build(s, model):
    # 28.77 mm across the keys, 28.34 mm vertically, 16.35 mm with the magnet.
    body = s.solid(s.plate("Mic 3 housing", s.front, (0, 0, -.17),
                          (27.99, 28.34, 11.74), 7.06, 3.58, s.housing))
    s.solid(s.plate("Magnetic dock", s.front, (0, 0, -6.44),
                    (18.9, 22.84, 1.3), 4.2, .5, s.cap))
    s.solid(s.plate("Magnet", s.front, (0, 0, -8.56),
                    (17.62, 21.8, 3.26), 3.67, .72, s.rubber))
    _inside(s)
    _cover(s)
    _port(s, body)
    # The orange control is above the independently moving link button.
    for side, material in [(s.right, s.green), (s.left, s.ink)]:
        def window(u, v, d):
            return side(u, 7.3 + 6.7*sin(.206 + v/6.7), 7.01 + (d-7.01)*cos(.206 + v/6.7))
        s.plate("Status well", window, (0, 0, 13.962), (3.51, 1.58, .26), .735, .112, s.gasket)
        s.plate("Indicator", window, (0, 0, 14.078), (3.08, 1.27, .225), .61, .108, material)
        s.line("Crown seam", [side(y, 5.38, 13.992) for y in (-2.55, 2.33)], .081, s.gasket)
    s.key(0, 1.66, 14, 3.49, 6.44, "record")
    s.key(0, -6.29, 14, 3.42, 4.69)
    s.plate("Charge well", s.top, (0, -.1, -14.138), (6.38, 4.25, .16), .86, .07, s.gasket)
    gold = s.shader("Contact gold", (.92, .539, .158), .31, .79)
    for y in (-1.09, .89):
        for x in (-1.98, 0, 1.98):
            s.plate("Contact", s.top, (x, y, -14.22), (1.44, 1.44, .065), .72, .03, gold, 9)

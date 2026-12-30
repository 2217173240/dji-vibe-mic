"""Portrait transmitters for Practice. Dimensions in mm, with Z up and -Y forward."""
from math import cos, sin, pi, sqrt, hypot


def build(s, model):
    if model == "Mic":
        original(s)
        spring_clip(s, 7.10, 20.01)
    elif model == "Mic2":
        shadow_black(s)
        spring_clip(s, 7.75, 21.83)
    else:
        raise ValueError(model)


def spring_clip(s, front, depth):
    # Fold the top of the stamped clip back around its pivot. The jaw at the
    # opposite end bears on the rubber pad instead of floating over the case.
    back = depth - front
    arm = s.solid(s.plate("Belt clip", s.front, (0, 2.3, 1.75-back),
                          (18.1, 35.6, 1.42), 4.1, .63, s.clip))
    for v in arm.data.vertices:
        t = (v.co.z - 2.3) / 17.8
        v.co.y += .94*t + .10*t*t
    s.solid(s.plate("Clip pad", s.front, (0, -10.4, -front-.9),
                    (14.7, 4.4, back-front-2.3), 1.8, .66, s.rubber))
    for side in (-1, 1):
        x = side*8.1
        s.solid(s.plate("Hinge cheek", s.right, (front+1, 10.2, x),
                        (5.8, 6.1, 1.2), 2.53, .3, s.anodized, 10))
        for radius, offset, mat in [(1.72, .64, s.clip), (.66, .81, s.gasket)]:
            s.plate("Pivot", s.right, (front+1.48, 10.2, x+offset*side),
                    (2*radius, 2*radius, .22), radius, .08, mat, 9)


def hatching(s, z0, d, w, h, pitch, radius, mat, relief):
    # Clipped diagonal knurl. Each engraved line has a dark valley and one
    # grazing bevel. End the strokes at the rounded corners of the panel.
    verts, faces = [], []
    n = int((w+h)/(2*pitch))
    for i in range(-n, n+1):
        c = pitch*i
        a, b = max(-w/2, -h/2-c), min(w/2, h/2-c)

        def inset(x):
            p, q = max(0, abs(x)-w/2+radius), max(0, abs(x+c)-h/2+radius)
            return max(0, hypot(p, q)-radius)

        a += inset(a)*.78
        b -= inset(b)*.78
        if b-a < .5:
            continue
        base = len(verts)
        for x in (a, b):
            for offset, height in ((-.17, -.002), (0, relief), (.17, -.002)):
                verts.append(s.front(x, x+c+z0+offset, d+height))
        faces += [(base, base+3, base+4, base+1), (base+1, base+4, base+5, base+2)]
    s.mesh("Machined diagonals", verts, faces, mat, False)


def corner_lights(s):
    # Wrap each indicator flush around the shoulder in two axes. The inner
    # and outer edges follow the cross section of the 3.12 mm fillet.
    unlit = s.shader("Opal indicator", (.16, .17, .19), .32, coat=.38)
    for sign, material in ((-1, unlit), (1, s.green)):
        for lift, width, finish in ((.032, 1.38, s.gasket), (.077, 1.02, material)):
            verts, faces = [], []
            for i in range(49):
                u = (3.44+width)*(i/48-.5)
                angle = pi/4 - sign*u/4.02
                span = sqrt(max(.00001, (width/2)**2 - max(0, abs(u)-1.72)**2))
                for j in range(9):
                    radius = 4.02 + span*(j/4-1)
                    d = 3.98 + sqrt(3.12**2 - (radius-1.83)**2)
                    verts.append(s.front(sign*(10.265+radius*cos(angle)),
                                         18.71+radius*sin(angle), d+lift))
                    if i and j:
                        n = i*9+j
                        faces.append((n-10, n-1, n, n-9))
            s.mesh("Inset light pipe", verts, faces, finish)


def original(s):
    # 47.32 × 30.43 × 20.01. The front shell wraps onto both sides and
    # has a parting line at the back, immediately in front of the hinge.
    plastic = s.shader("Original · satin basalt", (.032, .030, .034), .41,
                       grain=8, strength=.31, coat=.028)
    s.solid(s.plate("Mic housing", s.front, (0, 0, 1.02),
                    (30.43, 47.32, 12.16), 4.95, 3.12, plastic))
    s.solid(s.plate("Parting shoulder", s.front, (0, 0, -3.07),
                    (30.422, 47.31, 2.52), 4.95, .20, plastic))
    s.plate("Rear seal", s.front, (0, 0, -4.4), (30.2, 47.08, .31), 4.94, .1, s.gasket)
    s.solid(s.plate("Rear cover", s.front, (0, 0, -5.79),
                    (30.33, 47.16, 2.51), 4.93, 1.22, s.cap))
    hatching(s, 0, 7.1, 23.8, 40, 1.48, 3.8, plastic, .017)
    s.logo(7.1, 12.48)
    corner_lights(s)
    capsule_and_jack(s, 23.66, -6.3, 6.35)
    s.key(-.28, 12.7, 15.215, 3.74, 6.35, "bare-link")
    s.key(-.28, -1.08, 15.215, 3.74, 9.15, "blank")
    for side in (-1, 1):
        arc = [(-.55*cos(t), .69+.55*sin(t)) for t in (pi*i/26 for i in range(27))]
        arc += [(.55, .32), (.43, .09), (.18, -.015), (-.25, -.07)]
        s.line("Pair symbol", [s.right(-.28+x*side, 7.47+y*side, 15.19) for x, y in arc],
               .30, s.ink)
    # Rotate the REC baseline up the side of the transmitter.
    s.label("REC", lambda u, v, d: s.right(-v, u, d), (-7.87, .28, 15.218), 1.67, s.ink)


def capsule_and_jack(s, height, mic, jack, y=0):
    for x, r in ((mic, 3.16), (jack, 3.32)):
        s.plate("Machined socket", s.top, (x, y, height-.081),
                (2*r, 2*r, .31), r, .14, s.anodized)
        d = 2*r-.85
        s.plate("Socket depth", s.top, (x, y, height+.073),
                (d, d, .038), d/2, .016, s.foam)
    s.plate("Capsule ring", s.top, (mic, y, height+.115), (4.32, 4.32, .12),
            2.16, .04, s.clip)
    s.plate("Capsule onset", s.top, (mic, y, height+.177), (3.91, 3.91, .04),
            1.95, .013, s.gasket)
    for i in range(-5, 6):
        a = i*.333
        half = sqrt(1.92**2-a*a)
        for direction in (1, -1):
            strand = [(mic + a, y+t, height + .23) if direction == 1
                      else (mic + t, y+a, height + .235) for t in (-half, half)]
            s.line("Woven grille", strand, .13, s.silver)


def board(s):
    # Batch the small pads into a single mesh. They sit below the smoked
    # cover so their parallax remains visible through the turn.
    board = s.shader("FR4 · charcoal", (.021, .023, .028), .43, .27)
    pad = s.shader("Plated pads", (.32, .31, .282), .35, .51)
    s.plate("Printed board", s.front, (0, 6.18, 6.32), (19.8, 20.08, .43), .87, .16, board)
    verts, faces = [], []

    def contact(x, z, w, h):
        n = len(verts)
        verts.extend(s.front(x+a*w, z+b*h, 6.59) for a, b in
                     ((-.5, -.5), (.5, -.5), (.5, .5), (-.5, .5)))
        faces.append((n, n+1, n+2, n+3))

    for x, z, w, h in [(-5.68, 12.36, 3.6, 3.46), (.21, 12.59, 2.57, 3.04),
                       (5.68, 12.51, 3.92, 3.46), (-6.16, 7.03, 3.49, 3.65),
                       (-2.33, 7.84, 3.12, 2.0), (3.85, 2.26, 10.78, 11.18)]:
        s.plate("IC package", s.front, (x, z, 6.64), (w, h, .21), .14, .056, s.cap, 4)
        for side in (-1, 1):
            for i in range(int(w/.66)):
                contact(x-w/2+.42+i*.66, z+side*(h/2+.44), .36, .49)
            for i in range(int(h/.66)):
                contact(x+side*(w/2+.37), z-h/2+.43+i*.66, .39, .26)
    for i in range(22):
        contact(-9.14, 15.42-i*.87, .45, .48)
        contact(-8.8+i*.84, 15.71, .52, .32)
    s.mesh("SMD contacts", verts, faces, pad, False)
    s.plate("RF shield", s.front, (-.61, -10.54, 6.46), (19.2, 11.54, .55), 1, .21, s.cap)
    hatching(s, -10.54, 6.735, 18.65, 11.04, .74, 1.14, s.grille, .04)
    s.label("MIC", s.front, (-7.62, -18.11, 6.51), 2.27, s.clip)
    s.label("TX", s.front, (-3.55, -18.11, 6.51), 2.27, s.orange)
    s.plate("Bottom latch", s.front, (4.18, -18.76, 6.55),
            (5.59, 3.37, .55), .67, .22, s.rubber)


def vent_slots(s, shell):
    # A single pocketing pass cuts all ten real openings down through the
    # crown. The acoustic felt sits behind the open edges of each rib.
    verts, faces = [], []
    for i in range(10):
        x = (i-4.5)*2.46
        loop = s.outline(1.33, 3.76, .64, 7)
        n, base = len(loop), len(verts)
        for h in [21.06, 23.53]:
            verts.extend(s.top(x+u, -3.87+v, h) for u, v in loop)
        faces.append(tuple(range(base+n-1, base-1, -1)))
        faces.append(tuple(range(base+n, base+2*n)))
        for j in range(n):
            l, r = base+j, base+(j+1)%n
            faces.append((l, r, r+n, l+n))
    s.cut(shell, s.mesh("Vent cutters", verts, faces, None, False))
    s.plate("Acoustic felt", s.top, (0, -3.10, 21.06), (24.02, 4.73, .11), .84, .03, s.foam)


def shadow_black(s):
    # 46.06 × 30.96 × 21.83. A shallow smoke-tinted front lens reveals the
    # upper circuit packages and patterned shield underneath.
    graphite = s.shader("Mic 2 · graphite", (.046, .048, .053), .43, .31, grain=9)
    shell = s.solid(s.plate("Mic 2 chassis", s.front, (0, 0, -.78),
                            (30.96, 46.06, 14.06), 5.35, 3.61, graphite))
    vent_slots(s, shell)
    s.solid(s.plate("Lens surround", s.front, (0, -2.16, 4.38),
                    (30.94, 41.51, 3.78), 5.12, .62, s.anodized))
    board(s)
    for x, z in [(-12.02, 10.83), (11.60, -6.25)]:
        for r, y, mat in [(1.67, 6.38, s.gasket), (1.12, 6.55, s.rubber)]:
            s.plate("Security screw", s.front, (x, z, y), (r*2, r*2, .25), r, .1, mat, 9)
        for w, h in [(1.46, .31), (.31, 1.46)]:
            s.plate("Cross recess", s.front, (x, z, 6.69), (w, h, .07), .12, .03, s.gasket, 4)
    lens = s.shader("Smoke lens", (.03, .03, .033), .22, .25, coat=.4)
    tree = lens.node_tree
    surface = tree.nodes["Principled BSDF"]
    tint = tree.nodes.new("ShaderNodeBsdfTransparent")
    tint.inputs[0].default_value = (.78, .795, .81, 1)
    mix = tree.nodes.new("ShaderNodeMixShader")
    mix.inputs[0].default_value = .27
    tree.links.new(tint.outputs[0], mix.inputs[1])
    tree.links.new(surface.outputs[0], mix.inputs[2])
    tree.links.new(mix.outputs[0], tree.nodes["Material Output"].inputs["Surface"])
    s.solid(s.plate("Clear shield", s.front, (0, -2.16, 6.67),
                    (30.23, 41.21, 2.16), 5.09, 1.07, lens))
    s.logo(7.75, 13.72)
    s.key(-.38, 8.35, 15.48, 5.76, 5.85, "link")
    s.key(-.38, -.65, 15.48, 5.76, 5.85, "power")
    s.plate("Status gasket", s.right, (-.38, 14.23, 15.446), (4.34, 1.98, .21), .77, .09, s.gasket)
    s.plate("Wireless status", s.right, (-.38, 14.23, 15.543), (3.94, 1.57, .14), .59, .062, s.led)
    capsule_and_jack(s, 23.03, -6.15, 6.15, 1.66)

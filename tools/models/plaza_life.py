"""The plaza's life, after Filip's references of 2026-11-07 (docs/concept/grow-a-club/08-plaza-ref-street.webp and
09-plaza-ref-overview.webp), kept sparse on purpose ("not too crowded"): food trucks, a popcorn cart, cafe tables,
a bike rack, low hedges round the plots, string lights, the ring road with its cars and traffic lights, and the
skyline's LED boards and disco globe.

Each model stands around its pivot with its front towards -z, as World/PlazaLife places it. `plaza_festoon` and
`plaza_road` are built in plaza numbers (pivot at the fountain), so they read the layout below, which must stay in
step with Config/PlotLayout.plaza.
"""
import math

import bmesh

import kit
import street
from kit import rgb
from plaza import DARK, IRON, LEAF, LEAF_DARK, METAL, PINK_GLOW, STONE, STONE_DARK, WARM_GLOW

# --- the layout, as Config/PlotLayout.plaza has it ---------------------------------------------------------
SLOTS = 6
LAMP_RADIUS = 78  # the gap lamps (World/Plaza)
POLE_RADIUS = 46  # festoon.poleRadius
POLE_SHIFT = 8  # festoon.poleShift: off the walk from the plot to the fountain
SKIP_GAP = 1  # festoon.skipGap: the leaderboard's gap
ROAD_INNER, ROAD_OUTER = 160, 184  # road.inner, road.outer
ROAD_TOP = 0.08  # the road disc's top (World/PlazaLife)
CROSSINGS = (2, 4, 6)  # road.crossings


def gap_angle(gap):
    return math.radians((gap - 0.5) * 360 / SLOTS)


def plot_angle(index):
    return math.radians((index - 1) * 360 / SLOTS)


def polar(radius, angle, y=0.0):
    return (math.sin(angle) * radius, y, math.cos(angle) * radius)


WHITE = rgb(236, 232, 226)
GLASS = rgb(70, 100, 140)
TYRE = rgb(26, 26, 32)
CHROME = rgb(170, 170, 182)
LIGHT_HEAD = rgb(255, 236, 190)
TAIL_RED = rgb(200, 30, 40)
CYAN_GLOW = rgb(30, 150, 170)
SCREEN_GLOW = rgb(60, 20, 110)
SILHOUETTE = rgb(18, 12, 30)


def _wedges(s, name, centre, apex_y, rim_y, radius, sectors, pick, colour, thick=0.08, **look):
    """Every other sector of a shallow cone (an umbrella's canopy): pick 0 or 1 chooses which half."""
    bm = bmesh.new()
    cx, cz = centre
    for i in range(pick, sectors, 2):
        a0, a1 = 2 * math.pi * i / sectors, 2 * math.pi * (i + 1) / sectors
        top = [(cx, apex_y, cz), (cx + radius * math.cos(a0), rim_y, cz + radius * math.sin(a0)), (cx + radius * math.cos(a1), rim_y, cz + radius * math.sin(a1))]
        low = [(p[0], p[1] - thick, p[2]) for p in top]
        vt = [bm.verts.new(s.at(p)) for p in top]
        vb = [bm.verts.new(s.at(p)) for p in low]
        bm.faces.new(vt)
        bm.faces.new(vb[::-1])
        for k in range(3):
            j = (k + 1) % 3
            bm.faces.new((vt[k], vt[j], vb[j], vb[k]))
    return kit._finish(name, bm, colour, **look)


def _circle(radius, steps=16, centre=(0, 0)):
    return [(centre[0] + radius * math.cos(2 * math.pi * i / steps), centre[1] + radius * math.sin(2 * math.pi * i / steps)) for i in range(steps)]


# --- food -------------------------------------------------------------------------------------------------


def _food_truck(s, body, trim, awning, word):
    """A food truck 16 long (x) and 6.4 wide: the serving hatch and its awning face -z, the cab is at +x.
    Blockout: a solid box 16 x 8.3 x 6.4 (World/PlazaLife)."""
    s.boxes("Body", [((12, 6.4, 6.4), (-2, 5.1, 0))], body, bevel=0.35, segments=2, roughness=0.45)
    s.boxes("Cab", [((4.4, 4.7, 6.2), (5.9, 4.25, 0))], body, bevel=0.6, segments=2, roughness=0.45)
    s.boxes("Trim", [((12.06, 0.5, 6.46), (-2, 2.5, 0)), ((12.06, 0.3, 6.46), (-2, 7.9, 0))], trim, bevel=0.05)
    s.boxes("Chassis", [((15.6, 0.8, 5.4), (0, 1.6, 0))], TYRE, bevel=0.06)
    s.boxes("Bumper", [((0.4, 0.6, 6.0), (8.2, 1.6, 0))], CHROME, bevel=0.08, **METAL)
    s.boxes("Windows__Glass", [((0.1, 1.8, 5.0), (8.12, 5.0, 0))] + [((1.9, 1.4, 0.1), (6.3, 5.0, z)) for z in (-3.12, 3.12)], GLASS, bevel=0.02, roughness=0.15)
    s.boxes("GlowHeadlights", [((0.1, 0.6, 0.9), (8.13, 2.6, z)) for z in (-2.2, 2.2)], LIGHT_HEAD, bevel=0.02, glow=10)
    # The hatch: a lit interior, a frame, a counter and a striped awning.
    s.boxes("GlowHatch", [((7.0, 2.8, 0.1), (-2.5, 5.5, -3.22))], WARM_GLOW, bevel=0, glow=4)
    frame = [((7.6, 0.3, 0.3), (-2.5, y, -3.25)) for y in (4.0, 7.0)] + [((0.3, 3.2, 0.3), (x, 5.5, -3.25)) for x in (-6.15, 1.15)]
    s.boxes("HatchFrame", frame, trim, bevel=0.04)
    s.boxes("Counter", [((7.8, 0.25, 1.1), (-2.5, 4.0, -3.75))], WHITE, bevel=0.05)
    stripes_a, stripes_b = [], []
    for k in range(8):
        stripe = ((1.0, 0.14, 2.4), (-6.0 + k * 1.0, 7.25, -4.15), (-22, 0, 0))
        (stripes_a if k % 2 == 0 else stripes_b).append(stripe)
    s.boxes("AwningA", stripes_a, awning, bevel=0.02)
    s.boxes("AwningB", stripes_b, WHITE, bevel=0.02)
    # The roof sign: a dark board with the glowing word, on two posts.
    s.boxes("SignPosts", [((0.3, 1.0, 0.3), (x, 8.8, -1.5)) for x in (-5.5, -0.5)], IRON, bevel=0.03, **METAL)
    s.boxes("SignBoard", [((7.4, 1.9, 0.4), (-3.0, 10.2, -1.5))], DARK, bevel=0.1)
    s.text("GlowWord", word, 1.1, (-3.0, 10.2, -1.75), trim, glow=8)
    wheels = []
    for x in (-5.0, 5.6):
        for z in (-3.0, 3.0):
            wheels.append(s.lathe("Wheel", [(0.001, -0.45), (1.1, -0.45), (1.1, 0.45), (0.001, 0.45)], (x, 1.1, z), TYRE, facing="-Y", steps=14))
    kit.join("Wheels", wheels)
    s.boxes("Hubs", [((0.6, 0.6, 6.5), (x, 1.1, 0)) for x in (-5.0, 5.6)], CHROME, bevel=0.1, **METAL)


def plaza_taco_truck(s):
    _food_truck(s, rgb(242, 186, 60), rgb(200, 60, 40), rgb(210, 60, 50), "TACOS")
    # A taco on the roof: a folded yellow shell with lettuce and tomato.
    shell = [(math.cos(math.pi * i / 12) * 1.9, math.sin(math.pi * i / 12) * 1.9) for i in range(13)]
    s.slab("TacoShell", shell, 0.9, (3.0, 8.4, 0), rgb(240, 200, 80), roughness=0.7)
    rim = lambda x: 8.4 + math.sqrt(1.9**2 - x**2)  # noqa: E731
    s.balls("TacoLettuce", [((0.55, 0.45, 0.55), (3.0 + x, rim(x) - 0.15, 0)) for x in (-1.2, -0.4, 0.4, 1.2)], rgb(90, 170, 60), subdivisions=1, flat=True)
    s.balls("TacoTomato", [((0.3, 0.3, 0.3), (3.0 + x, rim(x) + 0.2, 0)) for x in (-0.8, 0.8)], rgb(220, 50, 40), subdivisions=1)


def plaza_icecream_truck(s):
    _food_truck(s, rgb(244, 170, 200), rgb(60, 170, 200), rgb(70, 190, 210), "ICE CREAM")
    # A cone with two scoops on the roof.
    s.lathe("Cone", [(0.001, 0), (1.0, 2.6), (1.15, 2.8), (0.001, 2.8)], (3.0, 8.3, 0), rgb(214, 160, 90), steps=12, roughness=0.8)
    s.balls("Scoops", [((1.3, 1.1, 1.3), (3.0, 11.6, 0))], rgb(250, 150, 200), subdivisions=2)
    s.balls("ScoopTop", [((1.0, 0.9, 1.0), (3.0, 12.9, 0))], rgb(250, 240, 220), subdivisions=2)
    s.balls("Cherry", [((0.3, 0.3, 0.3), (3.0, 13.9, 0))], rgb(220, 30, 50), subdivisions=1)


def plaza_popcorn(s):
    """A red and white popcorn cart with a glass case, two big wheels and a striped canopy. 4.6 x 2.4 at the
    base; blockout: a solid box 4.6 x 4.6 x 2.6."""
    s.boxes("Cart", [((4.4, 2.2, 2.4), (0, 2.2, 0))], rgb(200, 40, 50), bevel=0.15, segments=2, roughness=0.5)
    s.boxes("CartStripes", [((0.4, 2.24, 2.44), (x, 2.2, 0)) for x in (-1.5, -0.5, 0.5, 1.5)], WHITE, bevel=0.03)
    s.boxes("Case__Glass", [((3.8, 2.2, 2.0), (0, 4.45, 0))], GLASS, bevel=0.06, roughness=0.1)
    s.boxes("CaseFrame", [((0.16, 2.3, 0.16), (x, 4.45, z)) for x in (-1.9, 1.9) for z in (-1.0, 1.0)], rgb(200, 160, 60), bevel=0.02, **METAL)
    s.balls("Popcorn", [((0.5, 0.35, 0.5), (x, 3.75 + 0.15 * ((i * 7) % 3), z)) for i, (x, z) in enumerate((x, z) for x in (-1.3, -0.45, 0.45, 1.3) for z in (-0.5, 0.4))], rgb(250, 226, 140), subdivisions=1, flat=True, glow=1.5)
    s.boxes("Posts", [((0.14, 2.2, 0.14), (x, 6.6, z)) for x in (-2.0, 2.0) for z in (-1.1, 1.1)], rgb(200, 160, 60), bevel=0.02, **METAL)
    canopy_a = [((0.6, 0.18, 3.0), (-2.1 + k * 0.6 + 0.3, 7.8, 0)) for k in range(0, 7, 2)]
    canopy_b = [((0.6, 0.18, 3.0), (-2.1 + k * 0.6 + 0.3, 7.8, 0)) for k in range(1, 7, 2)]
    s.boxes("CanopyA", canopy_a, rgb(200, 40, 50), bevel=0.02)
    s.boxes("CanopyB", canopy_b, WHITE, bevel=0.02)
    s.boxes("SignBoard", [((3.6, 0.9, 0.2), (0, 8.5, -1.3))], DARK, bevel=0.05)
    s.text("GlowWord", "POPCORN", 0.55, (0, 8.5, -1.42), rgb(220, 160, 40), glow=8)
    for x in (-2.4, 2.4):
        s.lathe(f"Wheel{int(x * 10)}", [(0.001, -0.15), (1.05, -0.15), (1.05, 0.15), (0.001, 0.15)], (x, 1.05, 0), TYRE, facing="X", steps=14)
    s.boxes("Spokes", [((0.12, 1.9, 0.12), (x, 1.05, 0), (a, 0, 0)) for x in (-2.58, 2.58) for a in (0, 60, 120)], rgb(200, 160, 60), bevel=0, **METAL)
    s.boxes("Handle", [((0.14, 0.14, 2.0), (2.7, 3.3, 0))], rgb(200, 160, 60), bevel=0.02, **METAL)


# --- the cafe and the bikes ---------------------------------------------------------------------------------


def _cafe_table(s, canopy):
    """A round cafe table with four chairs and a striped umbrella (canopy colour and white). 6.6 across."""
    s.lathe("Table", [(0.9, 0), (0.9, 0.15), (0.2, 0.35), (0.14, 2.35), (1.6, 2.4), (1.6, 2.58), (0.001, 2.58)], (0, 0, 0), rgb(60, 58, 70), steps=20, **METAL)
    s.lathe("Pole", [(0.09, 0), (0.09, 5.3), (0.001, 5.3)], (0, 2.58, 0), WHITE, steps=8)
    _wedges(s, "CanopyA", (0, 0), 7.9, 6.7, 3.6, 8, 0, canopy, roughness=0.8)
    _wedges(s, "CanopyB", (0, 0), 7.9, 6.7, 3.6, 8, 1, WHITE, roughness=0.8)
    s.balls("Finial", [((0.22, 0.22, 0.22), (0, 8.0, 0))], WHITE, subdivisions=1)
    seats, legs, backs = [], [], []
    for k in range(4):
        a = math.pi / 4 + k * math.pi / 2
        c, d = math.sin(a), math.cos(a)
        yaw = math.degrees(a)

        def local(x, y, z):
            # Chair space: z points away from the table.
            return (c * (2.6 + z) + d * x, y, d * (2.6 + z) - c * x)

        seats.append(((1.3, 0.16, 1.3), local(0, 1.5, 0), (0, yaw, 0)))
        backs.append(((1.3, 1.2, 0.14), local(0, 2.2, 0.62), (-8, yaw, 0)))
        legs += [((0.12, 1.45, 0.12), local(x, 0.72, z), (0, yaw, 0)) for x in (-0.52, 0.52) for z in (-0.52, 0.52)]
    s.boxes("Seats", seats, canopy, bevel=0.05)
    s.boxes("Backs", backs, canopy, bevel=0.05)
    s.boxes("Legs", legs, rgb(60, 58, 70), bevel=0, **METAL)


def plaza_cafe_pink(s):
    _cafe_table(s, rgb(236, 96, 160))


def plaza_cafe_cyan(s):
    _cafe_table(s, rgb(70, 190, 210))


def plaza_bikes(s):
    """A bike rack of five hoops along x with two bikes in it, and a bin at its end (x = 6.5)."""
    hoops = []
    for x in (-4, -2, 0, 2, 4):
        hoops.append(s.tube("Hoop", [(x, 0, -1.0), (x, 2.4, -1.0), (x, 2.4, 1.0), (x, 0, 1.0)], 0.1, rgb(150, 150, 165), corner=0.6, smooth=3, **METAL))
    kit.join("Hoops", hoops)
    s.boxes("Rail", [((9, 0.14, 0.3), (0, 0.07, z)) for z in (-1.0, 1.0)], rgb(150, 150, 165), bevel=0.02, **METAL)
    for x, colour, name in ((-3.0, rgb(236, 96, 160), "Pink"), (1.0, rgb(70, 190, 210), "Cyan")):
        tyres = [s.loop("Tyre", [(x, 1.25 + 1.15 * math.sin(2 * math.pi * i / 24), z + 1.15 * math.cos(2 * math.pi * i / 24)) for i in range(24)], 0.13, TYRE) for z in (-1.8, 1.8)]
        kit.join("Tyres" + name, tyres)
        rear, seat, bracket, head, front = (x, 1.25, 1.8), (x, 2.9, 0.8), (x, 1.2, 0.1), (x, 3.0, -1.1), (x, 1.25, -1.8)
        # One straight tube per bar: a tube round a sharp corner folds into itself (gate A17).
        bars = ((rear, seat), (seat, bracket), (bracket, rear), (seat, head), (head, bracket), (head, front))
        frame = [s.tube("Frame", [a, b], 0.09, colour) for a, b in bars]
        kit.join("Frame" + name, frame)
        s.boxes("Seat" + name, [((0.4, 0.18, 0.9), (x, 3.05, 0.85))], DARK, bevel=0.06)
        s.boxes("Bars" + name, [((1.4, 0.12, 0.12), (x, 3.45, -1.2))], DARK, bevel=0.02)
        s.boxes("Stem" + name, [((0.12, 0.5, 0.12), (x, 3.2, -1.15))], DARK, bevel=0)
    street.street_bin(_Shifted(s, (6.5, 0, 0)))


class _Shifted:
    """Builds another model's parts moved by `offset` (Roblox numbers)."""

    def __init__(self, space, offset):
        self.space, self.offset = space, offset

    def _o(self, p):
        return (p[0] + self.offset[0], p[1] + self.offset[1], p[2] + self.offset[2])

    def boxes(self, name, specs, colour, **options):
        return self.space.boxes("Bin" + name, [(sp[0], self._o(sp[1])) + tuple(sp[2:]) for sp in specs], colour, **options)

    def lathe(self, name, profile, at, colour, **options):
        return self.space.lathe("Bin" + name, profile, self._o(at), colour, **options)


# --- hedges and string lights ------------------------------------------------------------------------------


def plaza_hedge(s):
    """A low hedge 24 long (x), 1.6 wide and about 2.5 tall, with a few flowers. Blockout: a solid box
    24 x 2.4 x 1.6."""
    s.boxes("Base", [((24, 1.7, 1.5), (0, 0.85, 0))], LEAF_DARK, bevel=0.3, segments=1, roughness=0.9)
    tops = [((1.25, 0.8, 0.9), (-11 + i * 2.0, 1.75, 0.08 * (1 if i % 2 else -1))) for i in range(12)]
    s.balls("Leaves", tops, LEAF, subdivisions=1, flat=True, roughness=0.85)
    s.balls("Flowers", [((0.22, 0.18, 0.22), (x, 2.5, z)) for x, z in ((-9.2, -0.3), (-3.1, 0.35), (2.9, -0.35), (8.8, 0.3))], rgb(240, 110, 180), subdivisions=1)


def plaza_festoon(s):
    """String lights over the plaza, in plaza numbers (pivot at the fountain): a slim pole in front of each plot,
    strung to the lamps of the gaps on either side, except over the leaderboard's gap."""
    poles = []
    for index in range(1, SLOTS + 1):
        p = polar(POLE_RADIUS, plot_angle(index) + POLE_SHIFT / POLE_RADIUS)
        poles.append(s.lathe("Pole", [(0.5, 0), (0.5, 0.3), (0.25, 0.6), (0.17, 11.8), (0.3, 12.0), (0.3, 12.3), (0.001, 12.4)], p, rgb(56, 54, 66), steps=10, **METAL))
    kit.join("Poles", poles)
    wires, bulbs = [], []
    for index in range(1, SLOTS + 1):
        a = polar(POLE_RADIUS, plot_angle(index) + POLE_SHIFT / POLE_RADIUS, 11.7)
        for gap in (index - 1 if index > 1 else SLOTS, index):
            if gap == SKIP_GAP:
                continue
            b = polar(LAMP_RADIUS, gap_angle(gap), 13.1)
            span = math.dist(a, b)
            sag = 0.05 * span

            def at(t):
                return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t - 4 * sag * t * (1 - t), a[2] + (b[2] - a[2]) * t)

            wires.append(s.tube("Wire", [at(k / 20) for k in range(21)], 0.045, DARK))
            count = round(span / 2.2)
            bulbs += [((0.26, 0.34, 0.26), (at(k / count)[0], at(k / count)[1] - 0.25, at(k / count)[2])) for k in range(1, count)]
    kit.join("Wires", wires)
    s.boxes("GlowBulbs", bulbs, WARM_GLOW, bevel=0, glow=10)


# --- the road -----------------------------------------------------------------------------------------------


def plaza_road(s):
    """The ring road's curbs and markings, in plaza numbers: a dashed centre line, three zebra crossings in the
    gaps that have them, and a stop line before each crossing in both lanes."""
    centre = (ROAD_INNER + ROAD_OUTER) / 2
    for name, radius in (("CurbInner", ROAD_INNER), ("CurbOuter", ROAD_OUTER)):
        s.loop(name, [(math.sin(2 * math.pi * i / 128) * radius, 0.12, math.cos(2 * math.pi * i / 128) * radius) for i in range(128)], 0.3, STONE_DARK, roughness=0.8)
    crossings = [gap_angle(g) for g in CROSSINGS]
    y = ROAD_TOP + 0.02
    dashes = []
    for i in range(90):
        a = 2 * math.pi * (i + 0.5) / 90
        if any(abs(math.atan2(math.sin(a - c), math.cos(a - c))) < 14 / centre for c in crossings):
            continue
        dashes.append(((0.5, 0.04, 5.0), polar(centre, a, y), (0, math.degrees(a) + 90, 0)))
    s.boxes("Dashes", dashes, WHITE, bevel=0)
    stripes = []
    for c in crossings:
        for k in range(-3, 4):
            a = c + k * 2.4 / centre
            stripes.append(((1.3, 0.04, ROAD_OUTER - ROAD_INNER - 3), polar(centre, a, y), (0, math.degrees(a), 0)))
        inner, outer = ROAD_INNER + 6, ROAD_OUTER - 6
        stripes.append(((0.7, 0.04, 10), polar(inner, c - 10.5 / inner, y), (0, math.degrees(c), 0)))
        stripes.append(((0.7, 0.04, 10), polar(outer, c + 10.5 / outer, y), (0, math.degrees(c), 0)))
    s.boxes("Stripes", stripes, WHITE, bevel=0)


def plaza_traffic_light(s):
    """A traffic light: a post at the pivot, an arm along -x over the lane and a signal head facing -z, red."""
    s.lathe("Post", [(0.6, 0), (0.6, 0.3), (0.3, 0.6), (0.22, 10.2), (0.3, 10.4), (0.001, 10.5)], (0, 0, 0), rgb(40, 40, 50), steps=10, **METAL)
    s.tube("Arm", [(0, 9.8, 0), (-3.5, 9.9, 0), (-7.2, 9.9, 0)], 0.14, rgb(40, 40, 50), **METAL)
    s.boxes("Hanger", [((0.16, 0.6, 0.16), (-6.4, 9.5, 0))], rgb(40, 40, 50), bevel=0)
    s.boxes("Head", [((1.3, 3.6, 1.0), (-6.4, 7.4, 0))], rgb(30, 30, 38), bevel=0.15, segments=2)
    s.boxes("Visors", [((1.1, 0.12, 0.6), (-6.4, y + 0.55, -0.75)) for y in (8.55, 7.4, 6.25)], rgb(30, 30, 38), bevel=0.02)
    s.lathe("GlowRed", [(0.001, 0), (0.42, 0), (0.42, 0.08), (0.001, 0.08)], (-6.4, 8.55, -0.5), rgb(220, 30, 30), facing="-Y", steps=14, glow=10)
    s.lathe("LensAmber", [(0.001, 0), (0.42, 0), (0.42, 0.08), (0.001, 0.08)], (-6.4, 7.4, -0.5), rgb(110, 80, 20), facing="-Y", steps=14)
    s.lathe("LensGreen", [(0.001, 0), (0.42, 0), (0.42, 0.08), (0.001, 0.08)], (-6.4, 6.25, -0.5), rgb(20, 80, 40), facing="-Y", steps=14)
    s.boxes("Button", [((0.5, 0.8, 0.4), (0, 3.6, -0.35))], rgb(220, 190, 40), bevel=0.06)


def _car(s, body, taxi=False):
    """A small rounded car 5.6 wide and 10.6 long, its nose to -z. Blockout: a solid box 5.6 x 4.6 x 10.6."""
    s.boxes("Body", [((5.6, 1.9, 10.4), (0, 1.95, 0)), ((4.8, 1.7, 5.4), (0, 3.65, 0.5))], body, bevel=0.5, segments=2, roughness=0.35)
    s.boxes("Windows__Glass", [((4.3, 1.2, 0.1), (0, 3.7, -2.2), (-28, 0, 0)), ((4.3, 1.1, 0.1), (0, 3.7, 3.2), (24, 0, 0))] + [((0.1, 1.05, 4.4), (x, 3.75, 0.5)) for x in (-2.42, 2.42)], GLASS, bevel=0.02, roughness=0.15)
    s.boxes("Bumpers", [((5.8, 0.5, 0.4), (0, 1.25, z)) for z in (-5.25, 5.25)], CHROME, bevel=0.1, **METAL)
    s.boxes("GlowHeadlights", [((1.0, 0.5, 0.1), (x, 2.35, -5.22)) for x in (-1.9, 1.9)], LIGHT_HEAD, bevel=0.02, glow=10)
    s.boxes("GlowTaillights", [((1.0, 0.45, 0.1), (x, 2.35, 5.22)) for x in (-1.9, 1.9)], TAIL_RED, bevel=0.02, glow=8)
    wheels = [s.lathe("Wheel", [(0.001, -0.4), (1.0, -0.4), (1.0, 0.4), (0.001, 0.4)], (x, 1.0, z), TYRE, facing="X", steps=14) for x in (-2.55, 2.55) for z in (-3.3, 3.3)]
    kit.join("Wheels", wheels)
    if taxi:
        s.boxes("Checks", [((5.66, 0.35, 0.7), (0, 2.55, -3.5 + k * 1.4)) for k in range(6)], DARK, bevel=0)
        s.boxes("GlowRoofSign", [((2.2, 0.7, 0.9), (0, 4.85, 0.5))], rgb(220, 170, 50), bevel=0.15, glow=6)
        s.text("SignWord", "TAXI", 0.45, (0, 4.85, 0.03), DARK)


def plaza_taxi(s):
    _car(s, rgb(245, 190, 40), taxi=True)


def plaza_car_pink(s):
    _car(s, rgb(235, 90, 170))


def plaza_car_cyan(s):
    _car(s, rgb(70, 200, 220))


# --- the skyline --------------------------------------------------------------------------------------------

BOARD_W, BOARD_H = 22, 13


def _board(s):
    """An LED board on a tower's face: the pivot is the bottom centre of its back, the screen faces -z."""
    s.boxes("Frame", [((BOARD_W + 1.2, BOARD_H + 1.2, 0.8), (0, BOARD_H / 2 + 0.6, -0.4))], rgb(22, 22, 34), bevel=0.2)
    s.boxes("GlowScreen", [((BOARD_W, BOARD_H, 0.1), (0, BOARD_H / 2 + 0.6, -0.85))], SCREEN_GLOW, bevel=0, glow=3)
    hw, top, bottom = BOARD_W / 2 + 0.35, BOARD_H + 0.95, 0.25
    edge = [((BOARD_W + 0.9, 0.3, 0.3), (0, y, -0.9)) for y in (top, bottom)] + [((0.3, BOARD_H + 0.7, 0.3), (x, BOARD_H / 2 + 0.6, -0.9)) for x in (-hw, hw)]
    s.boxes("GlowEdge", edge, PINK_GLOW, bevel=0.03, glow=10)


def plaza_led_dj(s):
    """A board with a DJ's silhouette, one arm up and headphones on, between glowing EQ bars."""
    _board(s)
    k = 1.15
    body = [(-3.2, 0), (3.2, 0), (3.0, 3.2), (2.4, 4.4), (1.0, 4.9), (-1.2, 4.9), (-2.0, 4.8), (-3.0, 6.5), (-3.6, 8.6), (-4.2, 8.5), (-3.8, 6.2), (-2.9, 4.4), (-3.0, 3.2)]
    s.slab("Figure", [(x * k, y * k) for x, y in body], 0.06, (0, 1.6, -0.93), SILHOUETTE)
    s.slab("Head", [(x * k, y * k) for x, y in _circle(1.2, 16)], 0.06, (0, 1.6 + 6.3 * k, -0.93), SILHOUETTE)
    arc = [(-math.cos(math.pi * i / 12) * 1.5 * k, 1.6 + (6.3 + math.sin(math.pi * i / 12) * 1.5) * k, -0.98) for i in range(13)]
    s.tube("GlowPhones", arc, 0.16, CYAN_GLOW, glow=10)
    s.boxes("GlowCups", [((0.6, 1.2, 0.1), (x * k, 1.6 + 6.2 * k, -0.98)) for x in (-1.45, 1.45)], CYAN_GLOW, bevel=0.05, glow=10)
    s.boxes("Deck", [((9, 1.4, 0.1), (0, 1.3, -0.97))], SILHOUETTE, bevel=0)
    bars = []
    for side in (-1, 1):
        for j, h in enumerate((3.0, 5.5, 8.0, 4.5, 6.5)):
            bars.append(((0.9, h, 0.1), (side * (6.2 + j * 1.0), 1.2 + h / 2, -0.95)))
    s.boxes("GlowBars", bars, CYAN_GLOW, bevel=0, glow=10)


def plaza_led_crowd(s):
    """A board with a dancing crowd's silhouettes under pink stage beams."""
    _board(s)
    beams = []
    for x, lean in ((-6, 18), (0, 0), (6, -18)):
        top = (x, BOARD_H + 0.2)
        beams.append([(top[0] - 0.4, top[1]), (top[0] + 0.4, top[1]), (top[0] + 3.5 + lean * 0.25, 4.0), (top[0] - 3.5 + lean * 0.25, 4.0)])
    for i, outline in enumerate(beams):
        s.slab(f"GlowBeam{i}", outline, 0.04, (0, 0.6, -0.93), PINK_GLOW, glow=4)
    people = []
    for i, x in enumerate((-8.5, -5.2, -1.8, 1.6, 5.0, 8.4)):
        h = 3.6 + 0.6 * (i % 3)
        up = i % 2 == 0
        if up:  # the right arm raised: up its outer edge, over the hand and down its inner edge
            shape = [(-1.3, 0), (1.3, 0), (1.3, h - 0.6), (1.6, h + 2.3), (1.1, h + 2.4), (0.7, h), (-0.6, h), (-1.2, h - 0.4)]
        else:
            shape = [(-1.3, 0), (1.3, 0), (1.2, h - 0.4), (0.6, h), (-0.6, h), (-1.2, h - 0.4)]
        people.append((x, shape, h))
    for i, (x, shape, h) in enumerate(people):
        s.slab(f"Person{i}", shape, 0.06, (x, 1.0, -0.98), SILHOUETTE)
        s.slab(f"PersonHead{i}", _circle(0.75, 12), 0.06, (x, 1.0 + h + 0.7, -0.98), SILHOUETTE)


def plaza_globe(s):
    """A wire disco globe on a rooftop stand: glowing meridians and parallels, radius 7, centre 11 up."""
    s.lathe("Stand", [(2.6, 0), (2.6, 1.2), (1.6, 1.6), (0.5, 2.0), (0.4, 4.2), (0.001, 4.2)], (0, 0, 0), rgb(40, 40, 50), steps=16, **METAL)
    s.lathe("GlowBase", [(2.7, 0), (2.9, 0), (2.9, 0.2), (2.7, 0.2)], (0, 1.2, 0), CYAN_GLOW, steps=24, glow=8)
    r, cy = 7.0, 11.0
    rings = []
    for m in range(4):
        a = math.pi * m / 4
        rings.append([(math.cos(a) * r * math.cos(2 * math.pi * i / 40), cy + r * math.sin(2 * math.pi * i / 40), math.sin(a) * r * math.cos(2 * math.pi * i / 40)) for i in range(40)])
    for lat in (-60, -30, 0, 30, 60):
        rr, y = r * math.cos(math.radians(lat)), cy + r * math.sin(math.radians(lat))
        rings.append([(rr * math.cos(2 * math.pi * i / 40), y, rr * math.sin(2 * math.pi * i / 40)) for i in range(40)])
    made = [s.loop("Ring", ring, 0.18, rgb(120, 170, 230), glow=10) for ring in rings]
    kit.join("GlowWire", made)
    s.balls("GlowCore", [((1.2, 1.2, 1.2), (0, cy, 0))], PINK_GLOW, subdivisions=2, glow=8)


MODELS = {
    "plaza_taco_truck": ("plaza", plaza_taco_truck),
    "plaza_icecream_truck": ("plaza", plaza_icecream_truck),
    "plaza_popcorn": ("plaza", plaza_popcorn),
    "plaza_cafe_pink": ("plaza", plaza_cafe_pink),
    "plaza_cafe_cyan": ("plaza", plaza_cafe_cyan),
    "plaza_bikes": ("plaza", plaza_bikes),
    "plaza_hedge": ("plaza", plaza_hedge),
    "plaza_festoon": ("plaza", plaza_festoon),
    "plaza_road": ("plaza", plaza_road),
    "plaza_traffic_light": ("plaza", plaza_traffic_light),
    "plaza_taxi": ("plaza", plaza_taxi),
    "plaza_car_pink": ("plaza", plaza_car_pink),
    "plaza_car_cyan": ("plaza", plaza_car_cyan),
    "plaza_led_dj": ("plaza", plaza_led_dj),
    "plaza_led_crowd": ("plaza", plaza_led_crowd),
    "plaza_globe": ("plaza", plaza_globe),
}


# --- where World/PlazaLife puts them, for the review render ------------------------------------------------

CORNER_RADIUS = 50  # corners.radius
CORNERS = {2: "popcorn", 3: "taco", 4: "cafe", 5: "icecream", 6: "bikes"}  # corners.groups
CARS = ((2, "inner", plaza_taxi), (2, "outer", plaza_car_pink), (4, "inner", plaza_car_cyan), (6, "outer", plaza_taxi))
HEDGES = [((x * 35, 0.5, z), 90) for x in (-1, 1) for z in (-2, 22)] + [((x, 0.5, 35), 0) for x in (-24, 0, 24)]


def _turned(local, yaw):
    """A plot-space point turned by yaw degrees about the up axis (Roblox CFrame.Angles(0, yaw, 0))."""
    c, d = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
    return (c * local[0] + d * local[2], local[1], -d * local[0] + c * local[2])


def layout():
    """(build, (x, y, z), yaw) for every placed model; yaw in degrees, the front (-z) turned like CFrame.Angles."""
    placed = [(plaza_festoon, (0, 0, 0), 0), (plaza_road, (0, 0, 0), 0)]
    for gap, group in CORNERS.items():
        a = gap_angle(gap)
        yaw = math.degrees(a)  # the front faces the fountain
        if group == "cafe":
            for (r, da), build in zip(((46, -0.17), (46, 0.17), (57, 0.0)), (plaza_cafe_pink, plaza_cafe_cyan, plaza_cafe_pink)):
                placed.append((build, polar(r, a + da), yaw + 20))
        else:
            build = {"popcorn": plaza_popcorn, "taco": plaza_taco_truck, "icecream": plaza_icecream_truck, "bikes": plaza_bikes}[group]
            placed.append((build, polar(CORNER_RADIUS, a), yaw))
    for index in range(1, SLOTS + 1):
        a = plot_angle(index)
        origin = polar(110, a)
        for local, turn in HEDGES:
            p = _turned(local, math.degrees(a))
            placed.append((plaza_hedge, (origin[0] + p[0], p[1], origin[2] + p[2]), math.degrees(a) + turn))
    for gap in CROSSINGS:
        a = gap_angle(gap)
        placed.append((plaza_traffic_light, polar(157, a - 10 / 157), math.degrees(a) + 90))
        placed.append((plaza_traffic_light, polar(187, a + 10 / 187), math.degrees(a) - 90))
    for gap, lane, build in CARS:
        a = gap_angle(gap)
        if lane == "inner":
            placed.append((build, polar(166, a - 15 / 166), math.degrees(a) - 90))
        else:
            placed.append((build, polar(178, a + 15 / 178), math.degrees(a) + 90))
    return placed

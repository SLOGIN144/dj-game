"""The four rare looks (docs/superpowers/plans/2026-11-17-guests-who-stay-7-looks.md): one standout piece each, and
a ring of three music notes."""


def _notes(lib, rarity):
    tier = lib.TIERS[rarity]
    lib.orbit(lib.note_mesh(lib.rgb(*tier["glow"]), grow=2.0), "notesGlow", 3, 2.2, 3.2, 1.2, spin=2.0, bob=0.15)


def promoter(lib, rarity):
    """The standout piece: a sharp blazer (navy, satin lapels, white shirt, blue tie) with a glowing pocket square."""
    S, rgb = lib.S, lib.rgb
    ux, uy, uz = lib.pos("UpperTorso")
    sx, sy, sz = lib.size("UpperTorso")
    front = uz - sz / 2 - 0.1  # the blazer's front face (Roblox -z is the front of the guest)
    navy, satin, white, blue = rgb(34, 44, 104), rgb(76, 98, 196), rgb(238, 238, 248), rgb(80, 160, 255)
    # The hem stops above the waist and the sleeves well above the elbow: the pieces are rigid, and the fit check
    # sits the shortest guest down and bends every arm.
    top, bottom = uy + sy / 2 + 0.02, uy - sy / 2 + 0.12
    body = S.boxes("tmp_body", [((sx + 0.06, top - bottom, sz + 0.2), (ux, (top + bottom) / 2, uz))], navy, bevel=0.1, segments=2)
    lib.costume(body, "BodyFrontAttachment", "blazer", symmetric=True)
    # Satin lapels: two slanted bars making a V, in front of the blazer (left lapel on the guest's left, -x).
    lapels = S.boxes(
        "tmp_lapels",
        [
            ((0.3, sy * 0.78, 0.1), (ux - 0.4, uy + 0.12, front - 0.05), (0, 0, 18)),
            ((0.3, sy * 0.78, 0.1), (ux + 0.4, uy + 0.12, front - 0.05), (0, 0, -18)),
        ],
        satin,
        bevel=0.04,
    )
    lib.costume(lapels, "BodyFrontAttachment", "lapels", symmetric=True)
    # The shirt's V and the tie, flat cut-outs in the opening between the lapels.
    shirt = S.slab("tmp_shirt", [(-0.5, 0.62), (0.5, 0.62), (0.0, -0.62)], 0.05, (ux, uy + 0.16, front + 0.0), white)
    lib.costume(shirt, "BodyFrontAttachment", "shirt", symmetric=True)
    tie = S.slab("tmp_tie", [(-0.1, 0.55), (0.1, 0.55), (0.15, -0.25), (0.0, -0.62), (-0.15, -0.25)], 0.05, (ux, uy + 0.12, front - 0.05), blue)
    lib.costume(tie, "BodyFrontAttachment", "tie", symmetric=True)
    # Short sleeves with a big shoulder pad: a cap on the top of each upper arm, well clear of the elbow, widened
    # outward only (the inner side must stay clear of the head when the arm goes up).
    for side, socket in ((1, "LeftShoulderAttachment"), (-1, "RightShoulderAttachment")):
        part = "LeftUpperArm" if side == 1 else "RightUpperArm"
        ax, ay, az = lib.pos(part)
        wx, wy, wz = lib.size(part)
        out = 0.2  # extra width on the outer side (raised arms swing it towards the head: more fails the fit check)
        sleeve = S.boxes("tmp_sleeve" + str(side), [((wx + 0.1 + out, 0.46, wz + 0.16), (ax + side * (-out / 2), ay + wy / 2 + 0.05 - 0.23, az))], navy, bevel=0.1, segments=2)
        lib.costume(sleeve, socket, "sleeve" + ("L" if side == 1 else "R"))
    # A glowing pocket square on the guest's left breast (-x), a diamond on the lapel's outside.
    square = S.boxes("tmp_square", [((0.26, 0.26, 0.05), (ux - 0.66, uy - 0.12, front - 0.02), (0, 0, 45))], rgb(*lib.TIERS[rarity]["glow"]), bevel=0.02, glow=lib.GLOW)
    lib.costume(square, "BodyFrontAttachment", "pocketGlow")
    _notes(lib, rarity)


def dancer(lib, rarity):
    """The standout piece: a shiny silver sequin vest with a V neck, glowing sequins and a glowing collar frame."""
    S, rgb = lib.S, lib.rgb
    ux, uy, uz = lib.pos("UpperTorso")
    sx, sy, sz = lib.size("UpperTorso")
    silver, glow = rgb(196, 202, 218), rgb(*lib.TIERS[rarity]["glow"])
    front, back = uz - sz / 2, uz + sz / 2
    top, bottom = uy + sy / 2 - 0.05, uy - sy / 2 + 0.3  # a cropped vest: hem above the waist, straps below the neck
    height, centre = top - bottom, (top + bottom) / 2
    half = sx / 2 - 0.03  # no wider than the torso: arms swing past it
    # The front panel is a flat cut-out with a V-shaped neckline; the back and the two side strips are boxes.
    v_front = S.slab(
        "tmp_vfront",
        [(-half, height / 2), (-0.4, height / 2), (0.0, -0.05), (0.4, height / 2), (half, height / 2), (half, -height / 2), (-half, -height / 2)],
        0.12,
        (ux, centre, front - 0.06),
        silver,
        metallic=0.8,
    )
    rest = S.boxes(
        "tmp_vrest",
        [
            ((2 * half, height, 0.12), (ux, centre, back + 0.06)),
            ((0.1, height, sz + 0.12), (ux - half + 0.05, centre, uz)),
            ((0.1, height, sz + 0.12), (ux + half - 0.05, centre, uz)),
        ],
        silver,
        bevel=0.04,
        metallic=0.8,
    )
    lib.costume(lib.kit.join("tmp_vest", [v_front, rest]), "BodyFrontAttachment", "vest", symmetric=True)
    # Three rows of glowing sequins on the front below the neckline (small diamonds, one object).
    dots = []
    for row, xs in enumerate(((-0.8, -0.4, 0.0, 0.4, 0.8), (-0.6, -0.2, 0.2, 0.6), (-0.75, 0.75))):
        for x in xs:
            dots.append(((0.2, 0.2, 0.04), (ux + x, bottom + 0.22 + 0.3 * row, front - 0.15), (0, 0, 45)))
    lib.costume(S.boxes("tmp_sequins", dots, glow, bevel=0, glow=lib.GLOW), "BodyFrontAttachment", "sequinsGlow", symmetric=True)
    # A glowing frame round the base of the head, lying on the shoulders.
    ring_y, ow, od, t = uy + sy / 2 + 0.04, 0.94, 0.66, 0.1
    collar = S.boxes(
        "tmp_collar",
        [
            ((2 * ow, 0.08, t), (ux, ring_y, uz - od + t / 2)),
            ((2 * ow, 0.08, t), (ux, ring_y, uz + od - t / 2)),
            ((t, 0.08, 2 * od - 2 * t), (ux - ow + t / 2, ring_y, uz)),
            ((t, 0.08, 2 * od - 2 * t), (ux + ow - t / 2, ring_y, uz)),
        ],
        glow,
        bevel=0.015,
        glow=lib.GLOW,
    )
    lib.costume(collar, "NeckAttachment", "collarGlow", symmetric=True)
    _notes(lib, rarity)


def skater(lib, rarity):
    """The standout piece: a bright backwards cap (the brim at the back) with a glowing racing stripe over the crown.
    The R15 head is a box, so the crown is stacked rounded boxes that enclose it: a round dome pokes out of its
    faces and its corners poke through the dome."""
    S, rgb = lib.S, lib.rgb
    hx, hy, hz = lib.socket("HatAttachment")  # the top of the head
    hw, _, hd = lib.size("Head")
    glow = rgb(*lib.TIERS[rarity]["glow"])
    orange = rgb(238, 118, 40)
    band_w, band_d = hw + 0.12, hd + 0.12
    lift = 0.05  # how far the cap's top ledge stands over the top of the head
    crown = S.boxes(
        "tmp_crown",
        [
            ((band_w, 0.3, band_d), (hx, hy - 0.1, hz)),  # the band round the top of the head
            ((band_w - 0.12, 0.36, band_d - 0.12), (hx, hy + lift + 0.18, hz)),  # the crown
            ((band_w - 0.36, 0.14, band_d - 0.36), (hx, hy + lift + 0.43, hz)),  # the top
        ],
        orange,
        bevel=0.09,
        segments=2,
        roughness=0.5,
    )
    # The brim at the back (+z): a shallow arc of three flat boxes, tipped slightly down.
    back = hz + band_d / 2
    brim = S.boxes(
        "tmp_brim",
        [
            ((0.76, 0.06, 0.8), (hx, hy - 0.2, back + 0.36), (-8, 0, 0)),
            ((0.42, 0.06, 0.46), (hx - 0.44, hy - 0.2, back + 0.15), (-8, 28, 0)),
            ((0.42, 0.06, 0.46), (hx + 0.44, hy - 0.2, back + 0.15), (-8, -28, 0)),
        ],
        orange,
        bevel=0.02,
        roughness=0.5,
    )
    lib.costume(lib.kit.join("tmp_cap", [crown, brim]), "HatAttachment", "cap")
    # A racing stripe over the cap from the front to the back, following its steps a hair above the surface.
    front, rear = hz - band_d / 2 - 0.04, hz + band_d / 2 + 0.04
    front2, rear2 = hz - (band_d - 0.12) / 2 - 0.04, hz + (band_d - 0.12) / 2 + 0.04
    path = [
        (hx, hy - 0.2, front),
        (hx, hy + 0.04, front),
        (hx, hy + lift + 0.25, front2),
        (hx, hy + lift + 0.52, hz - (band_d - 0.36) / 2),
        (hx, hy + lift + 0.52, hz + (band_d - 0.36) / 2),
        (hx, hy + lift + 0.25, rear2),
        (hx, hy + 0.04, rear),
        (hx, hy - 0.2, rear),
    ]
    stripe = S.tube("tmp_stripe", path, 0.04, glow, corner=0.12, smooth=3, profile=lib.kit.lc.circle(4), glow=lib.GLOW)
    lib.costume(stripe, "HatAttachment", "stripeGlow", symmetric=True)
    _notes(lib, rarity)


def influencer(lib, rarity):
    """The standout piece: big round sunglasses, dark frames and glowing lenses (a close-up render shows the face)."""
    S, kit, rgb = lib.S, lib.kit, lib.rgb
    fx, fy, fz = lib.socket("FaceFrontAttachment")
    glow = rgb(*lib.TIERS[rarity]["glow"])
    black = rgb(26, 26, 36)
    eye_y, lens_x, lens_r, z = fy + 0.1, 0.37, 0.33, fz - 0.04
    rings = [kit.ring(f"tmp_ring{i}", lens_r + 0.03, 0.04, S.at((fx + x, eye_y, z)), black, steps=20, roughness=0.3) for i, x in enumerate((-lens_x, lens_x))]
    parts = rings + [
        S.boxes(
            "tmp_arms",
            [
                ((2 * lens_x - 2 * lens_r + 0.1, 0.07, 0.07), (fx, eye_y + 0.06, z)),
                ((0.06, 0.06, 0.55), (fx - 0.6, eye_y + 0.02, z + 0.27)),
                ((0.06, 0.06, 0.55), (fx + 0.6, eye_y + 0.02, z + 0.27)),
            ],
            black,
            bevel=0.015,
            roughness=0.3,
        )
    ]
    lib.costume(kit.join("tmp_frames", parts), "FaceFrontAttachment", "frames", symmetric=True)
    lenses = [S.lathe(f"tmp_lens{i}", [(0.001, 0.0), (lens_r, 0.0), (lens_r, 0.035), (0.001, 0.035)], (fx + x, eye_y, z - 0.01), glow, facing="-Y", steps=18, glow=lib.GLOW) for i, x in enumerate((-lens_x, lens_x))]
    lib.costume(kit.join("tmp_lenses", lenses), "FaceFrontAttachment", "lensesGlow", symmetric=True)
    _notes(lib, rarity)


LOOKS = {"promoter": promoter, "dancer": dancer, "skater": skater, "influencer": influencer}

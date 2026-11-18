"""The four rare looks (docs/superpowers/plans/2026-11-17-guests-who-stay-7-looks.md): one standout piece each, and
a ring of three music notes."""


def _notes(lib, rarity):
    tier = lib.TIERS[rarity]
    lib.orbit(lib.note_mesh(lib.rgb(*tier["glow"])), "notesGlow", 3, 2.2, 3.2, 1.2, spin=2.0, bob=0.15)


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
    # Short sleeves with a shoulder pad: a cap on the top of each upper arm, well clear of the elbow.
    for side, socket in ((1, "LeftShoulderAttachment"), (-1, "RightShoulderAttachment")):
        part = "LeftUpperArm" if side == 1 else "RightUpperArm"
        ax, ay, az = lib.pos(part)
        wx, wy, wz = lib.size(part)
        sleeve = S.boxes("tmp_sleeve" + str(side), [((wx + 0.1, 0.42, wz + 0.16), (ax, ay + wy / 2 + 0.03 - 0.21, az))], navy, bevel=0.1, segments=2)
        lib.costume(sleeve, socket, "sleeve" + ("L" if side == 1 else "R"))
    # A glowing pocket square on the guest's left breast (-x), a diamond on the lapel's outside.
    square = S.boxes("tmp_square", [((0.26, 0.26, 0.05), (ux - 0.66, uy - 0.12, front - 0.02), (0, 0, 45))], rgb(*lib.TIERS[rarity]["glow"]), bevel=0.02, glow=1.0)
    lib.costume(square, "BodyFrontAttachment", "pocketGlow")
    _notes(lib, rarity)


LOOKS = {"promoter": promoter}

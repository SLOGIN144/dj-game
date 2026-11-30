# Promoter: build notes (2026-11-30)

Built one to one from `docs/concept/guests/promoter.webp` as hard, bevelled 3D pieces (no voxels). Code:
`tools/models/guests/promoter.py`; outputs `art/models/guests/promoter.glb` and `.json`. Not uploaded, not in Studio.

```
promoter (rare, 1.0x, budget 2000 triangles): draws 1,840
Pieces (one per colour, 18):
  HairAttachment: hair (brown)                         FaceFrontAttachment: frames (black), lenses (navy)
  BodyFrontAttachment: blazer (blue), trimGlow (lapel edging + pocket square), shirt (white, with collar wings),
                       tie (cyan), lanyard (black), star (gold)
  BodyBackAttachment: collar (grey-blue band across the back of the neck)
  Left/RightShoulderAttachment: sleeve (blue), cuffGlow (the glowing stripe)
  Left/RightFootAttachment: shoe (black, with the trouser cuff over the ankle), soleGlow
Orbit (3 meshes, 4 drawn): O_beamNoteGlow x2 (radius 2.2, height 5.0), O_noteGlow x1 (radius 2.4, height 2.9),
  O_swooshGlow x1: the glowing ring, built tilted in its own mesh, OrbitRadius 0, height 3.9, spin 0.8.
Keep: the picture's palette, the lapel edging, the star on the lanyard, the glowing cuffs and soles.
Simplify: the sleeve stops at the middle of the upper arm (see below); hair is blades on a cap, not one sculpted lock.
```

## What the game side must do (plan 3, `buildRole` and `GuestOrbits`; not done here)

- **Hair and sunglasses are costume pieces.** A guest look already has its own hair (and sometimes a face accessory)
  from its `HumanoidDescription`. When a role's costume has a piece on `HairAttachment` (or `FaceFrontAttachment`),
  `buildRole` must leave the look's own hair (face accessory) off, or the guest wears two.
- **The trousers are black in the picture.** They are the look's own pants, not a costume piece (rigid legs cannot
  bend at the knee). The promoter's look needs black trousers in its data if they should match.
- **The smile** is the head's own face.
- **The ring is an orbit mesh with `OrbitRadius = 0`**, one copy, centred at `OrbitHeight`. Its tilt is in the mesh
  (the sheet's staging, `lib.place_orbits`, applies `OrbitTilt` to where a copy is put, not to the mesh; plan 3 should
  confirm the game does the same). Please check `GuestView.lowRing` and `GuestOrbits` accept radius 0.
- Two kinds of note (two meshes, 2 + 1 copies) instead of 3 copies of one.

## Where it differs from the picture, and why

- **Sleeves are shorter.** The picture's sleeve ends at the elbow. A rigid sleeve below about 3.7 studs (the middle
  of the upper arm) cuts through the forearm when the elbow bends (`lib.fit_check`, pose `elbows`). Sleeves to the
  elbow need deformable clothing, not accessories.
- **Shapes are chunkier than the picture's soft ones** (no gradients, no painted highlights: one colour per piece).
- **Glow** is Neon in the game; the review sheet adds its own bloom (`lib.bloom`) to show roughly that.

## Fit exceptions the look accepts (`lib.fit_accept`, each printed by the check)

With the arms straight up the bare R15 upper arm already sinks about 0.4 studs into its own head box, and the
sleeves sit on that arm: `sleeve` and `cuffGlow` into the Head. The blazer's shoulder is the same blue as the sleeve
that covers the arm there, so nothing shows through: `blazer` into the upper arms. Checked on
`art/review/guests/promoter_pose_arms_out_up.png`. The thresholds (`FIT_SLACK`, `FIT_AREA`) are unchanged.

## Traps found (docs/traps.md was not touched: outside this session's folders; please add)

1. `bmesh.ops.recalc_face_normals` turns a single closed shell that is away from the origin inside out (gate A3:
   negative signed volume). Orient each shell by its signed volume (`promoter._orient`).
2. A concave n-gon prism (a pocket square with notches, a lapel with a dent) fails gate A17 (self-intersecting
   faces) even when its outline is simple: build it from convex pieces.
3. A glow ring that is wider than the sleeve it sits on cuts into the forearm in the elbow pose: make the stripe
   exactly the sleeve's width.
4. As the sheet stages it, `OrbitTilt` moves a copy's position and does not tilt the mesh: a tilted ring has to be
   built tilted (unconfirmed for the game's `GuestOrbits`).

## Rebuild and compare

```
"C:/Program Files/Blender Foundation/Blender 5.2/blender.exe" -b --factory-startup --python tools/models/guests/build_guests.py -- promoter
py -I tools/models/guests/compare_reference.py promoter     # art/review/guests/promoter_vs_reference.png
```

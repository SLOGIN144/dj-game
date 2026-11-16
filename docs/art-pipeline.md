# Art pipeline: from blockout to real models

Everything in the world is built from code at server start: plain parts called blockouts. They
fix sizes and positions, so gameplay works now. Real art replaces them one model at a time, with
no code changes.

## The model sheets

Every model the game needs has a card on the Claude Design canvas:
**https://claude.ai/artifact/VjmvYsj7Rbrkyvphc6WshY**

The boards are Street, Dorm, House party, Club, Ibiza and Characters. Each card gives:

- the model's **id** (the name to give it in Studio);
- its **size in studs** and where its **pivot** goes;
- its colours and materials;
- a prompt for an image or 3D generator.

The concept images in `docs/concept/` set the mood. The cards set the sizes.

## Where imported models go

Put models in **ServerStorage › Art › <folder>**, each named after what it replaces:

| Folder | Model name | Replaces | Pivot at |
| --- | --- | --- | --- |
| `dorm`, `house`, `club`, `ibiza` | an item id, e.g. `club_bar` | that item's blockout parts | the bottom centre of the item's blockout box |
| `dorm`, `house`, `club`, `ibiza` | `Shell` | the location's room (walls, floor, fixed decor) | the location's origin: the plot's centre, or for Ibiza the venue's origin |
| a floor id, e.g. `frat` | an item id, or `Shell` | that floor's item, or its room | the item's blockout anchor; the room's origin |
| `plaza` | `plaza_<prop>` | that plaza prop | its bottom centre |
| `tower` | `shell_<floor>` | that floor's outside on the tower | the bottom centre of the floor's footprint |
| `street` | a prop id: `street_tree`, `street_bench`, `street_bin`, `street_billboard`, `street_gate`, `street_jet` | that street prop | as the prop's card says |
| `street` | `building_<stage>`: `building_free`, `building_dorm`, `building_house`, `building_club`, `building_ibiza` | the plot's building at that stage | the bottom centre of its front face |

The server copies the model, anchors it and strips any scripts. `World/Art.luau` does this, and
`Shared/Util/Bounds.luau` works out the blockout box.

## Building a model in Blender (the default, Filip 2026-11-06)

Furniture, props and buildings are built by Python scripts in Blender, following the
`fwjelaa-blender-modeling` skill. `tools/models/kit.py` holds the shared pieces, `dorm.py` and `street.py`
the models, in the same numbers as their blockouts. `build.py` writes `art/models/<id>.glb` and review
renders to `art/review/`; add model ids after `--` to build only those.

```bash
"/c/Program Files/Blender Foundation/Blender 5.2/blender.exe" -b --factory-startup --python tools/models/build.py
```

- 1 unit = 1 stud, the model built around its pivot, the front towards -z in Roblox numbers.
- One object per colour or material. Names set the part up in Studio: `Glow` anywhere in the name is Neon, `Glow_<role>...`
  also gets that `LightRole`, `<name>__<Material>` gets that material, and `Wall...` keeps its collision.
- A model isn't done until the script prints `ALL PASSED` and the renders have been looked at.
- Two parts must not share the same faces: a leg inside a post shows as a flickering band.
- A `lathe` profile must not come back through itself, or the gate fails it (A17).
- A thick tube on a few points, or one with sharp corners, folds into itself (A17): pass `smooth=4`
  (Catmull-Rom resampling) or `corner=` (rounded corners) to `tube`/`loop`. Measured 2026-11-07 on the
  fountain's spray arcs and the bench's iron sides.
- Lettering (`text`) and flat cut-outs (`slab`, a crown) are real geometry; the font is turned into a
  mesh, so nothing ships but triangles. A blockout's text is dropped when its art arrives
  (`PartFactory.ghost`), so the art must carry its own words.
- `Solid...` meshes collide but the camera passes through them: big furniture a player bumps into,
  like the frat's pool table, arcade and fireplace. `Wall...` meshes collide and stop the camera.

### Floor 1 and the plaza (2026-11-07)

`tools/models/frat.py` holds the Frat Club's room (`frat_Shell.glb`, filed as `Shell` in the `frat`
folder) and its 10 items, after the reference picture Filip gave on 2026-11-07. `tools/models/plaza.py`
holds the plaza's props (folder `plaza`: `plaza_fountain`, `plaza_bench`, `plaza_lamp`, `plaza_bollard`,
`plaza_planter`, `plaza_palm`, `plaza_billboard`) and floor 1's outside on the tower (`shell_frat` in
`tower`). Build them and the two overview renders (`_frat_room`, `_plaza`) with:

```bash
"/c/Program Files/Blender Foundation/Blender 5.2/blender.exe" -b --factory-startup --python tools/models/build.py -- frat_Shell frat_booth frat_gear frat_speakers frat_lounge frat_lights frat_counter frat_dancefloor frat_propA frat_neon frat_register plaza_fountain plaza_bench plaza_lamp plaza_bollard plaza_planter plaza_palm plaza_billboard shell_frat _frat_room _plaza
```

Uploaded and installed in the place on 2026-11-07; their ids are in `art/models/assets.json`.

`tools/models/plaza_life.py` holds the plaza's dressing after Filip's references of 2026-11-07
(`docs/concept/grow-a-club/08-`, `09-plaza-ref-*`), placed by `World/PlazaLife` from `Config/PlotLayout.plaza`:
`plaza_taco_truck`, `plaza_icecream_truck`, `plaza_popcorn`, `plaza_cafe_pink`, `plaza_cafe_cyan`, `plaza_bikes`,
`plaza_hedge`, `plaza_festoon` and `plaza_road` (both in plaza numbers, pivot at the fountain),
`plaza_traffic_light`, `plaza_taxi`, `plaza_car_pink`, `plaza_car_cyan`, and for the skyline `plaza_led_dj`,
`plaza_led_crowd` and `plaza_globe`. `_plaza_life` renders the whole plaza to judge how full it reads. Built and
gated 2026-11-07, uploaded and installed in `grow a club` on 2026-11-08 (ids in `art/models/assets.json`).

### Floor 2, the Garage (2026-11-08)

`tools/models/garage.py` holds the Garage's room (`garage_Shell.glb`, filed as `Shell` in the `garage` folder) and
its 10 items, semi-realistic after Filip's reference `docs/concept/grow-a-club/10-garage-ref.webp`: cinder block
walls, red I-beams, a real sectional garage door with a warm gap under it, the workbench booth under a pegboard, a
pickup in its bay (`garage_propB`, the item is now called Old Pickup), tyre seats, oil-drum stools, a soda fridge
and a painted concrete dance floor. The reference is mirrored to fit FloorKit's slots (shelves and counter on -x,
lounge and pickup on +x). The anchors are worked out from FloorKit, not read from the game. `_garage_room` renders
the room, the booth and the door to `art/review/`. Uploaded and installed in `grow a club` on 2026-11-08; the room
is 26k triangles over four big meshes (one cinder block per box), the items 1-10k each.

```bash
"/c/Program Files/Blender Foundation/Blender 5.2/blender.exe" -b --factory-startup --python tools/models/build.py -- garage_Shell garage_booth garage_gear garage_speakers garage_lounge garage_lights garage_counter garage_dancefloor garage_propA garage_propB garage_disco _garage_room
```

The elevator (`tools/models/elevator.py`, folder `tower`) comes in pieces because the shaft grows with the
tower: `elevator_base`, `elevator_segment` (one per floor), `elevator_cap` and `elevator_cabin`.
World/Tower stacks them. Meshes named `...__Glass` are made see-through (0.6) by the installer.

## Importing the models into the game

Uploads are permanent assets owned by the game's owner. All 30 were uploaded on 2026-11-06; their ids are in `art/models/assets.json`.

To upload again, the game must be published, with `asset:read` and `asset:write` on and `art/models` in Assistant Settings > MCP Permissions. Then `open_cloud_invoke` POST `/assets/v1/assets` with `fileContent`, and poll `/assets/v1/operations/<id>`, a few at a time.

To get them into a place: `InsertService:LoadAsset(id)` in Edit, moving each result's inner model to the Workspace, then run `art/install.luau` (built by `tools/models/build.py`). Save the place: models live in the place file, so a copy from `rojo build` doesn't have them.

What a real import does, measured 2026-11-06: names and scale survive, each mesh sits in a `<name>_Node` model, a package link comes along, and **every colour is lost** (all parts arrive grey, Plastic), which is why the installer carries the colours. A mesh takes its Blender mesh's name, not the object's.

The game keeps the blockout's solid parts, lights and text invisibly under the art (`PartFactory.ghost`, `Art.hideBlockout`), so routes and the MapCheck stay the same. Only `Wall...` meshes collide, because the camera only stops at solid parts.

Dorm and street are done, except the plot buildings for the later stages (`building_house`, `building_club`, `building_ibiza`), which stay blockouts.

Neon with the night bloom turns bright colours white, so glowing parts need a much darker colour than they should end up looking: warm windows are 190, 120, 55. A colour can change without a new upload: run the installer's colours again, or set them in ServerStorage > Art.

## Generating a model through the Studio MCP

Use this for organic shapes and quick tries; the vault's reasons against it for hard surfaces are wrong proportions and a style that drifts from model to model.

`generate_mesh` makes a textured mesh from a prompt, with no setup and no keys. It publishes the model to Filip's Roblox account and drops it in the Workspace. To use one:

1. Prompt: stylized, smooth rounded edges, simple shapes, and always "no logo, no text, no brand markings". Name the parts that must glow (`partNames`), so they can carry a `LightRole`. Cap `maxTriangles` at 8000.
2. The front comes out facing −Z, which is what the game expects. Check it from both sides.
3. `ScaleTo` the blockout's size, set `WorldPivot` to the bottom centre, name the model after the item and put it in ServerStorage › Art › the location.
4. Set `LightRole` on the glowing parts.

Generated so far (2026-11-05, a trial, not in Filip's place yet):

| Item | Asset id | Scale | LightRole | Result |
| --- | --- | --- | --- | --- |
| `dorm_speaker` | 105299387215492 | 1.08 | `speaker` on `woofer_geom`, `tweeter_geom` | Good |
| `dorm_laptop` | 101711105176336 | 1.2 | `screen` on `screen_geom` | Usable: a small black glitch on the screen, keys like a calculator, and the lid's back is blue |

The parts sit in nested models (`dorm_laptop › screen › screen_geom`), so code that looks for a part inside an item has to search all the way down.

## Keeping the light show and the effects working

The client drives parts by their **attributes**, so imported models need them too:

| Attribute | Value | What happens |
| --- | --- | --- |
| `LightRole` | `led`, `speaker`, `spot`, `disco`, `screen`, `neon`, `wall`, `string` (string lights) or `fill` (the room's own light) | The light show (`Controllers/LightShow`, cues in `Shared/Lights/LightCue`) colours and pulses the part on the beat, and darkens it in a DJ set's build-up, group by group from the far wall towards the booth. A `spot` with a `Beam` inside sweeps it. |
| `Fx` | `confetti`, `co2`, `fireworks` or `sparks` | On every drop (`Controllers/Effects`), confetti, a CO2 jet, a firework or cold sparks come out of the top of the part. |

Lights (a `PointLight` or `SpotLight`) and `Beam`s inside a part are driven too. The light show looks in a plot's
`Items` and `Shell`. A part without the attribute still takes part when its name is `Glow_<role>...`, or when
`Config/LightCues.artRoles` names it (the Frat Club's `GlowBulbs` are its string lights, `GlowSconces` and
`GlowPoolLamp` its room light). Name new glowing parts `Glow_<role>...` so they need no entry there. A mesh counts as
one light, placed by its centre: a long string of bulbs in one mesh goes dark all at once.

Beams wear a soft texture once it is uploaded: `py tools/textures/beam_soft.py` writes `art/textures/beam_soft.png`
(generated, no stock asset); upload it as a Decal/Image and put `rbxassetid://<id>` in `Config/LightCues.beamTexture`.

## Rules for the art

- **Content rules** win over the concept images: no alcohol (soda, juice and water only), no real
  brands or logos, no real DJs.
- Smooth, rounded, stylized shapes, lit realistically: one dominant colour per location, with
  white beams as accents.
- Keep part counts low. All six plots are on screen together, and phones must hold 30 FPS.
- The player-facing side is the front: on the street that's −Z, with +X on the left as seen
  from the street.
- Characters and guests need R15 rigs and animation IDs from Filip before they replace the
  part-built figures (`Controllers/Guests`, `Controllers/StarDjView`, `World/Figures`).

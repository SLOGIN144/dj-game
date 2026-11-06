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
- One object per colour or material. Names set the part up in Studio: `Glow...` is Neon, `Glow_<role>...`
  also gets that `LightRole`, `<name>__<Material>` gets that material, and `Wall...` keeps its collision.
- A model isn't done until the script prints `ALL PASSED` and the renders have been looked at.
- Two parts must not share the same faces: a leg inside a post shows as a flickering band.
- A `lathe` profile must not come back through itself, or the gate fails it (A17).

## Importing the models into the game

Uploading publishes the models to the account that owns the game, so Filip does this step:

1. Open the game place in Studio, with Rojo connected.
2. File > Import 3D, pick the files in `art/models`, keep the names, Scale Unit Studs, and upload on.
3. Run `tools/models/install.luau` in the Command Bar. It reads the markers in each GLB, sets the pivot and facing, warns if the scale is off and files the model in ServerStorage > Art.
4. Save the place. Models live in the place file, so a copy from `rojo build` doesn't have them.

**Not yet tried with a real import (2026-11-06).** The installer and the game's hooks were tested in a test copy with part-built stand-ins. Check on the first real import: the object names survive, the colours arrive, the scale is right.

The game keeps the blockout's solid parts, lights and text invisibly under the art (`PartFactory.ghost`, `Art.hideBlockout`), so routes and the MapCheck stay the same. Only `Wall...` meshes collide, because the camera only stops at solid parts.

Dorm and street are done, except the plot buildings for the later stages (`building_house`, `building_club`, `building_ibiza`), which stay blockouts.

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
| `LightRole` | `led`, `speaker`, `spot`, `disco`, `screen` or `neon` | The light show (`Controllers/LightShow`) colours and pulses the part on the beat. A `spot` with a `Beam` inside sweeps it. |
| `Fx` | `confetti`, `co2` or `fireworks` | On every drop (`Controllers/Effects`), confetti, a CO2 jet or a firework comes out of the top of the part. |

Lights (a `PointLight` or `SpotLight`) and `Beam`s inside a part are driven too.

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

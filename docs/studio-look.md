# The look: Studio steps (part C of the DJ set immersion)

Everything in code is done and checked without Studio (`bash tools/check.sh`). These steps need Studio and the
"grow a club" place. Do them on the merged branch, one at a time.

## 1. Lighting mode ("Future")

`Lighting.Technology` is deprecated and only Studio can write it (docs, checked 2026-11-14). Roblox replaced it
with two properties, and `default.project.json` already sets both through Rojo:

| Property | Value | Why |
| --- | --- | --- |
| `Lighting.LightingStyle` | `Realistic` | the naturalistic look with the most advanced lights and shadows (the old "Future") |
| `Lighting.PrioritizeLightingQuality` | `true` | when quality scales down on a weak device, lose view distance first, not shadows and shaders |

If the place's Rojo plugin is connected, nothing to do. If not (it was disconnected on 2026-11-10), either:

1. In Studio's Explorer, click **Lighting**, find **LightingStyle** and **PrioritizeLightingQuality** in the
   Properties panel, and set them as above; or
2. Paste in the Command Bar (Edit mode, not Play):

```lua
local Lighting = game:GetService("Lighting")
Lighting.LightingStyle = Enum.LightingStyle.Realistic
Lighting.PrioritizeLightingQuality = true
```

3. Check the old property reads the same: `print(Lighting.Technology)` should show `Future` (a deprecated mirror).
4. Save the place. **Studio's Editor Quality Level** (File > Studio Settings > Rendering) must be on the highest
   level, or post effects (bloom, colour grading) don't show in the editor.

`Soft` is the flat retro look: it would undo this work.

## 2. Textures for the Frat Club

1. Textures are in `art/textures/` (9 PNGs, 512 x 512), made by `tools/models/textures.py`. Look at them first.
   They are generated, no pack, so no licence question. If you dislike them, run the script again after a change
   (same seed, same files).
2. Upload each as an **Image** (Asset Manager > Bulk Import; not as a Decal). Copy the 9 asset ids.
3. Paste the ids into `art/install_materials.luau` (`IDS`), run it in the Command Bar in Edit, save the place.
   It makes `FratBrick`, `FratWood` and `FratFloor` in MaterialService.
4. Play: the server sets each part's `MaterialVariant` name (`World/Art`), so brick, planks and the floor of the
   Frat Club show the textures. Until step 3, nothing changes (a missing variant is ignored).
5. Tune `studsPerTile` in both `Config/Materials.luau` and the installer if the brick or boards look too big or
   too small.

## 3. Before and after screenshots (for Filip to judge)

Take them at the same spots, on the branch **before** and **after** the merge, with the Frat Club built:

1. Standing at the elevator door looking at the room's far wall (brick, windows, string lights).
2. At the DJ booth looking at the dance floor.
3. Looking at the floor and a wall from 3 studs away (the texture detail).
4. The plaza from the spawn point (the tonemapper and bloom outside).
5. The same room with Settings > Graphics on **Low** (no sun rays, thinner bloom).

Tune by eye in the Explorer (select `Lighting > NeonBloom`, `NightTonemap`, `NightGrade`, `NightHaze`) while in
Play, then copy the numbers you like into `Config/Look.luau` and `Config/Skies.luau`: the server and Ambience
overwrite hand-edits at the next start.

## Not checked without Studio

How it looks; whether bloom threshold 1.2 to 1.3 lets the neon glow in a lit room (if the neon no longer glows,
lower `threshold` in `Config/Look.luau`); a phone's frame time with the bloom; the textures' tile sizes.

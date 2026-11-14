# DJ set immersion: camera director, light show 2.0, drop effects, the look

Status: design approved by Filip on 2026-11-14. Nothing built yet. Three sessions build parts A, B and C in
parallel, each in its own worktree; Studio playtests run one at a time afterwards (see "Working in parallel").

## Why

Playing the decks today shows one fixed shot with a slow drift and a shake on the drop
(`Controllers/Camera.luau`). The lights follow the mix's sections and dim in the build-up
(`Controllers/LightShow.luau`, `Controllers/SetTension.luau`), and bought items fire confetti, CO2 or fireworks
on drops (`Controllers/Effects.luau`). It reads as a game screen, not as standing in a club. Filip wants the
set to feel like a concert film: cameras that cut around the club on the music, lights that switch off and on,
the effects from his reference photos, and lighting that looks good, not like a default Roblox place.

Reference photos (Filip, 2026-11-14, kept outside git; they are web photos, used for mood only):
confetti and sparklers seen from behind the decks, CO2 columns behind the DJ, a single-colour cage of
narrow beams over the crowd, and a fan of beams behind a stage with the crowd as a dark silhouette.
What they teach: **the build-up is dark, one cold colour, narrow beams, haze; the drop is everything at once**:
full light in every colour, a white flash, confetti, sparks, CO2, the crowd jumping. The contrast is the point.

## Decisions (Filip, 2026-11-14)

- The cameras **cut on the music** (phrases), like a concert broadcast, with a hard cut on the drop.
- The cinematic cameras are for **the DJ only**. Visitors keep their own camera and see the lights and effects.
- **One look for every device.** The settings get a switch to turn the heavy parts off; the existing
  "low graphics" setting (`Preferences.low`, saved as `lowGraphics`) is that switch.
- The cinematic camera gets **its own switch** in the settings (some players get sick from cuts). Off means
  today's fixed shot.
- The Frat Club room is already modelled (`tools/models/frat.py`, `art/models/frat_*.glb`, placed under
  ServerStorage > Art > frat in the "grow a club" place). No new modelling in this work.
- Build A, B and C at the same time with several agents.

## Roblox facts this rests on (checked 2026-11-14 on create.roblox.com)

- There are **no custom shaders** in Roblox. A good look comes from PBR materials (SurfaceAppearance,
  MaterialVariant), the lighting technology, post effects and textured Beams and particles.
- `Lighting.Technology` "is non-scriptable and only modifiable in Studio": Future is set once in the place,
  by hand. `LightingStyle` and `PrioritizeLightingQuality` are its newer companions; check them before use.
- Lights have a `Shadows` boolean (PointLight, SpotLight, SurfaceLight). ShadowSoftness works with ShadowMap or
  Future "and the device is capable of rendering shadow maps".
- Post effects: BloomEffect, BlurEffect, ColorCorrectionEffect, DepthOfFieldEffect, SunRaysEffect and the newer
  **ColorGradingEffect** (TonemapperPreset Default or Retro). Effects under Lighting apply to every player,
  effects **under the Camera apply to one player**: that is how the DJ gets depth of field and visitors don't.
- Every other class, property and event a part uses is checked against the docs before it is written (CLAUDE.md
  rule 3).

## A. Camera director (DJ only)

**Shots.** `Config/Shots.luau` lists the shots per floor, as offsets from points the code already knows (the
booth, the dance floor's centre, the room's corners from the floor kit), so nothing is placed by hand in the
place. Every shot has a start and end CFrame (or a look-at target and a path) for a slow move over its length.
Kinds, at least: over the DJ's shoulder towards the crowd; the DJ from the front, low, from the dance floor;
wide from a high corner; close on the hands and controller; low among the guests; a slow orbit round the booth.
A shot whose camera is behind a wall (a ray from its target to the camera hits a collidable part) is dropped
for that room.

**The cut plan** is a pure module, `Shared/Camera/ShotPlan.luau`, with `tests/ShotPlan.spec.luau`: given the
set's timeline (beats, bar length, sections, build-up start, drop time; from `MixTimeline` and `SetTension`'s
window) and a seed, it returns the list of (start time, shot id). Rules:

- Outside a build-up: a cut every 8 bars, on a bar line.
- In the build-up: cuts get faster, 8, 4, 2, then 1 bar.
- The last bar before the drop: one slow push-in on the DJ, no cut.
- On the drop's beat: a hard cut to the wide crowd shot or the DJ from the front, with today's shake and a short
  field-of-view kick.
- The same shot never twice in a row. The same seed gives the same plan.

**The controller** (`Controllers/CameraDirector.luau`, used by `Controllers/Camera.luau` while the player plays
the decks) plays the plan with a Scriptable camera, eases each shot's move, and puts a DepthOfFieldEffect under
the Camera focused on each shot's target (off when `Preferences.low`). The pad UI stays on screen as today.

**The switch.** `Preferences.cinematic()` and a toggle in `UI/SettingsPanel.luau`, saved with the other
settings. The new saved field must be optional with a default (on) filled by `SaveSchema.cleanSettings`. If it
needs a save schema version bump, stop and ask Filip (CLAUDE.md rule 9). Off gives today's fixed shot.

**Checked by:** the ShotPlan spec; in Studio, a set played through with screenshots of each shot kind and of
the drop cut, and a check that no shot looks through a wall in the Frat Club.

## B. Light show 2.0 and drop effects

**Light cues** are a pure module, `Shared/Lights/LightCue.luau`, with `tests/LightCue.spec.luau`: given the
section, the build-up's progress (0..1, from `SetTension`) and the beat, it returns per light group an
intensity, a colour and a beam width. `Controllers/LightShow.luau` applies it. Tuning numbers go in a config
file of B's own (`Config/LightCues.luau`), not in `Balance.luau`, so the parallel sessions don't collide.

| Moment | What the room does |
| --- | --- |
| Normal | warm string lights on, soft spots, the neon glowing |
| Build-up | the lights switch off group by group from the back of the room to the front; everything shifts to one cold colour; beams narrow; the haze thickens (Atmosphere density); a strobe ticks faster with the roll |
| The last half beat | full blackout |
| The drop | everything on at once: a white flash, every colour, beams fanned wide, then chases on the beats |

**Groups.** The light roles (`Types.LightRole`) get what the cues need (for example the string lights as their
own group, and an order from back to front). Lights on imported art must still be found: check how LightShow
finds lights once the art has replaced the blockouts in the Frat Club, and fix it if they aren't.

**Beams through haze.** Spots get textured Beams (a soft gradient texture, generated, not emoji or a stock
asset) so the beams read in the haze. A few key spots cast shadows (`Shadows = true`); none when
`Preferences.low`.

**Drop effects per floor**, built on the items that already fire on drops (`Fx` attribute,
`Controllers/Effects.luau`): Frat Club, confetti from the booth and the string lights flashing; Warehouse, CO2
columns (the `co2` item); Neon Club, a cage of narrow beams. **Cold sparks** become a new item: a spark machine
on the booth, never sparklers on bottles (content rules: no alcohol). Its price and floor follow `Items.luau`'s
pattern. Fewer particles when `Preferences.low`.

**Checked by:** the LightCue spec; in Studio, screenshots of normal, mid build-up, the blackout and the drop in
the Frat Club, and a visitor's view of the same moment.

## C. The look

- **Future** lighting in the "grow a club" place: a Studio step for Filip or the MCP, written down, not code.
- `World/NightLook.luau`: add a ColorGradingEffect with a tonemapper, retune Bloom (only neon and the brightest
  lights bloom), ColorCorrection and the haze for the interiors. Every number names its source or is listed as
  a guess.
- Better materials on the Frat Club's brick, wood and floor: MaterialVariants (or SurfaceAppearance on the art),
  with textures that are generated or from an approved source (CLAUDE.md: free packs need Filip's OK).
- `Preferences.low` turns off light shadows, the DJ's depth of field and half the particles (A and B read it;
  C makes sure the settings panel calls it something a player understands, for example "Graphics: full / light").

**Checked by:** screenshots of the Frat Club before and after, at the same spots, for Filip to judge.

## Working in parallel

| Session | Model | Owns | Must not touch |
| --- | --- | --- | --- |
| A, camera director | Opus | `Controllers/Camera.luau`, new `CameraDirector`, `Shared/Camera/`, `Config/Shots.luau`, `Preferences.luau`, `UI/SettingsPanel.luau`, `Services/Settings.luau`, `SaveSchema` settings | LightShow, Effects, NightLook |
| B, lights and drop effects | Opus | `LightShow.luau`, `Effects.luau`, `SetTension.luau` (read), `Shared/Lights/`, `Config/LightCues.luau`, `Types.LightRole`, `Items.luau` (the spark machine), the floor kit's light roles | Camera, Preferences, SettingsPanel, NightLook |
| C, the look | Sonnet | `World/NightLook.luau`, `Config/Skies.luau`, MaterialVariants, the settings panel's label for the low switch (one line, after A merges) | Camera, LightShow, Effects |

- Each session works in its own worktree and commits on its own branch. It writes its plan first
  (`docs/superpowers/plans/2026-11-14-<part>.md`), then builds, and finishes with `bash tools/check.sh` passing.
- **No session runs `rojo serve` or playtests in Studio.** There is one Studio and one "grow a club" place, and
  its Rojo plugin was disconnected on 2026-11-10. Each session ends with a list of what still needs Studio
  (playtests, place changes like Future lighting). The branches are then merged and playtested one at a time.
- Every failure that teaches something goes into `docs/traps.md` in the same commit as the fix.

## Not checked by any of this

- Whether it looks beautiful: Filip judges the screenshots.
- A phone's frame time with Future lighting, shadows and beams.
- Whether the cuts disturb playing on the beat. Filip plays a set with the switch on and off.

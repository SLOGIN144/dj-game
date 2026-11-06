# This game's map numbers

Read from the code on 2026-11-06. The code is the truth: if this differs, fix this file.

## Movement

Roblox defaults; the game doesn't change them. `Config/MapCheck` holds them and the checker warns if the place differs.

| Value | Number |
| --- | --- |
| Walk speed | 16 studs/s |
| Jump height | 7.2 studs |
| Flat jump, perfect | 8.7 studs |
| Gravity | 196.2 |

## Street (`World/Street`, `Config/PlotLayout`)

| Thing | Number |
| --- | --- |
| Plot | 80 x 80, base top y = 0.5, which is the plot origin |
| Road / sidewalk | 30 wide / 6 wide, 0.6 high |
| Gap between plots | 8 |
| Lamp spacing | 30 |
| Street past the plots / airstrip | 100 / 190 |
| Button pad | 5 wide; slots 7 apart |

## Rooms

| Thing | Number |
| --- | --- |
| Dorm room | 36 x 32, walls 14 high, floor top y = 0.2 |
| Dorm, house, club space | 80 x 40 x 80 |
| Ibiza space | 140 x 60 x 140 |
| Door frame / panel | 7 x 9 / 5 x 8 |
| Door prompt range | 9 |

## Looks (`Config/Skies`, GDD)

| Location | Sky entry | Colour |
| --- | --- | --- |
| Dorm | `dormRoom` | warm lamp + purple LED |
| House party | `houseParty` | warm + party colours |
| Club | `clubBasement` | blue |
| Ibiza | `sunset` | sunset orange + magenta |

The vault's nearest recipes are "Neon city" for dark rooms and "Golden hour" for Ibiza, in `vault-notes/Stylized Lighting Recipes.md`. Starting points only: the GDD's look wins.

## Where the vault and this game differ

| Topic | Vault | Here | Why |
| --- | --- | --- | --- |
| Door size | 3.6-4 x 7.5-8 (`fwjelaa-worldbuilding`), 8 x 12 (`make-map`) | 5 x 8 panel | The game's own number. |
| Path width | 20-34 (its reference game has 9-stud characters) | Road 30, sidewalk 6 | The vault's distances run large: its reference characters are almost twice as tall. |
| Glowing pads | "No pads, no circles" | Move On pad and unconverted locations use pads | GDD asks for them. |
| AI generators | `make-map`: never use them | `docs/art-pipeline.md` uses `generate_mesh` | The project's pipeline wins in the game. |
| Lighting tech | `Lighting.Technology` is deprecated, use `LightingStyle` | GDD says "Future"; `default.project.json` sets `LightingStyle` Realistic | Follow the project file. |
| Plots | GDD: 6 | `Balance.World.plotCount` is 2 | On purpose: 2 for the prototype's two-player test, 6 at launch. |

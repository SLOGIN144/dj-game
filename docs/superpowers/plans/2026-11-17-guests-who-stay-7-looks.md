# Guests who stay, plan 7: the 13 looks in Blender Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Model the 13 rare-and-up guest looks (4 rare, 3 epic, 3 legendary, 3 secret) as costume pieces that fit R15 attachment points plus separate orbit meshes, show each to Filip as renders, upload them, and install them in the place where plan 3's `GuestRigs` looks for them.

**Architecture:** One Blender library (`tools/models/guests/lib.py`) holds the R15 proxy, the naming rules, the gates (triangle budget, symmetry, and a pose-fit check against the real R15 joints), the render sheets and the export. One small module per rarity holds the looks. A generated Luau installer turns the imported GLBs into `ServerStorage > Art > guests > <role>` (a Model with a `Costume` folder of `Accessory` instances and an `Orbit` folder of mesh parts carrying their orbit numbers). The costume is built on the measured R15 rest pose, so the guests keep their walk, sit and dance animations.

**Tech Stack:** Blender 5.2 (`C:\Program Files\Blender Foundation\Blender 5.2`, headless), Python, the repo's `tools/models/kit.py` (read only) and the `fwjelaa-blender-modeling` skill's `fwjelaa_bpy.py` (gate), Luau (installer), Studio MCP (`execute_luau`, `screen_capture`, `open_cloud_invoke`).

Read first: the contract `docs/superpowers/plans/2026-11-17-guests-who-stay-00-contract.md` (role ids, rarity table, scales), the spec `docs/superpowers/specs/2026-11-17-guests-who-stay-design.md` ("The looks: the rarer, the crazier"), `.claude/skills/fwjelaa-blender-modeling/SKILL.md` (every step: brief, blockout, symmetry, proportion, edge treatment, colour, gate, visual rubric, export), `docs/art-pipeline.md`, and `CLAUDE.md`.

**Needs:** nothing from plans 1-6 to build and render. Studio is needed for Tasks 1, 6, 7 and the matching tasks of the later rarities (install check, upload). Plan 3's code reads the result but this plan does not wait for it.

**Ownership (contract):** this plan writes only `tools/models/guests/*`, `art/models/guests/*`, the guest entries of `art/models/assets.json` and `art/review/guests/*`. It reads `tools/models/kit.py`, `tools/models/build.py` and `tools/models/install.luau` and does not change them. It does not edit `docs/art-pipeline.md` (see the report: that note is for the contract owner).

## What the vault and the repo said (and how it shaped the plan)

- `fwjelaa-blender-modeling` skill: gate every part, symmetry from half + mirror, one material per exported object, vertex colours or one colour per object, 1 unit = 1 stud, GLB through the kit's `export`, never ship a fail, a visual rubric of 9 points (accept 14/18 with no zero), the 64 px silhouette test.
- Vault "R15 Rig Anatomy and Attachments": the sockets (`HatAttachment`, `BodyFrontAttachment`, ...) and their measured offsets; accessories attach by matching the attachment name; there is no sleeve or trouser socket.
- Vault "Accessories and Armor That Follow Animation": weld gear, never touch joints; a rigid plate spanning a joint clips on every bend, so split at the joint; gear is massless and has no collision.
- Vault "Modeling Characters for R15 and Custom Rigs": build an R15 proxy and model on its pivots; author armour at reference scale and scale at runtime; open the inner sides of limb pieces.
- Vault "Exporting and Validating Models for Roblox" / "AI Pitfalls - Assets and Import": transforms applied, 1 unit = 1 stud, one material per mesh, size checked against an R15 avatar after import, colours set again in Studio (the repo's own trap: a GLB arrives grey).
- Repo: `docs/art-pipeline.md` (the GLB upload through `open_cloud_invoke`, the installer that carries the colours, neon colours must be darker than they look because of the night bloom, `Glow` in a name is Neon), `tools/models/kit.py` (`boxes`, `balls`, `lathe`, `tube`, `ring`, `slab`, `text`, `join`, `check`, `export` with the `PIVOT__` and `FRONT` markers), `art/models/assets.json` (how ids are recorded), `src/shared/Config/Blockouts/FloorKit.luau` (the floors' door is 9 studs high).

**Triangle budget** (spec, per guest): rare 2,000, epic 4,000, legendary 6,000, secret 10,000, no mesh over 10,000. In this plan the budget counts what the guest **draws**: the costume plus **every copy** of every orbit mesh (the client draws `count` copies). The Blender gate fails a look over its budget.

## The interface in Studio (read by plan 3; not in the contract)

The contract says only that `ServerStorage > Art > guests > <role>` exists. This plan fixes what is inside. **Plan 3 (`World/GuestRigs`, `Controllers/GuestOrbits`) must read exactly this, and the contract should get a line for it** (reported):

```
ServerStorage > Art > guests > <role>          Model. Attributes: Rarity (string), Role (string), Scale (number: the rarity's size),
                                               DrawnTris (number)
  Costume                                      Folder of Accessory instances, one per piece, named C_<Socket>_<label>
    <piece>                                    Accessory > Handle (MeshPart: massless, no collision, no touch, no query)
                                               and in the Handle an Attachment named like the R15 socket (HatAttachment...)
                                               so Humanoid:AddAccessory(accessory:Clone()) puts the piece where it was modelled
  Orbit                                        Folder of MeshParts named O_<label>, each centred on its own origin (CFrame at
                                               the world origin), anchored, with attributes (studs at scale 1, radians per second):
                                               OrbitCount, OrbitRadius, OrbitHeight, OrbitSpeed (negative = the other way),
                                               OrbitTilt (degrees), OrbitSpin (the mesh's own spin), OrbitBob (studs)
```

The look is authored at scale 1 (the default R15 body). The size of the guest (1.2, 1.6, 2.2) and of its orbits is applied by the client or `GuestRigs` to rig, costume and orbit radius together (`Model:ScaleTo`); Task 6 checks that accessories follow a scaled rig and reports if they do not.

## Naming rules (the code and the installer depend on them)

- A costume object: `C_<Socket>_<label>`, `<Socket>` one of the 18 R15 sockets in `lib.ATTACHMENTS`; `<label>` letters and digits only, unique inside the look. One object per colour, one Accessory per object.
- An orbit object: `O_<label>`, built **centred on the origin**, at scale 1.
- `Glow` anywhere in a name makes the part Neon in Studio. A glowing part's colour must be a much darker colour than it should look (night bloom): use the rarity's `glow` colour from `lib.TIERS`.
- Mesh data is named like the object (the importer names the part after the mesh). `lib.costume` and `lib.orbit` do both.
- Built in Roblox numbers through `kit.Space` (x right, y up, front towards -z). Positions and sizes of body parts come from `lib.pos`, `lib.size` and `lib.socket` (the measured proxy), never typed.
- What a piece may cover, because gear is rigid and the animations bend the body: the chest and back (UpperTorso), the hips (LowerTorso), the head, **only the top half of an upper arm**, **only a foot** (the sockets are on the foot), a hand's grip. Nothing crosses an elbow, a knee, a waist or a neck. `lib.check_look` measures this (below).
- No real brands, logos, people's faces or outfits, no real teams' kits, no statuettes or trademarked shapes. Lettering only plain numbers.

## What `lib.fit_check` does (and why)

Gear that looks right standing still can cut into the body when the guest dances or sits. The check runs on **all 21 measured bodies** (the default R15 and the 20 guest looks, whose heights and widths differ: `World/GuestRigs.description`), for **every** look, rare or secret. On each body the piece sits at the same offset from its socket (that is what the Accessory weld does). It poses the R15 proxy (arms up, arms forward, elbows bent, **sitting**, bending, turning the head) with **both signs** of each rotation, moves every piece with the body part of its socket, and measures how many studs the piece sinks into **other** body parts, compared with how much it sinks at rest. More than `FIT_SLACK` (0.25 studs, a **guess**: calibrate it on the promoter; Task 3 Step 3 says what to write down if you change it) fails the look. The sit pose is what catches coat panels, skirts and belts cutting into the thighs. It is an aid, not a verdict: the pose renders are looked at too.

## File structure

| File | Responsibility |
| --- | --- |
| `tools/models/guests/measure_r15.luau` | run in Studio Play: measures the default R15 rest pose |
| `tools/models/guests/collect_proxy.py` | turns the console text into `r15_proxy.json` |
| `tools/models/guests/r15_proxy.json` | the measured body: parts, joints, sockets |
| `tools/models/guests/lib.py` | proxy, naming, gates, fit check, renders, export, installer writer |
| `tools/models/guests/build_guests.py` | builds the looks named on the command line (or all) |
| `tools/models/guests/rare.py`, `epic.py`, `legendary.py`, `secret.py` | the 13 looks, one function each |
| `tools/models/guests/install_guests.template.luau` | the installer's source |
| `art/models/guests/<role>.glb`, `<role>.json`, `install_guests.luau` | outputs (the installer is generated) |
| `art/review/guests/<role>_*.png` | the review renders |

## The 13 looks (first ideas; each is rendered and shown to Filip before upload)

Orbit numbers are studs at scale 1 and radians per second. Every orbit label ends in `Glow`: the installer makes only parts with `Glow` in the name Neon, so a spinning thing without it would not glow (`lib.orbit` refuses a label without it). "Slice" is a target for the triangles of a piece (a budget, not a measurement); a look must pass `lib.check_look`. Sockets are in `lib.ATTACHMENTS`. Sym = built as one half and mirrored, gated for symmetry. Palette: 2-3 colours plus the rarity's glow colour (`lib.TIERS[...]["glow"]`: rare (30, 72, 115), epic (85, 45, 115), legendary (115, 85, 27), secret (115, 36, 90)).

| Role (shown name) | Rarity, size, budget | Costume pieces (socket: what, slice) | Orbit meshes | Checks beyond the standard ones |
| --- | --- | --- | --- | --- |
| `promoter` ("Promoter") | rare, 1.0, 2,000 | BodyFront: navy blazer with lapels, sym, 330; both shoulders: short sleeves, 110 each; BodyFront: glowing pocket square, 45. **Built in Task 3 as the worked example (draws 716).** | notesGlow: 3, r 2.2, h 3.2, speed 1.2, spin 2, bob 0.15 (44 tris each) | the standout piece reads as a blazer at 64 px |
| `dancer` ("Dancer") | rare, 1.0, 2,000 | BodyFront: sequin vest (silver, metallic 0.8), sym, 500; Neck: glowing collar line, 100 | the same notesGlow (132 drawn) | the vest does not hide the arms' swing (pose renders) |
| `skater` ("Skater") | rare, 1.0, 2,000 | Hat: backwards cap, crown and a brim at the back, 450; Hat: glowing stripe on the cap, 60 | the same notesGlow | the cap seats on the head box at HatAttachment, no floating |
| `influencer` ("Local Influencer") | rare, 1.0, 2,000 | FaceFront: big round sunglasses, frame 300 (sym) and two glowing lenses, 150 | the same notesGlow | the lenses read at 64 px; close-up render of the head |
| `streamer` ("Streamer") | epic, 1.2, 4,000 | Hat: cat-ear headset, 700, and glowing ear cups, 120; BodyFront: hoodie with a glowing chest stripe, 800; both shoulders: sleeves, 150 each; RightGrip: a plain gamepad (not a real console's), 600; both feet: chunky sneakers, 300 each. Costume 3,120 | lightsGlow: 6, r 2.8, h 3.0, speed 1.5 (80 tris each, 480); notesGlow: 3, r 2.2, h 4.2, speed -1.1, spin -2 (44 each, 132). Orbits 612, total about 3,730 | gamepad shape is generic; held in the hand's grip pose |
| `rapper` ("Rapper") | epic, 1.2, 4,000 | Neck: a thick gold chain (`kit.tube` with `smooth=4`) with a plain round medallion, 600; BodyFront: puffer jacket of stacked rounded bands, 900; Hat: bucket hat, 400; RightGrip: a microphone, 400; both feet: sneakers, 250 each. Costume 2,800 | lightsGlow and notesGlow as the streamer (612). Total about 3,410 | the chain does not float off the chest (seated on the torso box) |
| `football_star` ("Football Star") | epic, 1.2, 4,000 | BodyFront: jersey with a plain number 9 (`kit.text`), invented stripes, **no real club's colours or crest**, 700; WaistCenter: shorts block, 300; both feet: boots with glowing soles, 350 each; RightGrip: a plain ball, 300; Hat: sweatband, 100; both shoulders: caps, 150 each. Costume 2,400 | lightsGlow and notesGlow as the streamer (612). Total about 3,010 | colours are not a famous team's (purple and teal diagonal); the ball is an ordinary shape |
| `movie_star` ("Movie Star") | legendary, 1.6, 6,000 | BodyFront: long glittering coat, sym, 1,200; WaistFront and WaistBack: coat skirt panels, 300 each (stop above the knee); Neck: glowing lapels, 300; FaceFront: star-shaped sunglasses, 400; both shoulders: sparkle caps, 300 each; both feet: shiny shoes, 300 each. Costume 3,700 | sparksAGlow: 8, r 3.2, h 3.0, tilt 20, speed 1.6, spin 3 (24 tris each, 192); sparksBGlow: 6, r 3.8, h 3.6, tilt -25, speed -1.3 (144); trailGlow: 10, r 2.6, h 2.0, speed 2.2, spin 4, bob 1.2 (240). Orbits 576, total about 4,280 | no statuette or camera brand; the skirt panels pass the sit pose |
| `champion` ("World Champion") | legendary, 1.6, 6,000 | Hat: golden laurel crown, 700; WaistFront: wide championship belt plate with a glowing gem (generic, no real belt design), 1,200; BodyBack: a short cape slab, 900; both shoulders: pauldrons, 500 each; both feet: boots, 300 each. Costume 4,400 | sparksAGlow, sparksBGlow and trailGlow as the movie star (576). Total about 4,980 | the cape clears the arms in the arms-up pose |
| `famous_dj` ("Famous DJ") | legendary, 1.6, 6,000 | Hat: giant over-ear headphones (band and cups, glowing rings), 1,500; BodyFront: jacket with glowing LED panel strips, 1,500; both shoulders: caps, 250 each; both feet: sneakers with glowing soles, 300 each. Costume 4,100. **No helmet, no mask, no gloves in a famous duo's style** | sparksAGlow (192) and trailGlow (240) as the movie star; recordsGlow: 4, r 3.8, h 3.6, tilt -25, speed -1.3, spin 3 (120 tris each, 480) instead of sparksB. Orbits 912, total about 5,010 | does not copy a real DJ's look; headphones sit on the head box, not on the face |
| `alien` ("Alien") | secret, 2.2, 10,000 | Hat: a big dome head over the R15 head (1.5x), 1,200; FaceFront: two huge glowing eyes, 400; Hat: two antennae with glowing tips, 400; BodyFront: glow-lined suit, 1,500; both shoulders: sleeves, 300 each; WaistCenter: belt, 400; both feet: boots, 500 each. Costume 5,500 | ufoGlow: 1, r 3.8, h 3.6, speed 0.9, spin 1.0 (1,000 tris); orbsGlow: 6, r 3.0, h 2.4, tilt 30, speed -1.4 (80 each, 480). Orbits 1,480, total about 6,980 | not a known film alien: bright colour, rounded; the dome hides the head but not the neck joint (head turn pose) |
| `robot_dj` ("Robot DJ") | secret, 2.2, 10,000 | Hat: boxy robot head with a glowing visor, 1,600; BodyFront: chest plate with a speaker grille and glow, 1,800; both shoulders: disc pads, 500 each; BodyBack: turntable backpack, 1,500; WaistCenter: plate, 300; both feet: boots, 500 each. Costume 7,200 | recordsGlow: 4, r 3.8, h 3.4, tilt 15, speed 1.0, spin 3.0 (200 each, 800); notesGlow: 6, r 3.0, h 4.6, speed -1.5 (44 each, 264). Orbits 1,064, total about 8,260 | not a known robot; the backpack clears the arms |
| `time_traveller` ("Time Traveller") | secret, 2.2, 10,000 | FaceFront: goggles with glowing lenses, 900; BodyFront: long coat, 1,200; WaistFront and WaistBack: coat skirts, 500 each; BodyBack: a backpack with gear rings, 1,800; RightGrip: a wrist device, 500; both feet: boots, 400 each. Costume 6,200 | clocksGlow: 3, r 3.8, h 3.6, speed 0.8 (500 each, 1,500); gearsGlow: 5, r 2.8, h 2.6, tilt 40, speed -1.2, spin 2 (200 each, 1,000). Orbits 2,500, total about 8,700 | no police box, no known time machine; the coat skirts pass the sit pose |

**Order of work** (spec): the 4 rare looks first (a rare guest is seen in the first minute), then epic, legendary, secret. Each rarity ends with Filip's approval, an install check, and an upload.

**What only Filip can do** (their own steps below, never skipped): Task 5 (approve the rare renders), Task 7 (sign in, publish permission, the upload), and the same steps for each later rarity (Tasks 8-10).

---

### Task 1: Measure the R15 rest pose in Studio

**Files:**
- Create: `tools/models/guests/measure_r15.luau`
- Create: `tools/models/guests/collect_proxy.py`
- Create: `tools/models/guests/r15_proxy.json` (generated)

- [ ] **Step 1: Create `tools/models/guests/measure_r15.luau`** (this is a dev tool, run through `execute_luau`; it is not game code)

```lua
--!strict
-- Measures the R15 rest pose for the guest looks. Run on the SERVER while the test copy is in Play (execute_luau),
-- then save the console text and give it to tools/models/guests/collect_proxy.py. Prints lines
-- "RIGJSON <label> <part>/<parts> <text>" because a long line may be cut off.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")

local CHUNK = 1500

local function measure(rig: Model, label: string)
	local root = rig:FindFirstChild("HumanoidRootPart") :: BasePart
	local humanoid = rig:FindFirstChildOfClass("Humanoid") :: Humanoid
	-- The floor under the guest: the root sits HipHeight plus half its own height above it.
	local origin =
		Vector3.new(root.Position.X, root.Position.Y - (humanoid.HipHeight + root.Size.Y / 2), root.Position.Z)
	local function rel(point: Vector3): { number }
		local v = point - origin
		return { v.X, v.Y, v.Z }
	end
	local out = { label = label, hipHeight = humanoid.HipHeight, parts = {}, joints = {}, attachments = {} }
	for _, part in rig:GetChildren() do
		if part:IsA("BasePart") then
			if part.Orientation.Magnitude > 0.5 then
				warn(label .. ": " .. part.Name .. " is not at rest (orientation " .. tostring(part.Orientation) .. ")")
			end
			out.parts[part.Name] = { size = { part.Size.X, part.Size.Y, part.Size.Z }, pos = rel(part.Position) }
			for _, child in part:GetChildren() do
				if child:IsA("Attachment") and not string.find(child.Name, "Rig", 1, true) then
					local c = { child.WorldCFrame:GetComponents() }
					local at = rel(child.WorldPosition)
					c[1], c[2], c[3] = at[1], at[2], at[3]
					out.attachments[child.Name] = { part = part.Name, cf = c }
				end
			end
		end
	end
	for _, motor in rig:GetDescendants() do
		if motor:IsA("Motor6D") and motor.Part0 and motor.Part1 and motor.Part0.Parent == rig then
			table.insert(out.joints, {
				name = motor.Name,
				parent = motor.Part0.Name,
				child = motor.Part1.Name,
				pos = rel((motor.Part0.CFrame * motor.C0).Position),
			})
		end
	end
	local text = HttpService:JSONEncode(out)
	local count = math.ceil(#text / CHUNK)
	for index = 1, count do
		print(
			string.format(
				"RIGJSON %s %d/%d %s",
				label,
				index,
				count,
				string.sub(text, (index - 1) * CHUNK + 1, index * CHUNK)
			)
		)
	end
end

-- Puts a rig in the air, anchored before it can fall, lets the limbs settle, measures it and removes it.
local function measureCopy(rig: Model, label: string)
	rig.Parent = workspace
	rig:PivotTo(CFrame.new(0, 50, 0))
	local rootPart = rig:FindFirstChild("HumanoidRootPart") :: BasePart
	rootPart.Anchored = true
	task.wait(0.5)
	measure(rig, label)
	rig:Destroy()
end

-- The default R15 body: a plain HumanoidDescription (default scales).
measureCopy(
	Players:CreateHumanoidModelFromDescriptionAsync(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15),
	"default"
)
-- And the 20 guest looks, whose sizes differ (World/GuestRigs.description: height, width, body type, proportion).
local rigs = game:GetService("ReplicatedStorage"):WaitForChild("GuestRigs")
for index, source in rigs:GetChildren() do
	measureCopy(source:Clone() :: Model, string.format("guest%02d", index))
end
```

- [ ] **Step 2: Create `tools/models/guests/collect_proxy.py`**

```python
"""Turns the console text of measure_r15.luau into tools/models/guests/r15_proxy.json.

py tools/models/guests/collect_proxy.py <saved console text file>
"""
import json
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))


def main(path):
    chunks = {}
    with open(path, encoding="utf-8", errors="replace") as file:
        for line in file:
            found = re.search(r"RIGJSON (\S+) (\d+)/(\d+) (.*)$", line.rstrip("\r\n"))
            if found:
                chunks.setdefault(found[1], {})[int(found[2])] = (int(found[3]), found[4])
    if "default" not in chunks:
        sys.exit("no RIGJSON lines for 'default' in " + path)
    rigs, bad = {}, []
    for label, parts in sorted(chunks.items()):
        total = next(iter(parts.values()))[0]
        missing = [i for i in range(1, total + 1) if i not in parts]
        if missing:
            bad.append(f"{label}: missing chunks {missing} of {total}")
            continue
        rig = json.loads("".join(parts[i][1] for i in range(1, total + 1)))
        full = (
            len(rig["parts"]) == 16
            and len(rig["joints"]) == 15
            and all(n in rig["attachments"] for n in ("HatAttachment", "BodyFrontAttachment", "LeftShoulderAttachment", "RightGripAttachment", "LeftFootAttachment"))
        )
        if not full:
            bad.append(f"{label}: not a full R15 rig (16 parts, 15 joints, the sockets the looks use)")
            continue
        rigs[label] = rig
    print(f"{len(rigs)} bodies read (the default and {len(rigs) - 1} guest looks; the game has 20)")
    if bad or len(rigs) != 21:
        sys.exit("measure again: " + "; ".join(bad or ["expected the default and 20 guest looks"]))
    with open(os.path.join(HERE, "r15_proxy.json"), "w", encoding="utf-8") as file:
        json.dump(rigs, file, indent=1, sort_keys=True)
    print("wrote r15_proxy.json")


main(sys.argv[1])
```

- [ ] **Step 3: Run it in Studio.** In a **test copy** of the place (not Filip's open window; connect the Rojo plugin first, it was disconnected on 2026-11-10), start Play with the Studio MCP (`start_stop_play`), run `measure_r15.luau`'s text with `execute_luau` on the **server**, then read the output with `get_console_output` and save the lines that start with `RIGJSON` into a file in the scratchpad (for example `rig_console.txt`). Stop Play. Expected: `RIGJSON` lines for `default` and for `guest01` to `guest20` (about 100 lines) and no warning saying a part "is not at rest". If a warning says so, stop and report: the measurement is not a rest pose.

- [ ] **Step 4: Collect**

Run: `py tools/models/guests/collect_proxy.py <the file you saved>`
Expected:

```
21 bodies read (the default and 20 guest looks; the game has 20)
wrote r15_proxy.json
```

If the joint count is not 15 (a rig with `AnimationConstraint` instead of `Motor6D`, see the vault note "R15 Rig Anatomy and Attachments"), stop and report; do not edit the numbers by hand.

- [ ] **Step 5: Sanity-check the numbers against the vault's table.** Open `r15_proxy.json`: `HatAttachment` should be about 0.59 above the head's centre, `BodyFrontAttachment` about 0.5 in front of the chest's centre (Roblox -z), `RightGripAttachment` carrying a rotation (the vault: rotated -90 degrees about X). If something is far off, the rig was not at rest or the measure script is wrong: report it.

- [ ] **Step 6: Commit**

```bash
git add tools/models/guests/measure_r15.luau tools/models/guests/collect_proxy.py tools/models/guests/r15_proxy.json
git commit -m "Guest looks: measure the R15 rest pose (parts, joints, sockets) for the proxy

Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>"
```

---

### Task 2: The Blender library, the driver and the installer template

**Files:**
- Create: `tools/models/guests/lib.py`
- Create: `tools/models/guests/build_guests.py`
- Create: `tools/models/guests/install_guests.template.luau`

This code was test-run headless on Blender 5.2.3 with a hand-made stand-in for `r15_proxy.json` (a default body and one wider, taller variant) and one look (the promoter below): the gate, the fit check, the renders, the 64 px silhouette, the GLB export and the installer writer all ran. It has **not** been run against the real measurement: do that in Task 3.

- [ ] **Step 1: Create `tools/models/guests/lib.py`**

```python
"""Shared pieces of the 13 guest looks (docs/superpowers/plans/2026-11-17-guests-who-stay-7-looks.md).

Every look is built around the R15 rig's rest pose (tools/models/guests/r15_proxy.json, measured in Studio):
1 Blender unit = 1 stud, the origin on the floor under the guest, the front towards -Y (Roblox -Z), built in
Roblox numbers through kit.Space. Objects are named for what the installer does with them:
  C_<Attachment>_<label>  a costume piece: becomes an Accessory whose Handle fits that R15 attachment
  O_<label>               an orbit mesh, built centred on the origin; the client spins `count` copies of it
"Glow" anywhere in a name is Neon in Roblox, like every model of the game.
"""
import json
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
sys.path.append(os.path.join(REPO, "tools", "models"))
import bpy  # noqa: E402
import kit  # noqa: E402
from kit import Space, rgb  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402
from mathutils.bvhtree import BVHTree  # noqa: E402

import fwjelaa_bpy as lf  # noqa: E402  (kit put the skill's scripts on the path)

OUT = os.path.join(REPO, "art", "models", "guests")
REVIEW = os.path.join(REPO, "art", "review", "guests")
kit.OUT = OUT  # kit.export writes the GLB here

S = Space()
PROXY = None  # loaded by load_proxy()
WHICH = "default"

# From the contract (Config/GuestRarity is the truth): the size of the guest, the colour of the rarity, the
# triangles the guest may draw (the costume plus every copy of every orbit mesh the client draws).
TIERS = {
    "rare": {"scale": 1.0, "colour": (80, 160, 255), "glow": (30, 72, 115), "budget": 2000},
    "epic": {"scale": 1.2, "colour": (190, 100, 255), "glow": (85, 45, 115), "budget": 4000},
    "legendary": {"scale": 1.6, "colour": (255, 190, 60), "glow": (115, 85, 27), "budget": 6000},
    "secret": {"scale": 2.2, "colour": (255, 80, 200), "glow": (115, 36, 90), "budget": 10000},
}
DOOR_HEIGHT = 9  # studs: the floors' door (src/shared/Config/Blockouts/FloorKit.luau, DOOR_HEIGHT); the lineup draws a bar at this height
MESH_MAX = 10000  # no single mesh over this (spec; Roblox's own limit is 20,000)

# The R15 sockets a costume piece may use (vault: R15 Rig Anatomy and Attachments, section 3), and the part each is on.
ATTACHMENTS = {
    "HatAttachment": "Head",
    "HairAttachment": "Head",
    "FaceFrontAttachment": "Head",
    "FaceCenterAttachment": "Head",
    "NeckAttachment": "UpperTorso",
    "BodyFrontAttachment": "UpperTorso",
    "BodyBackAttachment": "UpperTorso",
    "LeftCollarAttachment": "UpperTorso",
    "RightCollarAttachment": "UpperTorso",
    "WaistFrontAttachment": "LowerTorso",
    "WaistBackAttachment": "LowerTorso",
    "WaistCenterAttachment": "LowerTorso",
    "LeftShoulderAttachment": "LeftUpperArm",
    "RightShoulderAttachment": "RightUpperArm",
    "LeftGripAttachment": "LeftHand",
    "RightGripAttachment": "RightHand",
    "LeftFootAttachment": "LeftFoot",
    "RightFootAttachment": "RightFoot",
}

# Poses for the fit check: joint -> (axis in Roblox numbers, degrees). Each is tried with both signs, because
# which way is "up" depends on the joint's axes (the check measures, it does not guess).
POSES = {
    "arms_out_up": {"LeftShoulder": ((0, 0, 1), 150), "RightShoulder": ((0, 0, 1), -150)},
    "arms_forward": {"LeftShoulder": ((1, 0, 0), 90), "RightShoulder": ((1, 0, 0), 90)},
    "elbows": {"LeftElbow": ((1, 0, 0), 100), "RightElbow": ((1, 0, 0), 100)},
    "sit": {"LeftHip": ((1, 0, 0), 90), "RightHip": ((1, 0, 0), 90), "LeftKnee": ((1, 0, 0), -90), "RightKnee": ((1, 0, 0), -90)},
    "bend": {"Waist": ((1, 0, 0), 30)},
    "turn_head": {"Neck": ((0, 1, 0), 60)},
}
FIT_SLACK = 0.25  # studs a piece may sink further into another body part than it does at rest. GUESS: calibrate on the first look


def variants():
    """Every measured body: the default R15 and the 20 guest looks (measure_r15.luau)."""
    return list(PROXY)


def load_proxy(which="default"):
    global PROXY, WHICH
    path = os.environ.get("GUEST_PROXY", os.path.join(HERE, "r15_proxy.json"))
    with open(path, encoding="utf-8") as file:
        PROXY = json.load(file)
    WHICH = which
    return PROXY


def proxy(which="default", dx=0.0, prefix="StageProxy"):
    """The R15 body as grey boxes (Stage objects: never checked or exported), at x offset dx. Returns part -> object."""
    out = {}
    for name, p in PROXY[which]["parts"].items():
        at = (p["pos"][0] + dx, p["pos"][1], p["pos"][2])
        ob = kit.boxes(f"{prefix}_{name}", [(Space.dims(p["size"]), S.at(at))], rgb(140, 140, 156), bevel=0)
        ob["part"] = name
        out[name] = ob
    return out


def costume(ob, attachment, label, symmetric=False):
    """Names an object a costume piece. `symmetric` pieces are gated for left-right symmetry."""
    if attachment not in ATTACHMENTS:
        raise ValueError(f"{attachment} is not an R15 socket: {sorted(ATTACHMENTS)}")
    ob.name = ob.data.name = f"C_{attachment}_{label}"
    ob["attachment"] = attachment
    ob["symmetric"] = symmetric
    return ob


def orbit(ob, label, count, radius, height, speed, tilt=0.0, spin=0.0, bob=0.0):
    """Names an object an orbit mesh: authored centred on the origin, at scale 1. The client spins `count` copies
    round the guest: radius and height in studs, speed and spin in radians per second (negative: the other way),
    tilt in degrees, bob in studs. The label must contain "Glow": the installer makes only such parts Neon, and
    an orbit that does not glow is lost against the room's lights."""
    if "Glow" not in label:
        raise ValueError(f"orbit label {label!r} must contain 'Glow'")
    ob.name = ob.data.name = f"O_{label}"
    ob["orbit"] = json.dumps({"count": count, "radius": radius, "height": height, "speed": speed, "tilt": tilt, "spin": spin, "bob": bob})
    return ob


def pieces():
    return [o for o in kit.parts() if o.name.startswith("C_")]


def orbits():
    return [o for o in kit.parts() if o.name.startswith("O_")]


def _tris(ob):
    return sum(len(p.vertices) - 2 for p in ob.data.polygons)


def drawn_tris():
    """What a guest draws: the costume, plus every copy of every orbit mesh."""
    total = sum(_tris(o) for o in pieces())
    for o in orbits():
        total += _tris(o) * json.loads(o["orbit"])["count"]
    return total


# ---- the fit check -------------------------------------------------------------------------------------------


def pose_of(pose, sign):
    """A function part -> its transform in the pose (rotations about each joint's rest pivot, down the R15 chain)."""
    by_child = {j["child"]: j for j in PROXY[WHICH]["joints"]}
    cache = {}

    def of(part):
        if part in cache:
            return cache[part]
        joint = by_child.get(part)
        matrix = Matrix.Identity(4)
        if joint is not None:
            matrix = of(joint["parent"])
            if joint["name"] in pose:
                axis, degrees = pose[joint["name"]]
                about = Vector((-axis[0], axis[2], axis[1]))  # Roblox axis -> Blender axis (Space.at is a true rotation)
                pivot = Vector(S.at(joint["pos"]))
                matrix = matrix @ Matrix.Translation(pivot) @ Matrix.Rotation(math.radians(degrees * sign), 4, about) @ Matrix.Translation(-pivot)
        cache[part] = matrix
        return matrix

    return of


def _depth(piece, piece_matrix, part, part_matrix):
    """How far two things sit inside each other, in studs (0 when they don't): the deepest vertex of the piece inside
    the body part's box, or the deepest of 27 points of the box (corners, edge and face middles, centre) inside the
    piece. The R15 parts are boxes in the proxy."""
    box = PROXY[WHICH]["parts"][part]
    centre = Vector(S.at(box["pos"]))
    half = Vector(Space.dims(box["size"])) / 2
    back = part_matrix.inverted()
    deepest = 0.0
    for vertex in piece.data.vertices:
        local = back @ (piece_matrix @ vertex.co) - centre
        deepest = max(deepest, min(half.x - abs(local.x), half.y - abs(local.y), half.z - abs(local.z)))
    tree = BVHTree.FromPolygons([piece_matrix @ v.co for v in piece.data.vertices], [tuple(p.vertices) for p in piece.data.polygons])
    for ix in (-1, 0, 1):
        for iy in (-1, 0, 1):
            for iz in (-1, 0, 1):
                point = part_matrix @ (centre + Vector((half.x * ix, half.y * iy, half.z * iz)))
                found, normal, _, distance = tree.find_nearest(point)
                if found is not None and (point - found).dot(normal) < 0:
                    deepest = max(deepest, distance)
    return deepest


def _socket_shift(attachment, which):
    """Where a piece moves when it is worn by body `which` instead of the default: the Accessory weld keeps the piece
    at the same offset from its socket, and the sockets of a taller or wider guest are elsewhere."""
    here = Vector(S.at(PROXY[which]["attachments"][attachment]["cf"][:3]))
    modelled = Vector(S.at(PROXY["default"]["attachments"][attachment]["cf"][:3]))
    return Matrix.Translation(here - modelled)


def fit_check():
    """Poses every piece (it moves with the body part of its socket) on EVERY measured body (the default R15 and
    the 20 guest looks) and measures how deep it sinks into the OTHER body parts, which are the R15 boxes of the
    proxy. Sinking more than at rest, by FIT_SLACK, is a fail: the piece would cut into an arm or a leg when the
    guest dances or sits (the sit pose is what catches coat panels and skirts on the thighs)."""
    global WHICH
    fails = []
    kept = WHICH
    for which in variants():
        WHICH = which
        rest = pose_of({}, 1)
        for piece in pieces():
            own = ATTACHMENTS[piece["attachment"]]
            shift = _socket_shift(piece["attachment"], which)
            base = {part: _depth(piece, rest(own) @ shift, part, rest(part)) for part in PROXY[which]["parts"] if part != own}
            for name, pose in POSES.items():
                for sign in (1, -1):
                    of = pose_of(pose, sign)
                    for part, was in base.items():
                        now = _depth(piece, of(own) @ shift, part, of(part))
                        if now > was + FIT_SLACK:
                            fails.append(f"{piece.name} on {which} sinks {now:.2f} studs into {part} in pose {name} ({'+' if sign > 0 else '-'}), {was:.2f} at rest")
    WHICH = kept
    return fails


def check_look(rarity):
    """The gate for one look. Returns (failures, drawn triangles)."""
    tier = TIERS[rarity]
    fails, names = [], set()
    bpy.context.view_layer.update()
    for ob in kit.parts():
        if ob.name in names:
            fails.append(f"duplicate name {ob.name}")
        names.add(ob.name)
        if not (ob.name.startswith("C_") or ob.name.startswith("O_")):
            fails.append(f"{ob.name}: a guest object must be named C_<Attachment>_<label> or O_<label>")
            continue
        passed, found, report = lf.gate(ob, "hero", symmetric="X" if ob.get("symmetric") else None)
        print(f"  {ob.name}: {report['tris']} tris, {report['dimensions']}, {'ok' if passed else found}")
        fails += [f"{ob.name}: {f}" for f in found]
        if report["tris"] > MESH_MAX:
            fails.append(f"{ob.name}: {report['tris']} tris, over {MESH_MAX}")
    drawn = drawn_tris()
    if drawn > tier["budget"]:
        fails.append(f"draws {drawn} tris, over the {rarity} budget {tier['budget']}")
    fails += fit_check()
    return fails, drawn


# ---- renders -------------------------------------------------------------------------------------------------


def place_orbits(scale=1.0):
    """Stage copies of every orbit mesh at their orbit positions (the originals sit at the origin and are hidden
    from the render). Returns the copies; remove_orbits puts everything back."""
    copies = []
    for ob in orbits():
        o = json.loads(ob["orbit"])
        ob.hide_render = True
        for i in range(o["count"]):
            angle = 2 * math.pi * i / o["count"]
            flat = Vector((o["radius"] * math.cos(angle), 0, o["radius"] * math.sin(angle)))
            tilted = Matrix.Rotation(math.radians(o["tilt"]), 3, "Z") @ flat
            at = S.at((tilted.x * scale, (o["height"] + tilted.y) * scale, tilted.z * scale))
            copy = ob.copy()
            copy.name = f"StageOrbit_{ob.name}_{i}"
            copy.hide_render = False
            copy.matrix_world = Matrix.Translation(at) @ Matrix.Scale(scale, 4)
            bpy.context.scene.collection.objects.link(copy)
            copies.append(copy)
    return copies


def remove_orbits(copies):
    for copy in copies:
        bpy.data.objects.remove(copy, do_unlink=True)
    for ob in orbits():
        ob.hide_render = False


def _lit_stage(rarity):
    kit.stage(figure_at=None)
    colour = TIERS[rarity]["colour"]
    kit.light((6, -9, 9), rgb(255, 214, 180), 700, size=6)
    kit.light((-8, -3, 7), rgb(*colour), 500, size=6)
    kit.light((0, 8, 6), rgb(170, 150, 255), 300, size=6)


def _shoot(name, eye, target, lens=45, size=(640, 800), samples=32):
    kit.render(os.path.join(REVIEW, name + ".png"), eye, target, lens=lens, size=size, samples=samples)


def sheet(role, rarity, bodies):
    """Front, three-quarter, back and side views with the orbits in place, a close-up of the head, and the poses."""
    copies = place_orbits()
    _lit_stage(rarity)
    aim = (0, 0, 3.2)
    r = 15
    for view, eye in (("front", (0, -r, 3.4)), ("q3", (r * 0.7, -r * 0.7, 4.2)), ("back", (0, r, 3.4)), ("side", (r, 0, 3.4))):
        _shoot(f"{role}_{view}", eye, aim)
    _shoot(f"{role}_head", (0, -5, 5.6), (0, 0, 5.2), lens=50, size=(640, 640))
    # Poses: the proxy and every piece move together.
    for name in ("arms_out_up", "sit", "bend"):
        for sign in (1, -1):
            of = pose_of(POSES[name], sign)
            for part, body in bodies.items():
                body.matrix_world = of(part)
            for piece in pieces():
                piece.matrix_world = of(ATTACHMENTS[piece["attachment"]])
            _shoot(f"{role}_pose_{name}_{'p' if sign > 0 else 'm'}", (0, -r, 3.4), aim, size=(480, 600), samples=24)
            for ob in list(bodies.values()) + pieces():
                ob.matrix_world = Matrix.Identity(4)
    remove_orbits(copies)


def silhouette(role):
    """The front view as a solid black shape on white, 64 px tall: it must still read as the guest (rubric V1)."""
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "FLAT"
    scene.display.shading.color_type = "SINGLE"
    scene.display.shading.single_color = (0, 0, 0)
    scene.world.color = (1, 1, 1)
    scene.render.resolution_x, scene.render.resolution_y = 640, 800
    camera = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    camera.data.lens = 45
    camera.location = (0, -15, 3.4)
    camera.rotation_euler = (Vector((0, 0, 3.2)) - Vector(camera.location)).to_track_quat("-Z", "Y").to_euler()
    scene.collection.objects.link(camera)
    scene.camera = camera
    copies = place_orbits()
    for ob in bpy.data.objects:
        if ob.name == "StageFloor":
            ob.hide_render = True
    path = os.path.join(REVIEW, f"{role}_silhouette.png")
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    remove_orbits(copies)
    bpy.data.objects.remove(camera, do_unlink=True)
    image = bpy.data.images.load(path)
    image.scale(51, 64)
    image.filepath_raw = path.replace(".png", "_64px.png")
    image.file_format = "PNG"
    image.save()


def lineup(role, rarity, bodies):
    """The guest at its real size beside a plain common guest and the 5-stud figure the other models use. Run last:
    it scales the costume and the proxy it is given (the one `proxy()` made for the build). The orbit meshes are NOT
    scaled here: `place_orbits(scale)` scales their copies, and scaling both made them 4.8x at 2.2x."""
    scale = TIERS[rarity]["scale"]
    for ob in pieces() + list(bodies.values()):
        ob.data.transform(Matrix.Scale(scale, 4))
        ob.data.update()
    proxy("default", dx=-6.0, prefix="StageCommon")
    copies = place_orbits(scale)
    _lit_stage(rarity)
    bpy.ops.mesh.primitive_cylinder_add(radius=0.9, depth=5, location=(S.at((6.0, 2.5, 0))[0], 0, 2.5))
    bpy.context.object.name = "StageFigure"
    kit.boxes("StageDoorBar", [((9.0, 0.08, 0.08), (0, 3.0, DOOR_HEIGHT))], rgb(255, 255, 255), bevel=0, glow=2.0)
    _shoot(f"{role}_lineup", (0, -26, 7), (0, 0, 5.5), lens=40, size=(1000, 700))
    remove_orbits(copies)


# ---- export --------------------------------------------------------------------------------------------------


def export(role, rarity, drawn):
    """Writes art/models/guests/<role>.glb and <role>.json (what the installer needs)."""
    os.makedirs(OUT, exist_ok=True)
    kit.export(role, "guests")
    manifest = {
        "role": role,
        "rarity": rarity,
        "scale": TIERS[rarity]["scale"],
        "budget": TIERS[rarity]["budget"],
        "drawnTris": drawn,
        "costume": [{"name": o.name, "attachment": o["attachment"], "look": list(o["look"])} for o in pieces()],
        "orbits": [{"name": o.name, "look": list(o["look"]), **json.loads(o["orbit"])} for o in orbits()],
    }
    with open(os.path.join(OUT, role + ".json"), "w", encoding="utf-8") as file:
        json.dump(manifest, file, indent=1, sort_keys=True)
    return manifest


# ---- helpers for the looks -----------------------------------------------------------------------------------


def pos(part):
    """A body part's centre in Roblox numbers, from the measured proxy."""
    return tuple(PROXY[WHICH]["parts"][part]["pos"])


def size(part):
    """A body part's size in Roblox numbers."""
    return tuple(PROXY[WHICH]["parts"][part]["size"])


def socket(name):
    """An attachment's position in Roblox numbers (rest pose, feet at y = 0)."""
    return tuple(PROXY[WHICH]["attachments"][name]["cf"][:3])


def note_mesh(colour, glow=1.0):
    """A music note about 0.6 studs tall, centred on the origin, facing -Y: the rare and epic orbit mesh."""
    head = kit.balls("tmp_note_head", [((0.15, 0.1, 0.11), (-0.08, 0, -0.2))], colour, subdivisions=1, glow=glow)
    stem = kit.boxes("tmp_note_stem", [((0.05, 0.05, 0.52), (0.03, 0, 0.06))], colour, bevel=0, glow=glow)
    flag = kit.boxes("tmp_note_flag", [((0.2, 0.05, 0.08), (0.13, 0, 0.3))], colour, bevel=0, glow=glow)
    return kit.join("tmp_note", [head, stem, flag])


# ---- the installer -------------------------------------------------------------------------------------------


def _lua(value):
    if isinstance(value, dict):
        return "{ " + ", ".join(f'["{k}"] = {_lua(v)}' for k, v in sorted(value.items())) + " }"
    if isinstance(value, list):
        return "{ " + ", ".join(_lua(v) for v in value) + " }"
    if isinstance(value, str):
        return json.dumps(value)
    if isinstance(value, bool):
        return "true" if value else "false"
    return repr(value)


def write_installer():
    """Writes art/models/guests/install_guests.luau from the template, with every manifest and the R15 sockets in it."""
    os.makedirs(OUT, exist_ok=True)
    manifests = {}
    if os.path.isdir(OUT):
        for name in sorted(os.listdir(OUT)):
            if name.endswith(".json"):
                with open(os.path.join(OUT, name), encoding="utf-8") as file:
                    manifest = json.load(file)
                manifests[manifest["role"]] = manifest
    sockets = {name: PROXY["default"]["attachments"][name] for name in ATTACHMENTS if name in PROXY["default"]["attachments"]}
    with open(os.path.join(HERE, "install_guests.template.luau"), encoding="utf-8") as file:
        source = file.read()
    source = source.replace("{} --[[MANIFEST]]", _lua(manifests)).replace("{} --[[ATTACH]]", _lua(sockets))
    with open(os.path.join(OUT, "install_guests.luau"), "w", encoding="utf-8") as file:
        file.write(source)
```

- [ ] **Step 2: Create `tools/models/guests/build_guests.py`**

```python
"""Builds the guest looks: checks each one, renders its review sheet, writes its GLB and manifest, and rewrites the installer.

blender -b --factory-startup --python tools/models/guests/build_guests.py -- [promoter dancer ...] [--no-render]
Without names it builds every look that exists. A look that fails its gate writes nothing.
"""
import importlib
import os
import sys

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import lib  # noqa: E402

# Role -> rarity, from the contract (docs/superpowers/plans/2026-11-17-guests-who-stay-00-contract.md).
RARITY = {
    "promoter": "rare", "dancer": "rare", "skater": "rare", "influencer": "rare",
    "streamer": "epic", "rapper": "epic", "football_star": "epic",
    "movie_star": "legendary", "champion": "legendary", "famous_dj": "legendary",
    "alien": "secret", "robot_dj": "secret", "time_traveller": "secret",
}  # fmt: skip
MODULES = ("rare", "epic", "legendary", "secret")


def builders():
    found = {}
    for name in MODULES:
        if os.path.exists(os.path.join(os.path.dirname(os.path.abspath(__file__)), name + ".py")):
            found.update(importlib.import_module(name).LOOKS)
    return found


def main():
    args = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    render = "--no-render" not in args
    roles = [a for a in args if not a.startswith("--")]
    lib.load_proxy()
    made = builders()
    failed = {}
    for role in roles or sorted(made, key=list(RARITY).index):
        rarity = RARITY[role]
        lib.kit.clear()
        bodies = lib.proxy()
        made[role](lib, rarity)
        fails, drawn = lib.check_look(rarity)
        print(f"== {role} ({rarity}): draws {drawn} of {lib.TIERS[rarity]['budget']} tris {'ok' if not fails else fails}")
        if render:
            lib.sheet(role, rarity, bodies)
            lib.silhouette(role)
        if fails:
            failed[role] = fails
            continue
        lib.export(role, rarity, drawn)
        if render:
            lib.lineup(role, rarity, bodies)
    lib.write_installer()
    print(f"FAILED: {failed}" if failed else "ALL PASSED")


main()
```

- [ ] **Step 3: Create `tools/models/guests/install_guests.template.luau`**

```lua
--!strict
-- Files the guests' costumes where the game finds them: ServerStorage > Art > guests > <role>. Dev tool, not game code.
-- tools/models/guests/build_guests.py makes art/models/guests/install_guests.luau from this, with every look's
-- colours, sockets and orbit numbers in it: run that one in Studio's Command Bar (or through the MCP in Edit) once
-- the GLBs are in the Workspace (see docs/superpowers/plans/2026-11-17-guests-who-stay-7-looks.md).
--
-- Result, per role, a Model with attributes Rarity, Role, Scale (the look's size in the rarity table) and DrawnTris:
--   Costume   one Accessory per piece. Handle is the mesh; its Attachment is named like the R15 socket (HatAttachment...)
--             and sits so that Humanoid:AddAccessory puts the piece exactly where it was modelled.
--   Orbit     one MeshPart per orbit mesh, centred on the origin, with attributes OrbitCount, OrbitRadius, OrbitHeight,
--             OrbitSpeed, OrbitTilt, OrbitSpin, OrbitBob (studs at scale 1, radians per second, degrees).
-- The GLBs lose their colours on import, so every part is coloured here from the manifest.

local ServerStorage = game:GetService("ServerStorage")

local MANIFEST: { [string]: any } = {} --[[MANIFEST]]
local SOCKETS: { [string]: any } = {} --[[ATTACH]]

local art = ServerStorage:FindFirstChild("Art")
if not art then
	art = Instance.new("Folder")
	art.Name = "Art"
	art.Parent = ServerStorage
end
local guests = (art :: Instance):FindFirstChild("guests")
if not guests then
	guests = Instance.new("Folder")
	guests.Name = "guests"
	guests.Parent = art
end

local function findMarker(root: Instance, prefix: string): BasePart?
	for _, item in root:GetDescendants() do
		if item:IsA("BasePart") and string.sub(item.Name, 1, #prefix) == prefix then
			return item
		end
	end
	return nil
end

-- Colour, material and the flags of anything worn: no mass, no collision, no touch.
local function setUp(part: MeshPart, look: { number })
	part.Color = Color3.fromRGB(look[1], look[2], look[3])
	part.Material = if look[4] >= 0.5 then Enum.Material.Metal else Enum.Material.SmoothPlastic
	if string.find(part.Name, "Glow", 1, true) then
		part.Material = Enum.Material.Neon
	end
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Massless = true
	part.CastShadow = false
end

local installed = 0
for _, root in workspace:GetChildren() do
	local pivot = findMarker(root, "PIVOT__guests__")
	local front = findMarker(root, "FRONT")
	if pivot and front and root:IsA("Model") then
		local role = string.match(pivot.Name, "^PIVOT__guests__(.+)$")
		local manifest = if role then MANIFEST[role] else nil
		if role and manifest then
			local distance = (front.Position - pivot.Position).Magnitude
			if math.abs(distance - 1) > 0.01 then
				warn(
					("[InstallGuests] %s: 1 stud in the model is %.3f studs here, so its scale is off"):format(
						role,
						distance
					)
				)
			end
			root.PrimaryPart = nil -- a model with a PrimaryPart ignores WorldPivot (docs/traps.md)
			root.WorldPivot = CFrame.lookAt(pivot.Position, front.Position)
			root:PivotTo(CFrame.new()) -- feet at the origin, facing -Z: the rest pose the sockets were measured in
			pivot:Destroy()
			front:Destroy()

			local byName: { [string]: MeshPart } = {}
			for _, item in root:GetDescendants() do
				if item:IsA("MeshPart") then
					byName[item.Name] = item -- a mesh takes its Blender mesh's name (docs/art-pipeline.md)
				end
			end

			local model = Instance.new("Model")
			model.Name = role
			model:SetAttribute("Rarity", manifest.rarity)
			model:SetAttribute("Role", role)
			model:SetAttribute("Scale", manifest.scale)
			model:SetAttribute("DrawnTris", manifest.drawnTris)
			local costume = Instance.new("Folder")
			costume.Name = "Costume"
			costume.Parent = model
			local orbit = Instance.new("Folder")
			orbit.Name = "Orbit"
			orbit.Parent = model

			for _, piece in manifest.costume do
				local part = byName[piece.name]
				local socket = SOCKETS[piece.attachment]
				if part and socket then
					setUp(part, piece.look)
					local accessory = Instance.new("Accessory")
					accessory.Name = piece.name
					local restSocket = CFrame.new(table.unpack(socket.cf))
					local attachment = Instance.new("Attachment")
					attachment.Name = piece.attachment
					attachment.CFrame = part.CFrame:ToObjectSpace(restSocket)
					part.Anchored = false
					part.Name = "Handle"
					attachment.Parent = part
					part.Parent = accessory
					accessory.Parent = costume
				else
					warn(("[InstallGuests] %s: no mesh or socket for %s"):format(role, piece.name))
				end
			end
			for _, spec in manifest.orbits do
				local part = byName[spec.name]
				if part then
					setUp(part, spec.look)
					part.Anchored = true
					part.CFrame = CFrame.new() -- authored round the origin; the client places the copies
					part:SetAttribute("OrbitCount", spec.count)
					part:SetAttribute("OrbitRadius", spec.radius)
					part:SetAttribute("OrbitHeight", spec.height)
					part:SetAttribute("OrbitSpeed", spec.speed)
					part:SetAttribute("OrbitTilt", spec.tilt)
					part:SetAttribute("OrbitSpin", spec.spin)
					part:SetAttribute("OrbitBob", spec.bob)
					part.Parent = orbit
				else
					warn(("[InstallGuests] %s: no mesh for %s"):format(role, spec.name))
				end
			end

			local old = (guests :: Instance):FindFirstChild(role)
			if old then
				old:Destroy()
			end
			model.Parent = guests
			root:Destroy()
			installed += 1
			print(
				("[InstallGuests] guests > %s: %d pieces, %d orbit meshes"):format(
					role,
					#manifest.costume,
					#manifest.orbits
				)
			)
		end
	end
end
print(("[InstallGuests] %d looks filed. Save the place to keep them."):format(installed))
```

- [ ] **Step 4: Check the files**

Run: `py -m py_compile tools/models/guests/lib.py tools/models/guests/build_guests.py tools/models/guests/collect_proxy.py`
Expected: no output.
Run: `bash tools/check.sh`
Expected: PASSED (Selene and StyLua look at `tools/`; if StyLua wants a different layout for the template, run `~/.rokit/bin/stylua tools/models/guests/install_guests.template.luau tools/models/guests/measure_r15.luau` and re-run).
Run the driver with no looks yet: `"/c/Program Files/Blender Foundation/Blender 5.2/blender.exe" -b --factory-startup --python tools/models/guests/build_guests.py`
Expected: it prints `ALL PASSED` and writes `art/models/guests/install_guests.luau` (with `MANIFEST` empty).

- [ ] **Step 5: Commit** (the generated installer is committed once it has content, in Task 3; leave it out now)

```bash
git add tools/models/guests/lib.py tools/models/guests/build_guests.py tools/models/guests/install_guests.template.luau
git commit -m "Guest looks: Blender library (proxy, gates, pose-fit check, renders, export) and installer template

Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>"
```

---

### Task 3: The first rare look, the promoter (the worked example)

**Files:**
- Create: `tools/models/guests/rare.py`

- [ ] **Step 1: Create `tools/models/guests/rare.py`** with the helper for the shared notes and the promoter:

```python
"""The four rare looks (docs/superpowers/plans/2026-11-17-guests-who-stay-7-looks.md): one standout piece each, and
a ring of three music notes."""


def _notes(lib, rarity):
    tier = lib.TIERS[rarity]
    lib.orbit(lib.note_mesh(lib.rgb(*tier["glow"])), "notesGlow", 3, 2.2, 3.2, 1.2, spin=2.0, bob=0.15)


def promoter(lib, rarity):
    """The standout piece: a sharp blazer with a glowing pocket square."""
    S, rgb = lib.S, lib.rgb
    ux, uy, uz = lib.pos("UpperTorso")
    sx, sy, sz = lib.size("UpperTorso")
    navy, edge = rgb(34, 40, 82), rgb(80, 160, 255)
    # The body of the blazer and its lapels (one colour, one object, at the chest socket).
    body = S.boxes(
        "tmp_body",
        [
            ((sx + 0.3, sy + 0.1, sz + 0.3), (ux, uy, uz)),
            ((0.34, sy * 0.8, 0.12), (ux - 0.42, uy + 0.1, uz - sz / 2 - 0.2), (0, 0, 18)),
            ((0.34, sy * 0.8, 0.12), (ux + 0.42, uy + 0.1, uz - sz / 2 - 0.2), (0, 0, -18)),
        ],
        navy,
        bevel=0.1,
        segments=2,
    )
    lib.costume(body, "BodyFrontAttachment", "blazer", symmetric=True)
    # Short sleeves: each on its shoulder socket, a little wider than the upper arm and only over its top half. A rigid
    # piece cannot bend with the elbow, so it must stop well above it (the fit check measures this).
    for side, socket in ((1, "LeftShoulderAttachment"), (-1, "RightShoulderAttachment")):
        part = "LeftUpperArm" if side == 1 else "RightUpperArm"
        ax, ay, az = lib.pos(part)
        wx, wy, wz = lib.size(part)
        sleeve = S.boxes("tmp_sleeve" + str(side), [((wx + 0.2, wy * 0.5, wz + 0.2), (ax, ay + wy / 2 + 0.05 - wy * 0.25, az))], navy, bevel=0.1, segments=2)
        lib.costume(sleeve, socket, "sleeve" + ("L" if side == 1 else "R"))
    # A glowing pocket square on the chest, clear of the lapels.
    square = S.boxes("tmp_square", [((0.3, 0.26, 0.06), (ux + 0.8, uy - 0.2, uz - sz / 2 - 0.2))], rgb(*lib.TIERS[rarity]["glow"]), bevel=0.02, glow=1.0)
    lib.costume(square, "BodyFrontAttachment", "pocketGlow")
    _notes(lib, rarity)


LOOKS = {"promoter": promoter}
```

- [ ] **Step 2: Build it**

Run: `"/c/Program Files/Blender Foundation/Blender 5.2/blender.exe" -b --factory-startup --python tools/models/guests/build_guests.py -- promoter`
Expected: a line `== promoter (rare): draws <N> of 2000 tris ok` and `ALL PASSED`, files `art/models/guests/promoter.glb`, `promoter.json`, `install_guests.luau`, and about 14 PNGs in `art/review/guests/` (`promoter_front`, `_q3`, `_back`, `_side`, `_head`, six `_pose_...`, `_silhouette`, `_silhouette_64px`, `_lineup`). About 40 seconds.

- [ ] **Step 3: Calibrate on the real body.** If the fit check fails on the real measurement while the pose renders look fine (or passes while they show a piece cutting in), change `FIT_SLACK` in `lib.py`, say why in the commit message, and add the rule and the number to `docs/traps.md` in the same commit (CLAUDE.md: every failure leaves a written rule; `docs/traps.md` is in this plan's row of the contract's ownership table, for this one rule). Do not loosen it to get one look through: loosen it only when the renders agree.

- [ ] **Step 4: LOOK at every image** (`Read` the PNGs; the skill says the renders are not optional). Score the look with the visual rubric V1-V9 from the skill (accept 14/18, no zero). Mandatory checks, each written down in the task's report: V1 (`promoter_silhouette_64px.png` reads as a guest with a jacket), the blazer sits on the torso (no floating, no burying), the sleeves stop above the elbow, the pose renders show no piece cutting into a limb, the notes ring is readable in `promoter_q3.png`, the lineup shows the guest the size of a normal guest.

- [ ] **Step 5: Commit** (only the four review images Filip will look at; the other renders stay on disk until the look is uploaded, they are large)

```bash
git add tools/models/guests/rare.py art/models/guests/promoter.glb art/models/guests/promoter.json art/models/guests/install_guests.luau art/review/guests/promoter_front.png art/review/guests/promoter_q3.png art/review/guests/promoter_lineup.png art/review/guests/promoter_silhouette_64px.png
git commit -m "Guest looks: the promoter (rare), first look through the whole pipeline

Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>"
```

---

### Task 4: The other three rare looks

**Files:**
- Modify: `tools/models/guests/rare.py` (add `dancer`, `skater`, `influencer` and add them to `LOOKS`)

For each of the three, in this order: `dancer`, `skater`, `influencer`.

- [ ] **Step 1: Write the look's function** next to `promoter`, after the promoter's pattern; the table row is the brief (pieces, sockets, slices, orbit numbers); `lib.check_look` must pass. Same shape: `def dancer(lib, rarity):`, the pieces from the table (socket, what, slice), body positions from `lib.pos`, `lib.size`, `lib.socket`, `lib.costume(ob, "<Socket>", "<label>", symmetric=...)` on every piece, then `_notes(lib, rarity)`. Follow the skill's order for each piece: blockout the big shape, check it in a render, then the medium and small shapes, then `bevel` through the kit's helpers (`segments=1`, at most 2 on anything small). Add the function to `LOOKS`:

```python
LOOKS = {"promoter": promoter, "dancer": dancer, "skater": skater, "influencer": influencer}
```

Real shapes for these (use the kit's `S.boxes`, `S.balls`, `S.lathe`, `S.tube`, `kit.ring`, `kit.join`; the promoter shows the style): the dancer's vest is a short torso box with a plain V front and three rows of small glowing sequin dots in one `Glow` object; the skater's cap is a half-ball crown (`S.balls` with flat radii) and a flat curved brim turned to the back (`Space.turn`); the influencer's sunglasses are two discs (`S.lathe` or a flattened `S.balls`) joined by a bar, frames in one object and lenses in a separate `...Glow` object.

- [ ] **Step 2: Build it**

Run: `"/c/Program Files/Blender Foundation/Blender 5.2/blender.exe" -b --factory-startup --python tools/models/guests/build_guests.py -- <role>`
Expected: `== <role> (rare): draws <N> of 2000 tris ok`, `ALL PASSED`. If it prints failures, fix the shapes (not the thresholds) and run again.

- [ ] **Step 3: LOOK at every image and score it** exactly as Task 3, Step 4, plus the check in the table's last column.

- [ ] **Step 4: Commit one look at a time**

```bash
git add tools/models/guests/rare.py art/models/guests/<role>.glb art/models/guests/<role>.json art/models/guests/install_guests.luau art/review/guests/<role>_front.png art/review/guests/<role>_q3.png art/review/guests/<role>_lineup.png art/review/guests/<role>_silhouette_64px.png
git commit -m "Guest looks: the <role> (rare)

Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>"
```

---

### Task 5: Filip approves the rare looks (Filip's step)

Nothing is uploaded until Filip has seen the renders and said yes. The agent does this one.

- [ ] **Step 1:** Make one comparison sheet so Filip can judge the four together: for each role open `art/review/guests/<role>_q3.png` and `<role>_lineup.png` (the files are in the repo; the agent shows them to Filip with the `Read` tool or the Artifact tool, one message, 8 images, and says where the other renders are).
- [ ] **Step 2: Ask Filip exactly this**, in plain words: "These are the four rare guests. Is each one (1) crazy enough for a rare, (2) clearly different from a normal guest at a glance, (3) fine to be in a kids' game? Say yes, or tell me what to change for each: shape, colour, what spins." Also ask the content question: "Does any of them look like a real person or a brand to you?"
- [ ] **Step 3:** Change what he asks (Tasks 3-4 loop, rebuild, show again). Record his answer for each role (yes, or the change) in the commit message of the next commit. Do not upload a role that did not get a yes.

---

### Task 6: Install the rare looks in a test copy and check they work on the real rigs

**Files:** none changed (this is a check; fixes go back to the look).

- [ ] **Step 1: Get the GLBs into the test copy.** For a quick look **before** uploading, import the GLB with Studio's 3D Importer: Home tab, Import 3D (Filip's click: it is a Studio dialog; if the agent cannot click it, Filip does this one and says when it is done), choose `art/models/guests/<role>.glb`, and put the result in the Workspace. Do this in a **test copy**, never Filip's open "grow a club".
- [ ] **Step 2: Run the installer.** Run `art/models/guests/install_guests.luau` in the Command Bar (or with `execute_luau` in Edit mode). Expected output: `[InstallGuests] guests > <role>: <n> pieces, <m> orbit meshes` for each imported role, and `N looks filed`. A `[InstallGuests] ... no mesh or socket for ...` warning means a name did not survive the import (the importer names a part after its mesh): fix the name in `lib` and rebuild, do not edit it in Studio.
- [ ] **Step 3: Check the structure.** With `execute_luau`:

```lua
local look = game.ServerStorage.Art.guests:FindFirstChild("promoter")
assert(look, "promoter is not in ServerStorage > Art > guests")
print(look:GetAttribute("Rarity"), look:GetAttribute("Scale"), look:GetAttribute("DrawnTris"))
for _, accessory in look.Costume:GetChildren() do
	local handle = accessory:FindFirstChild("Handle")
	assert(handle and handle:FindFirstChildWhichIsA("Attachment"), accessory.Name .. " has no Handle or Attachment")
	print(accessory.Name, handle.Attachment.Name, handle.Massless, handle.CanCollide)
end
for _, part in look.Orbit:GetChildren() do
	print(part.Name, part:GetAttribute("OrbitCount"), part:GetAttribute("OrbitRadius"), part:GetAttribute("OrbitSpeed"))
end
```

Expected: `rare 1 <tris>`, one line per piece with its socket name, `true false`, and one line per orbit mesh with its numbers.

- [ ] **Step 4: Put the look on the real guest bodies.** Start Play in the test copy and run on the server (this puts the look on all 20 guest rigs in a row, at the real size, and plays a dance and the sit clip on them):

```lua
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local role = "promoter"
local look = game.ServerStorage.Art.guests[role]
local clips = require(ReplicatedStorage.Shared.Config.Guests).clips
local folder = Instance.new("Folder")
folder.Name = "FitTest"
folder.Parent = workspace
for index, source in ReplicatedStorage.GuestRigs:GetChildren() do
	local rig = source:Clone()
	rig.Parent = folder
	rig:PivotTo(CFrame.new((index - 1) * 8, 8, 0))
	local humanoid = rig:FindFirstChildOfClass("Humanoid") :: Humanoid
	for _, accessory in look.Costume:GetChildren() do
		humanoid:AddAccessory(accessory:Clone())
	end
	rig:ScaleTo(look:GetAttribute("Scale"))
	local animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator", humanoid)
	local clip = Instance.new("Animation")
	clip.AnimationId = if index % 2 == 0 then clips.dances[1] else clips.sit
	animator:LoadAnimation(clip):Play()
end
```

Then take screenshots with `screen_capture` of the row from the front and the side (after pressing nothing: the camera is Filip's; place the camera with `workspace.CurrentCamera.CFrame` set from `execute_luau` on the client, or look from the Studio view if the capture is of the edit view). LOOK at them. Expected: every piece sits where the render showed; nothing is left behind when the guest dances or sits; the pieces scale with the rig (`ScaleTo`). **If a piece does not follow `ScaleTo`, or sits off on the tallest or widest body, write down which rig and which piece** and report it for plan 3 (the contract's `GuestRigs`): that is its job to solve (scale the accessory handles with the rig), not this plan's.

- [ ] **Step 5: Clean up.** Destroy the `FitTest` folder and stop Play. Nothing is saved from this test copy.

---

### Task 7: Upload the rare looks and install them in the place (Filip's sign-in and permissions)

The upload makes permanent assets owned by Filip's account. **Ask Filip before the first upload and say what will happen:** four GLB files, about the size of the files in `art/models/guests/`, uploaded to his Roblox account through Open Cloud, as the 30 earlier models were.

- [ ] **Step 1: What Filip does** (`docs/art-pipeline.md`, "Importing the models into the game"): the game "grow a club" must be published; Open Cloud must have `asset:read` and `asset:write` on for it; and `art/models` must be allowed in Studio's Assistant Settings, MCP Permissions. Filip does this in Studio and Creator Hub with his own sign-in: the agent does not touch his credentials. He says "ready".
- [ ] **Step 2: Upload.** Load the `open_cloud_invoke` tool's schema first (it is a deferred tool: `ToolSearch` with `select:mcp__Roblox_Studio__open_cloud_invoke`). For each approved role, POST `/assets/v1/assets` with the file `art/models/guests/<role>.glb` as `fileContent` and a request part `{ "assetType": "Model", "displayName": "guest_<role>", "description": "DJ Club Tycoon guest look: <Shown name>", "creationContext": { "creator": { "userId": <creatorUserId from art/models/assets.json> } } }` (the same shape as the earlier uploads; the field names are in the Open Cloud Assets API docs, which `docs/art-pipeline.md` points to). Two at a time. Poll `GET /assets/v1/operations/<id>` until `done` and read `response.assetId` and the moderation result. If an upload is refused or the moderation says `Rejected`, report the exact text; do not retry with a changed file without telling Filip.
- [ ] **Step 3: Record the ids.** In `art/models/assets.json`, inside `"assets"` add `"guest_<role>": <id>` for each uploaded role and add the key `"uploaded_guests_rare": "<today's date>"` beside the other `uploaded_*` keys. Change nothing else in the file.
- [ ] **Step 4: Install in the place.** Only with Filip's go: in **"grow a club"**, in Edit mode, `InsertService:LoadAsset(<id>)` for each id, move each result's inner model to the Workspace, run `art/models/guests/install_guests.luau`, then check `ServerStorage > Art > guests > <role>` exists with its `Costume` and `Orbit` folders (Task 6, Step 3 script), and save the place (models live in the place file: a `rojo build` copy does not have them; docs/art-pipeline.md). Filip must have the place open and the Rojo plugin connected before the agent starts.
- [ ] **Step 5: Commit**

```bash
git add art/models/assets.json
git commit -m "Guest looks: upload the four rare looks (asset ids), installed in grow a club

Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>"
```

- [ ] **Step 6:** Delete the extra renders that were not committed (`art/review/guests/<role>_head.png`, `_back.png`, `_side.png`, `_pose_*.png`, `_silhouette.png`) once Filip has said yes to all four.

---

### Task 8: The epic looks (`streamer`, `rapper`, `football_star`)

Same procedure as Tasks 3-7, in the same order, with these differences. **Do not start before Filip's yes in Task 5**: if he asked for a change of style in the rare looks (more colour, more spinning), it applies here too.

**Files:**
- Create: `tools/models/guests/epic.py`

- [ ] **Step 1: Create `epic.py`** with the shared orbit helper, then one function per role from the table. The helper (the lights are small glowing balls; the notes are `lib.note_mesh`):

```python
"""The three epic looks (docs/superpowers/plans/2026-11-17-guests-who-stay-7-looks.md): a costume with a prop in
hand, a ring of lights and a ring of notes going the other way."""


def _orbits(lib, rarity):
    tier = lib.TIERS[rarity]
    glow = lib.rgb(*tier["glow"])
    light = lib.kit.balls("tmp_light", [((0.14, 0.14, 0.14), (0, 0, 0))], glow, subdivisions=1, glow=1.0)
    lib.orbit(light, "lightsGlow", 6, 2.8, 3.0, 1.5, bob=0.1)
    lib.orbit(lib.note_mesh(glow), "notesGlow", 3, 2.2, 4.2, -1.1, spin=-2.0)


LOOKS = {}  # add "streamer": streamer, "rapper": rapper, "football_star": football_star as each is written
```

Each look function ends with `_orbits(lib, rarity)`. The pieces, sockets and slices are in the table; a hand prop is built at the `LeftGrip`/`RightGrip` socket's position (`lib.socket("RightGripAttachment")`), not at the hand's centre; legs carry only shoes (`LeftFootAttachment`, `RightFootAttachment`), built as one half and mirrored (`symmetric=False` per foot, each foot is its own object).
- [ ] **Step 2: Write each function** (`streamer`, `rapper`, `football_star`) after the promoter's pattern, from its table row, ending with `_orbits(lib, rarity)`; `lib.check_look` must pass. Then build, look, score, fix, commit per role, exactly as Task 4 Steps 2-4 with the epic budget (4,000). Expected line: `== <role> (epic): draws <N> of 4000 tris ok`.
- [ ] **Step 3: Filip approves** (Task 5's steps, epic looks; the lineup now shows the 1.2x size).
- [ ] **Step 4: Install check in a test copy** (Task 6 with `role = "<role>"` and `Scale` 1.2; the grips: the prop must sit in the hand while the dance plays).
- [ ] **Step 5: Upload and install** (Task 7; `uploaded_guests_epic` is the date key).

---

### Task 9: The legendary looks (`movie_star`, `champion`, `famous_dj`)

Same procedure, with these differences.

**Files:**
- Create: `tools/models/guests/legendary.py`

- [ ] **Step 1: Create `legendary.py`** with the shared orbits and one function per role. The sparkle is a four-point star made of two crossed thin bars (24 triangles), glowing:

```python
"""The three legendary looks (docs/superpowers/plans/2026-11-17-guests-who-stay-7-looks.md): a full outfit with a
glowing part, two rings and a trail of sparkles."""


def sparkle(lib, glow):
    """A four-point star about 0.4 studs across, centred on the origin, facing -Y."""
    h, w = 0.2, 0.05
    up = lib.kit.boxes("tmp_star_a", [((w, w, h * 2), (0, 0, 0)), ((h * 2, w, w), (0, 0, 0))], glow, bevel=0, glow=1.0)
    return up


def _orbits(lib, rarity, third=None):
    """sparksAGlow and trailGlow for every legendary; sparksBGlow unless `third` gives the look's own third orbit."""
    glow = lib.rgb(*lib.TIERS[rarity]["glow"])
    lib.orbit(sparkle(lib, glow), "sparksAGlow", 8, 3.2, 3.0, 1.6, tilt=20, spin=3.0)
    if third is None:
        lib.orbit(sparkle(lib, glow), "sparksBGlow", 6, 3.8, 3.6, -1.3, tilt=-25, spin=-3.0)
    else:
        third(lib, glow)
    lib.orbit(sparkle(lib, glow), "trailGlow", 10, 2.6, 2.0, 2.2, spin=4.0, bob=1.2)


LOOKS = {}  # add the three roles as each is written
```

The famous DJ passes `third=` a function that builds a record (a flat `lib.kit.lathe` disc with a dark label, glowing ring) and registers it as `lib.orbit(record, "recordsGlow", 4, 3.8, 3.6, -1.3, tilt=-25, spin=3.0)`. The costume pieces, sockets and slices are in the table; pieces larger than the rare ones need more care: split every wide piece at the joint it would cross, and build the coat's skirt panels as two pieces (`WaistFrontAttachment`, `WaistBackAttachment`) that stop above the knee.
- [ ] **Step 2: Write each function** (`movie_star`, `champion`, `famous_dj`) after the promoter's pattern, from its table row, ending with `_orbits(...)`; `lib.check_look` must pass. Then build, look, score, fix, commit per role (budget 6,000). Expected: `== <role> (legendary): draws <N> of 6000 tris ok`. The fit check will take longer here (more vertices): that is expected.
- [ ] **Step 3: Filip approves.** In the lineup the legendary guest is 1.6x: **tell Filip the height numbers** (the render shows a white bar at the floors' door height, 9 studs, from `FloorKit.luau`): the R15 body is about 5 studs tall (the kit's scale figure; Task 1's measurement gives the exact number), so 1.6x is about 8 studs, just under it. Ask him whether a legendary guest should be allowed to be as tall as the door.
- [ ] **Step 4: Install check** (Task 6, `Scale` 1.6) and **Step 5: Upload and install** (Task 7; `uploaded_guests_legendary`).

---

### Task 10: The secret looks (`alien`, `robot_dj`, `time_traveller`)

Same procedure (the fit check now runs on all 21 bodies and takes minutes for these big looks: expected), with these differences; these are the biggest and the strangest, so show Filip a **blockout** (silhouette and front render only: `--no-render` is for tests, so run the normal build and show only `_front`, `_q3` and `_lineup`) before the details are modelled, and ask whether the idea is right before spending the triangles.

**Files:**
- Create: `tools/models/guests/secret.py`

- [ ] **Step 1: Create `secret.py`** with one function per role; no shared orbit helper (each has its own, from the table: ufoGlow and orbsGlow, recordsGlow and notesGlow, clocksGlow and gearsGlow). Build each orbit mesh centred on the origin; a record is a `lib.kit.lathe` disc, a clock a short `lib.kit.lathe` drum with hands as boxes, a gear a `lib.kit.ring` with box teeth, a mini UFO a `lib.kit.lathe` saucer with a glowing dome. The alien's dome head and the robot's head are bigger than the R15 head: build them around `lib.pos("Head")`, 1.5x the head's size, seated so the neck joint still turns them (`HatAttachment`, one Accessory each).
- [ ] **Step 2: Write each function** (`alien`, `robot_dj`, `time_traveller`) after the promoter's pattern, from its table row and its own orbit numbers; `lib.check_look` must pass. Then build, look, score, fix, commit per role (budget 10,000, no mesh over 10,000). Expected: `== <role> (secret): draws <N> of 10000 tris ok`.
- [ ] **Step 3: Filip approves.** The secret guest is 2.2x: about 11 studs (check with Task 1's number), over the 9-stud door. **Tell Filip plainly** (the lineup shows the door bar): a secret guest cannot walk through the floors' doors at that size. Ask what he wants: a smaller secret size (about 1.5x), a taller door, or the guest arriving another way. This is the spec's own open check ("the map checker confirms a 2.2x guest fits the room's paths and seats") and plan 3 owns it: pass his answer on in the report.
- [ ] **Step 4: Install check** (Task 6, `Scale` 2.2) and **Step 5: Upload and install** (Task 7; `uploaded_guests_secret`).

---

### Task 11: Close out

- [ ] **Step 1:** `bash tools/check.sh`. Expected: PASSED.
- [ ] **Step 2:** The final tree: `art/models/guests/` holds 13 `.glb`, 13 `.json` and `install_guests.luau`; `art/models/assets.json` has 13 `guest_*` ids; the place has `ServerStorage > Art > guests` with 13 models.
- [ ] **Step 3: Independent review** (contract rule 8): a fresh reviewer gets the spec, the contract, this plan and the diff. Questions: (1) does every look use only the 18 sockets and stay inside its budget (read the `.json` manifests); (2) do the `.json` orbit numbers match the table; (3) were the renders looked at (the report quotes what was seen); (4) is any look close to a real brand or person. At most 2 rounds, then Filip decides.
- [ ] **Step 4: Report** as the contract asks: Changed / Verified (how) / NOT verified (needs Play or Filip: how the looks animate on the real clips, the phone's frame time with the orbits, the 2.2x door question) / Risks (accessory scaling on `ScaleTo`, the fit threshold is a guess, the importer's naming) / Check in Play.

---

## Self-review against the spec

- "13 looks with the contract's role ids": the table lists all 13 by id, rarity, size and budget; Tasks 3-4 (rare), 8, 9, 10.
- "Costume pieces attach to R15 attachment points so the guests walk, sit and dance with the same animations": `lib.ATTACHMENTS`, the installer's Accessories, the fit check, Task 6 step 4 plays the real clips.
- "Separate small meshes the client spins": the `Orbit` folder and its attributes (the interface section), consumed by plan 3's `Controllers/GuestOrbits`.
- "Triangle budget per guest: rare 2k, epic 4k, legendary 6k, secret 10k; no mesh over 10k": `lib.TIERS`, `MESH_MAX`, `check_look`.
- "Each look is shown to Filip as a render before upload": Task 5 and the approval steps of Tasks 8-10.
- "Until a role's model exists the guest uses today's look": plan 3's rule; nothing here changes it.
- "The map checker confirms a 2.2x guest fits": not done here; the lineup's door bar and Task 10 Step 3 raise it for Filip and plan 3.
- "No real brands, real people's faces or outfits": the naming rules, the table's last column, Task 5's content question, the review question 4.
- "Asset ids are looked up, never invented": Task 7 records ids from the upload results only.
- Names: `lib.costume`, `lib.orbit`, `lib.note_mesh`, `lib.pos`, `lib.size`, `lib.socket`, `lib.check_look`, `lib.sheet`, `lib.silhouette`, `lib.lineup`, `lib.export`, `lib.write_installer` are the same everywhere they appear; `LOOKS` is the registry each module exports.

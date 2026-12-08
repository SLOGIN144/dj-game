--!strict
-- The things that spin round a rare-or-better guest (docs/superpowers/specs/2026-11-17-guests-who-stay-design.md, "The
-- looks": more and wilder the rarer they are). Client only. A guest whose role art has an Orbit folder of meshes gets
-- those spun by their own numbers; a special guest whose role has no art at all yet gets plain notes. A role with art
-- and no orbit meshes (the promoter) gets nothing: Controllers/Guests leaves it out (Util/GuestView.orbitKind).
--
-- Built to cost nothing when nobody needs it (vault: Script Performance, VFX Performance Budgets and Culling):
--   - one shared step, called once a frame by Controllers/Guests with the special guests it moved; it returns at once
--     when there are none and nothing is alive (the idle gate);
--   - only guests on screen and near the camera get pieces, with two distances (`near` to start, `far` to stop) so they
--     do not flicker at the edge, the rarest first, then the nearest (Util/GuestView.pickOrbits);
--   - pools with a cap (Config/GuestView.orbitBudget); nothing is cloned or destroyed per guest;
--   - on a phone or with low graphics fewer, slower pieces and a smaller cap and distance;
--   - the slot lists are made once per rarity or art folder, and all pieces move in one BulkMoveTo.
-- A plain note is an invisible anchored part with a BillboardGui showing the kit's music icon in the rarity's colour.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GuestRarity = require(ReplicatedStorage.Shared.Config.GuestRarity)
local GuestView = require(ReplicatedStorage.Shared.Util.GuestView)
local Types = require(ReplicatedStorage.Shared.Types)
local UiKit = require(ReplicatedStorage.Shared.Config.UiKit)
local View = require(ReplicatedStorage.Shared.Config.GuestView)

local GuestOrbits = {}

-- A special guest to circle this frame: `key` tells it apart from frame to frame (its rig), `position` is its waist,
-- `orbit` the role art's Orbit folder (with meshes in it), or nil for plain notes.
export type Target = { key: Instance, position: Vector3, rarity: Types.Rarity, scale: number, orbit: Instance? }

-- One place a piece goes: an art mesh (`template`) or a plain note (nil), on a ring, as number `index` of it.
type Slot = { template: BasePart?, ring: GuestView.ArtRing, index: number }
type Piece = { part: BasePart, template: BasePart? }
type ArtEntry = { template: BasePart, ring: GuestView.ArtRing }

local folder: Folder? = nil
local notePool: { BasePart } = {}
local meshPool: { [BasePart]: { BasePart } } = {}
local made = 0 -- pieces ever made, never more than the cap
local used: { [Instance]: { Piece } } = {} -- a guest's rig -> its pieces
local lit: { [Instance]: boolean } = {} -- whose pieces were showing last frame
local slotCache: { [string]: { Slot } } = {}
local artCache: { [Instance]: { ArtEntry } } = {}
local moveParts: { BasePart } = {}
local moveFrames: { CFrame } = {}
local candidates: { GuestView.Candidate } = {}
local chosen: { Target } = {}
local chosenSlots: { { Slot } } = {}

local function newNote(): BasePart
	local part = Instance.new("Part")
	part.Name = "Note"
	part.Size = Vector3.one * 0.2
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	local gui = Instance.new("BillboardGui")
	gui.Name = "Gui"
	gui.Size = UDim2.fromScale(View.noteSize, View.noteSize)
	gui.LightInfluence = 0
	gui.AlwaysOnTop = false
	gui.MaxDistance = View.orbitFar * 1.2
	gui.Parent = part
	local image = Instance.new("ImageLabel")
	image.Name = "Image"
	image.BackgroundTransparency = 1
	image.Size = UDim2.fromScale(1, 1)
	image.Image = UiKit.ICONS.music
	image.ScaleType = Enum.ScaleType.Fit
	image.Parent = gui
	return part
end

local function newMesh(template: BasePart): BasePart
	local mesh = template:Clone()
	for _, descendant in mesh:GetDescendants() do
		if descendant:IsA("LuaSourceContainer") then
			descendant:Destroy()
		end
	end
	mesh.Anchored = true
	mesh.CanCollide = false
	mesh.CanQuery = false
	mesh.CanTouch = false
	mesh.CastShadow = false
	return mesh
end

-- A free piece for a slot (`colour` tints a plain note), or nil when the cap is reached.
local function take(template: BasePart?, colour: Color3): BasePart?
	local pool = if template then meshPool[template] else notePool
	local found = if pool then table.remove(pool) else nil
	if not found then
		if made >= View.orbitBudget.notes then
			return nil
		end
		made += 1
		found = if template then newMesh(template) else newNote()
	end
	local piece = found :: BasePart
	if not template then
		((piece:FindFirstChild("Gui") :: BillboardGui):FindFirstChild("Image") :: ImageLabel).ImageColor3 = colour
	end
	piece.Parent = folder
	return piece
end

local function give(pieces: { Piece }, count: number)
	for _ = 1, count do
		local piece = table.remove(pieces)
		if piece then
			piece.part.Parent = nil
			if piece.template then
				local pool = meshPool[piece.template]
				if not pool then
					pool = {}
					meshPool[piece.template] = pool
				end
				table.insert(pool :: { BasePart }, piece.part)
			else
				table.insert(notePool, piece.part)
			end
		end
	end
end

local function attribute(object: Instance, name: string, default: number): number
	local value = object:GetAttribute(name)
	return if typeof(value) == "number" then value else default
end

-- The rings of a role's Orbit folder (read once: art does not change while playing).
local function artRings(orbit: Instance): { ArtEntry }
	local found = artCache[orbit]
	if found then
		return found
	end
	local list: { ArtEntry } = {}
	for _, child in orbit:GetChildren() do
		if child:IsA("BasePart") then
			table.insert(list, {
				template = child,
				ring = {
					count = math.max(1, math.floor(attribute(child, "OrbitCount", 1))),
					radius = attribute(child, "OrbitRadius", 3),
					height = attribute(child, "OrbitHeight", 1),
					speed = attribute(child, "OrbitSpeed", 1),
					tilt = attribute(child, "OrbitTilt", 0),
					spin = attribute(child, "OrbitSpin", 0),
					bob = attribute(child, "OrbitBob", 0),
				},
			})
		end
	end
	artCache[orbit] = list
	return list
end

-- The places for a guest's pieces, made once per art folder (or per rarity for plain notes) and detail.
local function slotsFor(target: Target, small: boolean): { Slot }
	local id = if target.orbit then target.orbit:GetFullName() else target.rarity
	local key = id .. (if small then "/small" else "/full")
	local found = slotCache[key]
	if found then
		return found
	end
	local slots: { Slot } = {}
	local art = if target.orbit then artRings(target.orbit) else {}
	if #art > 0 then
		for _, entry in art do
			local ring = GuestView.lowRing(entry.ring, small)
			for index = 1, ring.count do
				table.insert(slots, { template = entry.template, ring = ring, index = index })
			end
		end
	else
		for _, ring in GuestView.orbitRings(target.rarity, small) do
			local plain: GuestView.ArtRing = {
				count = ring.count,
				radius = ring.radius,
				height = ring.height,
				speed = ring.speed,
				tilt = 0,
				spin = 0,
				bob = 0,
			}
			for index = 1, ring.count do
				table.insert(slots, { template = nil, ring = plain, index = index })
			end
		end
	end
	slotCache[key] = slots
	return slots
end

-- Whether a point is on screen, with a margin so pieces can swing in from the edge.
local function onScreen(camera: Camera, position: Vector3): boolean
	local point = camera:WorldToViewportPoint(position)
	local size = camera.ViewportSize
	local margin = size.Y * 0.1
	return point.Z > 0
		and point.X > -margin
		and point.X < size.X + margin
		and point.Y > -margin
		and point.Y < size.Y + margin
end

-- One frame: gives pieces to the special guests in `targets` that are near and on screen (within the budget), takes
-- them from the ones that are not, and moves them all. `small`: a phone or low graphics.
function GuestOrbits.step(targets: { Target }, camera: Camera, small: boolean)
	-- The idle gate: nobody to circle and nothing alive means nothing to do.
	if #targets == 0 and next(used) == nil then
		return
	end
	local eye = camera.CFrame.Position
	local near = if small then View.orbitNearSmall else View.orbitNear
	local far = if small then View.orbitFarSmall else View.orbitFar
	table.clear(candidates)
	table.clear(chosen)
	table.clear(chosenSlots)
	for _, target in targets do
		local distance = (target.position - eye).Magnitude
		if distance <= (if lit[target.key] then far else near) and onScreen(camera, target.position) then
			local slots = slotsFor(target, small)
			table.insert(candidates, { rarity = target.rarity, distance = distance, notes = #slots })
			table.insert(chosen, target)
			table.insert(chosenSlots, slots)
		end
	end
	local budget = if small then View.orbitBudget.notesSmall else View.orbitBudget.notes
	local picked = GuestView.pickOrbits(candidates, budget, small)

	table.clear(lit)
	table.clear(moveParts)
	table.clear(moveFrames)
	local now = os.clock()
	for _, index in picked do
		local target = chosen[index]
		local slots = chosenSlots[index]
		local pieces = used[target.key] or {}
		used[target.key] = pieces
		lit[target.key] = true
		if #pieces > #slots then
			give(pieces, #pieces - #slots)
		end
		local colour = GuestRarity.byId[target.rarity].colour
		for place, slot in slots do
			local piece = pieces[place]
			if piece and piece.template ~= slot.template then
				-- A different kind of piece than this place needs now: only the last can be handed back in order, so
				-- everything from here on is rebuilt.
				give(pieces, #pieces - place + 1)
				piece = nil
			end
			if not piece then
				local part = take(slot.template, colour)
				if not part then
					break
				end
				piece = { part = part, template = slot.template }
				pieces[place] = piece
			end
			local dx, dy, dz, spin = GuestView.artOffset(slot.ring, slot.index, now, target.scale)
			table.insert(moveParts, piece.part)
			table.insert(
				moveFrames,
				CFrame.new(target.position.X + dx, target.position.Y + dy, target.position.Z + dz)
					* CFrame.Angles(0, spin, 0)
			)
		end
	end
	-- Guests that lost their pieces (gone, too far, off screen, or not in the budget) hand them back to the pools.
	for key, pieces in used do
		if not lit[key] then
			give(pieces, #pieces)
			used[key] = nil
		end
	end
	if #moveParts > 0 then
		workspace:BulkMoveTo(moveParts, moveFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

function GuestOrbits.start()
	local holder = Instance.new("Folder")
	holder.Name = "LocalOrbits"
	holder.Parent = workspace
	folder = holder
end

return GuestOrbits

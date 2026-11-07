--!strict
-- A simple standing figure built from parts on this client (torso, head, legs, and an optional cap),
-- for people who stand still: guests queuing at the door (Controllers/DoorQueue) and staff at work
-- (Controllers/StaffFigures). R15 rigs replace them once there are animation IDs. Callers move the
-- parts with `frames` and workspace:BulkMoveTo.

local Figure = {}

export type Look = { shirt: Color3, skin: Color3, pants: Color3, cap: Color3? }
export type Figure = { model: Model, parts: { BasePart }, phase: number }

local function part(model: Model, name: string, size: Vector3, colour: Color3, shape: Enum.PartType?): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = colour
	p.Shape = shape or Enum.PartType.Block
	p.Material = Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Parent = model
	return p
end

function Figure.new(name: string, look: Look, phase: number, parent: Instance): Figure
	local model = Instance.new("Model")
	model.Name = name
	local parts = {
		part(model, "Torso", Vector3.new(2, 2, 1), look.shirt),
		part(model, "Head", Vector3.new(1.25, 1.25, 1.25), look.skin, Enum.PartType.Ball),
		part(model, "Legs", Vector3.new(1.8, 2, 0.9), look.pants),
	}
	local cap = look.cap
	if cap then
		table.insert(parts, part(model, "Cap", Vector3.new(1.35, 0.4, 1.35), cap))
	end
	model.Parent = parent
	return { model = model, parts = parts, phase = phase }
end

-- Where each part goes for a figure standing on `base` (its feet, facing its -Z), shifting its
-- weight a little at time `now`. Appends to `parts` and `frames`.
function Figure.pose(figure: Figure, base: CFrame, now: number, parts: { BasePart }, frames: { CFrame })
	local sway = math.sin(now * 1.6 + figure.phase) * 0.06
	local at = base * CFrame.Angles(0, 0, sway)
	local offsets = { 3, 4.65, 1, 5.35 }
	for index, p in figure.parts do
		table.insert(parts, p)
		table.insert(frames, at * CFrame.new(0, offsets[index], 0))
	end
end

return Figure

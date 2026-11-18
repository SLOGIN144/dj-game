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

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

local MANIFEST: { [string]: any } = { ["dancer"] = { ["budget"] = 2000, ["costume"] = { { ["attachment"] = "BodyFrontAttachment", ["look"] = { 196.0, 202.0, 218.0, 0.8 }, ["name"] = "C_BodyFrontAttachment_vest" }, { ["attachment"] = "BodyFrontAttachment", ["look"] = { 30.0, 72.0, 115.0, 0.0 }, ["name"] = "C_BodyFrontAttachment_sequinsGlow" }, { ["attachment"] = "NeckAttachment", ["look"] = { 30.0, 72.0, 115.0, 0.0 }, ["name"] = "C_NeckAttachment_collarGlow" } }, ["drawnTris"] = 596, ["orbits"] = { { ["bob"] = 0.15, ["count"] = 3, ["height"] = 3.2, ["look"] = { 30.0, 72.0, 115.0, 0.0 }, ["name"] = "O_notesGlow", ["radius"] = 2.2, ["speed"] = 1.2, ["spin"] = 2.0, ["tilt"] = 0.0 } }, ["rarity"] = "rare", ["role"] = "dancer", ["scale"] = 1.0 }, ["influencer"] = { ["budget"] = 2000, ["costume"] = { { ["attachment"] = "FaceFrontAttachment", ["look"] = { 26.0, 26.0, 36.0, 0.0 }, ["name"] = "C_FaceFrontAttachment_frames" }, { ["attachment"] = "FaceFrontAttachment", ["look"] = { 30.0, 72.0, 115.0, 0.0 }, ["name"] = "C_FaceFrontAttachment_lensesGlow" } }, ["drawnTris"] = 1032, ["orbits"] = { { ["bob"] = 0.15, ["count"] = 3, ["height"] = 3.2, ["look"] = { 30.0, 72.0, 115.0, 0.0 }, ["name"] = "O_notesGlow", ["radius"] = 2.2, ["speed"] = 1.2, ["spin"] = 2.0, ["tilt"] = 0.0 } }, ["rarity"] = "rare", ["role"] = "influencer", ["scale"] = 1.0 }, ["promoter"] = { ["budget"] = 2000, ["costume"] = { { ["attachment"] = "HairAttachment", ["look"] = { 68.0, 38.0, 32.0, 0.0 }, ["name"] = "C_HairAttachment_hair" }, { ["attachment"] = "FaceFrontAttachment", ["look"] = { 30.0, 28.0, 38.0, 0.0 }, ["name"] = "C_FaceFrontAttachment_frames" }, { ["attachment"] = "FaceFrontAttachment", ["look"] = { 6.0, 14.0, 48.0, 0.0 }, ["name"] = "C_FaceFrontAttachment_lenses" }, { ["attachment"] = "BodyFrontAttachment", ["look"] = { 12.0, 56.0, 226.0, 0.0 }, ["name"] = "C_BodyFrontAttachment_blazer" }, { ["attachment"] = "BodyFrontAttachment", ["look"] = { 30.0, 72.0, 115.0, 0.0 }, ["name"] = "C_BodyFrontAttachment_trimGlow" }, { ["attachment"] = "BodyFrontAttachment", ["look"] = { 228.0, 226.0, 240.0, 0.0 }, ["name"] = "C_BodyFrontAttachment_shirt" }, { ["attachment"] = "BodyFrontAttachment", ["look"] = { 36.0, 186.0, 255.0, 0.0 }, ["name"] = "C_BodyFrontAttachment_tie" }, { ["attachment"] = "BodyFrontAttachment", ["look"] = { 30.0, 28.0, 38.0, 0.0 }, ["name"] = "C_BodyFrontAttachment_lanyard" }, { ["attachment"] = "BodyFrontAttachment", ["look"] = { 243.0, 179.0, 53.0, 0.0 }, ["name"] = "C_BodyFrontAttachment_star" }, { ["attachment"] = "BodyBackAttachment", ["look"] = { 52.0, 70.0, 150.0, 0.0 }, ["name"] = "C_BodyBackAttachment_collar" }, { ["attachment"] = "LeftShoulderAttachment", ["look"] = { 12.0, 56.0, 226.0, 0.0 }, ["name"] = "C_LeftShoulderAttachment_sleeve" }, { ["attachment"] = "LeftShoulderAttachment", ["look"] = { 30.0, 72.0, 115.0, 0.0 }, ["name"] = "C_LeftShoulderAttachment_cuffGlow" }, { ["attachment"] = "RightShoulderAttachment", ["look"] = { 12.0, 56.0, 226.0, 0.0 }, ["name"] = "C_RightShoulderAttachment_sleeve" }, { ["attachment"] = "RightShoulderAttachment", ["look"] = { 30.0, 72.0, 115.0, 0.0 }, ["name"] = "C_RightShoulderAttachment_cuffGlow" }, { ["attachment"] = "LeftFootAttachment", ["look"] = { 30.0, 28.0, 38.0, 0.0 }, ["name"] = "C_LeftFootAttachment_shoe" }, { ["attachment"] = "LeftFootAttachment", ["look"] = { 30.0, 72.0, 115.0, 0.0 }, ["name"] = "C_LeftFootAttachment_soleGlow" }, { ["attachment"] = "RightFootAttachment", ["look"] = { 30.0, 28.0, 38.0, 0.0 }, ["name"] = "C_RightFootAttachment_shoe" }, { ["attachment"] = "RightFootAttachment", ["look"] = { 30.0, 72.0, 115.0, 0.0 }, ["name"] = "C_RightFootAttachment_soleGlow" } }, ["drawnTris"] = 1840, ["orbits"] = { { ["bob"] = 0.15, ["count"] = 2, ["height"] = 5.0, ["look"] = { 30.0, 72.0, 115.0, 0.0 }, ["name"] = "O_beamNoteGlow", ["radius"] = 2.2, ["speed"] = 1.2, ["spin"] = 1.6, ["tilt"] = 0.0 }, { ["bob"] = 0.15, ["count"] = 1, ["height"] = 2.9, ["look"] = { 30.0, 72.0, 115.0, 0.0 }, ["name"] = "O_noteGlow", ["radius"] = 2.4, ["speed"] = 1.0, ["spin"] = -1.8, ["tilt"] = 0.0 }, { ["bob"] = 0.1, ["count"] = 1, ["height"] = 3.9, ["look"] = { 30.0, 72.0, 115.0, 0.0 }, ["name"] = "O_swooshGlow", ["radius"] = 0.0, ["speed"] = 0.0, ["spin"] = 0.8, ["tilt"] = 0.0 } }, ["rarity"] = "rare", ["role"] = "promoter", ["scale"] = 1.0 }, ["skater"] = { ["budget"] = 2000, ["costume"] = { { ["attachment"] = "HatAttachment", ["look"] = { 238.0, 118.0, 40.0, 0.0 }, ["name"] = "C_HatAttachment_cap" }, { ["attachment"] = "HatAttachment", ["look"] = { 30.0, 72.0, 115.0, 0.0 }, ["name"] = "C_HatAttachment_stripeGlow" } }, ["drawnTris"] = 732, ["orbits"] = { { ["bob"] = 0.15, ["count"] = 3, ["height"] = 3.2, ["look"] = { 30.0, 72.0, 115.0, 0.0 }, ["name"] = "O_notesGlow", ["radius"] = 2.2, ["speed"] = 1.2, ["spin"] = 2.0, ["tilt"] = 0.0 } }, ["rarity"] = "rare", ["role"] = "skater", ["scale"] = 1.0 } }
local SOCKETS: { [string]: any } = { ["BodyBackAttachment"] = { ["cf"] = { -2.3492337675179442e-07, 3.229736328125, 0.5019997954368591, 1, 1.1920936060505483e-07, -4.768352823703026e-07, -1.1920930376163597e-07, 1, 1.1920879217086622e-07, 4.768352823703026e-07, -1.1920873532744736e-07, 1 }, ["part"] = "UpperTorso" }, ["BodyFrontAttachment"] = { ["cf"] = { 2.4381915864069015e-07, 3.229736328125, -0.5020000338554382, 1, 1.1920936060505483e-07, -4.768352823703026e-07, -1.1920930376163597e-07, 1, 1.1920879217086622e-07, 4.768352823703026e-07, -1.1920873532744736e-07, 1 }, ["part"] = "UpperTorso" }, ["FaceCenterAttachment"] = { ["cf"] = { 1.8859195449749677e-07, 4.774448394775391, -1.8859097394852142e-07, 1, 1.1920936060505483e-07, -4.768352823703026e-07, -1.1920930376163597e-07, 1, 1.1920879217086622e-07, 4.768352823703026e-07, -1.1920873532744736e-07, 1 }, ["part"] = "Head" }, ["FaceFrontAttachment"] = { ["cf"] = { 4.768023131873633e-07, 4.866813659667969, -0.581332266330719, 1, 1.1920936060505483e-07, -4.768352823703026e-07, -1.1920930376163597e-07, 1, 1.1920879217086622e-07, 4.768352823703026e-07, -1.1920873532744736e-07, 1 }, ["part"] = "Head" }, ["HairAttachment"] = { ["cf"] = { 2.6988374202119303e-07, 5.4563751220703125, -2.698823209357215e-07, 1, 1.1920936060505483e-07, -4.768352823703026e-07, -1.1920930376163597e-07, 1, 1.1920879217086622e-07, 4.768352823703026e-07, -1.1920873532744736e-07, 1 }, ["part"] = "Head" }, ["HatAttachment"] = { ["cf"] = { 2.6988374202119303e-07, 5.4563751220703125, -2.698823209357215e-07, 1, 1.1920936060505483e-07, -4.768352823703026e-07, -1.1920930376163597e-07, 1, 1.1920879217086622e-07, 4.768352823703026e-07, -1.1920873532744736e-07, 1 }, ["part"] = "Head" }, ["LeftCollarAttachment"] = { ["cf"] = { -0.9716035723686218, 4.291007995605469, -7.869724640841014e-07, 1, 1.1920936060505483e-07, -4.768352823703026e-07, -1.1920930376163597e-07, 1, 1.1920879217086622e-07, 4.768352823703026e-07, -1.1920873532744736e-07, 1 }, ["part"] = "UpperTorso" }, ["LeftFootAttachment"] = { ["cf"] = { -0.4794136881828308, -0.003604888916015625, -0.050317857414484024, 1, 1.1920936060505483e-07, -4.768352823703026e-07, -1.1920930376163597e-07, 1, 1.1920879217086622e-07, 4.768352823703026e-07, -1.1920873532744736e-07, 1 }, ["part"] = "LeftFoot" }, ["LeftGripAttachment"] = { ["cf"] = { -1.4721293449401855, 2.1693153381347656, -7.917309403637773e-07, 1, 4.768352823703026e-07, 1.1920936060505483e-07, -1.1920930376163597e-07, -1.1920879217086622e-07, 1, 4.768352823703026e-07, -1, -1.1920873532744736e-07 }, ["part"] = "LeftHand" }, ["LeftShoulderAttachment"] = { ["cf"] = { -1.4721370935440063, 4.241336822509766, -9.437280255042424e-07, 1, 1.1920936060505483e-07, -4.768352823703026e-07, -1.1920930376163597e-07, 1, 1.1920879217086622e-07, 4.768352823703026e-07, -1.1920873532744736e-07, 1 }, ["part"] = "LeftUpperArm" }, ["NeckAttachment"] = { ["cf"] = { 1.3972409362850158e-07, 4.291007995605469, -1.7924520534506883e-07, 1, 1.1920936060505483e-07, -4.768352823703026e-07, -1.1920930376163597e-07, 1, 1.1920879217086622e-07, 4.768352823703026e-07, -1.1920873532744736e-07, 1 }, ["part"] = "UpperTorso" }, ["RightCollarAttachment"] = { ["cf"] = { 0.9716039896011353, 4.291007995605469, 2.589622454252094e-07, 1, 1.1920936060505483e-07, -4.768352823703026e-07, -1.1920930376163597e-07, 1, 1.1920879217086622e-07, 4.768352823703026e-07, -1.1920873532744736e-07, 1 }, ["part"] = "UpperTorso" }, ["RightFootAttachment"] = { ["cf"] = { 0.47941306233406067, -0.003597259521484375, -0.050319623202085495, 1, 1.1920936060505483e-07, -4.768352823703026e-07, -1.1920930376163597e-07, 1, 1.1920879217086622e-07, 4.768352823703026e-07, -1.1920873532744736e-07, 1 }, ["part"] = "RightFoot" }, ["RightGripAttachment"] = { ["cf"] = { 1.4721368551254272, 2.1693153381347656, 6.121990736573935e-07, 1, 4.768352823703026e-07, 1.1920936060505483e-07, -1.1920930376163597e-07, -1.1920879217086622e-07, 1, 4.768352823703026e-07, -1, -1.1920873532744736e-07 }, ["part"] = "RightHand" }, ["RightShoulderAttachment"] = { ["cf"] = { 1.4721373319625854, 4.241336822509766, 4.6020588229112036e-07, 1, 1.1920936060505483e-07, -4.768352823703026e-07, -1.1920930376163597e-07, 1, 1.1920879217086622e-07, 4.768352823703026e-07, -1.1920873532744736e-07, 1 }, ["part"] = "RightUpperArm" }, ["WaistBackAttachment"] = { ["cf"] = { -3.8566778925996914e-07, 2.192424774169922, 0.5020001530647278, 1, 1.1920936060505483e-07, -4.768352823703026e-07, -1.1920930376163597e-07, 1, 1.1920879217086622e-07, 4.768352823703026e-07, -1.1920873532744736e-07, 1 }, ["part"] = "LowerTorso" }, ["WaistCenterAttachment"] = { ["cf"] = { -4.207008146295266e-07, 2.192424774169922, 1.192085932189002e-07, 1, 1.1920936060505483e-07, -4.768352823703026e-07, -1.1920930376163597e-07, 1, 1.1920879217086622e-07, 4.768352823703026e-07, -1.1920873532744736e-07, 1 }, ["part"] = "LowerTorso" }, ["WaistFrontAttachment"] = { ["cf"] = { 1.0720725640567252e-07, 2.192424774169922, -0.5019999146461487, 1, 1.1920936060505483e-07, -4.768352823703026e-07, -1.1920930376163597e-07, 1, 1.1920879217086622e-07, 4.768352823703026e-07, -1.1920873532744736e-07, 1 }, ["part"] = "LowerTorso" } }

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

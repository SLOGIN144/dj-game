--!strict
-- Files imported models where the game finds them. Dev tool, not game code. tools/models/build.py makes
-- art/install.luau from this, with every model's colours filled in: run that one in Studio's Command
-- Bar (or through the MCP in Edit) once the models from art/models are in the Workspace.
-- tools/models/kit.py puts two tiny markers in every GLB: PIVOT__<folder>__<id> at the pivot, FRONT a
-- stud in front of it. This reads them to set the pivot and facing and to check the scale, removes
-- them, sets each mesh up from its name and moves the model to ServerStorage > Art > <folder>.
--
-- Names: "...Glow..." is Neon, "Glow_<role>..." also gets that LightRole, "<name>__<Material>" gets that
-- material.

local ServerStorage = game:GetService("ServerStorage")

-- Model id (or "<folder>/<id>" where two folders share an id, like each room's Shell) > part name >
-- { red, green, blue, metallic }. Roblox drops a GLB's colours on import.
local LOOKS: { [string]: { [string]: { number } } } = {} --[[LOOKS]]

local ROLES =
	{ led = true, speaker = true, spot = true, disco = true, screen = true, neon = true, string = true, fill = true }

local art = ServerStorage:FindFirstChild("Art")
if not art then
	art = Instance.new("Folder")
	art.Name = "Art"
	art.Parent = ServerStorage
end

local function findMarker(root: Instance, prefix: string): BasePart?
	for _, item in root:GetDescendants() do
		if item:IsA("BasePart") and string.sub(item.Name, 1, #prefix) == prefix then
			return item
		end
	end
	return nil
end

local function setUp(part: BasePart, looks: { [string]: { number } }?)
	local name = part.Name
	local look = if looks then looks[name] else nil
	if look then
		part.Color = Color3.fromRGB(look[1], look[2], look[3])
		part.Material = if look[4] >= 0.5 then Enum.Material.Metal else Enum.Material.SmoothPlastic
	else
		warn("[Install] no colour for " .. part:GetFullName())
	end
	-- "Glow" anywhere in the name: window panes are named after their window ("Front19GlowPane").
	if string.find(name, "Glow", 1, true) then
		part.Material = Enum.Material.Neon
		local role = string.match(name, "^Glow_(%a+)")
		if role and ROLES[role] then
			part:SetAttribute("LightRole", role)
		end
	end
	local materialName = string.match(name, "__(%a+)$")
	if materialName then
		local ok, material = pcall(function()
			return (Enum.Material :: any)[materialName]
		end)
		if ok then
			part.Material = material
			if material == Enum.Material.Glass then
				part.Transparency = 0.6 -- a GLB brings no transparency
			end
		end
	end
	part.Anchored = true
	part.CastShadow = part.Size.Magnitude > 3 and part.Material ~= Enum.Material.Glass
end

local installed = 0
for _, root in workspace:GetChildren() do
	local pivot = findMarker(root, "PIVOT__")
	local front = findMarker(root, "FRONT")
	if pivot and front and root:IsA("Model") then
		local folderName, id = string.match(pivot.Name, "^PIVOT__(%a+)__(.+)$")
		if folderName and id then
			local distance = (front.Position - pivot.Position).Magnitude
			if math.abs(distance - 1) > 0.01 then
				warn(("[Install] %s: 1 stud in the model is %.3f studs here, so its scale is off"):format(id, distance))
			end
			root.PrimaryPart = nil -- a model with a PrimaryPart ignores WorldPivot (docs/traps.md)
			root.WorldPivot = CFrame.lookAt(pivot.Position, front.Position)
			pivot:Destroy()
			front:Destroy()
			-- Imported meshes each sit in a "<name>_Node" model, and a package link comes along: drop both.
			for _, item in root:GetDescendants() do
				if item:IsA("BasePart") then
					setUp(item, LOOKS[folderName .. "/" .. id] or LOOKS[id])
					item.Parent = root
				end
			end
			for _, item in root:GetChildren() do
				if not item:IsA("BasePart") then
					item:Destroy()
				end
			end
			root.Name = id
			local folder = art:FindFirstChild(folderName)
			if not folder then
				folder = Instance.new("Folder")
				folder.Name = folderName
				folder.Parent = art
			end
			local old = (folder :: Instance):FindFirstChild(id)
			if old then
				old:Destroy()
			end
			root.Parent = folder
			installed += 1
			print(("[Install] %s > %s, facing %s"):format(folderName, id, tostring(root.WorldPivot.LookVector)))
		end
	end
end
print(("[Install] %d models filed. Save the place to keep them."):format(installed))

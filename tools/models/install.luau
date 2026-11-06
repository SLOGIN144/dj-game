--!strict
-- Files imported models where the game finds them. Dev tool, not game code: paste it in Studio's
-- Command Bar (or run it through the MCP in Edit) after File > Import 3D on the GLBs in art/models.
-- tools/models/kit.py puts two tiny markers in every GLB: PIVOT__<folder>__<id> at the pivot, FRONT a
-- stud in front of it. This reads them to set the pivot and facing and to check the scale, removes
-- them, sets each mesh up from its name and moves the model to ServerStorage > Art > <folder>.
--
-- Names: "Glow..." is Neon, "Glow_<role>..." also gets that LightRole, "<name>__<Material>" gets that
-- material.

local ServerStorage = game:GetService("ServerStorage")

local ROLES = { led = true, speaker = true, spot = true, disco = true, screen = true, neon = true }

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
		-- The importer can name the holding model after the mesh instead.
		if item:IsA("Model") and string.sub(item.Name, 1, #prefix) == prefix then
			local part = item:FindFirstChildWhichIsA("BasePart", true)
			if part then
				part.Name = item.Name
				return part
			end
		end
	end
	return nil
end

local function setUp(part: BasePart)
	local owner = part.Parent
	local name = part.Name
	-- The importer may keep the object's name on a model around a generic mesh name.
	if
		owner and owner:IsA("Model") and string.find(owner.Name, "Glow", 1, true)
		or owner and string.find(owner.Name, "__", 1, true)
	then
		name = owner.Name
		part.Name = name
	end
	if string.sub(name, 1, 4) == "Glow" then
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
		end
	end
	part.Anchored = true
	part.CastShadow = part.Size.Magnitude > 3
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
			for _, item in root:GetDescendants() do
				if item:IsA("BasePart") then
					setUp(item)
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

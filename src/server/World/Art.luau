--!strict
-- Imported art (GDD: asset workflow). A model in ServerStorage › Art › <location> named after an
-- item (or "Shell" for a location's room, or a street prop id under "street") replaces its
-- blockout parts. Its pivot goes where the model sheets say: an item's at the bottom centre of its
-- blockout, the Shell's at the plot origin. Copies are anchored, and any script inside is removed.
-- Imported meshes don't collide, except those named "Wall...", which also stop the camera, and
-- "Solid..." (furniture a player bumps into, like the frat's pool table), which the camera passes
-- through. Otherwise collision stays with the blockout's solid parts, kept invisible, so a new model
-- never changes a route. Brick, wood and floor parts also get their MaterialVariant name (Config/Materials).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Materials = require(ReplicatedStorage.Shared.Config.Materials)

local Art = {}

-- The imported model for `name` in `folderName`, if there is one.
function Art.find(folderName: string, name: string): Model?
	local root = ServerStorage:FindFirstChild("Art")
	local folder = if root then root:FindFirstChild(folderName) else nil
	local model = if folder then folder:FindFirstChild(name) else nil
	return if model and model:IsA("Model") then model else nil
end

-- A clean, anchored copy of `model` with its pivot at `cframe`, parented to `parent`.
function Art.place(model: Model, cframe: CFrame, parent: Instance): Model
	local copy = model:Clone()
	local folderName = if model.Parent then model.Parent.Name else ""
	for _, descendant in copy:GetDescendants() do
		if descendant:IsA("LuaSourceContainer") then
			descendant:Destroy()
		elseif descendant:IsA("BasePart") then
			descendant.Anchored = true
			local wall = string.sub(descendant.Name, 1, 4) == "Wall"
			descendant.CanCollide = wall or string.sub(descendant.Name, 1, 5) == "Solid"
			descendant.CanTouch = false
			descendant.CanQuery = wall -- the camera stops only at walls
			-- PBR textures (Config/Materials); no effect until the variant exists in MaterialService.
			local variant = Materials.variantFor(folderName, descendant.Name)
			if variant then
				descendant.MaterialVariant = variant
			end
		end
	end
	copy:PivotTo(cframe)
	copy.Parent = parent
	return copy
end

-- Keeps what a blockout still does once art replaces it, invisibly: solid parts, lights and the
-- leaderboard's screen. Removes the rest.
function Art.hideBlockout(blockout: Instance)
	for _, part in blockout:GetDescendants() do
		if part:IsA("BasePart") then
			if part.CanCollide or part.Name == "Screen" or part:FindFirstChildWhichIsA("Light") then
				part.Transparency = 1
			else
				part:Destroy()
			end
		end
	end
end

-- A prop: a model named `name` (or `id`) holding the blockout `build` makes, replaced by the imported
-- model `id` from ServerStorage › Art › `folderName` if there is one, pivoted at `cframe`.
function Art.prop(
	folderName: string,
	id: string,
	cframe: CFrame,
	parent: Instance,
	build: (Model) -> (),
	name: string?
): Model
	local model = Instance.new("Model")
	model.Name = name or id
	build(model)
	local art = Art.find(folderName, id)
	if art then
		Art.hideBlockout(model)
		Art.place(art, cframe, model)
	end
	model.Parent = parent
	return model
end

return Art

--!strict
-- Builds the night street at server start: ground, road, sidewalks, street lamps and the plot
-- bases, with plots facing each other across the road, plus the props, the airstrip at the far
-- end and the skyline around it. Returns the plots in order.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Art = require(script.Parent.Art)
local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local NightLook = require(script.Parent.NightLook)
local PlotLayout = require(ReplicatedStorage.Shared.Config.PlotLayout)
local Skyline = require(script.Parent.Skyline)
local StreetBlocks = require(script.Parent.StreetBlocks)
local StreetProps = require(script.Parent.StreetProps)
local WaterLook = require(script.Parent.WaterLook)

local Street = {}

local ROAD_WIDTH = 30
local SIDEWALK_WIDTH = 6
local SIDEWALK_HEIGHT = 0.6
local PLOT_GAP = 8 -- between neighbouring plots on the same side
local LAMP_SPACING = 30
local END_ROOM = 100 -- street beyond the plots, for the billboard at one end and the gate at the other
local AIRSTRIP_LENGTH = 190

local function part(name: string, size: Vector3, cframe: CFrame, colour: Color3, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cframe
	p.Color = colour
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function buildLamp(x: number, z: number, parent: Instance)
	local post = part("LampPost", Vector3.new(0.6, 14, 0.6), CFrame.new(x, 7.6, z), Color3.fromRGB(40, 40, 48), parent)
	-- Warm sodium light, as in docs/concept/street.webp.
	local head = part("LampHead", Vector3.new(2, 0.6, 2), CFrame.new(x, 14.6, z), Color3.fromRGB(255, 186, 110), parent)
	head.Material = Enum.Material.Neon
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 172, 96)
	light.Brightness = 1.4
	light.Range = 28
	light.Shadows = false
	light.Parent = head

	-- The imported lamp reaches over the road; the post stays as its collision, the light moves under its head.
	local art = Art.find("street", "street_lamp")
	if art then
		local base = CFrame.new(x, SIDEWALK_HEIGHT, z) * CFrame.Angles(0, if z > 0 then 0 else math.pi, 0)
		Art.place(art, base, parent)
		post.Transparency = 1
		head.Transparency = 1
		head.CanCollide = false
		head.CFrame = base * CFrame.new(0, 14.2, -4.1)
	end
end

-- A new place's template comes with a baseplate and a spawn in the middle of what's now the road.
local function removeTemplateParts()
	for _, name in { "Baseplate", "SpawnLocation" } do
		local leftover = workspace:FindFirstChild(name)
		if leftover then
			leftover:Destroy()
		end
	end
end

function Street.build(): { Model }
	removeTemplateParts()
	NightLook.apply()
	WaterLook.apply()

	local folder = Instance.new("Folder")
	folder.Name = "Street"
	local plotsFolder = Instance.new("Folder")
	plotsFolder.Name = "Plots"
	plotsFolder.Parent = folder

	local plotSize = PlotLayout.size
	local columns = math.ceil(Balance.World.plotCount / 2)
	local length = columns * (plotSize.X + PLOT_GAP) + END_ROOM
	local depth = 2 * (ROAD_WIDTH / 2 + SIDEWALK_WIDTH + plotSize.Z) + 60

	part("Ground", Vector3.new(length, 1, depth), CFrame.new(0, -0.5, 0), Color3.fromRGB(24, 26, 30), folder)
	local road =
		part("Road", Vector3.new(length, 0.2, ROAD_WIDTH), CFrame.new(0, 0.1, 0), Color3.fromRGB(34, 34, 38), folder)
	road.Material = Enum.Material.Asphalt
	for x = -length / 2 + 6, length / 2 - 6, 12 do
		part("LaneMark", Vector3.new(5, 0.05, 0.4), CFrame.new(x, 0.22, 0), Color3.fromRGB(200, 200, 190), folder)
	end
	for _, side in { 1, -1 } do
		local z = side * (ROAD_WIDTH / 2 + SIDEWALK_WIDTH / 2)
		local sidewalk = part(
			"Sidewalk",
			Vector3.new(length, SIDEWALK_HEIGHT, SIDEWALK_WIDTH),
			CFrame.new(0, SIDEWALK_HEIGHT / 2, z),
			Color3.fromRGB(70, 70, 76),
			folder
		)
		sidewalk.Material = Enum.Material.Concrete
		for x = -length / 2 + LAMP_SPACING / 2, length / 2, LAMP_SPACING do
			buildLamp(x, side * (ROAD_WIDTH / 2 + 1), folder)
		end
	end

	-- Odd plots on the +Z side, even ones across the road; local -Z of every plot faces the road.
	local plots = {}
	for index = 1, Balance.World.plotCount do
		local side = if index % 2 == 1 then 1 else -1
		local column = math.ceil(index / 2)
		local x = (column - 1 - (columns - 1) / 2) * (plotSize.X + PLOT_GAP)
		local z = side * (ROAD_WIDTH / 2 + SIDEWALK_WIDTH + plotSize.Z / 2)
		local facing = if side == 1 then CFrame.identity else CFrame.Angles(0, math.pi, 0)
		local origin = CFrame.new(x, plotSize.Y, z) * facing

		local plot = Instance.new("Model")
		plot.Name = "Plot" .. index
		plot:SetAttribute("PlotIndex", index)
		local base =
			part("Base", plotSize, origin * CFrame.new(0, -plotSize.Y / 2, 0), Color3.fromRGB(46, 48, 56), plot)
		base.Material = Enum.Material.Concrete
		-- A model with a PrimaryPart pivots on that part and ignores WorldPivot, so the base carries
		-- the offset to the origin (the middle of its top face), which everything on the plot uses.
		base.PivotOffset = base.CFrame:ToObjectSpace(origin)
		plot.PrimaryPart = base
		plot.WorldPivot = origin
		plot.Parent = plotsFolder
		table.insert(plots, plot)
	end

	StreetBlocks.build(folder, {
		length = length,
		plotsHalf = columns * (plotSize.X + PLOT_GAP) / 2,
		sidewalkEdge = ROAD_WIDTH / 2 + SIDEWALK_WIDTH,
	})
	StreetProps.build(folder, {
		length = length,
		roadWidth = ROAD_WIDTH,
		sidewalkWidth = SIDEWALK_WIDTH,
		sidewalkTop = SIDEWALK_HEIGHT,
		airstripLength = AIRSTRIP_LENGTH,
	})
	Skyline.build(folder, length, depth, length / 2 + AIRSTRIP_LENGTH)

	folder.Parent = workspace
	return plots
end

return Street

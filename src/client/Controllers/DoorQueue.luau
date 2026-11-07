--!strict
-- The guests waiting at each plot's door (Services/Door), as many as the plot's "Queue" attribute:
-- simple figures built from parts on this client, in a line from the door stand along the front wall
-- (the floor's layout.door), shifting on the spot while they wait. Every client builds the same line,
-- so visitors see the queue too. Only queues near the camera are drawn.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local PlotMixes = require(script.Parent.PlotMixes)
local PlotSpace = require(ReplicatedStorage.Shared.Util.PlotSpace)

local DoorQueue = {}

local VIEW_DISTANCE = 120 -- studs from the camera within which a queue is drawn
local SHIRTS = {
	Color3.fromRGB(236, 120, 90),
	Color3.fromRGB(90, 170, 236),
	Color3.fromRGB(236, 206, 90),
	Color3.fromRGB(130, 210, 150),
	Color3.fromRGB(190, 130, 236),
}
local SKIN = { Color3.fromRGB(255, 220, 190), Color3.fromRGB(214, 160, 120), Color3.fromRGB(130, 90, 66) }
local PANTS = Color3.fromRGB(44, 44, 60)

type Figure = { model: Model, parts: { BasePart }, phase: number }

local queues: { [Model]: { Figure } } = {}
local folder: Folder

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

local function newFigure(plot: Model, index: number): Figure
	local plotIndex = plot:GetAttribute("PlotIndex")
	local random = Random.new((if typeof(plotIndex) == "number" then plotIndex else 0) * 131 + index)
	local model = Instance.new("Model")
	model.Name = string.format("%s_Queue%d", plot.Name, index)
	local shirt = SHIRTS[random:NextInteger(1, #SHIRTS)]
	local parts = {
		part(model, "Torso", Vector3.new(2, 2, 1), shirt),
		part(model, "Head", Vector3.new(1.25, 1.25, 1.25), SKIN[random:NextInteger(1, #SKIN)], Enum.PartType.Ball),
		part(model, "Legs", Vector3.new(1.8, 2, 0.9), PANTS),
	}
	model.Parent = folder
	return { model = model, parts = parts, phase = random:NextNumber(0, math.pi * 2) }
end

-- Adds or removes figures so the plot shows as many as wait at its door (none when it's far away).
local function fit(plot: Model, wanted: number)
	local list = queues[plot]
	if not list then
		list = {}
		queues[plot] = list
	end
	local figures = list :: { Figure }
	while #figures > wanted do
		local figure = table.remove(figures) :: Figure
		figure.model:Destroy()
	end
	while #figures < wanted do
		table.insert(figures, newFigure(plot, #figures + 1))
	end
end

function DoorQueue.start()
	folder = Instance.new("Folder")
	folder.Name = "LocalQueues"
	folder.Parent = workspace

	RunService.RenderStepped:Connect(function()
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		local eye = camera.CFrame.Position
		local now = os.clock()
		local parts: { BasePart } = {}
		local frames: { CFrame } = {}
		for _, plot in PlotMixes.plots() do
			local locationId = PlotSpace.locationId(plot)
			local door = if locationId then PlotSpace.layout(locationId).door else nil
			local queued = plot:GetAttribute("Queue")
			local wanted = if door
					and typeof(queued) == "number"
					and PlotSpace.distance(plot, eye) <= VIEW_DISTANCE
				then queued
				else 0
			fit(plot, wanted)
			if not door or wanted == 0 then
				continue
			end
			local origin = PlotSpace.origin(plot)
			for index, figure in queues[plot] do
				local spot = door.queue + door.step * (index - 1)
				-- Waiting: they face into the room and shift their weight now and then.
				local sway = math.sin(now * 1.6 + figure.phase) * 0.06
				local base = origin * CFrame.new(spot) * CFrame.Angles(0, math.pi, sway)
				table.insert(parts, figure.parts[1])
				table.insert(frames, base * CFrame.new(0, 3, 0))
				table.insert(parts, figure.parts[2])
				table.insert(frames, base * CFrame.new(0, 4.65, 0))
				table.insert(parts, figure.parts[3])
				table.insert(frames, base * CFrame.new(0, 1, 0))
			end
		end
		if #parts > 0 then
			workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end)
end

return DoorQueue

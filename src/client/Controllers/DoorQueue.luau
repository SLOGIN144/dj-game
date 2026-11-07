--!strict
-- The guests waiting at each plot's door (Services/Door), as many as the plot's "Queue" attribute:
-- simple figures (Controllers/Figure) in a line from the door stand along the front wall (the floor's
-- layout.door), shifting on the spot while they wait. Every client builds the same line, so visitors
-- see the queue too. Only queues near the camera are drawn.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Figure = require(script.Parent.Figure)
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

local queues: { [Model]: { Figure.Figure } } = {}
local folder: Folder

local function newFigure(plot: Model, index: number): Figure.Figure
	local plotIndex = plot:GetAttribute("PlotIndex")
	local random = Random.new((if typeof(plotIndex) == "number" then plotIndex else 0) * 131 + index)
	return Figure.new(string.format("%s_Queue%d", plot.Name, index), {
		shirt = SHIRTS[random:NextInteger(1, #SHIRTS)],
		skin = SKIN[random:NextInteger(1, #SKIN)],
		pants = PANTS,
	}, random:NextNumber(0, math.pi * 2), folder)
end

-- Adds or removes figures so the plot shows as many as wait at its door (none when it's far away).
local function fit(plot: Model, wanted: number): { Figure.Figure }
	local figures = queues[plot] or {}
	queues[plot] = figures
	while #figures > wanted do
		local figure = table.remove(figures) :: Figure.Figure
		figure.model:Destroy()
	end
	while #figures < wanted do
		table.insert(figures, newFigure(plot, #figures + 1))
	end
	return figures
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
			local near = PlotSpace.distance(plot, eye) <= VIEW_DISTANCE
			local figures = fit(plot, if door and near and typeof(queued) == "number" then queued else 0)
			if not door then
				continue
			end
			local origin = PlotSpace.origin(plot)
			for index, figure in figures do
				-- Waiting: they face into the room.
				local spot = door.queue + door.step * (index - 1)
				Figure.pose(figure, origin * CFrame.new(spot) * CFrame.Angles(0, math.pi, 0), now, parts, frames)
			end
		end
		if #parts > 0 then
			workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end)
end

return DoorQueue

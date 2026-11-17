--!strict
-- The staff working on each plot's floor, from the plot's "Staff" attribute (Services/Staff), drawn as
-- simple figures (Controllers/Figure) where they work: the bouncer at the front desk's queue end, the cashier
-- at the front desk's tip jar, the technician by the speakers, the host at the entrance and the bartender at the
-- end of the counter. Each role has its own uniform and a cap that gets brighter with its level.
-- Every client draws them, so visitors see who works there. Only floors near the camera are drawn.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Figure = require(script.Parent.Figure)
local PlotMixes = require(script.Parent.PlotMixes)
local Blockouts = require(ReplicatedStorage.Shared.Config.Blockouts)
local PlotSpace = require(ReplicatedStorage.Shared.Util.PlotSpace)
local Types = require(ReplicatedStorage.Shared.Types)

local StaffFigures = {}

local VIEW_DISTANCE = 120
local rgb = Color3.fromRGB
local SKIN = rgb(214, 160, 120)
-- Uniforms, and the cap's colour per level (1 to 3).
local LOOKS: { [string]: { shirt: Color3, pants: Color3, caps: { Color3 } } } = {
	bouncer = {
		shirt = rgb(24, 24, 30),
		pants = rgb(24, 24, 30),
		caps = { rgb(60, 60, 70), rgb(160, 160, 176), rgb(255, 214, 90) },
	},
	cashier = {
		shirt = rgb(60, 170, 110),
		pants = rgb(40, 40, 52),
		caps = { rgb(40, 110, 70), rgb(160, 160, 176), rgb(255, 214, 90) },
	},
	technician = {
		shirt = rgb(240, 140, 40),
		pants = rgb(50, 60, 80),
		caps = { rgb(180, 100, 30), rgb(160, 160, 176), rgb(255, 214, 90) },
	},
	host = {
		shirt = rgb(150, 40, 70),
		pants = rgb(30, 30, 40),
		caps = { rgb(100, 30, 50), rgb(160, 160, 176), rgb(255, 214, 90) },
	},
	bartender = {
		shirt = rgb(245, 245, 240),
		pants = rgb(30, 30, 40),
		caps = { rgb(40, 120, 200), rgb(160, 160, 176), rgb(255, 214, 90) },
	},
}

type Shown = { figure: Figure.Figure, level: number }

local shown: { [Model]: { [string]: Shown } } = {}
local folder: Folder

-- The plot's staff ("bouncer=2,cashier=1"), or none when it's far away.
local function staffOf(plot: Model, near: boolean): { [string]: number }
	local hired = {}
	local value = plot:GetAttribute("Staff")
	if near and typeof(value) == "string" then
		for roleId, level in string.gmatch(value, "([%w_]+)=(%d+)") do
			if LOOKS[roleId] then
				hired[roleId] = tonumber(level) or 1
			end
		end
	end
	return hired
end

-- Where a role stands on the floor and which way it faces, in floor space.
local function spot(roleId: string, layout: PlotSpace.Layout, blockout: Types.Blockout?): CFrame?
	if roleId == "technician" and blockout and blockout.speakerItem then
		-- Beside the left speaker, facing the room.
		local specs = blockout.items[blockout.speakerItem]
		local speaker = if specs and specs[1] then specs[1].offset else nil
		if speaker then
			return CFrame.new(Vector3.new(speaker.X - 3, 0.2, speaker.Z - 1)) * CFrame.Angles(0, math.pi, 0)
		end
	elseif roleId == "host" and blockout then
		-- A few steps into the room from the elevator, out of its doorway and of the guests' lane round the front
		-- desk, facing the room.
		return CFrame.new(blockout.guests.entrance + Vector3.new(-2.5, 0, 9)) * CFrame.Angles(0, math.pi, 0)
	elseif roleId == "bartender" and blockout and blockout.bar then
		-- At the far end of the counter, facing the room (+X).
		return CFrame.new(blockout.bar.bartender) * CFrame.Angles(0, -math.pi / 2, 0)
	end
	if roleId == "bouncer" and layout.door then
		-- Beside the front desk at the queue's end, past the rope, facing the line along the wall.
		local door = layout.door
		local side = if door.step.X > 0 then 1 else -1
		return CFrame.new(door.stand + Vector3.new(side * (door.desk.X / 2 + 4.5), 0.2, door.desk.Z / 2 + 1.5))
	elseif roleId == "cashier" then
		-- At the tip jar's end of the front desk, on the room side, facing the desk.
		return CFrame.new(layout.register + Vector3.new(0.8, 0.2, 2.8))
	end
	return nil
end

function StaffFigures.start()
	folder = Instance.new("Folder")
	folder.Name = "LocalStaff"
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
			local hired = staffOf(plot, locationId ~= nil and PlotSpace.distance(plot, eye) <= VIEW_DISTANCE)
			local mine = shown[plot] or {}
			shown[plot] = mine
			-- Remove who left (or changed level, so the cap's colour is right).
			for roleId, entry in mine do
				if hired[roleId] ~= entry.level then
					entry.figure.model:Destroy()
					mine[roleId] = nil
				end
			end
			if not locationId then
				continue
			end
			local layout = PlotSpace.layout(locationId)
			local origin = PlotSpace.origin(plot)
			for roleId, level in hired do
				local at = spot(roleId, layout, Blockouts[locationId])
				if not at then
					continue
				end
				local entry = mine[roleId]
				if not entry then
					local look = LOOKS[roleId]
					local figure = Figure.new(plot.Name .. "_" .. roleId, {
						shirt = look.shirt,
						skin = SKIN,
						pants = look.pants,
						cap = look.caps[math.clamp(level, 1, #look.caps)],
					}, #roleId, folder)
					entry = { figure = figure, level = level }
					mine[roleId] = entry
				end
				Figure.pose((entry :: Shown).figure, origin * (at :: CFrame), now, parts, frames)
			end
		end
		if #parts > 0 then
			workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end)
end

return StaffFigures

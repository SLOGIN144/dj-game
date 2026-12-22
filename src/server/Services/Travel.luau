--!strict
-- Moving characters between the plaza and a tower's top floor (docs/superpowers/specs/2026-11-07-
-- grow-a-club-design.md). The glass elevator at a tower's base takes anyone up to its owner's newest
-- floor, and the elevator door in that floor's room takes them back down; moving on also lands the
-- owner in the new floor. While a character moves, their screen fades (client UI/Fade) and the cabin
-- rides up or down the shaft, so everyone on the plaza sees the elevator move.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local PlotLayout = require(ReplicatedStorage.Shared.Config.PlotLayout)
local PlotSpace = require(ReplicatedStorage.Shared.Util.PlotSpace)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Tower = require(script.Parent.Parent.World.Tower)

local Travel = {}

local FADE_SECONDS = 0.7 -- the client's fade to dark; the character moves once it's dark
local STREAM_TIMEOUT = 6 -- seconds to wait for the destination to stream in, with streaming on
local RIDE_SECONDS = 2.4 -- the cabin's trip up or down the shaft

local busy: { [Player]: boolean } = {}

-- Where a character lands on the plaza: on the plot's spawn, facing its tower.
function Travel.plazaFrame(plot: Model): CFrame
	local spawn = plot:FindFirstChild("Spawn")
	if spawn and spawn:IsA("BasePart") then
		return spawn.CFrame * CFrame.new(0, 3.2, 0)
	end
	return plot:GetPivot() * CFrame.new(PlotLayout.spawn + Vector3.new(0, 3.2, 0)) * CFrame.Angles(0, math.pi, 0)
end

-- Where a character lands in the plot's current floor: just out of the elevator, facing the room.
function Travel.floorFrame(plot: Model): CFrame
	local layout = PlotSpace.layout(PlotSpace.locationId(plot))
	local origin = PlotSpace.origin(plot)
	local at = origin * (layout.spawn + Vector3.new(0, 3.2, 0))
	local centre = origin * Vector3.new(0, layout.spawn.Y + 3.2, 0)
	return CFrame.lookAt(at, centre)
end

-- The plot with this index, if the plaza has it.
local function plotByIndex(index: unknown): Model?
	local plaza = workspace:FindFirstChild("Plaza")
	local plots = if plaza then plaza:FindFirstChild("Plots") else nil
	local plot = if plots and typeof(index) == "number" then plots:FindFirstChild("Plot" .. index) else nil
	return if plot and plot:IsA("Model") then plot else nil
end

-- Whether `player` stands within `range` studs of the prompt's part.
local function near(player: Player, prompt: ProximityPrompt, range: number): boolean
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	local part = prompt.Parent
	if part and part:IsA("Attachment") then
		part = part.Parent
	end
	return root ~= nil
		and root:IsA("BasePart")
		and part ~= nil
		and part:IsA("BasePart")
		and (root.Position - part.Position).Magnitude <= range
end

-- Moves the player's character to `target` straight away, once the place has streamed in. Yields.
function Travel.place(player: Player, target: CFrame)
	pcall(function()
		player:RequestStreamAroundAsync(target.Position, STREAM_TIMEOUT)
	end)
	local character = player.Character
	if character and player.Parent then
		character:PivotTo(target)
	end
end

-- Rides the plot's elevator cabin to `height` studs above the plot (0 is the plaza), so everyone
-- sees it move. Doesn't yield.
local function ride(plot: Model, height: number)
	local cabin = Tower.cabin(plot)
	local floor = if cabin then cabin.PrimaryPart else nil
	if not cabin or not floor then
		return
	end
	local target = plot:GetPivot() * CFrame.new(PlotLayout.elevator.centre + Vector3.new(0, height + 0.2, 0))
	-- Tween a value and pivot the whole cabin along with it.
	local value = Instance.new("CFrameValue")
	value.Value = floor.CFrame
	value:GetPropertyChangedSignal("Value"):Connect(function()
		if cabin.Parent then
			cabin:PivotTo(value.Value)
		end
	end)
	local tween = TweenService:Create(value, TweenInfo.new(RIDE_SECONDS, Enum.EasingStyle.Sine), { Value = target })
	tween.Completed:Connect(function()
		value:Destroy()
	end)
	tween:Play()
end

-- How high the current floor sits on the tower, above the plot.
local function floorHeight(plot: Model): number
	local number = PlotSpace.floorNumber(PlotSpace.locationId(plot)) or 1
	return (number - 1) * PlotLayout.tower.floorHeight
end

-- Fades the player's screen to `text` with an optional `sound` (Config/Sounds), runs `prepare`
-- while it's dark (it returns where the character goes, or nil to stay put), moves the character
-- there and fades back in. Yields. Returns false if the player is already on their way somewhere.
function Travel.move(player: Player, text: string, prepare: () -> CFrame?, sound: string?): boolean
	if busy[player] then
		return false
	end
	busy[player] = true
	local remote = Remotes.event("Travel")
	remote:FireClient(player, "out", text, sound)
	task.wait(FADE_SECONDS)
	local ok, target = pcall(prepare)
	if not ok then
		warn("[Travel] " .. tostring(target))
		target = nil
	end
	if target and player.Parent then
		Travel.place(player, target)
	end
	if player.Parent then
		remote:FireClient(player, "in", text)
	end
	busy[player] = nil
	return true
end

-- Moves everyone but `except` who is on the plot's current floor down to the plaza, before the floor
-- is cleared (the owner moves on or leaves). Yields until they're out.
function Travel.ejectVisitors(plot: Model, except: Player?)
	if not PlotSpace.locationId(plot) then
		return
	end
	local pending = 0
	for _, other in Players:GetPlayers() do
		local character = other.Character
		local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
		if other ~= except and root and root:IsA("BasePart") and PlotSpace.contains(plot, root.Position) then
			pending += 1
			task.spawn(function()
				Travel.place(other, Travel.plazaFrame(plot))
				pending -= 1
			end)
		end
	end
	local began = os.clock()
	while pending > 0 and os.clock() - began < STREAM_TIMEOUT + 2 do
		task.wait(0.1)
	end
end

-- The elevator doors: anyone may ride while the plot has an owner.
local function onPrompt(prompt: ProximityPrompt, player: Player)
	local up = prompt:GetAttribute("Enter")
	local down = prompt:GetAttribute("Exit")
	if typeof(up) ~= "number" and typeof(down) ~= "number" then
		return
	end
	local plot = plotByIndex(if typeof(up) == "number" then up else down)
	if not plot or not near(player, prompt, 20) then
		return
	end
	if typeof(up) == "number" then
		local function open(): boolean
			return plot:GetAttribute("OwnerUserId") ~= nil and PlotSpace.locationId(plot) ~= nil
		end
		if open() then
			local number = PlotSpace.floorNumber(PlotSpace.locationId(plot)) or 1
			ride(plot, floorHeight(plot))
			task.spawn(Travel.move, player, string.format("Going up to floor %d...", number), function()
				-- The owner may have left while the screen faded.
				return if open() then Travel.floorFrame(plot) else Travel.plazaFrame(plot)
			end, "elevator")
		end
	else
		ride(plot, 0)
		task.spawn(Travel.move, player, "Going down...", function()
			return Travel.plazaFrame(plot)
		end, "elevator")
	end
end

function Travel.start()
	ProximityPromptService.PromptTriggered:Connect(onPrompt)
	Players.PlayerRemoving:Connect(function(player)
		busy[player] = nil
	end)
end

return Travel

--!strict
-- The owner's side of the decks (GDD: drop bonus). A "Play" ProximityPrompt on the plot's decks
-- item, made on this client so only the owner sees it, puts the player at the decks: the camera
-- moves to the decks shot and the main button appears. Space, a click or a tap on the button asks
-- the server to start a DJ set (Services/Decks). While the set runs (Controllers/SetPlay) the pads are bound:
-- D F J K and the gamepad's face buttons, unbound again when the set ends or the player leaves, and passed on
-- while a menu is open over the decks; in the build-up one pad is held down to the drop (also the gamepad's left
-- bumper). E (the prompt, now "Leave"), the Leave button or walking away leaves and
-- ends the set. Away from the decks, drops still fire the lights but give no hype.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local Blockouts = require(ReplicatedStorage.Shared.Config.Blockouts)
local Camera = require(script.Parent.Camera)
local DecksUI = require(script.Parent.Parent.UI.DecksUI)
local MixTimeline = require(ReplicatedStorage.Shared.Music.MixTimeline)
local OwnPlot = require(script.Parent.OwnPlot)
local PlotMixes = require(script.Parent.PlotMixes)
local PlotSpace = require(ReplicatedStorage.Shared.Util.PlotSpace)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SetPlay = require(script.Parent.SetPlay)
local TrackInfo = require(ReplicatedStorage.Shared.Music.TrackInfo)
local Types = require(ReplicatedStorage.Shared.Types)

local Decks = {}

local ACTION = "DecksMain"
local PAD_ACTION = "SetPad"
local HOLD_ACTION = "SetHoldBumper"
local START_KEY = Enum.KeyCode.Space
-- Above the main action, so the gamepad's A is a pad during a set and starts one otherwise.
local PAD_PRIORITY = Enum.ContextActionPriority.High.Value + 1
local PROMPT_DISTANCE = 9
local DROP_SHAKE = 0.35

local player = Players.LocalPlayer
local plot: Model? = nil
local prompt: ProximityPrompt? = nil
local playing = false
local padsBound = false
local lastShaken = -math.huge -- the drop time the camera last shook for
local openTracks: () -> () = function() end
local menuOpen: () -> boolean = function()
	return false
end

local function blockout(): Types.Blockout?
	local locationId = if plot then plot:GetAttribute("LocationId") else nil
	return if typeof(locationId) == "string" then Blockouts[locationId] else nil
end

local function rootPart(): BasePart?
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	return if root and root:IsA("BasePart") then root else nil
end

local function startSet()
	if playing and plot and plot:GetAttribute("Set") == nil then
		Remotes.event("SetStart"):FireServer()
	end
end

local function onAction(_: string, state: Enum.UserInputState, _: InputObject): Enum.ContextActionResult
	if menuOpen() then
		return Enum.ContextActionResult.Pass
	end
	if state == Enum.UserInputState.Begin and not SetPlay.active() then
		startSet()
	end
	return Enum.ContextActionResult.Sink -- Space doesn't jump at the decks
end

local function bindPads()
	if padsBound then
		return
	end
	padsBound = true
	for lane, key in SetPlay.KEYS do
		local function onPad(_: string, state: Enum.UserInputState): Enum.ContextActionResult
			-- A release always counts, so the held pad can't stick (also when a menu opened meanwhile).
			if state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
				SetPlay.release(lane)
			end
			if menuOpen() then
				return Enum.ContextActionResult.Sink -- a menu is open: no judging, and D doesn't walk the player off
			end
			if state == Enum.UserInputState.Begin then
				SetPlay.press(lane)
			end
			return Enum.ContextActionResult.Sink -- D doesn't walk the player off the decks mid-set
		end
		ContextActionService:BindActionAtPriority(
			PAD_ACTION .. lane,
			onPad,
			false,
			PAD_PRIORITY,
			key,
			SetPlay.BUTTONS[lane]
		)
	end
	-- The gamepad's bumper is the held pad, whichever lane this set put it on.
	local bumperLane: number? = nil
	ContextActionService:BindActionAtPriority(
		HOLD_ACTION,
		function(_: string, state: Enum.UserInputState): Enum.ContextActionResult
			if state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
				if bumperLane then
					SetPlay.release(bumperLane)
				end
				bumperLane = nil
			elseif state == Enum.UserInputState.Begin and not menuOpen() then
				bumperLane = SetPlay.holdLane()
				if bumperLane then
					SetPlay.press(bumperLane)
				end
			end
			return Enum.ContextActionResult.Sink
		end,
		false,
		PAD_PRIORITY,
		SetPlay.HOLD_BUTTON
	)
end

local function unbindPads()
	if not padsBound then
		return
	end
	padsBound = false
	for lane in SetPlay.KEYS do
		ContextActionService:UnbindAction(PAD_ACTION .. lane)
	end
	ContextActionService:UnbindAction(HOLD_ACTION)
	SetPlay.releaseAll()
end

-- Space presses at the decks, so jumping is off there; sinking the key alone may not stop the
-- default controls.
local function setJumping(enabled: boolean)
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if humanoid then
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, enabled)
	end
end

local function leave()
	if not playing then
		return
	end
	playing = false
	setJumping(true)
	ContextActionService:UnbindAction(ACTION)
	unbindPads()
	SetPlay.leave()
	Camera.release()
	DecksUI.setPlaying(false)
	DecksUI.show(false)
	if prompt then
		prompt.ActionText = "Play"
	end
end

local function enter()
	local layout = blockout()
	local root = rootPart()
	local character = player.Character
	if playing or not plot or not layout or not root or not character then
		return
	end
	if plot:GetAttribute("StarDj") ~= nil then
		return -- a star DJ has the decks
	end
	local origin = PlotSpace.origin(plot)
	local stand = origin * layout.decks.stand
	local items = plot:FindFirstChild("Items")
	local booth = if items then items:FindFirstChild(layout.decks.itemId) else nil
	local facing = if booth and booth:IsA("Model")
		then booth:GetPivot().Position
		else origin * layout.decks.cameraLookAt
	character:PivotTo(CFrame.lookAt(stand + Vector3.new(0, 3, 0), Vector3.new(facing.X, stand.Y + 3, facing.Z)))

	Camera.focus(origin * CFrame.lookAt(layout.decks.camera, layout.decks.cameraLookAt))
	ContextActionService:BindActionAtPriority(
		ACTION,
		onAction,
		false,
		Enum.ContextActionPriority.High.Value,
		START_KEY,
		Enum.KeyCode.ButtonA
	)
	playing = true
	setJumping(false)
	if prompt then
		prompt.ActionText = "Leave"
	end
	DecksUI.show(true)
end

local function attachPrompt(model: Instance)
	-- Anywhere inside: an imported model can keep its parts in nested models.
	local base = model:FindFirstChildWhichIsA("BasePart", true)
	while not base do
		model.DescendantAdded:Wait()
		base = model:FindFirstChildWhichIsA("BasePart", true)
	end
	local newPrompt = Instance.new("ProximityPrompt")
	newPrompt.Name = "DecksPrompt"
	newPrompt.ActionText = if playing then "Leave" else "Play"
	newPrompt.ObjectText = "Decks"
	newPrompt.KeyboardKeyCode = Enum.KeyCode.E
	-- Not the default ButtonX: that is pad lane 1 (SetPlay.BUTTONS), so a pad press could trigger "Leave".
	newPrompt.GamepadKeyCode = Enum.KeyCode.DPadDown
	newPrompt.HoldDuration = 0
	newPrompt.MaxActivationDistance = PROMPT_DISTANCE
	newPrompt.RequiresLineOfSight = false
	newPrompt.Triggered:Connect(function()
		if playing then
			leave()
		else
			enter()
		end
	end)
	newPrompt.Parent = base
	prompt = newPrompt
end

-- The decks view every frame: the ring, the track, the drop shake, and leaving when walked away.
local function update()
	if not playing or not plot then
		return
	end
	local layout = blockout()
	local root = rootPart()
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if not layout or not root or not humanoid or humanoid.Health <= 0 then
		leave()
		return
	end
	local stand = PlotSpace.origin(plot) * layout.decks.stand
	local offset = root.Position - stand
	if Vector2.new(offset.X, offset.Z).Magnitude > Balance.Boost.decksRange then
		leave()
		return
	end

	-- The pads are bound for as long as a set runs; the lanes take the bottom of the screen.
	local inSet = SetPlay.active()
	if inSet then
		bindPads()
		if menuOpen() then
			SetPlay.releaseAll() -- a menu over the decks lets go of the held pad
		end
	else
		unbindPads()
	end
	DecksUI.setPlaying(inSet)

	local now = PlotMixes.now()
	local entry = PlotMixes.get(plot)
	local _, main = PlotMixes.at(plot, now)
	if not entry or not main then
		DecksUI.update({ title = "Waiting for the music...", progress = 0, drops = {}, kick = 0 })
		return
	end
	local track = main.track
	local length = math.max(1, TrackInfo.safeEndBeat(track))
	local marks = {}
	for _, section in track.sections do
		if section.kind == "drop" then
			table.insert(marks, section.startBeat / length)
		end
	end

	local beatSeconds = 60 / (track.bpm * main.speed)
	local drop = MixTimeline.nextDrop(entry.drops, now - Balance.Timing.goodWindow)
	local beatsToDrop: number? = nil
	local secondsToDrop: number? = nil
	if drop then
		local seconds = drop.time - now
		secondsToDrop = seconds
		local beats = seconds / beatSeconds
		if beats <= Balance.Transition.countdownBeats then
			beatsToDrop = beats
		end
		if drop.time <= now and drop.time > lastShaken then
			lastShaken = drop.time
			Camera.shake(DROP_SHAKE)
		end
	end

	DecksUI.update({
		title = string.format("%s - %s", track.title, track.artist),
		progress = main.beat / length,
		drops = marks,
		beatsToDrop = beatsToDrop,
		secondsToDrop = secondsToDrop,
		kick = (1 - main.beat % 1) ^ 3,
	})
end

-- The track shop opens from the decks; UI/TrackShop sets this.
function Decks.setTracksHandler(handler: () -> ())
	openTracks = handler
end

-- Whether a menu (the shop, the track shop, the settings) is open over the decks: the pads and Space pass
-- their keys on then. Main.client sets this.
function Decks.setMenuCheck(check: () -> boolean)
	menuOpen = check
	SetPlay.setMenuCheck(check) -- the on-screen pads too
end

function Decks.isPlaying(): boolean
	return playing
end

function Decks.start()
	DecksUI.build({
		press = startSet,
		leave = leave,
		tracks = function()
			openTracks()
		end,
	})

	player.CharacterRemoving:Connect(leave)
	RunService.RenderStepped:Connect(update)

	task.spawn(function()
		local own = OwnPlot.wait()
		while typeof(own:GetAttribute("LocationId")) ~= "string" do
			own:GetAttributeChangedSignal("LocationId"):Wait()
		end
		plot = own
		-- While a star DJ plays, the decks are theirs: the owner steps away and the prompt says so.
		own:GetAttributeChangedSignal("StarDj"):Connect(function()
			local starPlaying = own:GetAttribute("StarDj") ~= nil
			if starPlaying and playing then
				leave()
			end
			if prompt then
				prompt.ActionText = if starPlaying then "Star DJ playing" elseif playing then "Leave" else "Play"
				prompt.Enabled = not starPlaying
			end
		end)
		local items = own:WaitForChild("Items")
		local function check(child: Instance)
			local layout = blockout()
			if layout and child.Name == layout.decks.itemId then
				attachPrompt(child)
			end
		end
		items.ChildAdded:Connect(check)
		for _, child in items:GetChildren() do
			task.spawn(check, child)
		end
	end)
end

return Decks

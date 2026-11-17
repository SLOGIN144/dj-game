--!strict
-- The goal tracker (GDD: HUD): the host's round portrait and the next goal still to do ("NEXT GOAL, Catch 3
-- Perfect drops 1/3"), top left. Finished goals and counts come from the "GoalsDone" and "GoalProgress"
-- Player attributes, owned tracks from "OwnedTracks". Once all are done the tracker says so and fades
-- away; moving on brings up the next host's goals.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local GoalCheck = require(ReplicatedStorage.Shared.Economy.GoalCheck)
local GoalsConfig = require(ReplicatedStorage.Shared.Config.Goals)
local OwnPlot = require(script.Parent.Parent.Controllers.OwnPlot)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Sfx = require(script.Parent.Parent.Controllers.Sfx)
local Style = require(script.Parent.Style)
local UiKit = require(ReplicatedStorage.Shared.Config.UiKit)

local GoalTracker = {}

-- Design px (Style.canvas; 01-hud.png: the portrait under the gear, NEXT GOAL in gold, the goal in white).
local PORTRAIT = 72 -- the round host portrait
local TOP = 104 -- under the settings gear (it ends at 80)
local TEXT_LEFT = 88 -- from the portrait's left edge
local WIDTH = 520
local PHONE_WIDTH = 360 -- on a phone the toast sits to the right at the same height (11-hud-phone.png): the goal wraps
local FADE_AFTER = 8 -- seconds the "all done" tracker stays before fading

local player = Players.LocalPlayer
local goalsGui: ScreenGui? = nil
local hidden = false -- while the owner plays a DJ set: the tracker would cover the lanes on a phone

local function doneSet(): { [string]: boolean }
	local set = {}
	local text = player:GetAttribute("GoalsDone")
	if typeof(text) == "string" then
		for id in string.gmatch(text, "[^,]+") do
			set[id] = true
		end
	end
	return set
end

local function counts(): { [string]: number }
	local result = {}
	local text = player:GetAttribute("GoalProgress")
	if typeof(text) == "string" then
		for id, count in string.gmatch(text, "([^,=]+)=(%d+)") do
			result[id] = tonumber(count) or 0
		end
	end
	return result
end

local function tracksOwned(): number
	local count = 0
	local text = player:GetAttribute("OwnedTracks")
	if typeof(text) == "string" then
		for _ in string.gmatch(text, "[^,]+") do
			count += 1
		end
	end
	return count
end

local function fadeAway(panel: Frame)
	local fade = TweenInfo.new(1)
	for _, descendant in panel:GetDescendants() do
		if descendant:IsA("TextLabel") then
			TweenService:Create(descendant, fade, { TextTransparency = 1 }):Play()
		elseif descendant:IsA("UIStroke") then
			TweenService:Create(descendant, fade, { Transparency = 1 }):Play()
		elseif descendant:IsA("Frame") then
			TweenService:Create(descendant, fade, { BackgroundTransparency = 1 }):Play()
		end
	end
	task.delay(1, function()
		if panel.Parent then -- not rebuilt for the next location meanwhile
			panel.Visible = false
		end
	end)
end

-- Builds the tracker for a location's host: the portrait and the first goal that isn't done yet, with its
-- count and reward. It has no panel, being always on screen. Returns its holder and how to refresh it.
local function build(gui: GuiObject, locationId: string): (Frame?, () -> ())
	local host = GoalsConfig[locationId]
	if not host then
		return nil, function() end
	end

	local panel = Instance.new("Frame")
	panel.Name = "Tracker"
	panel.Size = UDim2.fromOffset(WIDTH, PORTRAIT)
	Style.onResize(function()
		panel.Size = UDim2.fromOffset(if Style.isPhone() then PHONE_WIDTH else WIDTH, PORTRAIT)
	end)
	panel.Position = UDim2.fromOffset(UiKit.EDGE, TOP)
	panel.BackgroundTransparency = 1
	panel.Parent = gui
	Style.portrait(panel, PORTRAIT, UDim2.fromOffset(0, 0), host.colour, string.sub(host.name, 1, 1))
	local header = Style.label(
		panel,
		"Header",
		"NEXT GOAL",
		UDim2.new(1, -TEXT_LEFT, 0, 20),
		UDim2.fromOffset(TEXT_LEFT, 8),
		Style.GOLD,
		Style.BODY_BOLD
	)
	header.TextScaled = false
	header.TextSize = UiKit.MIN_TEXT
	header.TextXAlignment = Enum.TextXAlignment.Left
	local goalText = Style.label(
		panel,
		"Goal",
		"",
		UDim2.new(1, -TEXT_LEFT, 0, 60),
		UDim2.fromOffset(TEXT_LEFT, 30),
		Style.TEXT,
		Style.BODY_BOLD
	)
	goalText.TextScaled = false
	goalText.TextSize = UiKit.TITLE_SIZE
	goalText.TextWrapped = true
	goalText.TextXAlignment = Enum.TextXAlignment.Left
	goalText.TextYAlignment = Enum.TextYAlignment.Top

	local faded = false
	local function update()
		local done, progress, owned = doneSet(), counts(), tracksOwned()
		local pending: typeof(host.goals[1])? = nil
		for _, goal in host.goals do
			if not done[goal.id] then
				pending = goal
				break
			end
		end
		if pending then
			local needed = GoalCheck.needed(pending)
			local count = if needed > 1
				then string.format(" %d/%d", GoalCheck.count(pending, progress, owned), needed)
				else ""
			header.Text = "NEXT GOAL"
			-- The goal and its count, as in the reference ("Hire a Bouncer 1/3"); the reward shows when it's paid.
			goalText.Text = pending.text .. count
			goalText.TextColor3 = Style.TEXT
			return
		end
		header.Text = "GOALS"
		goalText.Text = "All done, nice!"
		goalText.TextColor3 = Style.GOOD
		if not faded then
			faded = true
			task.delay(FADE_AFTER, function()
				if panel.Parent then
					fadeAway(panel)
				end
			end)
		end
	end
	update()
	return panel, update
end

-- Hides the tracker while the owner plays a DJ set (Controllers/SetPlay), and brings it back after.
function GoalTracker.setHidden(hide: boolean)
	hidden = hide
	local gui = goalsGui
	if gui then
		gui.Enabled = not hide
		Style.hold(gui, hide)
	end
end

function GoalTracker.start()
	local gui = Style.screen("Goals")
	gui.DisplayOrder = 3
	goalsGui = gui
	local canvas = Style.canvas(gui)
	GoalTracker.setHidden(hidden)
	gui.Parent = player:WaitForChild("PlayerGui")

	local plot = OwnPlot.wait()
	local panel: Frame? = nil
	local refresh: () -> () = function() end
	local function rebuild()
		if panel then
			panel:Destroy()
			panel = nil
		end
		local locationId = plot:GetAttribute("LocationId")
		if typeof(locationId) == "string" then
			panel, refresh = build(canvas, locationId)
		end
	end
	plot:GetAttributeChangedSignal("LocationId"):Connect(rebuild)
	for _, attribute in { "GoalsDone", "GoalProgress", "OwnedTracks" } do
		player:GetAttributeChangedSignal(attribute):Connect(function()
			refresh()
		end)
	end
	Remotes.event("GoalDone").OnClientEvent:Connect(function()
		Sfx.play("goal")
	end)
	rebuild()
end

return GoalTracker

--!strict
-- Guests with wishes (Config/Wishes). While the owner is in their club with a few friends around,
-- every minute or two one guest wishes for something: a drop caught, a new track, another item built,
-- the register emptied, or a soda (served with E at the counter, or by a bartender: Services/Staff). The owner just does it within the time; the guest cheers and pays a tip. A
-- wish that lapses costs nothing. The wish is published on the plot for the clients, which draw the
-- bubble over that guest: "Wish" (the kind), "WishGuest" (which friend), "WishEndsAt" (server time)
-- and "WishCount" (how many were granted, so clients can cheer).

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local Blockouts = require(ReplicatedStorage.Shared.Config.Blockouts)
local Decks = require(script.Parent.Decks)
local Economy = require(script.Parent.Economy)
local PlayerState = require(script.Parent.PlayerState)
local PlotSpace = require(ReplicatedStorage.Shared.Util.PlotSpace)
local Progression = require(script.Parent.Progression)
local Shop = require(script.Parent.Shop)
local StaffRules = require(ReplicatedStorage.Shared.Economy.Staff)
local TrackShop = require(script.Parent.TrackShop)
local Tracks = require(ReplicatedStorage.Shared.Config.Tracks)
local Unlocks = require(ReplicatedStorage.Shared.Economy.Unlocks)
local Wishes = {}

local CHECK_EVERY = 1
local random = Random.new()

type Wish = { kind: string, startedAt: number, endsAt: number }

type Entry = {
	onFloor: number, -- seconds the owner has spent in their club since the last wish
	nextAt: number, -- seconds in the club when the next wish comes up
	forced: string?, -- the next wish's kind, when Studio testing asks for one (Services/DevTools)
	wish: Wish?,
	granted: number,
}

local entries: { [Player]: Entry } = {}
local servePrompts: { [Player]: BasePart } = {} -- the counter's "Serve soda" prompt, while a soda is wished for

local function nextDelay(): number
	return random:NextNumber(Balance.Wishes.minSeconds, Balance.Wishes.maxSeconds)
end

local function inClub(state: PlayerState.State): boolean
	local character = state.player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	return root ~= nil and root:IsA("BasePart") and PlotSpace.contains(state.plot, root.Position)
end

-- The wishes that make sense for the owner right now.
local function possible(state: PlayerState.State): { string }
	local kinds = {}
	local blockout = Blockouts[state.locationId]
	if blockout and state.bought[blockout.decks.itemId] then
		table.insert(kinds, "drop")
	end
	for _, track in Tracks do
		if not state.ownedTracks[track.id] then
			table.insert(kinds, "track")
			break
		end
	end
	if #Unlocks.visible(state.locationId, state.bought) > 0 then
		table.insert(kinds, "order")
	end
	if state.register >= math.max(1, state.income * Balance.Wishes.collectSeconds) then
		table.insert(kinds, "collect")
	end
	local bar = if blockout then blockout.bar else nil
	if bar and state.bought[bar.itemId] then
		table.insert(kinds, "soda")
	end
	return kinds
end

-- The owner's "Serve soda" prompt on the counter while a guest wishes for a soda, and none otherwise.
local function servePrompt(state: PlayerState.State, wanted: boolean)
	local old = servePrompts[state.player]
	if old then
		old:Destroy()
		servePrompts[state.player] = nil
	end
	local blockout = Blockouts[state.locationId]
	local bar = if blockout then blockout.bar else nil
	if not wanted or not bar then
		return
	end
	local anchor = Instance.new("Part")
	anchor.Name = "ServeSoda"
	anchor.Size = Vector3.new(1, 1, 1)
	anchor.Transparency = 1
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.CFrame = PlotSpace.origin(state.plot) * CFrame.new(bar.counter)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Serve soda"
	prompt.ObjectText = "Counter"
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("ServeSoda", true)
	prompt:SetAttribute("OwnerUserId", state.player.UserId) -- clients hide it from everyone else
	prompt.Parent = anchor
	anchor.Parent = state.plot
	servePrompts[state.player] = anchor
end

local function publish(state: PlayerState.State, entry: Entry)
	local plot = state.plot
	local wish = entry.wish
	if wish then
		local guests = plot:GetAttribute("Guests")
		local count = if typeof(guests) == "number" then math.max(1, math.floor(guests)) else 1
		plot:SetAttribute("WishGuest", random:NextInteger(1, count))
		plot:SetAttribute("WishEndsAt", workspace:GetServerTimeNow() + (wish.endsAt - os.clock()))
		plot:SetAttribute("Wish", wish.kind)
	else
		plot:SetAttribute("Wish", nil)
		plot:SetAttribute("WishGuest", nil)
		plot:SetAttribute("WishEndsAt", nil)
	end
	plot:SetAttribute("WishCount", entry.granted)
end

local function begin(state: PlayerState.State, entry: Entry): boolean
	local kinds = possible(state)
	if #kinds == 0 then
		return false
	end
	local now = os.clock()
	local forced = entry.forced
	entry.forced = nil
	local kind = if forced and table.find(kinds, forced) then forced else kinds[random:NextInteger(1, #kinds)]
	entry.wish = { kind = kind, startedAt = now, endsAt = now + Balance.Wishes.waitSeconds }
	servePrompt(state, kind == "soda")
	publish(state, entry)
	return true
end

-- Ends the owner's wish; `granted` pays the tip and tells the clients to cheer.
local function finish(state: PlayerState.State, entry: Entry, granted: boolean)
	local kind = if entry.wish then entry.wish.kind else nil
	entry.wish = nil
	entry.onFloor = 0
	entry.nextAt = nextDelay()
	servePrompt(state, false)
	if granted then
		entry.granted += 1
		-- A bartender's level adds a share to a soda's tip.
		local share = if kind == "soda" then 1 + StaffRules.bonus("bartender", state.staff) else 1
		local tip = math.floor(state.baseIncome * Balance.Wishes.tipSeconds * share)
		Economy.reward(state, math.max(Balance.Wishes.minTip, tip))
	end
	publish(state, entry)
end

-- What the owner just did, which grants a wish of that kind if one is up.
local function did(state: PlayerState.State, kind: string)
	local entry = entries[state.player]
	local wish = if entry then entry.wish else nil
	if entry and wish and wish.kind == kind then
		finish(state, entry, true)
	end
end

-- The wish that's up and when it came up (os.clock()), or nil: for the bartender (Services/Staff).
function Wishes.current(state: PlayerState.State): (string?, number?)
	local entry = entries[state.player]
	local wish = if entry then entry.wish else nil
	return if wish then wish.kind else nil, if wish then wish.startedAt else nil
end

-- Serves the soda a guest wished for (the owner at the counter, or a bartender).
function Wishes.serve(state: PlayerState.State)
	did(state, "soda")
end

-- Starts counting towards the owner's first wish.
function Wishes.begin(state: PlayerState.State)
	entries[state.player] = { onFloor = 0, nextAt = nextDelay(), forced = nil, wish = nil, granted = 0 }
end

-- Makes the next wish come up at the next check, of `kind` when that's possible (Studio testing, Services/DevTools).
function Wishes.soon(state: PlayerState.State, kind: string?)
	local entry = entries[state.player]
	if entry and not entry.wish then
		entry.onFloor = entry.nextAt
		entry.forced = kind
	end
end

-- Forgets a leaving owner's wish.
function Wishes.stop(state: PlayerState.State)
	servePrompt(state, false)
	entries[state.player] = nil
end

function Wishes.start()
	Decks.caught:connect(function(state: PlayerState.State)
		did(state, "drop")
	end)
	TrackShop.bought:connect(function(state: PlayerState.State)
		did(state, "track")
	end)
	Shop.bought:connect(function(state: PlayerState.State)
		did(state, "order")
	end)
	Economy.collected:connect(function(state: PlayerState.State)
		did(state, "collect")
	end)
	-- The owner serves a soda at the counter, if they stand by it.
	ProximityPromptService.PromptTriggered:Connect(function(prompt, player)
		if prompt:GetAttribute("ServeSoda") ~= true or prompt:GetAttribute("OwnerUserId") ~= player.UserId then
			return
		end
		local state = PlayerState.get(player)
		local character = player.Character
		local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
		local part = prompt.Parent
		if
			state
			and root
			and root:IsA("BasePart")
			and part
			and part:IsA("BasePart")
			and (root.Position - part.Position).Magnitude <= prompt.MaxActivationDistance + 4
		then
			did(state, "soda")
		end
	end)
	-- The old floor is sealed and the new one has its own friends: start afresh.
	Progression.leaving:connect(function(state: PlayerState.State)
		local entry = entries[state.player]
		if entry then
			entry.wish = nil
			entry.onFloor = 0
			entry.nextAt = nextDelay()
			servePrompt(state, false)
			publish(state, entry)
		end
	end)

	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed < CHECK_EVERY then
			return
		end
		local step = elapsed
		elapsed = 0
		for player, entry in entries do
			local state = PlayerState.get(player)
			if not state then
				continue
			end
			local wish = entry.wish
			if wish then
				if os.clock() >= wish.endsAt then
					finish(state, entry, false)
				end
				continue
			end
			local guests = state.plot:GetAttribute("Guests")
			if not inClub(state) or typeof(guests) ~= "number" or guests < Balance.Wishes.minGuests then
				continue
			end
			entry.onFloor += step
			if entry.onFloor >= entry.nextAt then
				if not begin(state, entry) then
					entry.onFloor = 0
					entry.nextAt = nextDelay() -- nothing to wish for yet; try again later
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		entries[player] = nil
		local prompt = servePrompts[player]
		if prompt then
			prompt:Destroy()
			servePrompts[player] = nil
		end
	end)
end

return Wishes

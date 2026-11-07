--!strict
-- What the owner can buy next, and buying it. The next few items of the floor are the "shelf" the
-- shop panel lists (mirrored on the player as "Shelf"); the "BuyItem" remote takes the cash and the
-- item appears at once. The server checks everything: only a shelf item can be bought, once. Once a
-- floor is finished, the Move On pad stands on the floor (Services/Progression moves the plot on).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local PlayerState = require(script.Parent.PlayerState)
local PlotLayout = require(ReplicatedStorage.Shared.Config.PlotLayout)
local PlotSpace = require(ReplicatedStorage.Shared.Util.PlotSpace)
local PlotView = require(script.Parent.Parent.World.PlotView)
local Pricing = require(ReplicatedStorage.Shared.Economy.Pricing)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local Unlocks = require(ReplicatedStorage.Shared.Economy.Unlocks)

local Shop = {}

-- Fires (state, itemId) after an item is built, (state) once the location's last item is built, and
-- (state) when the owner steps on the Move On pad.
Shop.bought = Signal.new()
Shop.completed = Signal.new()
Shop.moveOnPressed = Signal.new()

local MOVE_ON = "MoveOn" -- what `blocked` holds while the Move On pad is under its owner's feet

local STAND_RADIUS = PlotLayout.padSize / 2 + 1 -- a character this close to a pad's centre stands on it
local CHECK_EVERY = 0.1
local REQUEST_LOCK = 0.2 -- seconds between two purchases from one player

-- Whether the Move On pad appeared under its owner's feet. It only works once they step off, so
-- finishing the location never moves them on by accident.
local blocked: { [Player]: string? } = {}

local function root(player: Player): BasePart?
	local character = player.Character
	return if character then character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
end

-- The plot slot the player stands on, if any.
local function standingSlot(state: PlayerState.State): number?
	local part = root(state.player)
	if not part then
		return nil
	end
	local position = PlotSpace.origin(state.plot):PointToObjectSpace(part.Position)
	for index, slot in PlotSpace.layout(state.locationId).buttonSlots do
		if Vector2.new(position.X - slot.X, position.Z - slot.Z).Magnitude <= STAND_RADIUS then
			return index
		end
	end
	return nil
end

local function isOwner(state: PlayerState.State, hit: BasePart): boolean
	local character = hit:FindFirstAncestorOfClass("Model")
	return character ~= nil and Players:GetPlayerFromCharacter(character) == state.player
end

-- Shows the Move On pad for a finished location with another one after it.
local function offerMoveOn(state: PlayerState.State): boolean
	local nextId = Unlocks.nextLocation(state.locationId)
	local location = PlotSpace.location(nextId)
	if not location or not Unlocks.isComplete(state.locationId, state.bought) then
		return false
	end
	PlotView.setMoveOn(state.plot, location.name, function(hit)
		if blocked[state.player] ~= MOVE_ON and isOwner(state, hit) then
			Shop.moveOnPressed:fire(state)
		end
	end)
	blocked[state.player] = if standingSlot(state) == PlotLayout.moveOnSlot then MOVE_ON else nil
	return true
end

-- Publishes the shelf (the next items to order, ids in a comma list on the player) and shows the
-- Move On pad once the location is finished.
function Shop.refresh(state: PlayerState.State)
	local ids = {}
	for _, item in Unlocks.visible(state.locationId, state.bought) do
		table.insert(ids, item.id)
	end
	state.player:SetAttribute("Shelf", table.concat(ids, ","))
	if offerMoveOn(state) then
		return
	end
	PlotView.clearPads(state.plot)
	blocked[state.player] = nil
end

-- Builds an item (its cash is already taken) if it's on the shelf and not built yet. Returns whether
-- it was built.
function Shop.place(state: PlayerState.State, itemId: string, animate: boolean?): boolean
	if state.bought[itemId] or not Unlocks.canBuy(state.locationId, state.bought, itemId) then
		return false
	end
	state.bought[itemId] = true
	PlotView.showItem(state.plot, state.locationId, itemId, animate ~= false)
	PlayerState.updateIncome(state)
	Shop.refresh(state)

	Shop.bought:fire(state, itemId)
	if Unlocks.isComplete(state.locationId, state.bought) then
		Shop.completed:fire(state)
	end
	return true
end

-- Buys and builds a shelf item at once. Returns whether it worked, and why not ("locked", "cash").
function Shop.buy(state: PlayerState.State, itemId: string): (boolean, string?)
	if state.bought[itemId] or not Unlocks.canBuy(state.locationId, state.bought, itemId) then
		return false, "locked"
	end
	local cost = Pricing.effects(state.locationId)[itemId].cost
	if state.cash < cost then
		return false, "cash"
	end
	PlayerState.setCash(state, state.cash - cost)
	return Shop.place(state, itemId, true), nil
end

-- Listens for purchases, and unblocks the Move On pad once its owner has stepped off it.
function Shop.start()
	local lastRequest: { [Player]: number } = {}
	local result = Remotes.event("BuyResult")
	Remotes.event("BuyItem").OnServerEvent:Connect(function(player, itemId: unknown)
		local state = PlayerState.get(player)
		local now = os.clock()
		if not state or typeof(itemId) ~= "string" or now - (lastRequest[player] or 0) < REQUEST_LOCK then
			return
		end
		lastRequest[player] = now
		local ok, why = Shop.buy(state, itemId)
		result:FireClient(player, ok, why)
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastRequest[player] = nil
	end)

	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed < CHECK_EVERY then
			return
		end
		elapsed = 0
		for player in blocked do
			local state = PlayerState.get(player)
			if not state or standingSlot(state) == nil then
				blocked[player] = nil
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		blocked[player] = nil
	end)
end

return Shop

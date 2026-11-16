--!strict
-- What the owner can buy next, and buying it. The next few items of the floor are the "shelf" the
-- shop panel lists (mirrored on the player as "Shelf"); the "BuyItem" remote takes the cash and the
-- item appears at once. The server checks everything: only a shelf item can be bought, once. Once a
-- floor is finished, the Move On button shows on screen (Services/Progression moves the plot on).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Guard = require(script.Parent.Guard)
local PlayerState = require(script.Parent.PlayerState)
local PlotSpace = require(ReplicatedStorage.Shared.Util.PlotSpace)
local PlotView = require(script.Parent.Parent.World.PlotView)
local Pricing = require(ReplicatedStorage.Shared.Economy.Pricing)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local Unlocks = require(ReplicatedStorage.Shared.Economy.Unlocks)
local Validate = require(ReplicatedStorage.Shared.Util.Validate)

local Shop = {}

-- Fires (state, itemId) after an item is built, (state) once the location's last item is built, and
-- (state) when the owner presses the Move On button.
Shop.bought = Signal.new()
Shop.completed = Signal.new()
Shop.moveOnPressed = Signal.new()

-- The name of the next floor while the Move On button is on offer, mirrored on the player as "MoveOn"
-- (UI/MoveOn shows the button); nil otherwise.
local function offeredMoveOn(state: PlayerState.State): string?
	local location = PlotSpace.location(Unlocks.nextLocation(state.locationId))
	if location and Unlocks.isComplete(state.locationId, state.bought) then
		return location.name
	end
	return nil
end

-- Publishes the shelf (the next items to order, ids in a comma list on the player) and, once the
-- location is finished, the Move On offer.
function Shop.refresh(state: PlayerState.State)
	local ids = {}
	for _, item in Unlocks.visible(state.locationId, state.bought) do
		table.insert(ids, item.id)
	end
	state.player:SetAttribute("Shelf", table.concat(ids, ","))
	-- What UI/MoveOn's panel shows; "MoveOn" goes last, the client opens the panel when it changes.
	local offer = offeredMoveOn(state)
	local current = PlotSpace.location(state.locationId)
	state.player:SetAttribute("MoveOnFrom", if offer and current then current.name else nil)
	state.player:SetAttribute("MoveOnFloor", if offer then (PlotSpace.floorNumber(state.locationId) or 0) + 1 else nil)
	state.player:SetAttribute("MoveOnEarns", if offer then state.baseIncome else nil)
	state.player:SetAttribute("MoveOn", offer)
	PlotView.clearPads(state.plot)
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

-- Listens for purchases and for the Move On button.
function Shop.start()
	Guard.handle("MoveOn", {
		rate = { burst = 2, perSecond = 1 },
		args = {},
	}, function(player)
		local state = PlayerState.get(player)
		if state and offeredMoveOn(state) then
			Shop.moveOnPressed:fire(state)
		end
	end)

	local result = Remotes.event("BuyResult")
	Guard.handle("BuyItem", {
		rate = { burst = 3, perSecond = 5 },
		args = { Validate.string(64) },
	}, function(player, itemId: string)
		local state = PlayerState.get(player)
		if not state then
			return
		end
		local ok, why = Shop.buy(state, itemId)
		result:FireClient(player, ok, why)
	end)
end

return Shop

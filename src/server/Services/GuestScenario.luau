--!strict
-- A Studio-only scenario of the door, the make-room answers, the save and Move On, run through the real handlers
-- (Services/Guard's `simulate`, as the Fuzz test does): execute_luau cannot fire remotes, and a playtest by hand would
-- not catch a race. On the Server during Play, in a TEST COPY (it changes the first player's club: guests, floor):
--   workspace:SetAttribute("GuestScenario", os.clock())
-- The report goes to the Output: "[Scenario] ok: ..." per check, "[Scenario] FAIL: ..." per failure, and it ends with
-- "[Scenario] done, N failed". Start with a fresh club (nothing bought).

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Door = require(script.Parent.Door)
local Guard = require(script.Parent.Guard)
local GuestIncome = require(ReplicatedStorage.Shared.Economy.GuestIncome)
local GuestLine = require(ReplicatedStorage.Shared.Economy.GuestLine)
local PlayerData = require(script.Parent.PlayerData)
local PlayerState = require(script.Parent.PlayerState)
local Progression = require(script.Parent.Progression)
local SaveSchema = require(ReplicatedStorage.Shared.Data.SaveSchema)
local Types = require(ReplicatedStorage.Shared.Types)

local GuestScenario = {}

local failures = 0

local function check(ok: boolean, text: string)
	if ok then
		print("[Scenario] ok: " .. text)
	else
		failures += 1
		warn("[Scenario] FAIL: " .. text)
	end
end

-- Each guest as "floor.rarity.role.look", the numbers left out (a number is given again on load).
local function describe(guests: { Types.Guest }): string
	local parts = {}
	for _, guest in guests do
		table.insert(parts, ("%d.%s.%d.%d"):format(guest.floor, guest.rarity, guest.role, guest.look))
	end
	return table.concat(parts, ",")
end

local function has(guests: { Types.Guest }, id: number): boolean
	for _, guest in guests do
		if guest.id == id then
			return true
		end
	end
	return false
end

function GuestScenario.run()
	if not RunService:IsStudio() then
		return
	end
	local player = Players:GetPlayers()[1]
	local state = if player then PlayerState.get(player) else nil
	if not player or not state then
		print("[Scenario] needs a player with a plot")
		return
	end
	if PlayerData.isSaving(player) then
		-- Studio with API Services on loads the real club and would write the test's guests and floor into the live key.
		print(
			"[Scenario] refuses to run: this club is being saved. Use a test copy without saving (vault: tests never touch live keys)."
		)
		return
	end
	failures = 0
	local function door(): GuestLine.State
		return Door.get(state) :: GuestLine.State
	end

	-- A clean, empty door on this floor.
	PlayerState.setGuests(state, {})
	Door.begin(state)
	local cap = Door.capacity(state)
	check(cap >= 1 and #door().inside == 0, "an empty door with room for " .. cap)

	-- A full club earns: the income is the guests' total (a fresh club has no items, no tracks, no boost).
	Door.studioFill(state, cap, 1, "common")
	check(#door().inside == cap, "the club is full")
	local total = GuestIncome.total(door().inside)
	check(
		total > 0 and state.income >= total - 1e-6,
		("the income (%.3f) includes the guests' total (%.3f)"):format(state.income, total)
	)
	check(state.plot:GetAttribute("Guests") == cap and #state.guests == cap, "the plot and the state show the guests")

	-- E at a full club lets nobody in.
	Door.studioQueue(state, "rare")
	local letIn = 0
	local stopCounting = Door.checkedIn:connect(function()
		letIn += 1
	end)
	Door.press(state)
	check(
		#door().inside == cap and #door().line == 1 and letIn == 0,
		"E at a full club lets nobody in (the owner is asked)"
	)

	-- Swap: the weakest goes home, the newcomer comes in.
	local weakest = GuestIncome.weakestFirst(door().inside)[1]
	local incomeBefore = state.income
	local newcomer = door().line[1].guest.id
	task.wait(0.6) -- the MakeRoom bucket holds 3 and refills 2 a second: wait between calls so none is dropped
	Guard.simulate("MakeRoom", player, newcomer, weakest.id)
	check(#door().inside == cap and #door().line == 0, "a swap keeps the club full and empties the line")
	check(not has(door().inside, weakest.id), "the chosen guest went home")
	check(state.income >= incomeBefore - 1e-6, "a rare newcomer earns at least what the weakest did")
	check(letIn == 1, "the swap counted as one guest let in")

	-- The same answer twice (a race): the second finds nobody waiting and does nothing.
	Door.studioQueue(state, "common")
	local second = GuestIncome.weakestFirst(door().inside)[1]
	local secondNewcomer = door().line[1].guest.id
	task.wait(0.6)
	Guard.simulate("MakeRoom", player, secondNewcomer, second.id)
	Guard.simulate("MakeRoom", player, secondNewcomer, second.id)
	check(
		#door().inside == cap and #door().line == 0 and not has(door().inside, second.id),
		"two answers for one newcomer swap once"
	)

	-- Turn away.
	Door.studioQueue(state, "common")
	local before = describe(door().inside)
	local third = door().line[1].guest.id
	task.wait(0.6)
	Guard.simulate("MakeRoom", player, third, 0)
	check(#door().line == 0 and describe(door().inside) == before, "turning away lets nobody in and sends nobody home")

	-- A stale answer (the first in line is not the guest the owner saw), an unknown guest, nobody waiting: nothing happens.
	Door.studioQueue(state, "common")
	local waiting = door().line[1].guest.id
	task.wait(0.6)
	Guard.simulate("MakeRoom", player, waiting + 1000, GuestIncome.weakestFirst(door().inside)[1].id)
	check(#door().line == 1 and describe(door().inside) == before, "an answer for the wrong newcomer sends nobody home")
	task.wait(0.6)
	Guard.simulate("MakeRoom", player, waiting, 999999)
	Guard.simulate("SendHome", player, 999999)
	check(#door().line == 1 and describe(door().inside) == before, "an unknown guest number changes nothing")
	task.wait(0.6)
	Guard.simulate("MakeRoom", player, waiting, 0) -- clear the line again

	-- Send home from the list.
	local first = door().inside[1]
	Guard.simulate("SendHome", player, first.id)
	Guard.simulate("SendHome", player, first.id)
	check(#door().inside == cap - 1 and not has(door().inside, first.id), "send home removes the guest once")
	check(state.plot:GetAttribute("Guests") == cap - 1, "the plot shows one guest fewer")

	-- With room, E lets the next one in.
	Door.studioQueue(state, "common")
	Door.press(state)
	check(
		#door().inside == cap and #door().line == 0 and letIn == 3,
		"with room, E lets the first in line in (3 let in: swap, race swap, this one)"
	)
	stopCounting()

	-- The save: guests, the time, the VIP line; JSON round trip; size.
	local snapshot = PlayerState.snapshot(state)
	check(
		snapshot.version == SaveSchema.VERSION and #snapshot.guests == cap,
		"the snapshot is version 5 with the guests"
	)
	check(snapshot.awayAt > 1700000000, "awayAt is the server's time")
	local decoded = HttpService:JSONDecode(HttpService:JSONEncode(snapshot))
	local loaded = SaveSchema.migrate(decoded)
	local back = SaveSchema.guestsFromSaved(loaded.guests)
	check(describe(back) == describe(door().inside), "the guests survive a save and a load")
	check(back[1] ~= nil and back[1].id == 1 and back[#back].id == #back, "loaded guests are numbered 1 to n")
	print(("[Scenario] a save with %d guests is %d characters"):format(cap, #HttpService:JSONEncode(snapshot)))

	-- Move On with guests: they come up, the line is empty, nobody is sent home.
	local fromFloor = state.locationId
	local guestsBefore = describe(door().inside)
	Guard.simulate("DevCheat", player, "finish")
	Progression.moveOn(state)
	check(state.locationId ~= fromFloor, "moved on from " .. fromFloor .. " to " .. state.locationId)
	local newDoor = Door.get(state)
	check(newDoor ~= nil and describe(newDoor.inside) == guestsBefore, "the same guests are inside the new floor")
	check(newDoor ~= nil and #newDoor.line == 0, "the new floor's line starts empty")
	check(state.plot:GetAttribute("Guests") == cap, "the plot shows them")
	check(state.income >= GuestIncome.total(state.guests) - 1e-6, "they still earn")
	print(
		("[Scenario] club full on the new floor: %s"):format(
			tostring(newDoor ~= nil and GuestLine.isFull(newDoor, Door.capacity(state)))
		)
	)
	print(("[Scenario] done, %d failed"):format(failures))
end

return GuestScenario

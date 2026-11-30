--!strict
-- A Studio-only abuse test of our own remotes (vault: Testing Your Own Remotes - Fuzzing and Abuse
-- Tests). It sends every remote Services/Guard listens to junk as if from the first player's client:
-- wrong types, NaN and infinity, huge and broken strings, tables, Instances, missing and extra
-- arguments, and a flood. Then it checks that nothing was created from nothing: no cash, no upgrades,
-- no tracks, no DJs. To run it, on the Server during Play: workspace:SetAttribute("Fuzz", os.clock())
-- The report goes to the Output and ends with "[Fuzz] done". The Studio shortcuts remote is skipped:
-- giving cash is its job.
-- Also: workspace:SetAttribute("GuestScenario", os.clock()) runs Services/GuestScenario (the door and the save).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Door = require(script.Parent.Door)
local Guard = require(script.Parent.Guard)
local GuestLine = require(ReplicatedStorage.Shared.Economy.GuestLine)
local GuestScenario = require(script.Parent.GuestScenario)
local PlayerState = require(script.Parent.PlayerState)

local RemoteFuzz = {}

local SKIP = { DevCheat = true }
local FLOOD = 60 -- copies of one request sent at once

local function count(set: { [string]: any }): number
	local n = 0
	for _ in set do
		n += 1
	end
	return n
end

-- What the player owns, to compare before and after.
local function snapshot(state: PlayerState.State): { [string]: number }
	return {
		cash = state.cash,
		bought = count(state.bought),
		tracks = count(state.ownedTracks),
		djs = count(state.ownedDjs),
		staff = count(state.staff),
	}
end

-- Argument lists no honest client sends (packed, so a nil argument still counts as sent).
local function junk(): { { n: number, [number]: any } }
	local p = table.pack
	return {
		p(),
		p(nil),
		p(0 / 0),
		p(math.huge),
		p(-math.huge),
		p(1e300),
		p(-1),
		p(string.rep("a", 100000)),
		p("\255\254\253"),
		p({}),
		p({ 1, 2, 3 }),
		p(workspace),
		p(true),
		p(1.5), -- in range but not whole: a guest number is a whole number (Services/Door)
		p(1.5, 1.5),
		p(2 ^ 53),
		p("frat_neon"), -- a real id, but not buyable yet
		p("dj_mira"), -- a real DJ, locked here
		p("gold"), -- a real crate, no board yet
		p("x", "extra"),
		p(0.5, 0.5, 0.5, true, "extra"),
		p(0 / 0, 0 / 0, 0 / 0, true),
	}
end

function RemoteFuzz.run()
	local player = Players:GetPlayers()[1]
	local state = if player then PlayerState.get(player) else nil
	if not player or not state then
		print("[Fuzz] needs a player with a plot")
		return
	end
	local before = snapshot(state)
	local guestsBefore = GuestLine.encode(Door.guests(state))
	local violationsBefore = Guard.violations(player)
	for _, name in Guard.names() do
		if SKIP[name] then
			continue
		end
		local ran, sent = 0, 0
		-- Each junk request waits for a fresh token, so the checks after the rate limit are what's tested.
		local rule = Guard.rule(name)
		local gap = if rule then 1 / rule.perSecond + 0.05 else 0.3
		for _, args in junk() do
			sent += 1
			if Guard.simulate(name, player, table.unpack(args, 1, args.n)) then
				ran += 1
			end
			task.wait(gap)
		end
		local flooded = 0
		for _ = 1, FLOOD do
			if Guard.simulate(name, player, "not_a_thing") then
				flooded += 1
			end
		end
		print(
			("[Fuzz] %s: %d of %d junk requests reached the handler; %d of a %d-request flood got through"):format(
				name,
				ran,
				sent,
				flooded,
				FLOOD
			)
		)
	end
	local after = snapshot(state)
	local problems = {}
	for key, value in before do
		if after[key] > value then
			table.insert(problems, ("%s went up from %s to %s"):format(key, tostring(value), tostring(after[key])))
		end
	end
	if GuestLine.encode(Door.guests(state)) ~= guestsBefore then
		table.insert(problems, "the guests inside changed (a junk request let in or sent home a guest)")
	end
	print(("[Fuzz] %d requests dropped by the guard"):format(Guard.violations(player) - violationsBefore))
	if #problems > 0 then
		warn("[Fuzz] FAILED: something was created from nothing: " .. table.concat(problems, "; "))
	else
		print("[Fuzz] passed: nothing was created from nothing")
	end
	print("[Fuzz] done")
end

function RemoteFuzz.start()
	if not RunService:IsStudio() then
		return
	end
	workspace:GetAttributeChangedSignal("Fuzz"):Connect(function()
		task.spawn(RemoteFuzz.run)
	end)
	workspace:GetAttributeChangedSignal("GuestScenario"):Connect(function()
		task.spawn(GuestScenario.run)
	end)
end

return RemoteFuzz

--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Balance = require(Shared.Config.Balance)
local SaveSchema = require(Shared.Data.SaveSchema)
local SessionLock = require(Shared.Data.SessionLock)
local GuestRarity = require(Shared.Config.GuestRarity)
local GuestLine = require(Shared.Economy.GuestLine)
local Guests = require(Shared.Config.Guests)
local Locations = require(Shared.Config.Locations)
local T = require(script.Parent.TestUtil)

local STALE = 300

return {
	-- SaveSchema
	["a new player starts with the starting cash, the first floor and the starter tracks"] = function()
		local data = SaveSchema.migrate(nil)
		T.equal(data.version, SaveSchema.VERSION)
		T.equal(data.cash, Balance.Start.cash)
		T.equal(data.location, Balance.Start.locationId)
		T.equal(#data.boughtItems, 0)
		T.equal(table.concat(data.ownedTracks, ","), table.concat(Balance.Start.tracks, ","))
	end,

	["a saved club loads back as it was"] = function()
		local saved = {
			version = 1,
			cash = 1234.5,
			totalEarned = 9000,
			location = "frat",
			boughtItems = { "frat_booth", "frat_speakers", "frat_lounge" },
			ownedTracks = { "until_sunrise", "london_loves", "neon_ruins" },
			goalsDone = { "frat_collect" },
			register = 42.25,
			stats = { perfectDrops = 3, goodDrops = 1, eventsDone = 2, playSeconds = 600 },
		}
		local data = SaveSchema.migrate(saved)
		T.equal(data.cash, 1234.5)
		T.equal(data.totalEarned, 9000)
		T.equal(table.concat(data.boughtItems, ","), "frat_booth,frat_speakers,frat_lounge")
		T.equal(table.concat(data.ownedTracks, ","), "until_sunrise,london_loves,neon_ruins")
		T.equal(table.concat(data.goalsDone, ","), "frat_collect")
		T.equal(data.register, 42.25)
		T.equal(data.stats.perfectDrops, 3)
		T.equal(data.stats.playSeconds, 600)
	end,

	["unknown ids, duplicates and broken numbers are cleaned up"] = function()
		local data = SaveSchema.migrate({
			version = 1,
			cash = -50,
			totalEarned = 0 / 0,
			location = "moon_base",
			boughtItems = { "frat_booth", "frat_booth", "frat_rocket", 7 :: any },
			ownedTracks = { "not_a_track", "neon_ruins" },
			goalsDone = { "frat_drop", "fly_to_the_moon" },
			stats = { perfectDrops = "lots" },
		})
		T.equal(data.cash, 0, "never negative")
		T.equal(data.totalEarned, 0, "NaN falls back")
		T.equal(data.location, Balance.Start.locationId, "unknown location")
		T.equal(table.concat(data.boughtItems, ","), "frat_booth")
		T.truthy(table.find(data.ownedTracks, "neon_ruins"), "a known track stays")
		T.equal(table.find(data.ownedTracks, "not_a_track"), nil)
		for _, trackId in Balance.Start.tracks do
			T.truthy(table.find(data.ownedTracks, trackId), "starter tracks are always owned")
		end
		T.equal(table.concat(data.goalsDone, ","), "frat_drop")
		T.equal(data.stats.perfectDrops, 0)
	end,

	["a version 1 save loads with no goal progress, rested DJs and full volume"] = function()
		local data = SaveSchema.migrate({ version = 1, cash = 10, location = "house", boughtItems = { "house_booth" } })
		T.equal(data.version, SaveSchema.VERSION)
		T.equal(data.location, "house")
		T.equal(next(data.goalProgress), nil)
		T.equal(next(data.djRestUntil), nil)
		T.equal(data.settings.musicVolume, 1)
		T.equal(data.settings.sfxVolume, 1)
	end,

	["goal progress, DJ rests and settings load back, cleaned up"] = function()
		local data = SaveSchema.migrate({
			version = 2,
			location = "house",
			goalProgress = { house_perfect = 2.7, frat_drop = 1, made_up = 4, house_fix = -3 },
			djRestUntil = { dj_kiko = 1800000000, dj_nobody = 5 },
			settings = { masterVolume = 0 / 0, musicVolume = 0.4, sfxVolume = 7, lowGraphics = "yes" },
		})
		T.equal(data.goalProgress.house_perfect, 2, "whole counts")
		T.equal(data.goalProgress.frat_drop, nil, "another location's goal")
		T.equal(data.goalProgress.made_up, nil)
		T.equal(data.goalProgress.house_fix, 0, "never negative")
		T.equal(data.djRestUntil.dj_kiko, 1800000000)
		T.equal(data.djRestUntil.dj_nobody, nil)
		T.near(data.settings.musicVolume, 0.4)
		T.equal(data.settings.sfxVolume, 1, "capped at full volume")
		T.equal(data.settings.masterVolume, 1, "NaN falls back to full volume")
		T.equal(data.settings.lowGraphics, false, "only true turns low graphics on")
	end,

	["the cinematic camera is on unless a save turned it off"] = function()
		T.equal(SaveSchema.default().settings.cinematic, true, "a new player")
		local before = SaveSchema.migrate({
			version = SaveSchema.VERSION,
			settings = { masterVolume = 0.5, musicVolume = 1, sfxVolume = 1, lowGraphics = true },
		})
		T.equal(before.version, SaveSchema.VERSION, "no new version for an optional setting")
		T.equal(before.settings.cinematic, true, "a save from before the switch")
		T.near(before.settings.masterVolume, 0.5, nil, "the other settings stay")
		T.equal(before.settings.lowGraphics, true)
		local off = SaveSchema.migrate({ version = SaveSchema.VERSION, settings = { cinematic = false } })
		T.equal(off.settings.cinematic, false, "switched off stays off")
		T.equal(SaveSchema.cleanSettings({ cinematic = "no" }).cinematic, true, "only false turns it off")
	end,

	["anything that isn't a table loads as a new player"] = function()
		T.equal(SaveSchema.migrate("oops").cash, Balance.Start.cash)
		T.equal(SaveSchema.migrate(5).location, Balance.Start.locationId)
	end,

	-- Version 5: the guests
	["a version 4 save loads into version 5 with no guests, no VIP line and never saved"] = function()
		local data = SaveSchema.migrate({ version = 4, cash = 10, location = "frat", staff = { bouncer = 1 } })
		T.equal(SaveSchema.VERSION, 5)
		T.equal(data.version, 5)
		T.equal(#data.guests, 0)
		T.equal(#data.vipLine, 0)
		T.equal(data.awayAt, 0)
		T.equal(data.staff.bouncer, 1, "the rest is kept")
		T.truthy(SaveSchema.default().guests ~= SaveSchema.default().guests, "every default has its own tables")
	end,

	["guests, the away time and the VIP line load back as they were"] = function()
		local data = SaveSchema.migrate({
			version = 5,
			location = "garage",
			guests = {
				{ floor = 1, rarity = 1, role = 0, look = 3 },
				{ floor = 2, rarity = 3, role = 2, look = 20 },
			},
			awayAt = 1800000000.7,
			vipLine = { { floor = 2, rarity = 2, role = 4, look = 1 } },
		})
		T.equal(#data.guests, 2)
		T.equal(data.guests[1].rarity, 1)
		T.equal(data.guests[2].rarity, 3)
		T.equal(data.guests[2].role, 2)
		T.equal(data.guests[2].look, 20)
		T.equal(data.guests[2].floor, 2)
		T.equal(data.awayAt, 1800000000, "whole seconds")
		T.equal(#data.vipLine, 1)
		T.equal(data.vipLine[1].role, 4)
	end,

	["a guest with an unknown floor, rarity, role or look is dropped"] = function()
		local function guest(override: { [string]: any }): any
			local base = { floor = 1, rarity = 2, role = 1, look = 1 }
			for key, value in override do
				base[key] = value
			end
			return base
		end
		local data = SaveSchema.migrate({
			version = 5,
			location = "frat",
			guests = {
				guest({}),
				guest({ floor = 0 }),
				guest({ floor = #Locations + 1 }),
				guest({ floor = 1.5 }),
				guest({ floor = 0 / 0 }),
				guest({ floor = 2 }), -- from a floor above the save's own (frat is floor 1)
				guest({ rarity = 3, role = 1 }), -- an epic on floor 1: epics start on floor 2 (GuestRarity firstFloor)
				guest({ rarity = 0 }),
				guest({ rarity = #GuestRarity.tiers + 1 }),
				guest({ rarity = 1 }), -- a common with a role
				guest({ role = 0 }), -- a rare with no role
				guest({ role = #GuestRarity.tiers[2].roles + 1 }),
				guest({ look = 0 }),
				guest({ look = #Guests.outfits + 1 }),
				"junk",
				7,
				guest({ rarity = 1, role = 0, look = #Guests.outfits }), -- a valid common
			} :: any,
		})
		T.equal(#data.guests, 2, "the rare and the common stay, the rest go")
		T.equal(data.guests[1].rarity, 2)
		T.equal(data.guests[2].rarity, 1)
		T.equal(SaveSchema.migrate({ version = 5, guests = "lots", vipLine = 3 }).guests[1], nil)
	end,

	["the guest lists are trimmed to their caps"] = function()
		local many = {}
		for _ = 1, 500 do
			table.insert(many, { floor = 1, rarity = 1, role = 0, look = 1 })
		end
		local data = SaveSchema.migrate({ version = 5, location = "frat", guests = many, vipLine = many })
		T.equal(#data.guests, SaveSchema.guestCap("frat"))
		T.equal(#data.vipLine, Balance.Away.vipLineMax)
		T.truthy(SaveSchema.guestCap("frat") >= Locations[1].guests.max, "never less than the floor's room")
		T.truthy(SaveSchema.guestCap("karaoke") > SaveSchema.guestCap("frat"), "a higher floor holds more")
	end,

	["a broken away time loads as never saved"] = function()
		T.equal(SaveSchema.migrate({ version = 5, awayAt = 0 / 0 }).awayAt, 0)
		T.equal(SaveSchema.migrate({ version = 5, awayAt = -5 }).awayAt, 0)
		T.equal(SaveSchema.migrate({ version = 5, awayAt = "yesterday" }).awayAt, 0)
	end,

	["guests become saved numbers and back, with new numbers from 1"] = function()
		local guests = {
			{ id = 7, floor = 1, rarity = "common" :: any, role = 0, look = 4 },
			{ id = 9, floor = 3, rarity = "legendary" :: any, role = 1, look = 12 },
		}
		local saved = SaveSchema.guestsToSaved(guests)
		T.equal(saved[2].rarity, GuestRarity.index.legendary)
		T.equal(saved[2].look, 12)
		local back = SaveSchema.guestsFromSaved(saved)
		T.equal(back[1].id, 1)
		T.equal(back[2].id, 2)
		T.equal(back[2].rarity, "legendary")
		T.equal(back[2].floor, 3)
		T.equal(back[2].role, 1)
	end,

	["on Move On the room never shrinks, so every guest fits, and a door started with them keeps them inside"] = function()
		for index = 2, #Locations do
			T.truthy(
				Locations[index].guests.max >= Locations[index - 1].guests.max,
				Locations[index].id .. " room never shrinks"
			)
			T.truthy(
				SaveSchema.guestCap(Locations[index].id) >= SaveSchema.guestCap(Locations[index - 1].id),
				"so a save keeps them"
			)
		end
		-- The new floor's door (Services/Door.begin) is GuestLine.new with the guests inside: they stay, the line is empty,
		-- and until the floor's equipment makes more room the club counts as full.
		local inside = {}
		for id = 1, 10 do
			table.insert(inside, { id = id, floor = 1, rarity = "common" :: any, role = 0, look = id })
		end
		local door = GuestLine.new(0, 1, inside, false)
		T.equal(#door.inside, 10)
		T.equal(door.inside[10].id, 10, "same numbers")
		T.equal(#door.line, 0)
		T.equal(GuestLine.isFull(door, Locations[2].guests.min), true, "full until there is more room")
		T.equal(GuestLine.isFull(door, 11), false)
		-- Not covered here (needs Roblox): Door.begin's numbering past the highest id and the plot's attributes; they
		-- are in the Studio scenario (Services/GuestScenario).
	end,

	["only a brand-new save gets the first rare guest"] = function()
		T.equal(SaveSchema.isBrandNew(SaveSchema.default()), true)
		local played = SaveSchema.default()
		played.totalEarned = 5
		T.equal(SaveSchema.isBrandNew(played), false, "has earned")
		local kept = SaveSchema.default()
		kept.guests = { { floor = 1, rarity = 1, role = 0, look = 1 } }
		T.equal(SaveSchema.isBrandNew(kept), false, "has a guest")
		local bought = SaveSchema.default()
		bought.boughtItems = { "frat_booth" }
		T.equal(SaveSchema.isBrandNew(bought), false, "has bought something")
		local higher = SaveSchema.default()
		higher.location = "garage"
		T.equal(SaveSchema.isBrandNew(higher), false, "past the first floor")
		T.equal(
			SaveSchema.isBrandNew(SaveSchema.migrate({ version = 4, cash = 50 })),
			true,
			"an old save with nothing in it"
		)
		T.equal(
			SaveSchema.isBrandNew(SaveSchema.migrate({ version = 4, totalEarned = 9000 })),
			false,
			"an old save that played"
		)
	end,

	-- SessionLock
	["a save from a newer game version is never claimed, so it can't be written back without its new fields"] = function()
		local stored = { data = { version = SaveSchema.VERSION + 1, cash = 5 } }
		local value, outcome = SessionLock.claim(stored, "a", 1000, STALE, false, SaveSchema.VERSION)
		T.equal(outcome, "newer")
		T.equal(value, nil, "nothing is written")
		local _, current =
			SessionLock.claim({ data = { version = SaveSchema.VERSION } }, "a", 1000, STALE, false, SaveSchema.VERSION)
		T.equal(current, "claimed", "the same version is fine")
		local _, forced = SessionLock.claim(stored, "a", 1000, STALE, true, SaveSchema.VERSION)
		T.equal(forced, "newer", "not even in Studio")
	end,

	["a free record is claimed"] = function()
		local value, outcome = SessionLock.claim(nil, "a", 1000, STALE)
		T.equal(outcome, "claimed")
		T.equal((value :: any).session.id, "a")
	end,

	["another server's fresh claim blocks, a stale one doesn't"] = function()
		local stored = { data = { cash = 5 }, session = { id = "b", time = 1000 } }
		local value, outcome = SessionLock.claim(stored, "a", 1100, STALE)
		T.equal(outcome, "locked")
		T.equal(value, nil, "nothing is written")
		value, outcome = SessionLock.claim(stored, "a", 1000 + STALE + 1, STALE)
		T.equal(outcome, "claimed")
		T.equal((value :: any).data.cash, 5, "the data is kept")
		T.equal(stored.session.id, "b", "the stored value isn't changed in place")
		T.equal(select(2, SessionLock.claim(stored, "a", 1100, STALE, true)), "claimed", "forced in Studio")
	end,

	["only the claiming server can save, and releasing lets go"] = function()
		local stored = (SessionLock.claim(nil, "a", 1000, STALE)) :: any
		local saved, outcome = SessionLock.save(stored, "a", 1060, { cash = 99 }, false)
		T.equal(outcome, "saved")
		T.equal((saved :: any).data.cash, 99)
		T.equal((saved :: any).session.time, 1060, "the claim is refreshed")
		local _, lost = SessionLock.save(saved, "b", 1070, { cash = 1 }, false)
		T.equal(lost, "lost")
		local released = (SessionLock.save(saved, "a", 1080, { cash = 100 }, true)) :: any
		T.equal(released.session, nil)
		T.equal(select(2, SessionLock.save(released, "a", 1090, { cash = 0 }, false)), "lost", "after letting go")
	end,
}

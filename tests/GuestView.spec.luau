--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Balance = require(Shared.Config.Balance)
local GuestIncome = require(Shared.Economy.GuestIncome)
local GuestRarity = require(Shared.Config.GuestRarity)
local GuestView = require(Shared.Util.GuestView)
local T = require(script.Parent.TestUtil)
local Sounds = require(Shared.Config.Sounds)
local Types = require(Shared.Types)
local View = require(Shared.Config.GuestView)

local function guest(id: number, rarity: Types.Rarity, role: number, floor: number?): Types.Guest
	return { id = id, floor = floor or 1, rarity = rarity, role = role, look = 1 }
end

local function ids(list: { Types.Guest }): string
	local result = {}
	for _, one in list do
		table.insert(result, tostring(one.id))
	end
	return table.concat(result, ",")
end

return {
	["every role has a shown name and every special rarity has orbits, a sound and a tile paint"] = function()
		for _, tier in GuestRarity.tiers do
			for _, role in tier.roles do
				T.truthy(GuestRarity.roleNames[role], "name of " .. role)
			end
			T.truthy(View.tilePaints[tier.id], "paint of " .. tier.id)
			if tier.id ~= "common" then
				T.truthy(View.orbits[tier.id], "orbits of " .. tier.id)
				T.truthy(View.noticeSounds[tier.id], "sound of " .. tier.id)
			end
		end
	end,

	["every sound key this plan plays exists in Config/Sounds"] = function()
		for _, key in { "click", "knock" } do
			T.truthy(Sounds[key] ~= nil, "Sounds." .. key)
		end
		for rarity, key in View.noticeSounds do
			T.truthy(Sounds[key] ~= nil, "Sounds." .. key .. " for " .. rarity)
		end
	end,

	["drawn rarest first, then who earns more, then the lower number"] = function()
		local list = {
			guest(1, "common", 0),
			guest(2, "rare", 1),
			guest(3, "secret", 1, 5),
			guest(4, "epic", 1, 2),
			guest(5, "common", 0, 2),
		}
		T.equal(ids(GuestView.drawOrder(list)), "3,4,2,5,1")
		T.equal(ids(GuestView.drawOrder({ guest(7, "common", 0), guest(6, "common", 0) })), "6,7")
		T.equal(ids(list), "1,2,3,4,5", "the list given is not changed")
	end,

	["the budget keeps the rarest of the line and the room together"] = function()
		local inside = { guest(1, "common", 0), guest(2, "rare", 1), guest(3, "common", 0) }
		local line = { guest(4, "legendary", 1, 3), guest(5, "common", 0) }
		local two = GuestView.wanted(inside, line, 2)
		T.equal(two[4], true)
		T.equal(two[2], true)
		T.equal(two[1], nil)
		T.equal(next(GuestView.wanted(inside, line, 0)), nil)
		local all = GuestView.wanted(inside, line, 99)
		for id = 1, 5 do
			T.equal(all[id], true)
		end
	end,

	["a guest's size and look come from its rarity and its saved look"] = function()
		T.equal(GuestView.scaleOf(guest(1, "secret", 1)), GuestRarity.byId.secret.scale)
		T.equal(GuestView.scaleOf(guest(1, "common", 0)), GuestRarity.byId.common.scale)
		T.equal(GuestView.lookIndex({ id = 1, floor = 1, rarity = "common", role = 0, look = 20 }, 20), 20)
		T.equal(GuestView.lookIndex({ id = 1, floor = 1, rarity = "common", role = 0, look = 21 }, 20), 1)
	end,

	["a guest too big for the seats dances and does not sit"] = function()
		T.equal(GuestView.fitsSeat(guest(1, "common", 0), Balance.Guests.seatWidth), true)
		T.equal(GuestView.fitsSeat(guest(1, "rare", 1), Balance.Guests.seatWidth), true)
		T.equal(
			GuestView.fitsSeat(guest(1, "epic", 1), Balance.Guests.seatWidth),
			false,
			"arms out, 4 x 1.2 > the seat"
		)
		T.equal(GuestView.fitsSeat(guest(1, "secret", 1), Balance.Guests.seatWidth), false)
	end,

	["the tag says rarity, role, home floor and what the guest earns"] = function()
		local legend = guest(1, "legendary", 1, 3)
		local tag = GuestView.tag(legend)
		T.equal(tag.title, "Legendary Movie Star")
		T.equal(tag.detail, "Floor 3: Laundromat")
		T.equal(tag.rate, GuestView.rateText(GuestIncome.perSecond(legend)))
		T.equal(GuestView.tag(guest(2, "common", 0)).title, "Common guest")
		T.equal(GuestView.roleName(guest(3, "epic", 3, 2)), "Football Star")
		T.equal(GuestView.roleName(guest(4, "common", 0)), "Guest")
	end,

	["a rate has no plus sign and reads in $ per second"] = function()
		T.equal(GuestView.rateText(0.3), "$0.3/s")
		T.equal(GuestView.rateText(21), "$21/s")
		T.equal(GuestView.rateText(52700), "$52.7K/s")
		T.equal(GuestView.gainText(0.6), "+$0.6/s")
		T.equal(GuestView.gainText(-2), "-$2/s")
		T.equal(GuestView.gainText(0), "+$0/s")
	end,

	["the odds line lists the rarities that can come, in order"] = function()
		T.equal(
			GuestView.oddsLine({ common = 80, rare = 15, epic = 4, legendary = 0.9, secret = 0.1 }),
			"Common 80%  ·  Rare 15%  ·  Epic 4%  ·  Legendary 0.9%  ·  Secret 0.1%"
		)
		T.equal(GuestView.oddsLine({ common = 100 }), "Common 100%")
		T.equal(GuestView.oddsLine({ common = 95, rare = 5, epic = 0 }), "Common 95%  ·  Rare 5%")
	end,

	["the swap gain is what the newcomer earns minus who goes home"] = function()
		local weak = guest(1, "common", 0)
		local strong = guest(2, "rare", 1)
		T.near(GuestView.swapGain(strong, weak), GuestIncome.perSecond(strong) - GuestIncome.perSecond(weak))
		T.truthy(GuestView.swapGain(weak, strong) < 0)
	end,

	["only rare and better guests ask twice before going home from the list"] = function()
		T.equal(GuestView.needsConfirm(guest(1, "common", 0)), false)
		T.equal(GuestView.needsConfirm(guest(1, "rare", 1)), true)
	end,

	["a notice is a line for a rare guest and nothing for a common one"] = function()
		T.equal(GuestView.noticeLine(guest(1, "epic", 1), "Filip", true), "Epic Streamer joined your line!")
		T.equal(
			GuestView.noticeLine(guest(2, "legendary", 1, 3), "Filip", false),
			"Legendary Movie Star joined Filip's line!"
		)
		T.equal(GuestView.noticeLine(guest(3, "common", 0), "Filip", true), "")
		T.equal(GuestView.noticeSound("secret"), View.noticeSounds.secret)
		T.equal(GuestView.noticeSound("common"), nil)
	end,

	["a payload from the server is checked before it is used"] = function()
		local good = GuestView.validGuest({ id = 4, floor = 2, rarity = "epic", role = 1, look = 7 })
		T.truthy(good)
		T.equal((good :: Types.Guest).look, 7)
		T.equal(GuestView.validGuest("nope"), nil)
		T.equal(GuestView.validGuest({ id = 4, floor = 2, rarity = "mythic", role = 1, look = 7 }), nil)
		T.equal(GuestView.validGuest({ id = 4, floor = 2, rarity = "epic", role = 9, look = 7 }), nil, "no such role")
		T.equal(
			GuestView.validGuest({ id = 4, floor = 2, rarity = "common", role = 0, look = 99 }),
			nil,
			"no such look"
		)
		T.equal(GuestView.validGuest({ id = 4.5, floor = 2, rarity = "common", role = 0, look = 1 }), nil, "not whole")
		T.equal(
			GuestView.validGuest({ id = 4, floor = 99, rarity = "common", role = 0, look = 1 }),
			nil,
			"no such floor"
		)
	end,

	["a rarer guest has more notes, a common none, and a phone has fewer"] = function()
		T.equal(GuestView.orbitNotes("common", false), 0)
		local last = 0
		for _, rarity in { "rare", "epic", "legendary", "secret" } do
			local notes = GuestView.orbitNotes(rarity :: Types.Rarity, false)
			T.truthy(notes > last, rarity .. " has more than the one below")
			T.truthy(GuestView.orbitNotes(rarity :: Types.Rarity, true) < notes, rarity .. " has fewer on a phone")
			T.truthy(GuestView.orbitNotes(rarity :: Types.Rarity, true) >= 1)
			last = notes
		end
	end,

	["an epic guest has a ring going the other way, and a phone's rings are slower"] = function()
		local rings = GuestView.orbitRings("epic", false)
		T.truthy(rings[1].speed > 0)
		T.truthy(rings[2].speed < 0)
		local slow = GuestView.orbitRings("epic", true)
		T.truthy(math.abs(slow[1].speed) < math.abs(rings[1].speed))
		T.equal(#GuestView.orbitRings("common", false), 0)
	end,

	["a note is placed on its ring and moves with the time and the guest's size"] = function()
		local ring = { count = 4, radius = 2, speed = 1, height = 0.5 }
		local x, y, z = GuestView.orbitOffset(ring, 1, 0, 1)
		T.near(x, 2)
		T.near(y, 0.5)
		T.near(z, 0)
		local x2, _, z2 = GuestView.orbitOffset(ring, 2, 0, 1)
		T.near(x2, 0, 1e-9)
		T.near(z2, 2)
		local x3, y3, z3 = GuestView.orbitOffset(ring, 1, 0, 2)
		T.near(x3, 4)
		T.near(y3, 1)
		T.near(z3, 0)
		local x4, _, z4 = GuestView.orbitOffset(ring, 1, math.pi / 2, 1)
		T.near(x4, 0, 1e-9)
		T.near(z4, 2)
	end,

	["an art mesh is placed on its tilted ring, bobs and spins on its own"] = function()
		local ring = { count = 4, radius = 2, height = 1, speed = 1, tilt = 0, spin = 2, bob = 0 }
		local x, y, z, spin = GuestView.artOffset(ring, 1, 0, 1)
		T.near(x, 2)
		T.near(y, 1)
		T.near(z, 0)
		T.near(spin, 0)
		local _, _, _, later = GuestView.artOffset(ring, 1, 1, 1)
		T.near(later, 2)
		-- Tilted 90 degrees, the quarter turn that was on z goes up instead.
		local tilted = { count = 4, radius = 2, height = 0, speed = 1, tilt = 90, spin = 0, bob = 0 }
		local _, ty, tz = GuestView.artOffset(tilted, 2, 0, 1)
		T.near(ty, -2, 1e-9)
		T.near(tz, 0, 1e-9)
		-- Scaled with the guest.
		local bx, by = GuestView.artOffset(ring, 1, 0, 2)
		T.near(bx, 4)
		T.near(by, 2)
		-- A bobbing mesh stays within `bob` studs of its height, and each note bobs out of step with the others.
		local bobbing = { count = 4, radius = 2, height = 1, speed = 1, tilt = 0, spin = 0, bob = 0.5 }
		local _, up1 = GuestView.artOffset(bobbing, 1, 0.3, 1)
		local _, up2 = GuestView.artOffset(bobbing, 2, 0.3, 1)
		T.truthy(math.abs(up1 - 1) <= 0.5 + 1e-9 and math.abs(up2 - 1) <= 0.5 + 1e-9, "within the bob")
		T.truthy(math.abs(up1 - up2) > 1e-6, "out of step")
		-- Fewer and slower on a phone.
		local low = GuestView.lowRing(ring, true)
		T.truthy(low.count < ring.count and low.speed < ring.speed)
		T.equal(GuestView.lowRing(ring, false), ring)
	end,

	["a candidate with its own notes count uses it"] = function()
		local candidates = {
			{ rarity = "rare" :: Types.Rarity, distance = 1, notes = 7 },
			{ rarity = "rare" :: Types.Rarity, distance = 2 },
		}
		T.equal(table.concat(GuestView.pickOrbits(candidates, 7, false), ","), "1")
		T.equal(
			table.concat(GuestView.pickOrbits(candidates, 7 + GuestView.orbitNotes("rare", false), false), ","),
			"1,2"
		)
	end,

	["what circles a guest: its art's own meshes, plain notes only without art, nothing for a plain role"] = function()
		T.equal(GuestView.orbitKind("common", false, 0), "none")
		T.equal(GuestView.orbitKind("common", true, 3), "none", "a common guest has no role art")
		T.equal(GuestView.orbitKind("rare", true, 3), "art")
		T.equal(GuestView.orbitKind("epic", false, 0), "notes", "a role with no art yet")
		T.equal(GuestView.orbitKind("rare", true, 0), "none", "the promoter: art, and no orbit meshes in it")
	end,

	["a candidate with no notes at all is never picked"] = function()
		local candidates = {
			{ rarity = "rare" :: Types.Rarity, distance = 1, notes = 0 },
			{ rarity = "rare" :: Types.Rarity, distance = 2 },
		}
		T.equal(table.concat(GuestView.pickOrbits(candidates, 99, false), ","), "2")
	end,

	["the notes go to the rarest guests, then the nearest, while the budget lasts"] = function()
		local candidates = {
			{ rarity = "secret" :: Types.Rarity, distance = 40 },
			{ rarity = "rare" :: Types.Rarity, distance = 10 },
			{ rarity = "epic" :: Types.Rarity, distance = 5 },
			{ rarity = "common" :: Types.Rarity, distance = 1 },
		}
		local budget = GuestView.orbitNotes("secret", false) + GuestView.orbitNotes("epic", false)
		local picked = GuestView.pickOrbits(candidates, budget, false)
		T.equal(table.concat(picked, ","), "1,3")
		-- A guest whose notes do not fit is skipped, a smaller one still gets its own.
		local skipped = GuestView.pickOrbits(candidates, GuestView.orbitNotes("secret", false) - 1, false)
		T.equal(table.concat(skipped, ","), "3,2")
		T.equal(#GuestView.pickOrbits(candidates, 0, false), 0)
		-- Same rarity: the nearer first.
		local pair = {
			{ rarity = "rare" :: Types.Rarity, distance = 30 },
			{ rarity = "rare" :: Types.Rarity, distance = 3 },
		}
		T.equal(GuestView.pickOrbits(pair, GuestView.orbitNotes("rare", false), false)[1], 2)
	end,

	["a costume piece on the hair or face replaces the look's own hair or face accessory"] = function()
		local hair = GuestView.replacedSockets({ "BodyFrontAttachment", "HairAttachment" })
		T.equal(hair.HairAttachment, true)
		T.equal(hair.HatAttachment, true, "a hat sits where hair does")
		T.equal(hair.FaceFrontAttachment, nil)
		T.equal(hair.BodyFrontAttachment, nil, "the body is never cleared")
		local face = GuestView.replacedSockets({ "FaceFrontAttachment" })
		T.equal(face.FaceFrontAttachment, true)
		T.equal(face.FaceCenterAttachment, true)
		T.equal(face.HairAttachment, nil)
		T.equal(next(GuestView.replacedSockets({ "BodyFrontAttachment", "LeftFootAttachment" })), nil)
		T.equal(next(GuestView.replacedSockets({})), nil)
	end,

	["the give-up times keep their place in the line, blanks included"] = function()
		local times = GuestView.parseGiveUps("10,,12")
		T.equal(times[1], 10)
		T.equal(times[2], nil)
		T.equal(times[3], 12)
		T.equal(next(GuestView.parseGiveUps("")), nil)
	end,
}

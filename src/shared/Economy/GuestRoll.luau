--!strict
-- Rolls the guests who come to the door (docs/superpowers/specs/2026-11-17-guests-who-stay-design.md): a rarity from
-- the odds in Config/GuestRarity, moved by the floor's locks and by luck, then which role and which look. Pure, so
-- the server's roll and the specs use the same code. Never for sale: no Robux, no way to buy a roll (GDD).

local Balance = require(script.Parent.Parent.Config.Balance)
local Guests = require(script.Parent.Parent.Config.Guests)
local GuestRarity = require(script.Parent.Parent.Config.GuestRarity)
local Rng = require(script.Parent.Parent.Util.Rng)
local Types = require(script.Parent.Parent.Types)

local GuestRoll = {}

local tiers = GuestRarity.tiers

-- The tier a roll of tier `index` lands on at `floor`: itself, or the highest unlocked tier below it.
local function unlockedAtOrBelow(index: number, floor: number): number
	while index > 1 and floor < tiers[index].firstFloor do
		index -= 1
	end
	return index
end

-- The chance, in percent, of each rarity on `floor`. A locked rarity's chance goes to the highest unlocked rarity
-- below it. Luck multiplies every unlocked rarity above common and common takes the rest, so luck only ever moves
-- chance away from common (a luck below 1 counts as 1, and the rarities above common never take more than 100).
function GuestRoll.odds(floor: number, luck: number): { [Types.Rarity]: number }
	local result: { [Types.Rarity]: number } = {}
	for _, tier in tiers do
		result[tier.id] = 0
	end
	if not Balance.Guests.rarityOn then
		result.common = 100
		return result
	end
	for index, tier in tiers do
		local target = tiers[unlockedAtOrBelow(index, floor)]
		result[target.id] += tier.chance
	end
	local factor = math.max(1, luck)
	local above = 0
	for index = 2, #tiers do
		local id = tiers[index].id
		result[id] *= factor
		above += result[id]
	end
	if above > 100 then
		for index = 2, #tiers do
			local id = tiers[index].id
			result[id] *= 100 / above
		end
		above = 100
	end
	result.common = 100 - above
	return result
end

-- The rarity a roll `r` (from 0 up to, but never reaching, 1) lands on: the lowest r is common, the highest the rarest
-- tier that can come.
function GuestRoll.rarity(r: number, floor: number, luck: number): Types.Rarity
	local chances = GuestRoll.odds(floor, luck)
	local pick = r * 100
	local last: Types.Rarity = "common"
	for _, tier in tiers do
		local chance = chances[tier.id]
		if chance > 0 then
			last = tier.id
			pick -= chance
			if pick < 0 then
				return tier.id
			end
		end
	end
	return last -- only when rounding leaves r a hair past the end
end

-- One new guest for `floor`'s door. `atLeast` raises a lower roll to that rarity, but never past what the floor
-- has unlocked (and with rarityOn off every guest is common, whatever is asked).
function GuestRoll.guest(rng: Rng.Rng, id: number, floor: number, luck: number, atLeast: Types.Rarity?): Types.Guest
	local rarity = GuestRoll.rarity(rng:nextNumber(), floor, luck)
	if atLeast and Balance.Guests.rarityOn then
		local wanted = unlockedAtOrBelow(GuestRarity.index[atLeast], floor)
		if GuestRarity.index[rarity] < wanted then
			rarity = tiers[wanted].id
		end
	end
	local roles = GuestRarity.byId[rarity].roles
	local role = if #roles > 0 then rng:nextInt(#roles) else 0
	local look = rng:nextInt(#Guests.outfits)
	return { id = id, floor = floor, rarity = rarity, role = role, look = look }
end

return GuestRoll

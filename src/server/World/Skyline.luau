--!strict
-- The city around the plaza: dark towers with a few lit windows, neon roof edges and red aircraft
-- lights, far enough out that they're only ever backdrop. The same
-- seed builds the same skyline on every server.

local Builder = require(script.Parent.Builder)

local Skyline = {}

-- A tower of the front band, for the plaza's dressing: `frame` is its centre, facing the plaza.
export type Tower = { frame: CFrame, width: number, depth: number, height: number }

local SEED = 2026
local WARM = Color3.fromRGB(255, 200, 130)
local COOL = Color3.fromRGB(150, 190, 255)
local NEON = { Color3.fromRGB(255, 80, 200), Color3.fromRGB(60, 160, 255), Color3.fromRGB(150, 90, 255) }
local RED = Color3.fromRGB(255, 50, 60)

-- One tower whose plaza-facing side looks along `facing` (a unit vector on the ground).
local function tower(random: Random, base: Vector3, facing: Vector3, parent: Instance): Tower
	local width = random:NextNumber(16, 34)
	local depth = random:NextNumber(16, 30)
	local height = random:NextNumber(50, 150)
	local shade = random:NextInteger(16, 32)
	local frame = CFrame.lookAt(base, base + facing) * CFrame.new(0, height / 2, 0)
	local body = Builder.part(
		"Tower",
		Vector3.new(width, height, depth),
		frame,
		-- Violet, not black: against the dusk sky the towers read as a skyline, not as holes.
		Color3.fromRGB(shade, shade + 2, shade + 14):Lerp(Color3.fromRGB(96, 84, 140), 0.55),
		parent
	)

	-- A few lit windows on the side facing the plaza.
	local front = frame * CFrame.new(0, 0, -depth / 2 - 0.05)
	for _ = 1, random:NextInteger(4, 9) do
		local x = random:NextNumber(-width / 2 + 2, width / 2 - 2)
		local y = random:NextNumber(-height / 2 + 6, height / 2 - 4)
		local colour = if random:NextNumber() < 0.75 then WARM else COOL
		Builder.neon("Window", Vector3.new(1.6, 2.2, 0.1), front * CFrame.new(x, y, 0), colour, body)
	end
	-- A neon edge on some roofs, a red light on the tallest.
	if random:NextNumber() < 0.35 then
		local colour = NEON[random:NextInteger(1, #NEON)]
		Builder.neon("RoofEdge", Vector3.new(width, 0.5, 0.5), front * CFrame.new(0, height / 2 - 0.3, 0), colour, body)
	end
	if height > 120 then
		Builder.neon("AircraftLight", Vector3.new(0.8, 0.8, 0.8), frame * CFrame.new(0, height / 2 + 0.4, 0), RED, body)
	end
	return { frame = frame, width = width, depth = depth, height = height }
end

-- A ring of towers round the plaza, from `radius` outwards, each facing the middle. Returns the
-- front band's towers.
function Skyline.ring(parent: Instance, radius: number): { Tower }
	local folder = Builder.folder("Skyline", parent)
	local random = Random.new(SEED)
	local front = {}
	for _, band in { 0, 70 } do
		local angle = random:NextNumber(0, 0.2)
		while angle < 2 * math.pi do
			local distance = radius + band + random:NextNumber(0, 40)
			local direction = Vector3.new(math.sin(angle), 0, math.cos(angle))
			local made = tower(random, direction * distance, -direction, folder)
			if band == 0 then
				table.insert(front, made)
			end
			angle += random:NextNumber(32, 46) / distance
		end
	end
	return front
end

return Skyline

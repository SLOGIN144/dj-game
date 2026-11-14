--!strict
-- PBR materials for the art (design: part C). A MaterialVariant swaps a base Roblox material's look
-- for textures: colour, normal and roughness maps made by tools/models/textures.py into art/textures/.
-- The MaterialVariant instances live in MaterialService in the place (their texture properties need
-- plugin security, so art/install_materials.luau makes them once in Studio). World/Art only sets each
-- part's `MaterialVariant` name, which a game script may do; with no variant in the place the part
-- keeps its plain material, so this ships safely before the textures are uploaded.
--
-- `studsPerTile` is a GUESS (how big one texture repeat looks): the brick tile is 4 bricks across and 8 rows
-- high, so 8 studs makes a brick 2 studs long and 1 high; tune by eye.

export type Variant = {
	name: string,
	base: string, -- Enum.Material name
	studsPerTile: number,
	pattern: string, -- Enum.MaterialPattern name: Regular for man-made, Organic otherwise
	files: { color: string, normal: string, roughness: string }, -- in art/textures/
}

local Materials = {}

Materials.variants = {
	{
		name = "FratBrick",
		base = "Brick",
		studsPerTile = 8,
		pattern = "Regular",
		files = {
			color = "frat_brick_color.png",
			normal = "frat_brick_normal.png",
			roughness = "frat_brick_roughness.png",
		},
	},
	{
		name = "FratWood",
		base = "WoodPlanks",
		studsPerTile = 6,
		pattern = "Regular",
		files = {
			color = "frat_wood_color.png",
			normal = "frat_wood_normal.png",
			roughness = "frat_wood_roughness.png",
		},
	},
	{
		name = "FratFloor",
		base = "WoodPlanks",
		studsPerTile = 10,
		pattern = "Regular",
		files = {
			color = "frat_floor_color.png",
			normal = "frat_floor_normal.png",
			roughness = "frat_floor_roughness.png",
		},
	},
} :: { Variant }

-- Which variant a part of imported art gets, by the art folder (a floor id) and the part's name.
-- Part names carry their material after "__" (docs/art-pipeline.md): "Floor__WoodPlanks".
function Materials.variantFor(folderName: string, partName: string): string?
	if folderName ~= "frat" then
		return nil
	end
	local material = string.match(partName, "__(%a+)$")
	if material == "Brick" then
		return "FratBrick"
	elseif material == "WoodPlanks" then
		-- The room's and the dance floor's floor is the polished one, every other plank is plain wood.
		if string.sub(partName, 1, 5) == "Floor" then
			return "FratFloor"
		end
		return "FratWood"
	end
	return nil
end

return Materials

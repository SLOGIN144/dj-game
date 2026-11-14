--!strict
-- Makes the MaterialVariants for the Frat Club (src/shared/Config/Materials) in MaterialService. Dev tool,
-- not game code: run it in Studio's Command Bar in Edit, then save the place. The variants' texture
-- properties have plugin security, so a game script can't make them; World/Art only names them on parts.
--
-- 1. Generate the PNGs:  tools/models/textures.py (see its header), they land in art/textures/.
-- 2. Upload each as an IMAGE (Asset Manager > Bulk Import, or the Studio MCP's upload_image), not as a
--    Decal: a Decal's id does not work as a texture. Copy each asset id into IDS below.
-- 3. Paste this file in the Command Bar. It prints what it made and skips a variant whose ids are empty.
-- Keep VARIANTS in step with Config/Materials.

local MaterialService = game:GetService("MaterialService")

-- name > "color" / "normal" / "roughness" > asset id (digits only), filled in after the upload.
local IDS: { [string]: { color: string, normal: string, roughness: string } } = {
	FratBrick = { color = "", normal = "", roughness = "" },
	FratWood = { color = "", normal = "", roughness = "" },
	FratFloor = { color = "", normal = "", roughness = "" },
}

local VARIANTS: { { name: string, base: Enum.Material, studsPerTile: number, pattern: Enum.MaterialPattern } } = {
	{ name = "FratBrick", base = Enum.Material.Brick, studsPerTile = 8, pattern = Enum.MaterialPattern.Regular },
	{ name = "FratWood", base = Enum.Material.WoodPlanks, studsPerTile = 6, pattern = Enum.MaterialPattern.Regular },
	{ name = "FratFloor", base = Enum.Material.WoodPlanks, studsPerTile = 10, pattern = Enum.MaterialPattern.Regular },
}

local made = 0
for _, spec in VARIANTS do
	local ids = IDS[spec.name]
	if ids.color == "" or ids.normal == "" or ids.roughness == "" then
		warn("[Materials] " .. spec.name .. ": ids missing, skipped")
		continue
	end
	local old = MaterialService:FindFirstChild(spec.name)
	if old then
		old:Destroy()
	end
	local variant = Instance.new("MaterialVariant")
	variant.Name = spec.name
	variant.BaseMaterial = spec.base
	variant.StudsPerTile = spec.studsPerTile
	variant.MaterialPattern = spec.pattern
	variant.ColorMap = "rbxassetid://" .. ids.color
	variant.NormalMap = "rbxassetid://" .. ids.normal
	variant.RoughnessMap = "rbxassetid://" .. ids.roughness
	variant.Parent = MaterialService
	made += 1
	print("[Materials] made " .. spec.name)
end
print(("[Materials] %d variants made. Save the place to keep them."):format(made))

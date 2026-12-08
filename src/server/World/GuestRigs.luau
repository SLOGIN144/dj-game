--!strict
-- Builds the 20 guests of Config/Guests once, when the server starts, as R15 rigs in ReplicatedStorage.GuestRigs
-- (docs/superpowers/specs/2026-11-08-living-guests-design.md). Clients clone them: no guest is a server
-- character, so the server stays cheap and nothing can push a guest around. Each rig's root is anchored and its
-- limbs are free, so an Animator on the client can play walk and dance clips on it. The role art (costumes and orbit
-- meshes) is shared once by shareArt.
--
-- Players:CreateHumanoidModelFromDescriptionAsync loads the catalog items; the club's own shirts are images, not
-- catalog shirts, so their ShirtTemplate is set on the rig after it's built.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local GuestConfig = require(ReplicatedStorage.Shared.Config.Guests)

local GuestRigs = {}

local ATTEMPTS = 3 -- a catalog load can fail now and then; try again before giving up on a look

-- The HumanoidDescription of one look (everything but a club shirt).
function GuestRigs.description(outfit: GuestConfig.Outfit): HumanoidDescription
	local description = Instance.new("HumanoidDescription")
	description.HairAccessory = tostring(outfit.hair)
	if typeof(outfit.shirt) == "number" then
		description.Shirt = outfit.shirt
	end
	description.Pants = outfit.pants
	if outfit.face then
		description.FaceAccessory = tostring(outfit.face)
	end
	if outfit.neck then
		description.NeckAccessory = tostring(outfit.neck)
	end
	local skin = GuestConfig.skins[outfit.skin]
	description.HeadColor = skin
	description.TorsoColor = skin
	description.LeftArmColor = skin
	description.RightArmColor = skin
	description.LeftLegColor = skin
	description.RightLegColor = skin
	description.HeightScale = outfit.height
	description.WidthScale = outfit.width
	description.DepthScale = outfit.width
	description.BodyTypeScale = outfit.bodyType
	description.ProportionScale = outfit.proportion
	return description
end

local function build(index: number, outfit: GuestConfig.Outfit, folder: Folder)
	local description = GuestRigs.description(outfit)
	local rig: Model? = nil
	for attempt = 1, ATTEMPTS do
		local ok, result = pcall(function()
			return Players:CreateHumanoidModelFromDescriptionAsync(description, Enum.HumanoidRigType.R15)
		end)
		if ok then
			rig = result
			break
		end
		warn(string.format("[GuestRigs] %s, attempt %d: %s", outfit.name, attempt, tostring(result)))
		task.wait(attempt)
	end
	if not rig then
		return
	end
	if typeof(outfit.shirt) == "string" then
		local shirt = rig:FindFirstChildOfClass("Shirt") or Instance.new("Shirt")
		shirt.ShirtTemplate = "rbxassetid://" .. GuestConfig.clubShirts[outfit.shirt]
		shirt.Parent = rig
	end
	for _, part in rig:GetDescendants() do
		if part:IsA("BasePart") then
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
		end
	end
	local root = rig:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		root.Anchored = true
	end
	rig.Name = string.format("Guest%02d_%s", index, outfit.name)
	rig:SetAttribute("Outfit", index)
	rig.Parent = folder
end

-- Copies the role art (ServerStorage > Art > guests > <role>, plan 7 of docs/superpowers/specs/2026-11-17-guests-who-
-- stay-design.md) to ReplicatedStorage.GuestArt once, so clients can read it. Scripts in it are removed: art never runs
-- code. Nothing is made when there is no art yet; the client then falls back to the look rig, a coloured name tag and
-- plain notes (Controllers/Guests, Controllers/GuestOrbits).
local function shareArt()
	local root = ServerStorage:FindFirstChild("Art")
	local guests = if root then root:FindFirstChild("guests") else nil
	if not guests then
		return
	end
	local copy = guests:Clone()
	for _, descendant in copy:GetDescendants() do
		if descendant:IsA("LuaSourceContainer") then
			descendant:Destroy()
		end
	end
	copy.Name = "GuestArt"
	copy.Parent = ReplicatedStorage
end

function GuestRigs.start()
	local folder = Instance.new("Folder")
	folder.Name = "GuestRigs"
	folder.Parent = ReplicatedStorage
	for index, outfit in GuestConfig.outfits do
		task.spawn(build, index, outfit, folder)
	end
	shareArt()
end

return GuestRigs

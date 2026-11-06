--!strict
-- Files imported models where the game finds them. Dev tool, not game code. tools/models/build.py makes
-- art/install.luau from this, with every model's colours filled in: run that one in Studio's Command
-- Bar (or through the MCP in Edit) once the models from art/models are in the Workspace.
-- tools/models/kit.py puts two tiny markers in every GLB: PIVOT__<folder>__<id> at the pivot, FRONT a
-- stud in front of it. This reads them to set the pivot and facing and to check the scale, removes
-- them, sets each mesh up from its name and moves the model to ServerStorage > Art > <folder>.
--
-- Names: "Glow..." is Neon, "Glow_<role>..." also gets that LightRole, "<name>__<Material>" gets that
-- material.

local ServerStorage = game:GetService("ServerStorage")

-- Model id > part name > { red, green, blue, metallic }. Roblox drops a GLB's colours on import.
local LOOKS: { [string]: { [string]: { number } } } = {
	["Shell"] = { ["BedLeaves"] = { 56.0, 124.0, 70.0, 0.0 }, ["BedPot"] = { 200.0, 200.0, 212.0, 0.0 }, ["Blanket__Fabric"] = { 110.0, 70.0, 190.0, 0.0 }, ["BooksBlue"] = { 60.0, 70.0, 120.0, 0.0 }, ["BooksGold"] = { 200.0, 180.0, 120.0, 0.0 }, ["BooksRed"] = { 110.0, 60.0, 90.0, 0.0 }, ["ChairBack__Fabric"] = { 44.0, 44.0, 54.0, 0.0 }, ["ChairBase"] = { 26.0, 26.0, 32.0, 0.0 }, ["ChairSeat__Fabric"] = { 44.0, 44.0, 54.0, 0.0 }, ["DeskTop"] = { 150.0, 106.0, 86.0, 0.0 }, ["DoorLeaves"] = { 56.0, 124.0, 70.0, 0.0 }, ["DoorPot"] = { 200.0, 200.0, 212.0, 0.0 }, ["DrawerFronts"] = { 186.0, 140.0, 112.0, 0.0 }, ["Drawers"] = { 150.0, 106.0, 86.0, 0.0 }, ["Floor__WoodPlanks"] = { 186.0, 140.0, 112.0, 0.0 }, ["Fold__Fabric"] = { 170.0, 140.0, 225.0, 0.0 }, ["Frame"] = { 150.0, 106.0, 86.0, 0.0 }, ["GlowCity"] = { 255.0, 196.0, 120.0, 0.0 }, ["GlowDeskStrip"] = { 150.0, 90.0, 255.0, 0.0 }, ["GlowLampShade"] = { 255.0, 214.0, 160.0, 0.0 }, ["GlowNight"] = { 26.0, 34.0, 82.0, 0.0 }, ["Handles"] = { 26.0, 26.0, 32.0, 0.0 }, ["LampBase"] = { 26.0, 26.0, 32.0, 0.0 }, ["Mat__Fabric"] = { 96.0, 60.0, 150.0, 0.0 }, ["Mattress__Fabric"] = { 226.0, 222.0, 214.0, 0.0 }, ["Mug"] = { 90.0, 50.0, 140.0, 0.0 }, ["NightDrawer"] = { 150.0, 106.0, 86.0, 0.0 }, ["NightStand"] = { 96.0, 66.0, 52.0, 0.0 }, ["Pillow__Fabric"] = { 236.0, 234.0, 242.0, 0.0 }, ["Shelf"] = { 96.0, 66.0, 52.0, 0.0 }, ["ShelfPlant"] = { 56.0, 124.0, 70.0, 0.0 }, ["Skirting"] = { 70.0, 62.0, 84.0, 0.0 }, ["Slats"] = { 96.0, 66.0, 52.0, 0.0 }, ["Towers"] = { 14.0, 16.0, 34.0, 0.0 }, ["WallBack"] = { 190.0, 168.0, 214.0, 0.0 }, ["WallBooks"] = { 60.0, 70.0, 120.0, 0.0 }, ["WallFrontLeft"] = { 190.0, 168.0, 214.0, 0.0 }, ["WallFrontRight"] = { 190.0, 168.0, 214.0, 0.0 }, ["WallLeft"] = { 190.0, 168.0, 214.0, 0.0 }, ["WallOverDoor"] = { 190.0, 168.0, 214.0, 0.0 }, ["WallRight"] = { 190.0, 168.0, 214.0, 0.0 }, ["WallShelf"] = { 150.0, 106.0, 86.0, 0.0 }, ["WindowFrame"] = { 70.0, 62.0, 84.0, 0.0 } },
	["block_4"] = { ["AirCon"] = { 150.0, 150.0, 160.0, 0.4 }, ["AirConFan"] = { 70.0, 70.0, 80.0, 0.0 }, ["Bands"] = { 62.0, 58.0, 72.0, 0.0 }, ["GlowWindowsLit"] = { 255.0, 206.0, 140.0, 0.0 }, ["Parapet"] = { 62.0, 58.0, 72.0, 0.0 }, ["Sills"] = { 62.0, 58.0, 72.0, 0.0 }, ["WallBody__Concrete"] = { 84.0, 80.0, 98.0, 0.0 }, ["WaterTank"] = { 96.0, 80.0, 70.0, 0.0 }, ["WindowFrames"] = { 62.0, 58.0, 72.0, 0.0 }, ["WindowsDark__Glass"] = { 28.0, 32.0, 50.0, 0.0 } },
	["block_5"] = { ["AirCon"] = { 150.0, 150.0, 160.0, 0.4 }, ["AirConFan"] = { 70.0, 70.0, 80.0, 0.0 }, ["Bands"] = { 62.0, 58.0, 72.0, 0.0 }, ["GlowWindowsLit"] = { 255.0, 206.0, 140.0, 0.0 }, ["Parapet"] = { 62.0, 58.0, 72.0, 0.0 }, ["Sills"] = { 62.0, 58.0, 72.0, 0.0 }, ["WallBody__Concrete"] = { 96.0, 86.0, 104.0, 0.0 }, ["WaterTank"] = { 96.0, 80.0, 70.0, 0.0 }, ["WindowFrames"] = { 62.0, 58.0, 72.0, 0.0 }, ["WindowsDark__Glass"] = { 28.0, 32.0, 50.0, 0.0 } },
	["block_6"] = { ["AirCon"] = { 150.0, 150.0, 160.0, 0.4 }, ["AirConFan"] = { 70.0, 70.0, 80.0, 0.0 }, ["Bands"] = { 62.0, 58.0, 72.0, 0.0 }, ["GlowCorners"] = { 255.0, 170.0, 60.0, 0.0 }, ["GlowRoof"] = { 255.0, 170.0, 60.0, 0.0 }, ["GlowWindowsLit"] = { 255.0, 206.0, 140.0, 0.0 }, ["Parapet"] = { 62.0, 58.0, 72.0, 0.0 }, ["Sills"] = { 62.0, 58.0, 72.0, 0.0 }, ["WallBody__Concrete"] = { 90.0, 84.0, 104.0, 0.0 }, ["WaterTank"] = { 96.0, 80.0, 70.0, 0.0 }, ["WindowFrames"] = { 62.0, 58.0, 72.0, 0.0 }, ["WindowsDark__Glass"] = { 28.0, 32.0, 50.0, 0.0 } },
	["building_dorm"] = { ["AirCon"] = { 150.0, 150.0, 160.0, 0.4 }, ["AirConFan"] = { 70.0, 70.0, 80.0, 0.0 }, ["Awning"] = { 82.0, 72.0, 82.0, 0.0 }, ["Bands"] = { 82.0, 72.0, 82.0, 0.0 }, ["GlowWindowsLit"] = { 255.0, 206.0, 140.0, 0.0 }, ["Parapet"] = { 82.0, 72.0, 82.0, 0.0 }, ["Sills"] = { 82.0, 72.0, 82.0, 0.0 }, ["Step"] = { 90.0, 90.0, 98.0, 0.0 }, ["WallBody__Concrete"] = { 118.0, 104.0, 112.0, 0.0 }, ["WaterTank"] = { 96.0, 80.0, 70.0, 0.0 }, ["WindowFrames"] = { 82.0, 72.0, 82.0, 0.0 }, ["WindowsDark__Glass"] = { 28.0, 32.0, 50.0, 0.0 } },
	["building_free"] = { ["AirCon"] = { 150.0, 150.0, 160.0, 0.4 }, ["AirConFan"] = { 70.0, 70.0, 80.0, 0.0 }, ["Awning"] = { 62.0, 58.0, 68.0, 0.0 }, ["Bands"] = { 62.0, 58.0, 68.0, 0.0 }, ["GlowWindowsLit"] = { 255.0, 206.0, 140.0, 0.0 }, ["Parapet"] = { 62.0, 58.0, 68.0, 0.0 }, ["Sills"] = { 62.0, 58.0, 68.0, 0.0 }, ["Step"] = { 90.0, 90.0, 98.0, 0.0 }, ["WallBody__Concrete"] = { 88.0, 82.0, 92.0, 0.0 }, ["WaterTank"] = { 96.0, 80.0, 70.0, 0.0 }, ["WindowFrames"] = { 62.0, 58.0, 68.0, 0.0 }, ["WindowsDark__Glass"] = { 28.0, 32.0, 50.0, 0.0 } },
	["dorm_beanbags"] = { ["BagDark__Fabric"] = { 40.0, 38.0, 60.0, 0.0 }, ["BagPurple__Fabric"] = { 130.0, 70.0, 170.0, 0.0 } },
	["dorm_bed"] = { ["Blanket__Fabric"] = { 70.0, 110.0, 220.0, 0.0 }, ["Fold__Fabric"] = { 150.0, 176.0, 236.0, 0.0 }, ["Frame"] = { 150.0, 106.0, 86.0, 0.0 }, ["Mattress__Fabric"] = { 226.0, 222.0, 214.0, 0.0 }, ["Pillow__Fabric"] = { 236.0, 234.0, 242.0, 0.0 }, ["Slats"] = { 96.0, 66.0, 52.0, 0.0 } },
	["dorm_controller"] = { ["Body"] = { 40.0, 40.0, 46.0, 0.0 }, ["Faders"] = { 200.0, 200.0, 210.0, 0.0 }, ["Glow_screen"] = { 80.0, 220.0, 255.0, 0.0 }, ["WheelA"] = { 90.0, 90.0, 100.0, 0.6 }, ["WheelB"] = { 90.0, 90.0, 100.0, 0.6 } },
	["dorm_curtains"] = { ["Curtains__Fabric"] = { 150.0, 60.0, 200.0, 0.0 }, ["Frame"] = { 70.0, 62.0, 84.0, 0.0 }, ["GlowCity"] = { 255.0, 196.0, 120.0, 0.0 }, ["GlowNight"] = { 26.0, 34.0, 82.0, 0.0 }, ["Rod"] = { 64.0, 60.0, 74.0, 0.5 }, ["Towers"] = { 14.0, 16.0, 34.0, 0.0 } },
	["dorm_desk"] = { ["ChairBack__Fabric"] = { 44.0, 44.0, 54.0, 0.0 }, ["ChairBase"] = { 26.0, 26.0, 32.0, 0.0 }, ["ChairSeat__Fabric"] = { 44.0, 44.0, 54.0, 0.0 }, ["Drawers"] = { 150.0, 106.0, 86.0, 0.0 }, ["Fronts"] = { 186.0, 140.0, 112.0, 0.0 }, ["Mug"] = { 220.0, 90.0, 140.0, 0.0 }, ["Top"] = { 150.0, 106.0, 86.0, 0.0 } },
	["dorm_discoball"] = { ["Ball__Foil"] = { 220.0, 220.0, 230.0, 1.0 }, ["Rod"] = { 26.0, 26.0, 32.0, 0.0 } },
	["dorm_fridge"] = { ["Body"] = { 232.0, 232.0, 240.0, 0.0 }, ["CanBlue"] = { 80.0, 160.0, 255.0, 0.0 }, ["CanOrange"] = { 255.0, 170.0, 60.0, 0.0 }, ["CanRed"] = { 255.0, 80.0, 120.0, 0.0 }, ["Feet"] = { 26.0, 26.0, 32.0, 0.0 }, ["GlowDoor"] = { 120.0, 200.0, 255.0, 0.0 }, ["Handle"] = { 120.0, 120.0, 130.0, 0.8 } },
	["dorm_lamp"] = { ["Arm"] = { 26.0, 26.0, 32.0, 0.0 }, ["Base"] = { 26.0, 26.0, 32.0, 0.0 }, ["Glow_bulb"] = { 255.0, 200.0, 130.0, 0.0 }, ["Shade"] = { 46.0, 44.0, 56.0, 0.0 } },
	["dorm_laptop"] = { ["Base"] = { 60.0, 62.0, 70.0, 0.4 }, ["Glow_screen"] = { 70.0, 110.0, 220.0, 0.0 }, ["Keys"] = { 30.0, 30.0, 36.0, 0.0 }, ["Lid"] = { 60.0, 62.0, 70.0, 0.4 } },
	["dorm_led"] = { ["Glow_led"] = { 150.0, 90.0, 255.0, 0.0 } },
	["dorm_neon"] = { ["Board"] = { 26.0, 26.0, 32.0, 0.0 }, ["Glow_neon"] = { 255.0, 70.0, 200.0, 0.0 } },
	["dorm_partylights"] = { ["Glow_spot_Left"] = { 255.0, 70.0, 200.0, 0.0 }, ["Glow_spot_Right"] = { 60.0, 220.0, 255.0, 0.0 }, ["LeftBracket"] = { 26.0, 26.0, 32.0, 0.0 }, ["LeftHead"] = { 26.0, 26.0, 32.0, 0.0 }, ["RightBracket"] = { 26.0, 26.0, 32.0, 0.0 }, ["RightHead"] = { 26.0, 26.0, 32.0, 0.0 } },
	["dorm_posters"] = { ["Disc"] = { 230.0, 60.0, 110.0, 0.0 }, ["Frames"] = { 30.0, 28.0, 40.0, 0.0 }, ["Star"] = { 255.0, 70.0, 200.0, 0.0 }, ["Waves"] = { 140.0, 90.0, 220.0, 0.0 } },
	["dorm_register"] = { ["Counter"] = { 50.0, 52.0, 62.0, 0.0 }, ["CounterTop"] = { 86.0, 90.0, 104.0, 0.0 }, ["GlowScreen"] = { 120.0, 255.0, 160.0, 0.0 }, ["ScreenBack"] = { 30.0, 34.0, 40.0, 0.0 }, ["Till"] = { 40.0, 42.0, 50.0, 0.0 }, ["TillDrawer"] = { 86.0, 90.0, 104.0, 0.0 } },
	["dorm_rug"] = { ["Inner__Fabric"] = { 196.0, 160.0, 250.0, 0.0 }, ["Rug__Fabric"] = { 150.0, 112.0, 214.0, 0.0 } },
	["dorm_speaker"] = { ["Baffle"] = { 38.0, 38.0, 46.0, 0.0 }, ["Cabinet"] = { 26.0, 26.0, 32.0, 0.0 }, ["Feet"] = { 26.0, 26.0, 32.0, 0.0 }, ["Glow_speaker_tweeter"] = { 150.0, 90.0, 255.0, 0.0 }, ["Glow_speaker_woofer"] = { 150.0, 90.0, 255.0, 0.0 }, ["TweeterCap"] = { 58.0, 58.0, 68.0, 0.0 }, ["TweeterCone"] = { 58.0, 58.0, 68.0, 0.0 }, ["WooferCap"] = { 58.0, 58.0, 68.0, 0.0 }, ["WooferCone"] = { 58.0, 58.0, 68.0, 0.0 } },
	["street_bench"] = { ["Frames"] = { 46.0, 46.0, 58.0, 0.5 }, ["Slats"] = { 138.0, 98.0, 68.0, 0.0 } },
	["street_billboard"] = { ["Frame"] = { 26.0, 26.0, 40.0, 0.0 }, ["GlowEdge"] = { 60.0, 160.0, 255.0, 0.0 }, ["Panel"] = { 14.0, 14.0, 26.0, 0.0 }, ["Plates"] = { 46.0, 46.0, 58.0, 0.5 }, ["Posts"] = { 46.0, 46.0, 58.0, 0.5 } },
	["street_bin"] = { ["Body"] = { 51.0, 92.0, 72.0, 0.0 }, ["Handle"] = { 42.0, 74.0, 58.0, 0.0 }, ["Lid"] = { 42.0, 74.0, 58.0, 0.0 }, ["WheelL"] = { 30.0, 30.0, 38.0, 0.0 }, ["WheelR"] = { 30.0, 30.0, 38.0, 0.0 } },
	["street_gate"] = { ["Bars"] = { 46.0, 46.0, 58.0, 0.5 }, ["Caps"] = { 62.0, 58.0, 72.0, 0.0 }, ["GlowLamps"] = { 255.0, 210.0, 160.0, 0.0 }, ["GlowLock"] = { 255.0, 60.0, 90.0, 0.0 }, ["Pillars"] = { 84.0, 80.0, 92.0, 0.0 }, ["Rails"] = { 46.0, 46.0, 58.0, 0.5 } },
	["street_jet"] = { ["Airstair"] = { 200.0, 200.0, 210.0, 0.0 }, ["EngineL"] = { 200.0, 200.0, 212.0, 0.5 }, ["EngineR"] = { 200.0, 200.0, 212.0, 0.5 }, ["Fin"] = { 220.0, 220.0, 232.0, 0.0 }, ["Fuselage"] = { 236.0, 236.0, 244.0, 0.0 }, ["Gear"] = { 46.0, 46.0, 58.0, 0.5 }, ["GlowStripe"] = { 150.0, 90.0, 255.0, 0.0 }, ["GlowWindows"] = { 255.0, 214.0, 150.0, 0.0 }, ["GlowWingGreen"] = { 60.0, 255.0, 120.0, 0.0 }, ["GlowWingRed"] = { 255.0, 60.0, 60.0, 0.0 }, ["Tailplane"] = { 220.0, 220.0, 232.0, 0.0 }, ["TyreL"] = { 30.0, 30.0, 38.0, 0.0 }, ["TyreN"] = { 30.0, 30.0, 38.0, 0.0 }, ["TyreR"] = { 30.0, 30.0, 38.0, 0.0 }, ["Wings"] = { 224.0, 224.0, 234.0, 0.0 } },
	["street_lamp"] = { ["Arm"] = { 46.0, 46.0, 58.0, 0.5 }, ["GlowLamp"] = { 255.0, 186.0, 110.0, 0.0 }, ["Hood"] = { 46.0, 46.0, 58.0, 0.5 }, ["Post"] = { 46.0, 46.0, 58.0, 0.5 } },
	["street_tree"] = { ["Crown"] = { 47.0, 94.0, 62.0, 0.0 }, ["CrownLight"] = { 55.0, 107.0, 70.0, 0.0 }, ["Planter"] = { 74.0, 74.0, 86.0, 0.0 }, ["Soil"] = { 40.0, 32.0, 28.0, 0.0 }, ["Trunk"] = { 90.0, 64.0, 48.0, 0.0 } },
	["street_truck"] = { ["Bumper"] = { 90.0, 90.0, 100.0, 0.5 }, ["Cab"] = { 236.0, 236.0, 244.0, 0.0 }, ["Cargo"] = { 236.0, 236.0, 244.0, 0.0 }, ["Chassis"] = { 30.0, 30.0, 38.0, 0.0 }, ["GlowHead"] = { 255.0, 240.0, 200.0, 0.0 }, ["GlowStripe"] = { 150.0, 90.0, 255.0, 0.0 }, ["GlowTail"] = { 255.0, 60.0, 60.0, 0.0 }, ["SideWindows"] = { 60.0, 90.0, 130.0, 0.0 }, ["Wheels"] = { 24.0, 24.0, 30.0, 0.0 }, ["Windscreen"] = { 60.0, 90.0, 130.0, 0.0 } },
}

local ROLES = { led = true, speaker = true, spot = true, disco = true, screen = true, neon = true }

local art = ServerStorage:FindFirstChild("Art")
if not art then
	art = Instance.new("Folder")
	art.Name = "Art"
	art.Parent = ServerStorage
end

local function findMarker(root: Instance, prefix: string): BasePart?
	for _, item in root:GetDescendants() do
		if item:IsA("BasePart") and string.sub(item.Name, 1, #prefix) == prefix then
			return item
		end
	end
	return nil
end

local function setUp(part: BasePart, looks: { [string]: { number } }?)
	local name = part.Name
	local look = if looks then looks[name] else nil
	if look then
		part.Color = Color3.fromRGB(look[1], look[2], look[3])
		part.Material = if look[4] >= 0.5 then Enum.Material.Metal else Enum.Material.SmoothPlastic
	else
		warn("[Install] no colour for " .. part:GetFullName())
	end
	if string.sub(name, 1, 4) == "Glow" then
		part.Material = Enum.Material.Neon
		local role = string.match(name, "^Glow_(%a+)")
		if role and ROLES[role] then
			part:SetAttribute("LightRole", role)
		end
	end
	local materialName = string.match(name, "__(%a+)$")
	if materialName then
		local ok, material = pcall(function()
			return (Enum.Material :: any)[materialName]
		end)
		if ok then
			part.Material = material
		end
	end
	part.Anchored = true
	part.CastShadow = part.Size.Magnitude > 3
end

local installed = 0
for _, root in workspace:GetChildren() do
	local pivot = findMarker(root, "PIVOT__")
	local front = findMarker(root, "FRONT")
	if pivot and front and root:IsA("Model") then
		local folderName, id = string.match(pivot.Name, "^PIVOT__(%a+)__(.+)$")
		if folderName and id then
			local distance = (front.Position - pivot.Position).Magnitude
			if math.abs(distance - 1) > 0.01 then
				warn(("[Install] %s: 1 stud in the model is %.3f studs here, so its scale is off"):format(id, distance))
			end
			root.PrimaryPart = nil -- a model with a PrimaryPart ignores WorldPivot (docs/traps.md)
			root.WorldPivot = CFrame.lookAt(pivot.Position, front.Position)
			pivot:Destroy()
			front:Destroy()
			-- Imported meshes each sit in a "<name>_Node" model, and a package link comes along: drop both.
			for _, item in root:GetDescendants() do
				if item:IsA("BasePart") then
					setUp(item, LOOKS[id])
					item.Parent = root
				end
			end
			for _, item in root:GetChildren() do
				if not item:IsA("BasePart") then
					item:Destroy()
				end
			end
			root.Name = id
			local folder = art:FindFirstChild(folderName)
			if not folder then
				folder = Instance.new("Folder")
				folder.Name = folderName
				folder.Parent = art
			end
			local old = (folder :: Instance):FindFirstChild(id)
			if old then
				old:Destroy()
			end
			root.Parent = folder
			installed += 1
			print(("[Install] %s > %s, facing %s"):format(folderName, id, tostring(root.WorldPivot.LookVector)))
		end
	end
end
print(("[Install] %d models filed. Save the place to keep them."):format(installed))

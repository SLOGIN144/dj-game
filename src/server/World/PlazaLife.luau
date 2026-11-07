--!strict
-- The plaza's life, after Filip's references of 2026-11-07 (docs/concept/grow-a-club/08-plaza-ref-street.webp,
-- 09-plaza-ref-overview.webp), kept sparse on his word ("not too crowded"): the ring road with its crossings,
-- traffic lights and waiting cars; low hedges round each plot; string lights; one small group in each gap
-- between plots (food trucks, a popcorn cart, cafe tables, bikes); and LED boards, searchlights and a disco
-- globe on the skyline. Numbers are in Config/PlotLayout.plaza. Imported art from ServerStorage › Art ›
-- plaza (tools/models/plaza_life.py) replaces each blockout.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Art = require(script.Parent.Art)
local Builder = require(script.Parent.Builder)
local PlotLayout = require(ReplicatedStorage.Shared.Config.PlotLayout)
local Skyline = require(script.Parent.Skyline)

local PlazaLife = {}

local rgb = Color3.fromRGB
local PLAZA = PlotLayout.plaza
local SLOTS = PLAZA.slots
local ROAD = PLAZA.road
local FLAT = CFrame.Angles(0, 0, math.rad(90)) -- a cylinder's axis is its X: lay it flat
local WHITE = rgb(236, 232, 226)
local IRON = rgb(46, 46, 58)
local LEAF = rgb(47, 94, 62)
local SIDEWALK = rgb(96, 92, 104)
local ASPHALT = rgb(40, 40, 48)
local BOARD = Vector3.new(22, 13, 1) -- an LED board, as tools/models/plaza_life.py builds it

local function gapAngle(gap: number): number
	return (gap - 0.5) * (2 * math.pi / SLOTS)
end

local function plotAngle(index: number): number
	return (index - 1) * (2 * math.pi / SLOTS)
end

local function polar(radius: number, angle: number): Vector3
	return Vector3.new(math.sin(angle) * radius, 0, math.cos(angle) * radius)
end

-- A frame at `position` turned `yaw` radians about the up axis. A yaw equal to the position's angle
-- round the plaza turns a model's front (-Z) to the fountain.
local function at(position: Vector3, yaw: number): CFrame
	return CFrame.new(position) * CFrame.Angles(0, yaw, 0)
end

-- A blockout box standing on the cframe, solid when `collide`.
local function box(model: Model, name: string, size: Vector3, cframe: CFrame, colour: Color3, collide: boolean?)
	Builder.part(name, size, cframe * CFrame.new(0, size.Y / 2, 0), colour, model, { collide = collide })
end

-- A flat disc of ground whose top is at `top`.
local function disc(name: string, radius: number, top: number, colour: Color3, parent: Instance)
	Builder.part(name, Vector3.new(0.1, radius * 2, radius * 2), CFrame.new(0, top - 0.05, 0) * FLAT, colour, parent, {
		material = Enum.Material.Asphalt,
	})
end

-- The ring road under the props: the far sidewalk, the lanes and the near sidewalk, each disc's top
-- above the one under it (World/Plaza lays the paving at 0.16), and the curbs and markings on top.
function PlazaLife.road(folder: Instance, props: Instance)
	disc("FarWalk", ROAD.walk, 0.04, SIDEWALK, folder)
	disc("Road", ROAD.outer, 0.08, ASPHALT, folder)
	disc("Sidewalk", ROAD.inner, 0.12, SIDEWALK, folder)
	local middle = (ROAD.inner + ROAD.outer) / 2
	Art.prop("plaza", "plaza_road", CFrame.identity, props, function(model)
		for _, gap in ROAD.crossings do
			local angle = gapAngle(gap)
			for k = -3, 3 do
				local a = angle + k * 2.4 / middle
				local length = ROAD.outer - ROAD.inner - 3
				Builder.part(
					"Stripe",
					Vector3.new(1.3, 0.04, length),
					at(polar(middle, a) + Vector3.new(0, 0.1, 0), a),
					WHITE,
					model
				)
			end
		end
	end)
	for _, gap in ROAD.crossings do
		local angle = gapAngle(gap)
		-- The light for the inner lane stands on the near sidewalk before the crossing, its arm out over
		-- the lane; the outer lane's on the far sidewalk after it (tools/models/plaza_life.py: layout).
		for _, side in
			{
				{ radius = ROAD.inner - 3, shift = -10, turn = math.pi / 2 },
				{ radius = ROAD.outer + 3, shift = 10, turn = -math.pi / 2 },
			}
		do
			local position = polar(side.radius, angle + side.shift / side.radius)
			Art.prop("plaza", "plaza_traffic_light", at(position, angle + side.turn), props, function(model)
				local base = at(position, angle + side.turn)
				box(model, "Post", Vector3.new(0.5, 10.4, 0.5), base, IRON, true)
				box(model, "Arm", Vector3.new(7.2, 0.3, 0.3), base * CFrame.new(-3.6, 9.75, 0), IRON)
				box(model, "Head", Vector3.new(1.3, 3.6, 1), base * CFrame.new(-6.4, 5.6, 0), IRON)
				Builder.neon(
					"Red",
					Vector3.new(0.8, 0.8, 0.1),
					base * CFrame.new(-6.4, 8.55, -0.55),
					rgb(220, 30, 30),
					model
				)
			end)
		end
	end
	local colours: { [string]: Color3 } =
		{ plaza_taxi = rgb(245, 190, 40), plaza_car_pink = rgb(235, 90, 170), plaza_car_cyan = rgb(70, 200, 220) }
	for _, car in PLAZA.cars do
		local angle = gapAngle(car.gap)
		local inner = car.lane == "inner"
		local radius = if inner then middle - 6 else middle + 6
		local position = polar(radius, angle + (if inner then -15 else 15) / radius)
		local frame = at(position, angle + (if inner then -math.pi / 2 else math.pi / 2))
		Art.prop("plaza", car.id, frame, props, function(model)
			box(model, "Body", Vector3.new(5.6, 4.6, 10.6), frame, colours[car.id] or WHITE, true)
		end)
	end
end

-- Low hedges round a plot's sides and back; `origin` is the plot's (Plaza.plotOrigin).
local function hedges(origin: CFrame, props: Instance)
	local hedge = PLAZA.hedge
	local spots = {}
	for _, x in { -hedge.side, hedge.side } do
		for _, z in hedge.sideCentres do
			table.insert(spots, origin * CFrame.new(x, 0, z) * CFrame.Angles(0, math.rad(90), 0))
		end
	end
	for _, x in hedge.backCentres do
		table.insert(spots, origin * CFrame.new(x, 0, hedge.back))
	end
	for _, spot in spots do
		Art.prop("plaza", "plaza_hedge", spot, props, function(model)
			box(model, "Hedge", Vector3.new(hedge.length, 2.4, 1.6), spot, LEAF, true)
		end)
	end
end

-- String lights from a pole in front of each plot to the lamps of the gaps beside it.
local function festoon(props: Instance)
	local poleRadius = PLAZA.festoon.poleRadius
	Art.prop("plaza", "plaza_festoon", CFrame.identity, props, function(model)
		for index = 1, SLOTS do
			local base = polar(poleRadius, plotAngle(index) + PLAZA.festoon.poleShift / poleRadius)
			box(model, "Pole", Vector3.new(0.5, 12.4, 0.5), CFrame.new(base), IRON, true)
			for _, gap in { if index > 1 then index - 1 else SLOTS, index } do
				if gap ~= PLAZA.festoon.skipGap then
					local from = base + Vector3.new(0, 11.7, 0)
					local to = polar(PLAZA.lampRadius, gapAngle(gap)) + Vector3.new(0, 13.1, 0)
					local wire = CFrame.lookAt((from + to) / 2, to)
					Builder.neon("Lights", Vector3.new(0.2, 0.2, (to - from).Magnitude), wire, rgb(190, 120, 55), model)
				end
			end
		end
	end)
end

-- One small group in each gap between plots, on the empty ring round the fountain.
local function corners(props: Instance)
	local radius = PLAZA.corners.radius
	for gap, group in PLAZA.corners.groups do
		local angle = gapAngle(gap)
		if group == "cafe" then
			local tables =
				{ { 46, -0.17, "plaza_cafe_pink" }, { 46, 0.17, "plaza_cafe_cyan" }, { 57, 0, "plaza_cafe_pink" } }
			for _, spot in tables do
				local frame = at(polar(spot[1] :: number, angle + spot[2] :: number), angle + math.rad(20))
				Art.prop("plaza", spot[3] :: string, frame, props, function(model)
					box(model, "Table", Vector3.new(3.2, 2.6, 3.2), frame, rgb(60, 58, 70))
					box(model, "Umbrella", Vector3.new(7, 0.6, 7), frame * CFrame.new(0, 7, 0), WHITE)
				end)
			end
		else
			local frame = at(polar(radius, angle), angle)
			local sizes: { [string]: Vector3 } = {
				taco = Vector3.new(16, 8.3, 6.4),
				icecream = Vector3.new(16, 8.3, 6.4),
				popcorn = Vector3.new(4.6, 4.6, 2.6),
				bikes = Vector3.new(15, 2.6, 2.4),
			}
			local ids: { [string]: string } = {
				taco = "plaza_taco_truck",
				icecream = "plaza_icecream_truck",
				popcorn = "plaza_popcorn",
				bikes = "plaza_bikes",
			}
			local size = sizes[group]
			if size then
				Art.prop("plaza", ids[group], frame, props, function(model)
					-- The bike rack is low and open; a truck or a cart is something you walk round.
					box(model, "Body", size, frame, rgb(200, 120, 90), group ~= "bikes")
				end)
			end
		end
	end
end

function PlazaLife.dress(props: Instance, plotOrigin: (number) -> CFrame)
	for index = 1, SLOTS do
		hedges(plotOrigin(index), props)
	end
	festoon(props)
	corners(props)
end

-- The front tower nearest `angle` (radians round the plaza) that is at least `width` wide and not taken.
local function nearest(towers: { Skyline.Tower }, angle: number, width: number, taken: { [Skyline.Tower]: boolean })
	local best, bestGap = nil, math.huge
	for _, tower in towers do
		local p = tower.frame.Position
		local gap = math.abs(math.atan2(math.sin(math.atan2(p.X, p.Z) - angle), math.cos(math.atan2(p.X, p.Z) - angle)))
		if tower.width >= width and not taken[tower] and gap < bestGap then
			best, bestGap = tower, gap
		end
	end
	if best then
		taken[best] = true
	end
	return best
end

-- A searchlight on a roof: a lamp and a pale beam leaning out from the plaza.
local function searchlight(tower: Skyline.Tower, parent: Instance)
	local roof = tower.frame * CFrame.new(0, tower.height / 2 + 0.6, 0)
	local lamp = Builder.neon("Searchlight", Vector3.new(2, 1.2, 2), roof, rgb(200, 190, 255), parent)
	local outward = -tower.frame.LookVector
	local up = (Vector3.yAxis + outward * 0.35 + tower.frame.RightVector * 0.2).Unit
	local from = Instance.new("Attachment")
	from.Parent = lamp
	local to = Instance.new("Attachment")
	to.Parent = lamp
	to.WorldPosition = lamp.Position + up * 420
	local beam = Instance.new("Beam")
	beam.Attachment0 = from
	beam.Attachment1 = to
	beam.Width0 = 3
	beam.Width1 = 36
	beam.FaceCamera = true
	beam.LightEmission = 1
	beam.LightInfluence = 0
	beam.Color = ColorSequence.new(rgb(170, 150, 255))
	beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 1) })
	beam.Segments = 1
	beam.Parent = lamp
end

-- The skyline's dressing on the front towers Skyline.ring returned.
function PlazaLife.city(towers: { Skyline.Tower }, parent: Instance)
	local folder = Builder.folder("City", parent)
	local taken = {}
	local city = PLAZA.city
	for _, board in city.boards do
		local tower = nearest(towers, math.rad(board.angle), BOARD.X + 2, taken)
		if tower then
			-- Hung on the tower's plaza-facing side, well below its roof.
			local bottom = math.min(tower.height - BOARD.Y - 8, 40)
			local frame = tower.frame * CFrame.new(0, bottom - tower.height / 2, -tower.depth / 2)
			Art.prop("plaza", board.id, frame, folder, function(model)
				box(
					model,
					"Frame",
					BOARD + Vector3.new(1.2, 1.2, -0.2),
					frame * CFrame.new(0, 0, -0.4),
					rgb(22, 22, 34)
				)
				Builder.neon(
					"Screen",
					Vector3.new(BOARD.X, BOARD.Y, 0.1),
					frame * CFrame.new(0, BOARD.Y / 2 + 0.6, -0.85),
					rgb(60, 20, 110),
					model
				)
			end)
		end
	end
	local globeTower = nearest(towers, math.rad(city.globe), 0, taken)
	if globeTower then
		local roof = globeTower.frame * CFrame.new(0, globeTower.height / 2, 0)
		Art.prop("plaza", "plaza_globe", roof, folder, function(model)
			box(model, "Stand", Vector3.new(4, 4.2, 4), roof, IRON)
			Builder.part("Globe", Vector3.new(14, 14, 14), roof * CFrame.new(0, 11, 0), rgb(120, 170, 230), model, {
				shape = Enum.PartType.Ball,
				material = Enum.Material.Neon,
				transparency = 0.6,
			})
		end)
	end
	for _, angle in city.searchlights do
		local tower = nearest(towers, math.rad(angle), 0, taken)
		if tower then
			searchlight(tower, folder)
		end
	end
end

return PlazaLife

--!strict
-- The guests on every plot, as real Roblox characters (docs/superpowers/specs/2026-11-08-living-guests-design.md).
-- The server's door (Services/Door) gives every guest a number and lists who waits and who is inside in the
-- plot's "QueueIds" and "InsideIds"; this controller follows those lists. A new number in the queue walks in
-- from the elevator door to its place in the line; one that moves from the queue to inside walks past the door
-- stand to a spot on the dance floor and dances; one that drops out of the queue gave up and walks back to the
-- elevator; one that drops out of inside goes home the same way. The rest of the line steps up when the head
-- goes in. Routes are in Util/GuestPaths. A guest near the end of their patience ("QueueGiveUp") shows it over
-- their head, "..." then "!", and one who gives up shakes their head and stomps off, "Too slow!".
-- Guests inside dance a while, then sit a while on the floor's seats once they're bought (Balance.Guests), and a
-- guest served the soda they wished for holds the can for a while.
--
-- The looks are the 20 rigs the server builds at start (World/GuestRigs); a guest's number picks one, so every
-- client dresses the same guest the same way and no two guests in a room look alike until there are more than
-- 20. The rigs are anchored at the root and moved from here; an Animator plays Roblox's walk, idle and dance clips
-- (Config/Guests.clips). Only plots near the camera get guests, nearest first, within a budget for the whole
-- client (Balance.Guests: about 40 on PC, 15 on a phone or with low graphics).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local Blockouts = require(ReplicatedStorage.Shared.Config.Blockouts)
local GuestLine = require(ReplicatedStorage.Shared.Economy.GuestLine)
local GuestConfig = require(ReplicatedStorage.Shared.Config.Guests)
local GuestPaths = require(ReplicatedStorage.Shared.Util.GuestPaths)
local PlotMixes = require(script.Parent.PlotMixes)
local SetTension = require(script.Parent.SetTension)
local PlotMusic = require(script.Parent.PlotMusic)
local PlotSpace = require(ReplicatedStorage.Shared.Util.PlotSpace)
local Preferences = require(script.Parent.Preferences)
local Sfx = require(script.Parent.Sfx)
local WishConfig = require(ReplicatedStorage.Shared.Config.Wishes)

local Guests = {}

local VIEW_DISTANCE = 120 -- studs from the camera within which a plot gets its guests
local BUBBLE_DISTANCE = 70 -- studs from the camera within which a wish bubble shows
local WALK_SPEED = 7 -- studs per second: a stroll, slower than a player
local WALK_CLIP_SPEED = WALK_SPEED / 12 -- the walk clip's pace at speed 1 is about 12 studs/s (tuned by eye)
local SETTLE = 0.3 -- studs off its place before a waiting guest steps up
local JUMP_SECONDS = 0.45
local JUMP_HEIGHT = 1.1
local SIT_LIFT = 0.55 -- studs from the seat's top up to a sitting guest's hips (above half the root, by eye)
local SEAT_STEP = 1.6 -- studs in front of a seat where a guest walks to before sitting down
local SHAKE_SECONDS = 0.9 -- a guest who gives up shakes their head this long before stomping off
local STOMP = 1.6 -- how much faster an angry guest walks
local MOOD_DISTANCE = 60 -- studs from the camera within which the mood bubbles show
local MOODS = {
	restless = { text = "...", colour = Color3.fromRGB(230, 140, 30), width = 50 },
	angry = { text = "!", colour = Color3.fromRGB(220, 45, 55), width = 40 },
	leaving = { text = "Too slow!", colour = Color3.fromRGB(220, 45, 55), width = 120 },
}

type Place = "queue" | "inside" | "leaving"

type Guest = {
	id: number,
	rig: Model,
	root: BasePart,
	head: BasePart?,
	lift: number, -- the root's height above the floor
	walk: AnimationTrack,
	idle: AnimationTrack,
	dance: AnimationTrack,
	playing: AnimationTrack?,
	place: Place,
	position: Vector3, -- in plot space, on the floor
	facing: Vector3,
	route: GuestPaths.Route?,
	walked: number,
	length: number,
	spot: number?, -- index into the floor's dance spots, while inside
	giveUpAt: number?, -- server time this waiting guest gives up
	angry: boolean, -- gave up waiting: shakes their head, then stomps off
	shakeUntil: number, -- os.clock() until which they shake their head before walking
	mood: TextLabel?, -- the bubble over their head
	seat: number?, -- index into the floor's seats, while sitting or on the way there
	seated: boolean, -- sitting down on it now
	sit: AnimationTrack,
	soda: BasePart?, -- the can in their hand
	sodaUntil: number,
}

type PlotGuests = {
	guests: { [number]: Guest },
	inside: { number }, -- InsideIds in order, for the wish bubble's "WishGuest"
	taken: { [number]: number }, -- dance spot index -> guest number
	seatsTaken: { [number]: number }, -- seat index -> guest number
	wish: string?, -- the wish that was up last frame, and the guest who wished it
	wisher: number?,
	locationId: string?,
	seen: boolean, -- false until the plot's guests have been placed once: then nobody walks in
	jumpAt: number, -- os.clock() of the last cheer jump, how high it goes and how long it lasts
	jumpHeight: number,
	jumpSeconds: number,
	bubble: TextLabel?,
	seenWishes: number?,
}

local plots: { [Model]: PlotGuests } = {}
local folder: Folder
local clips: { walk: Animation, idle: Animation, sit: Animation, dances: { Animation } }

local function animation(id: string): Animation
	local clip = Instance.new("Animation")
	clip.AnimationId = id
	return clip
end

local function ids(text: unknown): { number }
	local list = {}
	if typeof(text) == "string" then
		for word in string.gmatch(text, "%d+") do
			table.insert(list, tonumber(word) :: number)
		end
	end
	return list
end

-- The rig a guest number wears: the numbers run through the 20 looks in order.
local function rigFor(id: number): Model?
	local rigs = ReplicatedStorage:FindFirstChild("GuestRigs")
	if not rigs then
		return nil
	end
	local wanted = (id - 1) % #GuestConfig.outfits + 1
	local fallback: Model? = nil
	for _, rig in rigs:GetChildren() do
		if rig:IsA("Model") then
			if rig:GetAttribute("Outfit") == wanted then
				return rig
			end
			fallback = fallback or rig
		end
	end
	return fallback -- a look that failed to load is stood in for by another
end

local function spawnGuest(id: number, place: Place, position: Vector3, facing: Vector3): Guest?
	local template = rigFor(id)
	if not template then
		return nil
	end
	local rig = template:Clone()
	for _, child in rig:GetDescendants() do
		if child:IsA("BaseScript") then
			child:Destroy()
		end
	end
	local humanoid = rig:FindFirstChildOfClass("Humanoid")
	local root = rig:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root or not root:IsA("BasePart") then
		rig:Destroy()
		return nil
	end
	humanoid.EvaluateStateMachine = false -- moved from here, never by physics
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	local animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator")
	animator.Parent = humanoid
	rig.Name = "Guest" .. id
	rig.Parent = folder
	local head = rig:FindFirstChild("Head")
	local guest: Guest = {
		id = id,
		rig = rig,
		root = root,
		head = if head and head:IsA("BasePart") then head else nil,
		lift = humanoid.HipHeight + root.Size.Y / 2,
		walk = animator:LoadAnimation(clips.walk),
		idle = animator:LoadAnimation(clips.idle),
		sit = animator:LoadAnimation(clips.sit),
		dance = animator:LoadAnimation(clips.dances[(id - 1) % #clips.dances + 1]),
		playing = nil,
		place = place,
		position = position,
		facing = facing,
		route = nil,
		walked = 0,
		length = 0,
		spot = nil,
		giveUpAt = nil,
		angry = false,
		shakeUntil = 0,
		mood = nil,
		seat = nil,
		seated = false,
		soda = nil,
		sodaUntil = 0,
	}
	guest.walk.Looped = true
	guest.idle.Looped = true
	guest.dance.Looped = true
	guest.sit.Looped = true
	return guest
end

local function play(guest: Guest, track: AnimationTrack, speed: number?)
	if guest.playing ~= track then
		if guest.playing then
			guest.playing:Stop(0.25)
		end
		track:Play(0.25)
		guest.playing = track
	end
	track:AdjustSpeed(speed or 1)
end

local function walkTo(guest: Guest, route: GuestPaths.Route)
	-- Start the route from wherever the guest stands now.
	local from = { guest.position }
	for index = 2, #route do
		table.insert(from, route[index])
	end
	guest.route = from
	guest.walked = 0
	guest.length = GuestPaths.length(from)
end

local function freeSpot(entry: PlotGuests, spots: { Vector3 }, id: number): number?
	for index = 1, #spots do
		if not entry.taken[index] then
			entry.taken[index] = id
			return index
		end
	end
	return nil
end

local function remove(guest: Guest)
	guest.rig:Destroy()
	if guest.mood then
		guest.mood:Destroy()
	end
end

-- Puts a soda can in the guest's right hand (welded, so it follows the hand through the dance) for a while.
local function giveSoda(guest: Guest)
	if guest.soda then
		guest.soda:Destroy()
	end
	local hand = guest.rig:FindFirstChild("RightHand")
	if not hand or not hand:IsA("BasePart") then
		return
	end
	local can = Instance.new("Part")
	can.Name = "Soda"
	can.Shape = Enum.PartType.Cylinder
	can.Size = Vector3.new(0.7, 0.4, 0.4)
	can.Color = Color3.fromRGB(220, 40, 50)
	can.Material = Enum.Material.Metal
	can.CanCollide = false
	can.CanQuery = false
	can.CanTouch = false
	can.Massless = true
	-- Upright in the palm: the cylinder's axis is X, turned to the hand's up.
	can.CFrame = hand.CFrame * CFrame.new(0, -0.35, -0.1) * CFrame.Angles(0, 0, math.pi / 2)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = hand
	weld.Part1 = can
	weld.Parent = can
	can.Parent = guest.rig
	guest.soda = can
	guest.sodaUntil = os.clock() + Balance.Guests.sodaSeconds
end

local function clear(entry: PlotGuests)
	for _, guest in entry.guests do
		remove(guest)
	end
	table.clear(entry.guests)
	table.clear(entry.taken)
	table.clear(entry.seatsTaken)
	table.clear(entry.inside)
	entry.seen = false
end

local function flat(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

-- The floor's seats once its lounge is built: the "GuestSeat" attachments the server puts on it (World/PlotView),
-- in floor space, looking the way a sitter faces, in their "Index" order. Empty without a lounge.
local function seatsOf(plot: Model, blockout: any): { CFrame }
	local seats: { CFrame } = {}
	local items = plot:FindFirstChild("Items")
	local lounge = if items and blockout.loungeItem then items:FindFirstChild(blockout.loungeItem) else nil
	local holder = if lounge then lounge:FindFirstChild("GuestSeats") else nil
	if holder then
		for _, attachment in holder:GetChildren() do
			local index = attachment:GetAttribute("Index")
			if attachment:IsA("Attachment") and typeof(index) == "number" then
				seats[index] = attachment.CFrame
			end
		end
	end
	return seats
end

-- Brings the plot's guests in line with the door's lists: who arrives, who goes in, who leaves.
local function follow(
	plot: Model,
	entry: PlotGuests,
	blockout: any,
	door: GuestPaths.Door,
	allowed: number,
	seats: { CFrame }
)
	local entrance: Vector3 = blockout.guests.entrance
	local spots: { Vector3 } = blockout.guests.spots
	local queue = ids(plot:GetAttribute("QueueIds"))
	local inside = ids(plot:GetAttribute("InsideIds"))
	local giveUp = ids(plot:GetAttribute("QueueGiveUp"))
	entry.inside = inside
	local inQueue, isInside = {}, {}
	for index, id in queue do
		inQueue[id] = index
	end
	for _, id in inside do
		isInside[id] = true
	end

	-- Who moved on: in through the door, or out to the elevator.
	for id, guest in entry.guests do
		if guest.place == "queue" and isInside[id] then
			local spot = freeSpot(entry, spots, id)
			if spot then
				guest.place = "inside"
				guest.spot = spot
				walkTo(guest, GuestPaths.letIn(door, guest.position, spots[spot]))
			end
		elseif guest.place ~= "leaving" and not inQueue[id] and not isInside[id] then
			if guest.spot then
				entry.taken[guest.spot] = nil
				guest.spot = nil
			end
			if guest.seat then
				entry.seatsTaken[guest.seat] = nil
				guest.seat = nil
				guest.seated = false
			end
			if guest.place == "queue" then
				guest.angry = true
				guest.shakeUntil = os.clock() + SHAKE_SECONDS
			end
			local route = if guest.place == "queue"
				then GuestPaths.walkOut(entrance, guest.position)
				else GuestPaths.home(entrance, door, guest.position)
			guest.place = "leaving"
			walkTo(guest, route)
		end
	end

	-- Who's new: the queue walks in from the elevator; guests already inside when the plot comes into view are
	-- simply there.
	local drawn = 0
	for _, guest in entry.guests do
		if guest.place ~= "leaving" then
			drawn += 1
		end
	end
	for index, id in queue do
		if not entry.guests[id] and drawn < allowed then
			local spot = GuestPaths.queueSpot(door, index)
			local guest = spawnGuest(id, "queue", if entry.seen then entrance else spot, Vector3.zAxis)
			if guest then
				entry.guests[id] = guest
				drawn += 1
				if entry.seen then
					walkTo(guest, GuestPaths.arrive(entrance, door, index))
				end
			end
		end
	end
	for _, id in inside do
		if not entry.guests[id] and drawn < allowed then
			local spot = freeSpot(entry, spots, id)
			if spot then
				local guest = spawnGuest(id, "inside", spots[spot], Vector3.zAxis)
				if guest then
					guest.spot = spot
					entry.guests[id] = guest
					drawn += 1
					-- A knock at the door when a guest arrives where you are (not for the crowd already there).
					if entry.seen and PlotMusic.listening() == plot then
						Sfx.play("knock")
					end
				end
			end
		end
	end

	-- The line steps up when its head goes in or gives up.
	for index, id in queue do
		local guest = entry.guests[id]
		if guest then
			guest.giveUpAt = giveUp[index]
		end
		local spot = GuestPaths.queueSpot(door, index)
		if guest and guest.place == "queue" and not guest.route and flat(guest.position, spot) > SETTLE then
			walkTo(guest, { guest.position, spot })
		end
	end
	-- Dancers take a seat in their turn, and get up again when it's over (all clients agree: the turn comes from the
	-- server's clock and the guest's number, and seats go to the lowest numbers first).
	local canSit = #seats > 0
	local serverNow = workspace:GetServerTimeNow()
	local cycle = Balance.Guests.danceSeconds + Balance.Guests.sitSeconds
	for _, id in inside do
		local guest = entry.guests[id]
		if not guest or guest.place ~= "inside" or guest.route then
			continue
		end
		local turn = canSit and (serverNow + id * 17.3) % cycle >= Balance.Guests.danceSeconds
		if guest.seat and not turn then
			entry.seatsTaken[guest.seat] = nil
			guest.seat = nil
			guest.seated = false
			if guest.spot then
				walkTo(guest, { guest.position, spots[guest.spot] })
			end
		elseif turn and not guest.seat then
			for index, seat in seats do
				if not entry.seatsTaken[index] then
					entry.seatsTaken[index] = id
					guest.seat = index
					local facing = Vector3.new(seat.LookVector.X, 0, seat.LookVector.Z).Unit
					local front = Vector3.new(seat.X, guest.position.Y, seat.Z) + facing * SEAT_STEP
					walkTo(guest, { guest.position, front })
					break
				end
			end
		end
	end
	entry.seen = true
end

-- Moves every guest on along its route and plays the clip that fits: walking, waiting, or dancing (with a jump
-- on a drop's first beat or a cheer).
local function move(
	plot: Model,
	entry: PlotGuests,
	blockout: any,
	dt: number,
	seats: { CFrame },
	roots: { BasePart },
	frames: { CFrame }
)
	local origin = PlotSpace.origin(plot)
	local lookAt: Vector3 = blockout.guests.lookAt
	local mix = PlotMixes.get(plot)
	local now = PlotMixes.now()
	local dropAge = math.huge
	if mix then
		for _, drop in mix.drops do
			local age = now - drop.time
			if age >= 0 and age < dropAge then
				dropAge = age
			end
		end
	end
	local cheerAge = os.clock() - entry.jumpAt
	local jump = math.max(
		if dropAge < JUMP_SECONDS then math.sin(dropAge / JUMP_SECONDS * math.pi) * JUMP_HEIGHT else 0,
		if cheerAge < entry.jumpSeconds then math.sin(cheerAge / entry.jumpSeconds * math.pi) * entry.jumpHeight else 0
	)
	-- A DJ set at x3 or more: the floor goes wild, dancing faster with a bounce on every beat (Balance.Set.cheer).
	local cheer = Balance.Set.cheer
	local multiplier = plot:GetAttribute("SetMultiplier")
	local wild = typeof(multiplier) == "number" and multiplier >= cheer.wildFrom
	local danceSpeed = if wild then cheer.wildDanceSpeed else 1
	-- A set's build-up: the floor dances harder towards the drop (Controllers/SetTension).
	local tension = SetTension.of(plot, now)
	danceSpeed = math.max(danceSpeed, 1 + cheer.tensionDanceSpeed * tension)
	local bounce = math.max(if wild then cheer.wildBounce else 0, cheer.tensionBounce * tension)
	if bounce > 0 then
		local _, main = PlotMixes.at(plot, now)
		if main then
			jump += math.abs(math.sin(main.beat * math.pi)) * bounce
		end
	end

	for id, guest in entry.guests do
		local route = guest.route
		local shaking = guest.angry and os.clock() < guest.shakeUntil
		if route and not shaking then
			guest.walked += dt * WALK_SPEED * (if guest.angry then STOMP else 1)
			guest.position, guest.facing = GuestPaths.at(route, guest.walked)
			if guest.walked >= guest.length then
				guest.route = nil
				if guest.place == "leaving" then
					remove(guest)
					entry.guests[id] = nil
					continue
				end
			end
		end
		if guest.soda and os.clock() >= guest.sodaUntil then
			guest.soda:Destroy()
			guest.soda = nil
		end
		local up = 0
		local facing = guest.facing
		local base = guest.position + Vector3.new(0, guest.lift, 0)
		if shaking then
			-- No, no, no: the head (the whole body, these rigs turn as one) shakes from side to side.
			local angle = math.sin((guest.shakeUntil - os.clock()) * 22) * math.rad(25)
			facing = CFrame.fromAxisAngle(Vector3.yAxis, angle):VectorToWorldSpace(guest.facing)
			play(guest, guest.idle)
		elseif guest.route then
			play(guest, guest.walk, WALK_CLIP_SPEED * (if guest.angry then STOMP else 1))
		elseif guest.place == "inside" and guest.seat and seats[guest.seat] then
			-- Sitting on the seat, facing into the room.
			guest.seated = true
			local seat = seats[guest.seat]
			facing = Vector3.new(seat.LookVector.X, 0, seat.LookVector.Z).Unit
			guest.facing = facing
			base = seat.Position + Vector3.new(0, SIT_LIFT + guest.root.Size.Y / 2, 0)
			play(guest, guest.sit)
		elseif guest.place == "inside" then
			local toBooth = Vector3.new(lookAt.X - guest.position.X, 0, lookAt.Z - guest.position.Z)
			if toBooth.Magnitude > 1e-3 then
				guest.facing = toBooth.Unit
			end
			play(guest, guest.dance, danceSpeed)
			up = jump
		else
			guest.facing = Vector3.zAxis -- waiting: facing into the room
			play(guest, guest.idle)
		end
		local at = base + Vector3.new(0, up, 0)
		roots[#roots + 1] = guest.root
		frames[#frames + 1] = origin * CFrame.lookAt(at, at + facing)
	end
end

-- The screen the wish bubbles are drawn on: ordinary UI placed over each guest's head every frame.
local bubbleScreen: ScreenGui? = nil

local function bubbleParent(): ScreenGui
	if not bubbleScreen then
		local screen = Instance.new("ScreenGui")
		screen.Name = "WishBubbles"
		screen.ResetOnSpawn = false
		-- Under every panel: these belong to the world, and must never cover the HUD or the goals (roblox-ui skill).
		screen.DisplayOrder = -1
		screen.IgnoreGuiInset = true
		screen.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
		bubbleScreen = screen
	end
	return bubbleScreen :: ScreenGui
end

local function newBubble(): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = "WishBubble"
	label.AnchorPoint = Vector2.new(0.5, 1)
	label.Size = UDim2.fromOffset(170, 40)
	label.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	label.TextColor3 = Color3.fromRGB(30, 24, 44)
	label.FontFace = Font.fromEnum(Enum.Font.BuilderSansExtraBold)
	label.TextSize = 24
	label.Visible = false
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 14)
	corner.Parent = label
	label.Parent = bubbleParent()
	return label
end

-- Starts a cheer jump of the plot's dancers (move() draws it).
local function jumpNow(entry: PlotGuests, height: number, seconds: number)
	entry.jumpAt = os.clock()
	entry.jumpHeight = height
	entry.jumpSeconds = seconds
end

-- The speech bubble of the plot's wish over the guest who wishes (Services/Wishes publishes "Wish", "WishGuest",
-- the guest's place among those inside, and "WishEndsAt"), and a cheer from everyone when one is granted.
local function wishBubble(plot: Model, entry: PlotGuests)
	local count = plot:GetAttribute("WishCount")
	if typeof(count) == "number" then
		if entry.seenWishes and count > entry.seenWishes then
			jumpNow(entry, JUMP_HEIGHT, JUMP_SECONDS)
			-- A soda served: the guest who wished for it gets the can.
			local served = if entry.wish == "soda" and entry.wisher then entry.guests[entry.wisher] else nil
			if served then
				giveSoda(served)
			end
		end
		entry.seenWishes = count
	end
	local kind = plot:GetAttribute("Wish")
	local number = plot:GetAttribute("WishGuest")
	local wish = if typeof(kind) == "string" then WishConfig[kind] else nil
	local id = if wish and typeof(number) == "number" then entry.inside[number] else nil
	local guest = if id then entry.guests[id] else nil
	entry.wish = if wish then kind :: string else nil
	entry.wisher = id
	local camera = workspace.CurrentCamera
	if not guest or not guest.head or not wish or not camera then
		if entry.bubble then
			entry.bubble.Visible = false
		end
		return
	end
	local bubble = entry.bubble or newBubble()
	entry.bubble = bubble
	local point, onScreen = camera:WorldToViewportPoint((guest.head :: BasePart).Position + Vector3.new(0, 2.4, 0))
	bubble.Visible = onScreen and point.Z > 0 and point.Z < BUBBLE_DISTANCE
	if not bubble.Visible then
		return
	end
	bubble.Position = UDim2.fromOffset(point.X, point.Y)
	local endsAt = plot:GetAttribute("WishEndsAt")
	local left = if typeof(endsAt) == "number" then math.max(0, math.ceil(endsAt - workspace:GetServerTimeNow())) else 0
	bubble.Text = string.format("%s  %ds", wish.text, left)
end

-- How a guest feels, for the bubble over their head: restless or angry near the end of their wait, and "Too slow!"
-- as they stomp off. Nil when there's nothing to show.
local function moodOf(guest: Guest, serverNow: number): string?
	if guest.place == "leaving" then
		return if guest.angry then "leaving" else nil
	elseif guest.place == "queue" and guest.giveUpAt then
		local mood = GuestLine.mood(guest.giveUpAt - serverNow)
		return if mood == "calm" then nil else mood
	end
	return nil
end

local function moodBubbles(entry: PlotGuests, camera: Camera)
	local serverNow = workspace:GetServerTimeNow()
	for _, guest in entry.guests do
		local kind = moodOf(guest, serverNow)
		local look = if kind then MOODS[kind] else nil
		local head = guest.head
		local point: Vector3?, onScreen = nil, false
		if look and head then
			point, onScreen = camera:WorldToViewportPoint(head.Position + Vector3.new(0, 2.2, 0))
		end
		if not look or not point or not onScreen or point.Z <= 0 or point.Z > MOOD_DISTANCE then
			if guest.mood then
				guest.mood.Visible = false
			end
			continue
		end
		local label = guest.mood or newBubble()
		guest.mood = label
		label.Text = look.text
		label.TextColor3 = look.colour
		label.Size = UDim2.fromOffset(look.width, 36)
		label.Position = UDim2.fromOffset(point.X, point.Y)
		label.Visible = true
	end
end

-- Every dancing guest on a plot jumps: on a hit drop, or on a DJ set's multiplier `step`, higher for a higher step
-- (Balance.Set.cheer).
function Guests.cheer(plot: Model, step: number?)
	local entry = plots[plot]
	if not entry then
		return
	end
	if step then
		local cheer = Balance.Set.cheer
		jumpNow(entry, cheer.jumpHeight + cheer.jumpPerStep * math.min(step, cheer.maxStep), cheer.jumpSeconds)
	else
		jumpNow(entry, JUMP_HEIGHT, JUMP_SECONDS)
	end
end

function Guests.start()
	folder = Instance.new("Folder")
	folder.Name = "LocalGuests"
	folder.Parent = workspace
	local dances = {}
	for _, id in GuestConfig.clips.dances do
		table.insert(dances, animation(id))
	end
	clips = {
		walk = animation(GuestConfig.clips.walk),
		idle = animation(GuestConfig.clips.idle),
		sit = animation(GuestConfig.clips.sit),
		dances = dances,
	}

	-- Plots stream in after this starts; each gets its entry when it arrives.
	PlotMixes.onPlot(function(plot: Model)
		plots[plot] = {
			guests = {},
			inside = {},
			taken = {},
			seatsTaken = {},
			wish = nil,
			wisher = nil,
			locationId = nil,
			seen = false,
			jumpAt = -math.huge,
			jumpHeight = JUMP_HEIGHT,
			jumpSeconds = JUMP_SECONDS,
			bubble = nil,
			seenWishes = nil,
		}
	end)
	local mobile = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

	RunService.RenderStepped:Connect(function(dt)
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		local eye = camera.CFrame.Position

		-- The plots in view, nearest first, share the budget.
		type InView = { plot: Model, distance: number }
		local inView: { InView } = {}
		for plot in plots do
			local distance = PlotSpace.distance(plot, eye)
			if distance <= VIEW_DISTANCE then
				table.insert(inView, { plot = plot, distance = distance })
			end
		end
		table.sort(inView, function(a, b)
			return a.distance < b.distance
		end)
		local allowed: { [Model]: number } = {}
		local small = mobile or Preferences.lowGraphics()
		local left = if small then Balance.Guests.renderBudgetMobile else Balance.Guests.renderBudget
		for _, seen in inView do
			allowed[seen.plot] = left
			local queued, guests = seen.plot:GetAttribute("Queue"), seen.plot:GetAttribute("Guests")
			left = math.max(
				0,
				left
					- (if typeof(queued) == "number" then queued else 0)
					- (if typeof(guests) == "number" then guests else 0)
			)
		end

		local roots: { BasePart } = {}
		local frames: { CFrame } = {}
		for plot, entry in plots do
			local locationId = PlotSpace.locationId(plot)
			local blockout = if locationId then Blockouts[locationId] else nil
			local door = PlotSpace.layout(locationId).door
			if entry.locationId ~= locationId or not allowed[plot] or not blockout or not door then
				-- Moved on, out of view, or no room yet: start over when it's back.
				if next(entry.guests) then
					clear(entry)
				end
				entry.seen = false
				entry.locationId = locationId
			else
				local seats = seatsOf(plot, blockout)
				follow(plot, entry, blockout, door, allowed[plot], seats)
				move(plot, entry, blockout, dt, seats, roots, frames)
				moodBubbles(entry, camera)
			end
			wishBubble(plot, entry)
		end
		if #roots > 0 then
			workspace:BulkMoveTo(roots, frames, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end)
end

return Guests

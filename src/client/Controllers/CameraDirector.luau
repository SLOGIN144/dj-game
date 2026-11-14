--!strict
-- The camera director (docs/superpowers/specs/2026-11-14-dj-set-immersion-design.md, part A): while the owner plays
-- a DJ set at the decks, the camera cuts round the club on the music like a concert film. Controllers/Camera asks for
-- the view every frame while it holds the decks shot, and shows today's fixed shot whenever this gives none (no set,
-- before its first cut, after its end, or the cinematic camera switched off in the settings).
--
-- When the plot's "Set" fingerprint changes, the set's chart is rebuilt from it and the mix plan (as
-- Controllers/SetPlay does), its bars become a cut plan (Shared/Camera/ShotPlan, seeded by the set), and the floor's
-- shots (Config/Shots, placed by Shared/Camera/ShotSpace) that would look through a wall in this room are dropped.
-- A DepthOfFieldEffect under the Camera keeps each shot's look point sharp; under the Camera it draws for this
-- player only, so visitors never get it. Off with low graphics.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlotMixes = require(script.Parent.PlotMixes)
local PlotSpace = require(ReplicatedStorage.Shared.Util.PlotSpace)
local Preferences = require(script.Parent.Preferences)
local SetChart = require(ReplicatedStorage.Shared.Music.SetChart)
local ShotPlan = require(ReplicatedStorage.Shared.Camera.ShotPlan)
local ShotSpace = require(ReplicatedStorage.Shared.Camera.ShotSpace)
local Shots = require(ReplicatedStorage.Shared.Config.Shots)
local Types = require(ReplicatedStorage.Shared.Types)

local CameraDirector = {}

export type View = { cframe: CFrame, fov: number }

type Built = {
	text: string, -- the "Set" fingerprint it was built from
	cuts: { ShotPlan.Cut },
	placed: { [string]: ShotSpace.Placed }, -- the shots left after the wall check, by id
	origin: CFrame, -- the room's origin (Util/PlotSpace)
	dropTime: number,
	endTime: number,
}

local FOCUS_NAME = "DirectorFocus"
local CHECKED_AT = { 0, 0.5, 1 } -- the shares of a shot whose camera the wall check looks at

local built: Built? = nil
local focus: DepthOfFieldEffect? = nil

local function segment(plan: { Types.MixSegment }, n: number): Types.MixSegment?
	for _, entry in plan do
		if entry.n == n then
			return entry
		end
	end
	return nil
end

-- The floor's shots whose camera sees its look point in this room: a ray from the look point to the camera that
-- hits a collidable part (a wall, solid furniture) before the camera drops the shot. Characters don't count; guests
-- and lights don't collide.
local function clear(placed: { ShotSpace.Placed }, origin: CFrame, locationId: string): { ShotSpace.Placed }
	local characters: { Instance } = {}
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(characters, player.Character)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = characters
	params.RespectCanCollide = true
	params.IgnoreWater = true

	local kept, dropped = {}, {}
	for _, entry in placed do
		local blocked: string? = nil
		for _, alpha in CHECKED_AT do
			local camera, look = ShotSpace.pose(entry, alpha)
			local from = origin * look
			local direction = origin * camera - from
			local hit = workspace:Raycast(from, direction, params)
			if hit and hit.Distance < direction.Magnitude - Shots.wallMargin then
				blocked = hit.Instance:GetFullName()
				break
			end
		end
		if blocked then
			table.insert(dropped, string.format("%s (%s)", entry.shot.id, blocked))
		else
			table.insert(kept, entry)
		end
	end
	if #dropped > 0 then
		print(
			string.format("[CameraDirector] %s: behind a wall, left out: %s", locationId, table.concat(dropped, ", "))
		)
	end
	return kept
end

-- The running set's film, or nil while the plan it needs hasn't arrived (tried again next frame).
local function build(plot: Model, text: string): Built?
	local info = SetChart.decode(text)
	local entry = PlotMixes.get(plot)
	local locationId = PlotSpace.locationId(plot)
	if not info or not entry or not locationId then
		return nil
	end
	local a, b = segment(entry.plan, info.a), segment(entry.plan, info.b)
	local aTrack = if a then PlotMixes.tracks[a.trackId] else nil
	local bTrack = if b then PlotMixes.tracks[b.trackId] else nil
	if not a or not b or not aTrack or not bTrack or not SetChart.matches(info, a, b) then
		return nil
	end
	local chart = SetChart.build(a, aTrack, b, bTrack, info.time, info.seed)
	local origin = PlotSpace.origin(plot)
	local result: Built = {
		text = text,
		cuts = {},
		placed = {},
		origin = origin,
		dropTime = chart.dropTime,
		endTime = chart.endTime,
	}
	local timeline = ShotPlan.timeline(a, aTrack, b, bTrack, chart.startTime, chart.endTime)
	if not timeline then
		return result -- no bar grid: the fixed shot for this set
	end
	local picks: { ShotPlan.Pick } = {}
	for _, placed in clear(ShotSpace.placed(locationId), origin, locationId) do
		result.placed[placed.shot.id] = placed
		table.insert(picks, { id = placed.shot.id, kind = placed.shot.kind })
	end
	result.cuts = ShotPlan.plan(timeline, picks, info.seed)
	return result
end

-- Depth of field focused `distance` studs ahead, or off with nil (and always with low graphics).
local function setFocus(distance: number?)
	local camera = workspace.CurrentCamera
	if distance == nil or not camera or Preferences.lowGraphics() then
		if focus then
			focus.Enabled = false
		end
		return
	end
	local effect = focus
	if not effect or effect.Parent ~= camera then
		if effect then
			effect:Destroy()
		end
		local made = Instance.new("DepthOfFieldEffect")
		made.Name = FOCUS_NAME
		made.FarIntensity = Shots.Focus.farIntensity
		made.NearIntensity = Shots.Focus.nearIntensity
		made.InFocusRadius = Shots.Focus.inFocusRadius
		made.Parent = camera
		effect = made
		focus = made
	end
	local current = effect :: DepthOfFieldEffect
	current.FocusDistance = distance
	current.Enabled = true
end

-- The directed view of `plot`'s running set at server time `now`, or nil for the fixed shot.
function CameraDirector.view(plot: Model, now: number): View?
	local text = plot:GetAttribute("Set")
	if typeof(text) ~= "string" then
		built = nil
		return nil
	end
	if not built or built.text ~= text then
		built = build(plot, text)
	end
	local current = built
	if not current or now >= current.endTime then
		return nil
	end
	local index: number? = nil
	for i, cut in current.cuts do
		if cut.time > now then
			break
		end
		index = i
	end
	if not index then
		return nil -- before the first bar line: the fixed shot holds until then
	end
	local cut = current.cuts[index]
	local nextCut = current.cuts[index + 1]
	local ends = if nextCut then nextCut.time else current.endTime
	local placed = current.placed[cut.shot]
	local camera, look = ShotSpace.pose(placed, (now - cut.time) / math.max(0.001, ends - cut.time))
	local position, target = current.origin * camera, current.origin * look

	local fov = placed.shot.fov
	local sinceDrop = now - current.dropTime
	if sinceDrop >= 0 and sinceDrop < Shots.Drop.kickSeconds then
		fov += Shots.Drop.fovKick * (1 - sinceDrop / Shots.Drop.kickSeconds) ^ 2
	end
	setFocus((position - target).Magnitude)
	return { cframe = CFrame.lookAt(position, target), fov = fov }
end

-- No directed view this frame: the depth of field goes off.
function CameraDirector.idle()
	setFocus(nil)
end

return CameraDirector

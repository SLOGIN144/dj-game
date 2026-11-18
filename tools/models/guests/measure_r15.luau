--!strict
-- Measures the R15 rest pose for the guest looks. Run on the SERVER while the test copy is in Play (execute_luau),
-- then save the console text and give it to tools/models/guests/collect_proxy.py. Prints lines
-- "RIGJSON <label> <part>/<parts> <text>" because a long line may be cut off.
-- The text does not have to go through a chat: Studio writes every print to its log file
-- (%LOCALAPPDATA%\Roblox\logs\*_Studio_*_last.log, as "[FLog::CreatorOutput] ..."), so
-- `grep RIGJSON <that log> > rig_console.txt` is the whole "save the console text" step.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")

-- Studio's log file cuts a line at about 950 characters (measured 2026-11-18: 1500 lost the middle), so keep a chunk
-- well under that.
local CHUNK = 600

local function measure(rig: Model, label: string)
	local root = rig:FindFirstChild("HumanoidRootPart") :: BasePart
	local humanoid = rig:FindFirstChildOfClass("Humanoid") :: Humanoid
	-- The floor under the guest: the root sits HipHeight plus half its own height above it.
	local origin =
		Vector3.new(root.Position.X, root.Position.Y - (humanoid.HipHeight + root.Size.Y / 2), root.Position.Z)
	local function rel(point: Vector3): { number }
		local v = point - origin
		return { v.X, v.Y, v.Z }
	end
	local out = { label = label, hipHeight = humanoid.HipHeight, parts = {}, joints = {}, attachments = {} }
	for _, part in rig:GetChildren() do
		if part:IsA("BasePart") then
			if part.Orientation.Magnitude > 0.5 then
				warn(label .. ": " .. part.Name .. " is not at rest (orientation " .. tostring(part.Orientation) .. ")")
			end
			out.parts[part.Name] = { size = { part.Size.X, part.Size.Y, part.Size.Z }, pos = rel(part.Position) }
			for _, child in part:GetChildren() do
				-- The joints' own rig attachments end in "RigAttachment"; the sockets for gear don't. (The plan's
				-- plain "Rig" test also threw away every "Right..." socket: "Right" contains "Rig".)
				if child:IsA("Attachment") and not string.find(child.Name, "RigAttachment$") then
					local c = { child.WorldCFrame:GetComponents() }
					local at = rel(child.WorldPosition)
					c[1], c[2], c[3] = at[1], at[2], at[3]
					out.attachments[child.Name] = { part = part.Name, cf = c }
				end
			end
		end
	end
	for _, joint in rig:GetDescendants() do
		-- Rigs from CreateHumanoidModelFromDescriptionAsync use AnimationConstraint (Studio 0.748, 2026-11-18): the
		-- joint's pivot is its Attachment0, on the parent part. A Motor6D rig is read the same way.
		if joint:IsA("AnimationConstraint") then
			local a0, a1 = joint.Attachment0, joint.Attachment1
			if a0 and a1 and a0.Parent and a1.Parent and a0.Parent.Parent == rig then
				table.insert(out.joints, {
					name = joint.Name,
					parent = a0.Parent.Name,
					child = a1.Parent.Name,
					pos = rel(a0.WorldPosition),
				})
			end
		elseif joint:IsA("Motor6D") and joint.Part0 and joint.Part1 and joint.Part0.Parent == rig then
			table.insert(out.joints, {
				name = joint.Name,
				parent = joint.Part0.Name,
				child = joint.Part1.Name,
				pos = rel((joint.Part0.CFrame * joint.C0).Position),
			})
		end
	end
	local text = HttpService:JSONEncode(out)
	local count = math.ceil(#text / CHUNK)
	for index = 1, count do
		print(
			string.format(
				"RIGJSON %s %d/%d %s",
				label,
				index,
				count,
				string.sub(text, (index - 1) * CHUNK + 1, index * CHUNK)
			)
		)
	end
end

-- Puts a rig in the air, anchored before it can fall, lets the limbs settle, measures it and removes it.
local function measureCopy(rig: Model, label: string)
	rig.Parent = workspace
	rig:PivotTo(CFrame.new(0, 50, 0))
	local rootPart = rig:FindFirstChild("HumanoidRootPart") :: BasePart
	rootPart.Anchored = true
	task.wait(0.5)
	measure(rig, label)
	rig:Destroy()
end

-- The default R15 body: a plain HumanoidDescription (default scales).
measureCopy(
	Players:CreateHumanoidModelFromDescriptionAsync(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15),
	"default"
)
-- And the 20 guest looks, whose sizes differ (World/GuestRigs.description: height, width, body type, proportion).
local rigs = game:GetService("ReplicatedStorage"):WaitForChild("GuestRigs")
for index, source in rigs:GetChildren() do
	measureCopy(source:Clone() :: Model, string.format("guest%02d", index))
end

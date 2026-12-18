-- Client cosmetics for Hollows: the server's R15 stays as the invisible hitbox, and each client
-- poses a local skinned Hollow over it, choosing the clip from EPhase (SkinnedPose drives its Bones).

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rig = require(Shared:WaitForChild("HollowRig"))
local SkinnedPose = require(Shared:WaitForChild("SkinnedPose"))
local template = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Hollow2") :: Model

local WINDUP = 0.9 -- Combat ENEMY_WINDUP; the windup clip is the same length
local SWING_HIT = Rig.clips.swing.hitFrame / Rig.fps -- the swing starts this early so the blade lands when damage does

type View = { pose: any, phase: string, since: number, last: Vector3 }
local views: { [Model]: View } = {}

local function view(model: Model, root: BasePart): View
	local v = views[model]
	if v then return v end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") or d:IsA("Decal") then d.LocalTransparencyModifier = 1 end
	end
	local mesh = template:Clone()
	mesh.Parent = model
	v = { pose = SkinnedPose.new(Rig, mesh.PrimaryPart, CFrame.new()), phase = "", since = time(), last = root.Position }
	views[model] = v
	return v
end

RunService.RenderStepped:Connect(function(dt)
	local folder = workspace:FindFirstChild("Enemies")
	if folder == nil then return end
	local now = time()
	for _, model in folder:GetChildren() do
		local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		if root == nil or humanoid == nil or root:GetAttribute("Kind") == "beast" then continue end
		local v = view(model, root)
		local phase = root:GetAttribute("EPhase") or "idle"
		if phase ~= v.phase then v.phase, v.since = phase, now end
		local elapsed = now - v.since
		local speed = (root.Position - v.last).Magnitude / math.max(dt, 1e-3)
		v.last = root.Position

		local clip, t = "idle", now
		if phase == "windup" then
			local left = (root:GetAttribute("EPhaseEnd") or now) - now
			if left < SWING_HIT then clip, t = "swing", SWING_HIT - left else clip, t = "windup", WINDUP - left end
		elseif phase == "recover" then
			clip, t = "swing", SWING_HIT + elapsed
		elseif phase == "stagger" then
			clip, t = phase, elapsed
		elseif phase == "dead" then
			clip, t = "death", elapsed
		elseif speed > 2 then
			clip = "walk"
		end
		local feet = root.CFrame * CFrame.new(0, -(humanoid.HipHeight + root.Size.Y / 2), 0)
		v.pose:apply(clip, t, feet)
	end
end)

return nil

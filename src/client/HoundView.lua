-- Client cosmetics for great beasts: poses a local copy of the skinned Pale Hound from the server's
-- Anim/AnimStart attributes every frame (SkinnedPose drives its Bones), and shows the boss health bar.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local HoundPose = require(Shared:WaitForChild("HoundPose"))
local SkinnedPose = require(Shared:WaitForChild("SkinnedPose"))
local template = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("PaleHound2") :: Model

local player = Players.LocalPlayer

type View = { mesh: Model, pose: any, meshParts: { BasePart }, clip: string, start: number, display: CFrame? }
local views: { [Model]: View } = {}

local function view(model: Model, root: BasePart): View
	local v = views[model]
	if v then return v end
	local mesh = template:Clone()
	mesh.Parent = model
	local meshParts = {}
	for _, p in mesh:GetDescendants() do
		if p:IsA("MeshPart") then table.insert(meshParts, p) end
	end
	v = { mesh = mesh, pose = SkinnedPose.new(HoundPose.rig, mesh.PrimaryPart, CFrame.new()), meshParts = meshParts, clip = "idle", start = time() }
	root:GetAttributeChangedSignal("AnimStart"):Connect(function()
		v.clip, v.start = root:GetAttribute("Anim") or "idle", time()
	end)
	v.clip = root:GetAttribute("Anim") or "idle"
	views[model] = v
	return v
end

-- Boss bar.
local gui = Instance.new("ScreenGui")
gui.Name = "BossBar"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")
local frame = Instance.new("Frame")
frame.AnchorPoint = Vector2.new(0.5, 1)
frame.Position = UDim2.new(0.5, 0, 1, -70)
frame.Size = UDim2.fromOffset(520, 12)
frame.BackgroundColor3 = Color3.fromRGB(20, 18, 18)
frame.BorderSizePixel = 0
frame.Visible = false
frame.Parent = gui
local fill = Instance.new("Frame")
fill.Size = UDim2.fromScale(1, 1)
fill.BackgroundColor3 = Color3.fromRGB(150, 25, 25)
fill.BorderSizePixel = 0
fill.Parent = frame
local title = Instance.new("TextLabel")
title.AnchorPoint = Vector2.new(0, 1)
title.Position = UDim2.new(0, 0, 0, -4)
title.Size = UDim2.new(1, 0, 0, 26)
title.BackgroundTransparency = 1
title.Font = Enum.Font.Antique
title.TextSize = 24
title.TextXAlignment = Enum.TextXAlignment.Left
title.TextColor3 = Color3.fromRGB(225, 220, 205)
title.TextStrokeTransparency = 0.5
title.Parent = frame

RunService.RenderStepped:Connect(function(dt)
	local folder = workspace:FindFirstChild("Enemies")
	local me = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local bossShown = false
	for model, v in views do
		if model.Parent == nil then
			v.mesh:Destroy()
			views[model] = nil
		end
	end
	if folder == nil then
		frame.Visible = false
		return
	end
	for _, model in folder:GetChildren() do
		local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root == nil or root:GetAttribute("Kind") ~= "beast" then continue end
		local v = view(model, root)
		local dead = root:GetAttribute("EPhase") == "dead"
		for _, part in v.meshParts do part.LocalTransparencyModifier = if dead then 1 else 0 end

		-- Smooth the server's root so the hound glides instead of stepping.
		local target = root.CFrame * CFrame.new(0, -(root:GetAttribute("RootHeight") or 8), 0)
		v.display = if v.display and (v.display.Position - target.Position).Magnitude < 30
			then v.display:Lerp(target, 1 - math.exp(-14 * dt))
			else target
		v.pose:apply(v.clip, (time() - v.start) * (root:GetAttribute("AnimSpeed") or 1), v.display :: CFrame)

		local health, maxHealth = root:GetAttribute("Health") or 0, root:GetAttribute("MaxHealth") or 1
		if me and not dead and (me.Position - root.Position).Magnitude < 100 and (root:GetAttribute("Hunting") or health < maxHealth) then
			bossShown = true
			fill.Size = UDim2.fromScale(math.clamp(health / maxHealth, 0, 1), 1)
			title.Text = model.Name
		end
	end
	frame.Visible = bossShown
end)

return {}

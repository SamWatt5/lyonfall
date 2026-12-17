-- Client-only cosmetics for combat slice 1. Reads the attributes the simulation writes;
-- never changes gameplay state. Placeholder visuals until real animations exist.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Combat = require(ReplicatedStorage:WaitForChild("Simulation"):WaitForChild("Combat"))

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

-- Our HUD replaces Roblox's top-right health bar.
game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)

-- After a respawn under Server Authority, this client kept its copy of the old character after the
-- server had removed it, leaving a frozen clone (and its placeholder sword) behind. Clear it ourselves.
-- shortcut: only cleans up the local player's old character, upgrade if other players' ghosts show up in multiplayer tests.
local lastCharacter = player.Character
player.CharacterAdded:Connect(function(character)
	if lastCharacter and lastCharacter ~= character and lastCharacter.Parent then
		lastCharacter:Destroy()
	end
	lastCharacter = character
end)

-- HUD: health and stamina bars, top left.
local gui = Instance.new("ScreenGui")
gui.Name = "CombatHUD"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local function makeBar(y: number, width: number, color: Color3): Frame
	local back = Instance.new("Frame")
	back.Position = UDim2.fromOffset(24, y)
	back.Size = UDim2.fromOffset(width, 12)
	back.BackgroundColor3 = Color3.fromRGB(20, 20, 22)
	back.BorderSizePixel = 0
	back.Parent = gui
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = color
	fill.BorderSizePixel = 0
	fill.Parent = back
	return fill
end
local healthFill = makeBar(24, 300, Color3.fromRGB(170, 30, 30))
local staminaFill = makeBar(42, 240, Color3.fromRGB(60, 150, 70))

-- Placeholder swords, one per character, positioned every frame.
local swords: { [Model]: BasePart } = {}
local function swordFor(character: Model): BasePart
	local sword = swords[character]
	if sword == nil then
		sword = Instance.new("Part")
		sword.Name = "SwordVisual"
		sword.Size = Vector3.new(0.2, 0.45, 4.2)
		sword.Material = Enum.Material.Metal
		sword.Color = Color3.fromRGB(200, 205, 215)
		sword.Anchored = true
		sword.CanCollide = false
		sword.CanQuery = false
		sword.CanTouch = false
		sword.Parent = workspace
		swords[character] = sword
	end
	return sword
end

-- Blade pose relative to a pivot by the right shoulder. Positive X angle raises the blade,
-- positive Y angle swings it left.
local function swordPose(root: BasePart, now: number): CFrame
	local atkT = now - (root:GetAttribute("AtkStart") or -10)
	if atkT < Combat.ATTACK_TIME then
		local p = math.clamp((atkT - 0.06) / (Combat.ATTACK_HIT_AT + 0.06), 0, 1)
		p = 1 - (1 - p) ^ 3
		local index = root:GetAttribute("AtkIndex") or 1
		if index == 3 then
			return CFrame.Angles(math.rad(75 - 135 * p), 0, 0) -- overhead chop
		end
		local from, to = -85, 85
		if index == 2 then from, to = 85, -85 end
		return CFrame.Angles(math.rad(-10), math.rad(from + (to - from) * p), 0)
	elseif root:GetAttribute("Blocking") then
		return CFrame.Angles(math.rad(20), math.rad(75), 0)
	end
	return CFrame.Angles(math.rad(-30), math.rad(10), 0)
end

-- Enemy cosmetics: highlight for telegraph/stagger/hit, and a health bar.
local enemyViews: { [Model]: { highlight: Highlight, fill: Frame } } = {}
local function enemyView(model: Model)
	local view = enemyViews[model]
	if view then return view end
	local highlight = Instance.new("Highlight")
	highlight.FillTransparency = 1
	highlight.OutlineTransparency = 1
	highlight.Parent = model
	local board = Instance.new("BillboardGui")
	board.Size = UDim2.fromOffset(120, 8)
	board.StudsOffset = Vector3.new(0, 3.5, 0)
	board.AlwaysOnTop = true
	board.Adornee = model:FindFirstChild("HumanoidRootPart")
	board.Parent = model
	local back = Instance.new("Frame")
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = Color3.fromRGB(20, 20, 22)
	back.BorderSizePixel = 0
	back.Parent = board
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Color3.fromRGB(170, 30, 30)
	fill.BorderSizePixel = 0
	fill.Parent = back
	view = { highlight = highlight, fill = fill }
	enemyViews[model] = view
	return view
end

-- Lock-on marker.
local marker = Instance.new("BillboardGui")
marker.Size = UDim2.fromOffset(14, 14)
marker.AlwaysOnTop = true
marker.Enabled = false
marker.Parent = player.PlayerGui -- BillboardGuis don't render inside a ScreenGui
local dot = Instance.new("Frame")
dot.Size = UDim2.fromScale(1, 1)
dot.BackgroundColor3 = Color3.fromRGB(240, 240, 240)
dot.Parent = marker
Instance.new("UICorner", dot).CornerRadius = UDim.new(1, 0)

-- Touch buttons, shown only when the player is mainly on touch. Each one presses its action's
-- Scriptable "Touch" binding, so the simulation sees it exactly like a key.
local UserInputService = game:GetService("UserInputService")
local touchFrame = Instance.new("Frame")
touchFrame.Name = "TouchButtons"
touchFrame.Size = UDim2.fromScale(1, 1)
touchFrame.BackgroundTransparency = 1
touchFrame.Parent = gui

local function updateTouchVisible()
	touchFrame.Visible = UserInputService.PreferredInput == Enum.PreferredInput.Touch
end
updateTouchVisible()
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(updateTouchVisible)

-- Offsets are from the bottom-right corner, laid out to clear Roblox's own jump button.
local function touchButton(actionName: string, label: string, size: number, right: number, bottom: number)
	local button = Instance.new("TextButton")
	button.Name = actionName
	button.AnchorPoint = Vector2.new(1, 1)
	button.Position = UDim2.new(1, right, 1, bottom)
	button.Size = UDim2.fromOffset(size, size)
	button.BackgroundColor3 = Color3.fromRGB(25, 25, 28)
	button.BackgroundTransparency = 0.35
	button.TextColor3 = Color3.fromRGB(230, 230, 230)
	button.Font = Enum.Font.GothamBold
	button.TextSize = 14
	button.Text = label
	button.AutoButtonColor = true
	Instance.new("UICorner", button).CornerRadius = UDim.new(1, 0)
	button.Parent = touchFrame

	task.spawn(function()
		local binding = player:WaitForChild("GameplayContext"):WaitForChild(actionName):WaitForChild("Touch") :: InputBinding
		local function isPress(input: InputObject): boolean
			return input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1
		end
		button.InputBegan:Connect(function(input)
			if isPress(input) then binding:Fire(true) end
		end)
		button.InputEnded:Connect(function(input)
			if isPress(input) then binding:Fire(false) end
		end)
	end)
end
touchButton("AttackAction", "ATTACK", 90, -200, -40)
touchButton("DodgeAction", "DODGE", 70, -210, -145)
touchButton("BlockAction", "BLOCK", 70, -305, -50)
touchButton("LockOnAction", "LOCK", 56, -70, -190)

RunService.RenderStepped:Connect(function(dt)
	local now = time()

	-- Drop swords whose character left the world (a removed character doesn't always fire Destroying here).
	for character, sword in swords do
		if character.Parent == nil then
			sword:Destroy()
			swords[character] = nil
		end
	end

	-- Swords and player flashes for every character.
	for _, other in Players:GetPlayers() do
		local character = other.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if character == nil or root == nil then continue end
		local sword = swordFor(character)
		sword.CFrame = root.CFrame * CFrame.new(0.9, 0.6, -0.6) * swordPose(root, now) * CFrame.new(0, 0, -2.1)
		local parried = now - (root:GetAttribute("ParryAt") or -10) < 0.25
		sword.Color = if parried then Color3.fromRGB(255, 210, 90) else Color3.fromRGB(200, 205, 215)
		sword.Material = if parried then Enum.Material.Neon else Enum.Material.Metal
	end

	-- Enemies.
	local folder = workspace:FindFirstChild("Enemies")
	if folder then
		for _, model in folder:GetChildren() do
			local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root == nil or not model:IsA("Model") then continue end
			local view = enemyView(model)
			local phase = root:GetAttribute("EPhase")
			local justHit = now - (root:GetAttribute("LastHitAt") or -10) < 0.12
			local h = view.highlight
			if phase == "dead" then
				h.FillColor, h.FillTransparency, h.OutlineTransparency = Color3.new(0, 0, 0), 0.2, 1
			elseif justHit then
				h.FillColor, h.FillTransparency, h.OutlineTransparency = Color3.new(1, 1, 1), 0.3, 1
			elseif phase == "windup" then
				h.OutlineColor, h.FillColor, h.FillTransparency, h.OutlineTransparency =
					Color3.fromRGB(255, 60, 40), Color3.fromRGB(255, 60, 40), 0.75, 0
			elseif phase == "stagger" then
				h.OutlineColor, h.FillTransparency, h.OutlineTransparency = Color3.fromRGB(255, 210, 90), 1, 0
			else
				h.FillTransparency, h.OutlineTransparency = 1, 1
			end
			view.fill.Size = UDim2.fromScale(math.clamp((root:GetAttribute("Health") or 0) / Combat.ENEMY_HEALTH, 0, 1), 1)
		end
	end

	-- HUD and camera for the local player.
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root == nil then return end
	healthFill.Size = UDim2.fromScale(math.clamp((root:GetAttribute("Health") or 0) / Combat.MAX_HEALTH, 0, 1), 1)
	staminaFill.Size = UDim2.fromScale(math.clamp((root:GetAttribute("Stamina") or 0) / Combat.MAX_STAMINA, 0, 1), 1)
	local winded = now < (root:GetAttribute("WindedUntil") or 0)
	staminaFill.BackgroundColor3 = if winded then Color3.fromRGB(150, 120, 40) else Color3.fromRGB(60, 150, 70)

	local lockName = root:GetAttribute("LockTarget")
	local model = folder and type(lockName) == "string" and lockName ~= "" and folder:FindFirstChild(lockName)
	local target = model and model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if target then
		marker.Adornee = target
		marker.Enabled = true
		camera.CameraType = Enum.CameraType.Scriptable
		local toTarget = Vector3.new(target.Position.X - root.Position.X, 0, target.Position.Z - root.Position.Z)
		if toTarget.Magnitude < 0.1 then toTarget = root.CFrame.LookVector end
		local right = toTarget.Unit:Cross(Vector3.yAxis)
		local eye = root.Position - toTarget.Unit * 11 + right * 2.5 + Vector3.new(0, 4.5, 0) -- over the right shoulder
		local goal = CFrame.lookAt(eye, target.Position:Lerp(root.Position, 0.35))
		camera.CFrame = camera.CFrame:Lerp(goal, math.min(1, dt * 10))
	else
		marker.Enabled = false
		if camera.CameraType == Enum.CameraType.Scriptable then
			camera.CameraType = Enum.CameraType.Custom
		end
	end
end)

return {}

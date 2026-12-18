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
local flaskLabel = Instance.new("TextLabel")
flaskLabel.Position = UDim2.fromOffset(24, 60)
flaskLabel.Size = UDim2.fromOffset(200, 22)
flaskLabel.BackgroundTransparency = 1
flaskLabel.TextXAlignment = Enum.TextXAlignment.Left
flaskLabel.Font = Enum.Font.GothamBold
flaskLabel.TextSize = 16
flaskLabel.TextColor3 = Color3.fromRGB(230, 190, 110)
flaskLabel.TextStrokeTransparency = 0.5
flaskLabel.Parent = gui

-- Centre-screen message, shown when resting at a shrine.
local toast = Instance.new("TextLabel")
toast.AnchorPoint = Vector2.new(0.5, 0.5)
toast.Position = UDim2.fromScale(0.5, 0.35)
toast.Size = UDim2.fromOffset(500, 50)
toast.BackgroundTransparency = 1
toast.Font = Enum.Font.Antique
toast.TextSize = 36
toast.TextColor3 = Color3.fromRGB(235, 200, 130)
toast.TextStrokeTransparency = 0.4
toast.TextTransparency = 1
toast.Text = "Rested"
toast.Parent = gui
local toastAt = -10

-- Valor and level, top right, with a "+40" that fades out when Valor goes up.
local function cornerLabel(y: number, size: number): TextLabel
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(1, 0)
	label.Position = UDim2.new(1, -24, 0, y)
	label.Size = UDim2.fromOffset(240, size + 4)
	label.BackgroundTransparency = 1
	label.TextXAlignment = Enum.TextXAlignment.Right
	label.Font = Enum.Font.Antique
	label.TextSize = size
	label.TextColor3 = Color3.fromRGB(235, 200, 110)
	label.TextStrokeTransparency = 0.5
	label.Parent = gui
	return label
end
local valorLabel = cornerLabel(20, 26)
local levelLabel = cornerLabel(48, 18)
local gainLabel = cornerLabel(70, 22)
gainLabel.TextTransparency = 1
local shownValor = player:GetAttribute("Valor") or 0
local function updateValor()
	local valor = player:GetAttribute("Valor") or 0
	valorLabel.Text = "Valor " .. valor
	levelLabel.Text = "Level " .. (player:GetAttribute("Level") or 10)
	if valor > shownValor then
		gainLabel.Text = "+" .. (valor - shownValor)
		gainLabel.TextTransparency = 0
		gainLabel.Position = UDim2.new(1, -24, 0, 70)
		game:GetService("TweenService"):Create(gainLabel, TweenInfo.new(1.5), { TextTransparency = 1, Position = UDim2.new(1, -24, 0, 58) }):Play()
	end
	shownValor = valor
end
updateValor()
player:GetAttributeChangedSignal("Valor"):Connect(updateValor)
player:GetAttributeChangedSignal("Level"):Connect(updateValor)

-- Hit feedback: a spark burst in the world, and a camera shake added after the camera updates.
local function sparks(position: Vector3, color: Color3, count: number)
	local part = Instance.new("Part")
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
	part.Transparency = 1
	part.Size = Vector3.one * 0.2
	part.Position = position
	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(color)
	emitter.LightEmission = 1
	emitter.Size = NumberSequence.new(0.25, 0)
	emitter.Speed = NumberRange.new(14, 26)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Lifetime = NumberRange.new(0.15, 0.35)
	emitter.Drag = 6
	emitter.Enabled = false
	emitter.Parent = part
	part.Parent = workspace
	emitter:Emit(count)
	game:GetService("Debris"):AddItem(part, 1)
end

local shakeUntil, shakeStrength = 0, 0
local function shake(strength: number, duration: number)
	if strength >= shakeStrength or time() > shakeUntil then
		shakeStrength, shakeUntil = strength, time() + duration
	end
end
RunService:BindToRenderStep("CombatShake", Enum.RenderPriority.Camera.Value + 1, function()
	local left = shakeUntil - time()
	if left <= 0 then return end
	local a = shakeStrength * math.min(1, left * 6)
	camera.CFrame *= CFrame.Angles(math.rad((math.random() - 0.5) * a), math.rad((math.random() - 0.5) * a), 0)
end)

-- Last values seen, to spot new hits, parries and blows taken.
local lastSeen: { [Instance]: { [string]: number } } = {}
local function changed(inst: Instance, attr: string): boolean
	local seen = lastSeen[inst]
	if seen == nil then
		seen = {}
		lastSeen[inst] = seen
	end
	local value = inst:GetAttribute(attr)
	if type(value) ~= "number" then
		seen[attr] = -math.huge -- unset so far: the first value counts as a change
		return false
	end
	local before = seen[attr]
	seen[attr] = value
	return before ~= nil and value > before
end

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
	local kind = root:GetAttribute("AtkKind") or "light"
	local atkTime, hitAt = Combat.attackTiming(kind)
	if atkT < atkTime and kind == "heavy" then
		local up = math.clamp(atkT / Combat.HEAVY_CHARGE_FROM, 0, 1) -- raise, then hold while charging
		local down = math.clamp((atkT - Combat.HEAVY_CHARGE_FROM) / (hitAt - Combat.HEAVY_CHARGE_FROM), 0, 1)
		return CFrame.Angles(math.rad(-30 + 130 * up - 165 * down ^ 2), 0, 0)
	elseif atkT < atkTime and kind == "riposte" then
		local p = math.clamp(atkT / hitAt, 0, 1)
		return CFrame.new(0, 0, 1.8 - 3.6 * p ^ 3) * CFrame.Angles(math.rad(-5), math.rad(-8), 0) -- draw back, then thrust
	elseif atkT < atkTime then
		local p = math.clamp((atkT - 0.06) / (hitAt + 0.06), 0, 1)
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
	board.Enabled = model.HumanoidRootPart:GetAttribute("Kind") ~= "beast" -- beasts get the boss bar (HoundView)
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
touchButton("HeavyAction", "HEAVY", 70, -305, -145)
touchButton("HealAction", "HEAL", 56, -20, -250)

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
		if changed(root, "ParryAt") then
			sparks(sword.Position, Color3.fromRGB(255, 215, 100), 30)
			if other == player then shake(1.5, 0.2) end
		end
		if changed(root, "HitAt") and other == player then
			shake(3, 0.3)
		end
		sword.CFrame = root.CFrame * CFrame.new(0.9, 0.6, -0.6) * swordPose(root, now) * CFrame.new(0, 0, -2.1)
		local parried = now - (root:GetAttribute("ParryAt") or -10) < 0.25
		local charge = if root:GetAttribute("AtkKind") == "heavy" then root:GetAttribute("AtkCharge") or 0 else 0
		sword.Color = if parried then Color3.fromRGB(255, 210, 90)
			else Color3.fromRGB(200, 205, 215):Lerp(Color3.fromRGB(255, 120, 40), charge)
		sword.Material = if parried or charge > 0.05 then Enum.Material.Neon else Enum.Material.Metal
	end

	-- Enemies.
	local folder = workspace:FindFirstChild("Enemies")
	if folder then
		for _, model in folder:GetChildren() do
			local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root == nil or not model:IsA("Model") then continue end
			local view = enemyView(model)
			if changed(root, "LastHitAt") then
				sparks(root.Position + Vector3.new(0, 1, 0), Color3.fromRGB(255, 200, 140), 18)
				local me = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if me and (me.Position - root.Position).Magnitude < 10 then shake(1.2, 0.15) end
			end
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
			view.fill.Size = UDim2.fromScale(math.clamp((root:GetAttribute("Health") or 0) / (root:GetAttribute("MaxHealth") or Combat.ENEMY_HEALTH), 0, 1), 1)
		end
	end

	-- HUD and camera for the local player.
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root == nil then return end
	healthFill.Size = UDim2.fromScale(math.clamp((root:GetAttribute("Health") or 0) / (root:GetAttribute("MaxHealth") or Combat.MAX_HEALTH), 0, 1), 1)
	staminaFill.Size = UDim2.fromScale(math.clamp((root:GetAttribute("Stamina") or 0) / (root:GetAttribute("MaxStamina") or Combat.MAX_STAMINA), 0, 1), 1)
	local winded = now < (root:GetAttribute("WindedUntil") or 0)
	flaskLabel.Text = "Flask x" .. (root:GetAttribute("FlaskCharges") or 3)
	if changed(root, "RestedAt") then toastAt = now end
	toast.TextTransparency = math.clamp((now - toastAt - 1.5) / 1, 0, 1)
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

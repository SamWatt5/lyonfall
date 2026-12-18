-- Progression: Valor (XP and currency), stats and levels, Fallen Banners on death, level up at shrines.
-- Runs OUTSIDE the simulation: watches attributes the simulation writes and writes root attributes
-- (MaxHealth, MaxStamina, DamageMult) that Combat reads; prediction corrects the client.
-- Player attributes Valor, Level, LevelCost, Heart, Breath, Might are for the client UI.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local Net = require(game:GetService("ReplicatedStorage").Shared.Net)

local STATS = { "Heart", "Breath", "Might" }
local START_STAT, MAX_STAT = 10, 99
local KILL_VALOR, BEAST_VALOR, KILL_RANGE = 40, 2000, 60
local SHRINE_RANGE = 12

local openLevelUp = Net.get("OpenLevelUp")
local levelUpRemote = Net.get("LevelUp")

local okStore, store = pcall(DataStoreService.GetDataStore, DataStoreService, "Progression")
if not okStore then store = nil end -- Studio without API access: play on, nothing persists

-- Valor to go from level L to L+1: the souls-like cubic curve, never below 200.
local function cost(level: number): number
	return math.max(200, math.floor(0.02 * level ^ 3 + 3.06 * level ^ 2 + 105.6 * level - 895))
end
assert(cost(1) == 200 and cost(10) == 487 and cost(12) == 847, "level cost curve changed")

local data: { [Player]: { valor: number, stats: { [string]: number }, loaded: boolean } } = {}
local banners: { [Player]: { model: Model, valor: number } } = {}

local function level(d): number
	return d.stats.Heart + d.stats.Breath + d.stats.Might - 20
end

local function livingRoot(player: Player): BasePart?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return if root and (root:GetAttribute("Health") or 1) > 0 then root else nil
end

-- Push stats to the character. refill: a fresh spawn starts at the new maximums.
local function apply(player: Player, refill: boolean)
	local d = data[player]
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if d == nil or root == nil then return end
	local maxHealth = 100 + (d.stats.Heart - 10) * 8
	local maxStamina = 100 + (d.stats.Breath - 10) * 4
	root:SetAttribute("MaxHealth", maxHealth)
	root:SetAttribute("MaxStamina", maxStamina)
	root:SetAttribute("DamageMult", 1 + (d.stats.Might - 10) * 0.03)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then humanoid.MaxHealth = maxHealth end
	if refill then
		root:SetAttribute("Health", maxHealth)
		root:SetAttribute("Stamina", maxStamina)
	end
end

local function sync(player: Player)
	local d = data[player]
	player:SetAttribute("Valor", d.valor)
	player:SetAttribute("Level", level(d))
	player:SetAttribute("LevelCost", cost(level(d)))
	for _, stat in STATS do player:SetAttribute(stat, d.stats[stat]) end
end

local function retry(fn: () -> any): (boolean, any)
	for attempt = 1, 3 do
		local ok, result = pcall(fn)
		if ok then return true, result end
		warn("[Progression] DataStore: " .. tostring(result))
		if attempt < 3 then task.wait(attempt) end
	end
	return false, nil
end

local function save(player: Player)
	local d = data[player]
	-- never overwrite saved progress with defaults after a failed load
	if store == nil or d == nil or not d.loaded then return end
	-- leaving is not dying: an unrecovered banner's Valor goes home with you
	local valor = d.valor + (if banners[player] then banners[player].valor else 0)
	local payload = { valor = valor, stats = d.stats, shrine = player:GetAttribute("Shrine") }
	retry(function() store:SetAsync("player_" .. player.UserId, payload) end)
end

local function addValor(player: Player, amount: number)
	local d = data[player]
	if d == nil then return end
	d.valor += amount
	sync(player)
end

-- Fallen Banner: all unspent Valor stays where you fell. Only the owner can take it back.
local bannerFolder = Instance.new("Folder")
bannerFolder.Name = "FallenBanners"
bannerFolder.Parent = workspace

local function clearBanner(player: Player)
	local banner = banners[player]
	if banner then banner.model:Destroy() end
	banners[player] = nil
end

local function dropBanner(player: Player, position: Vector3)
	clearBanner(player) -- dying again before recovering: the old banner and its Valor are gone
	local d = data[player]
	if d == nil or d.valor <= 0 then return end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character :: Instance, workspace:FindFirstChild("Enemies") :: Instance }
	local hit = workspace:Raycast(position, Vector3.new(0, -60, 0), params)
	local ground = if hit then hit.Position else position

	local model = Instance.new("Model")
	model.Name = player.Name
	local pole = Instance.new("Part")
	pole.Name = "Pole"
	pole.Size = Vector3.new(0.3, 7, 0.3)
	pole.CFrame = CFrame.new(ground + Vector3.new(0, 3.5, 0)) * CFrame.Angles(0, 0, math.rad(6))
	pole.Material = Enum.Material.Wood
	pole.Color = Color3.fromRGB(60, 42, 30)
	pole.Parent = model
	local cloth = Instance.new("Part")
	cloth.Name = "Cloth"
	cloth.Size = Vector3.new(2.2, 3, 0.08)
	cloth.CFrame = pole.CFrame * CFrame.new(1.1, 1.8, 0) * CFrame.Angles(0, math.rad(12), math.rad(-4))
	cloth.Material = Enum.Material.Fabric
	cloth.Color = Color3.fromRGB(105, 25, 20)
	cloth.Parent = model
	for _, part in { pole, cloth } do
		part.Anchored, part.CanCollide, part.CanTouch = true, false, false
	end
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 120, 50)
	light.Brightness = 0.6
	light.Range = 8
	light.Parent = cloth

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Recover Valor"
	prompt.ObjectText = player.Name .. "'s Fallen Banner"
	prompt.KeyboardKeyCode = Enum.KeyCode.F -- E blocks, ButtonX heals
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonY
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt.Parent = pole
	-- shortcut: everyone sees the prompt but only the owner can use it, hide it client-side if that confuses testers.
	prompt.Triggered:Connect(function(who)
		local banner = banners[player]
		if who ~= player or banner == nil or banner.model ~= model or livingRoot(player) == nil then return end
		clearBanner(player)
		addValor(player, banner.valor)
	end)

	model.Parent = bannerFolder
	banners[player] = { model = model, valor = d.valor }
	d.valor = 0
	sync(player)
end

local function onCharacter(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	local root = character:WaitForChild("HumanoidRootPart") :: BasePart
	apply(player, true)
	humanoid.Died:Once(function()
		dropBanner(player, root.Position)
	end)
end

local function onPlayer(player: Player)
	local d = { valor = 0, stats = { Heart = START_STAT, Breath = START_STAT, Might = START_STAT }, loaded = false }
	data[player] = d
	sync(player)
	player.CharacterAdded:Connect(function(character) onCharacter(player, character) end)
	if player.Character then task.spawn(onCharacter, player, player.Character) end

	if store == nil then return end
	local ok, saved = retry(function() return store:GetAsync("player_" .. player.UserId) end)
	if not ok or data[player] ~= d then return end -- load failed (or they left): play on, never save
	d.loaded = true
	if type(saved) == "table" then
		d.valor = math.max(0, tonumber(saved.valor) or 0)
		for _, stat in STATS do
			local v = type(saved.stats) == "table" and tonumber(saved.stats[stat])
			d.stats[stat] = math.clamp(math.floor(v or START_STAT), 1, MAX_STAT)
		end
		-- shortcut: a character that spawned before the load finished stays at the default shrine until its next respawn, fine while loads take under a second.
		if type(saved.shrine) == "string" then player:SetAttribute("Shrine", saved.shrine) end
	end
	sync(player)
	apply(player, true)
end

Players.PlayerAdded:Connect(onPlayer)
for _, player in Players:GetPlayers() do task.spawn(onPlayer, player) end
Players.PlayerRemoving:Connect(function(player)
	save(player)
	clearBanner(player)
	data[player] = nil
end)
game:BindToClose(function()
	local pending = 0
	for _, player in Players:GetPlayers() do
		pending += 1
		task.spawn(function() save(player); pending -= 1 end)
	end
	while pending > 0 do task.wait() end
end)

-- Kills: Valor for every living player near an enemy when its Health drops to 0.
-- shortcut: proximity, not damage contribution, upgrade when Hunts need fair shares or leeching shows up.
local function watchEnemy(model: Instance)
	local root = model:WaitForChild("HumanoidRootPart", 5)
	if root == nil then return end
	local last = root:GetAttribute("Health") or 0
	root:GetAttributeChangedSignal("Health"):Connect(function()
		local health = root:GetAttribute("Health") or 0
		if last > 0 and health <= 0 then
			local reward = if root:GetAttribute("Kind") == "beast" then BEAST_VALOR else KILL_VALOR
			for _, player in Players:GetPlayers() do
				local proot = livingRoot(player)
				if proot and (proot.Position - root.Position).Magnitude <= KILL_RANGE then addValor(player, reward) end
			end
		end
		last = health
	end)
end
task.spawn(function()
	local enemies = workspace:WaitForChild("Enemies")
	enemies.ChildAdded:Connect(watchEnemy)
	for _, model in enemies:GetChildren() do task.spawn(watchEnemy, model) end
end)

-- Level up at shrines: a second prompt opens the client panel; the server checks every request.
local shrines = workspace:WaitForChild("Shrines")
for _, shrine in shrines:GetChildren() do
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Level Up"
	prompt.ObjectText = shrine.Name .. " Shrine"
	prompt.KeyboardKeyCode = Enum.KeyCode.G
	prompt.GamepadKeyCode = Enum.KeyCode.DPadUp
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.UIOffset = Vector2.new(0, 80) -- don't sit on top of the Rest prompt
	prompt.Parent = shrine.PrimaryPart or shrine:FindFirstChildWhichIsA("BasePart", true)
	prompt.Triggered:Connect(function(player) openLevelUp:FireClient(player) end)
end

local function nearShrine(root: BasePart): boolean
	for _, shrine in shrines:GetChildren() do
		if (shrine:GetPivot().Position - root.Position).Magnitude <= SHRINE_RANGE then return true end
	end
	return false
end

local lastLevelUp: { [Player]: number } = {}
levelUpRemote.OnServerEvent:Connect(function(player, stat)
	local now = os.clock()
	if now - (lastLevelUp[player] or 0) < 0.2 then return end -- shortcut: naive per-player rate limit, fine for one remote
	lastLevelUp[player] = now
	local d = data[player]
	local root = livingRoot(player)
	if d == nil or root == nil or not table.find(STATS, stat) or not nearShrine(root) then return end
	local price = cost(level(d))
	if d.valor < price or d.stats[stat] >= MAX_STAT then return end
	d.valor -= price
	d.stats[stat] += 1
	sync(player)
	apply(player, false)
end)
Players.PlayerRemoving:Connect(function(player) lastLevelUp[player] = nil end)

return {}

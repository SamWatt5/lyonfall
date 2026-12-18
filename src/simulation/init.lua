-- ReplicatedStorage.Simulation: the ONE entry point for Server Authority gameplay.
-- Started by its Client and Server child Scripts. Mechanics live in the group modules in GROUPS.
-- Structure follows Roblox's Server Authority template.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local CONTEXT_NAME = "GameplayContext"

local GROUPS = {
	require(script.Combat),
	require(script.Beast),
}

local module = {}

-- Runs on the server, outside the simulation: one shared InputContext per player.
local function ensureInputContext(player: Player)
	local context = player:FindFirstChild(CONTEXT_NAME)
	local isNew = context == nil
	if context == nil then
		context = Instance.new("InputContext")
		context.Name = CONTEXT_NAME
	end
	for _, group in GROUPS do
		for _, spec in group.Actions or {} do
			if context:FindFirstChild(spec.Name) == nil then
				local action = Instance.new("InputAction")
				action.Name = spec.Name
				action.Type = spec.Type
				for _, key in spec.Keys do
					local binding = Instance.new("InputBinding")
					binding.KeyCode = key
					binding.Parent = action
				end
				-- Driven by on-screen touch buttons on the client (CombatView) via binding:Fire().
				local touch = Instance.new("InputBinding")
				touch.Name = "Touch"
				touch.Type = Enum.InputBindingType.Scriptable
				touch.Parent = action
				action.Parent = context
			end
		end
	end
	if isNew then
		context.Parent = player
	end
end

local function checkActionNames()
	local seen = {}
	for _, group in GROUPS do
		for _, spec in group.Actions or {} do
			assert(not seen[spec.Name], "Two groups declare the action " .. spec.Name)
			assert(spec.Name ~= "JumpAction", "JumpAction is a built-in action name")
			seen[spec.Name] = true
		end
	end
end

-- Runs on client and server, and again on every resimulation.
function module.Simulate(deltaTime: number)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if character == nil then continue end
		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		local context = player:FindFirstChild(CONTEXT_NAME)
		if root == nil or humanoid == nil or context == nil then continue end
		if RunService:GetPredictionStatus(root) == Enum.PredictionStatus.None then continue end
		for _, group in GROUPS do
			if group.SimulatePlayer then
				group.SimulatePlayer(player, humanoid, root, context, deltaTime)
			end
		end
	end
	for _, group in GROUPS do
		if group.Simulate then
			group.Simulate(deltaTime)
		end
	end
end

function module.Start()
	checkActionNames()
	for _, group in GROUPS do
		if group.Start then
			group.Start()
		end
	end
	if RunService:IsServer() then
		Players.PlayerAdded:Connect(ensureInputContext)
		for _, player in Players:GetPlayers() do
			ensureInputContext(player)
		end
	end
	RunService:BindToSimulation(module.Simulate, Enum.StepFrequency.Hz60) -- combat timing needs 60 Hz
end

return module

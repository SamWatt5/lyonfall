-- Shrines: rest to refill health, stamina and flask, set your respawn point, and reset the camps.
-- Shrine models live in the place under workspace.Shrines; this only adds the prompt and the logic.
-- Runs OUTSIDE the simulation: the server writes the attributes and prediction corrects the client.

local Players = game:GetService("Players")
local Combat = require(game:GetService("ReplicatedStorage").Simulation.Combat)

local DEFAULT_SHRINE = "Lastwatch"

local folder = workspace:WaitForChild("Shrines")

local function shrineCFrame(name: string): CFrame?
	local shrine = folder:FindFirstChild(name)
	-- stand in front of the stone (its -Z side), facing away from it
	return shrine and shrine:GetPivot() * CFrame.new(0, 3, -6) * CFrame.Angles(0, math.pi, 0)
end

local function rest(player: Player, shrine: Model)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root == nil or (root:GetAttribute("Health") or 1) <= 0 then return end
	root:SetAttribute("Health", root:GetAttribute("MaxHealth") or Combat.MAX_HEALTH)
	root:SetAttribute("Stamina", root:GetAttribute("MaxStamina") or Combat.MAX_STAMINA)
	root:SetAttribute("WindedUntil", 0)
	root:SetAttribute("FlaskCharges", Combat.FLASK_CHARGES)
	root:SetAttribute("RestedAt", workspace:GetServerTimeNow()) -- the client shows a toast
	player:SetAttribute("Shrine", shrine.Name)
	Combat.ResetEnemies(shrine:GetPivot().Position, root)
end

for _, shrine in folder:GetChildren() do
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Rest"
	prompt.ObjectText = shrine.Name .. " Shrine"
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonY
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.Parent = shrine.PrimaryPart or shrine:FindFirstChildWhichIsA("BasePart", true)
	prompt.Triggered:Connect(function(player)
		rest(player, shrine)
	end)
end

local function onCharacter(player: Player, character: Model)
	local cf = shrineCFrame(player:GetAttribute("Shrine") or DEFAULT_SHRINE)
	if cf then
		character:WaitForChild("HumanoidRootPart")
		character:PivotTo(cf)
	end
end

local function setupPlayer(player: Player)
	player.CharacterAdded:Connect(function(character) onCharacter(player, character) end)
	if player.Character then onCharacter(player, player.Character) end
end
Players.PlayerAdded:Connect(setupPlayer)
for _, player in Players:GetPlayers() do setupPlayer(player) end

return {}

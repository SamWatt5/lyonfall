-- Level-up panel, opened by the shrine's "Level Up" prompt (server fires OpenLevelUp).
-- Shows Player attributes the server keeps (server/Progression.lua); the server validates every request.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local openLevelUp = remotes:WaitForChild("OpenLevelUp") :: RemoteEvent
local levelUp = remotes:WaitForChild("LevelUp") :: RemoteEvent

local player = Players.LocalPlayer
local GOLD = Color3.fromRGB(235, 200, 110)
local INK = Color3.fromRGB(225, 215, 190)

local gui = Instance.new("ScreenGui")
gui.Name = "LevelUpPanel"
gui.ResetOnSpawn = false
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")

local frame = Instance.new("Frame")
frame.AnchorPoint = Vector2.new(0.5, 0.5)
frame.Position = UDim2.fromScale(0.5, 0.5)
frame.Size = UDim2.fromOffset(340, 300)
frame.BackgroundColor3 = Color3.fromRGB(38, 31, 24)
frame.BackgroundTransparency = 0.05
frame.Parent = gui
Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 6)
local stroke = Instance.new("UIStroke", frame)
stroke.Color = Color3.fromRGB(140, 110, 60)
stroke.Thickness = 2

local function label(text: string, y: number, size: number, color: Color3): TextLabel
	local l = Instance.new("TextLabel")
	l.Position = UDim2.fromOffset(24, y)
	l.Size = UDim2.new(1, -48, 0, size + 6)
	l.BackgroundTransparency = 1
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.Font = Enum.Font.Antique
	l.TextSize = size
	l.TextColor3 = color
	l.Text = text
	l.Parent = frame
	return l
end

local function button(text: string, size: UDim2, position: UDim2): TextButton
	local b = Instance.new("TextButton")
	b.AnchorPoint = Vector2.new(1, 0)
	b.Position = position
	b.Size = size
	b.BackgroundColor3 = Color3.fromRGB(70, 55, 35)
	b.TextColor3 = GOLD
	b.Font = Enum.Font.Antique
	b.TextSize = 22
	b.Text = text
	b.Parent = frame
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 4)
	return b
end

local levelLabel = label("", 16, 30, GOLD)
local valorLabel = label("", 56, 20, INK)
local costLabel = label("", 80, 20, INK)

local rows: { [string]: { value: TextLabel, plus: TextButton } } = {}
for i, stat in { "Heart", "Breath", "Might" } do
	local y = 120 + (i - 1) * 40
	label(stat, y, 22, INK)
	local value = label("", y, 22, INK)
	value.Size = UDim2.fromOffset(60, 28)
	value.Position = UDim2.fromOffset(160, y)
	local plus = button("+", UDim2.fromOffset(40, 30), UDim2.new(1, -24, 0, y - 1))
	plus.Activated:Connect(function()
		if plus.Active then levelUp:FireServer(stat) end
	end)
	rows[stat] = { value = value, plus = plus }
end

local close = button("Close", UDim2.fromOffset(100, 34), UDim2.new(1, -24, 1, -50))
close.Modal = true -- frees a locked mouse while the panel is open
close.Activated:Connect(function() gui.Enabled = false end)

local function refresh()
	local valor = player:GetAttribute("Valor") or 0
	local cost = player:GetAttribute("LevelCost") or math.huge
	levelLabel.Text = "Level " .. (player:GetAttribute("Level") or 10)
	valorLabel.Text = "Valor " .. valor
	costLabel.Text = "Next level costs " .. cost
	for stat, row in rows do
		local v = player:GetAttribute(stat) or 10
		local can = valor >= cost and v < 99
		row.value.Text = tostring(v)
		row.plus.Active = can
		row.plus.AutoButtonColor = can
		row.plus.BackgroundTransparency = if can then 0 else 0.6
		row.plus.TextTransparency = if can then 0 else 0.6
	end
end
refresh()
player.AttributeChanged:Connect(refresh)

openLevelUp.OnClientEvent:Connect(function()
	refresh()
	gui.Enabled = true
end)

return {}

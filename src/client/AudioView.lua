-- Client-only sound. Reads the attributes the simulation writes (like CombatView) and plays
-- Audio API sounds: AudioPlayer -> Wire -> AudioEmitter (3D) or AudioDeviceOutput (2D).

-- Every sound in one place, easy to swap. All Roblox-licensed library audio (Pro Sound Effects / APM), free to use.
local SOUNDS = {
	whoosh = 9120729007, -- Whoosh Heavy Punches 3, arm-swing whoosh, 0.9s (light/riposte swing)
	heavyWhoosh = 107073250463751, -- Whoosh Heavy Low (APM), heavy swing
	hit = 9114635801, -- Grapefruit Impact 22, wet stab thud, 1.0s (blade into flesh)
	parry = 9119072660, -- Shield Clang As Hit Metal Sword 1, 0.8s
	block = 9113502506, -- Body Hits 8, dull wood-panel thud, 1.8s
	roll = 9113469292, -- Body Fall 1, body into sand/dirt, 2.0s
	drink = 9114171960, -- Drinking Cu Gulping 5, gulp/swallow, 1.0s
	hurt = 9120417632, -- Video Game Effects 25, fight vocal getting hit, 0.6s
	death = 9043338951, -- FEAR HIT 10 (APM horror tools), scary hit sting, 8s
	hollowRasp = 9119302136, -- Snake Growl 2, giant hiss/growl, 2.8s (Hollow windup)
	houndGrowl = 9120790555, -- Wolf Snarl 1, whiplash snarls, 2.0s
	houndBite = 9116312246, -- Lion Snarl 15, sped up, 1.5s (bite snap)
	houndLand = 9113470178, -- Body Fall Heavy 3, heavy slappy thud, 2.2s (lunge landing)
	houndHowl = 9120790553, -- Wolf Howl Two Versions 2, single close howl, 5.2s
	rest = 9120117080, -- Tonal Ring Bys Glowing Hum Hovering 4, glowing ring + slow whoosh, 4.4s
	fire = 9112780193, -- Fireplace Constant Burning Flame 1, crackly loop, 36s
	wind = 9114057104, -- Desert Wind Whistley Light Gusts 1, 37s loop
	river = 9120550536, -- Waterfall Cu Stream Above 1, rushing stream, 46s loop
}

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Debris = game:GetService("Debris")

local Combat = require(ReplicatedStorage:WaitForChild("Simulation"):WaitForChild("Combat"))
local _, HEAVY_HIT_AT = Combat.attackTiming("heavy")

local player = Players.LocalPlayer

local function asset(id: number): string
	return "rbxassetid://" .. id
end

task.spawn(function()
	local list = {}
	for _, id in SOUNDS do
		local p = Instance.new("AudioPlayer")
		p.Asset = asset(id)
		table.insert(list, p) -- instances, not strings: a bare id string preloads as an image
	end
	game:GetService("ContentProvider"):PreloadAsync(list) -- so the first swing isn't silent while loading
end)

local function wire(source: Instance, target: Instance)
	local w = Instance.new("Wire")
	w.SourceInstance, w.TargetInstance = source, target
	w.Parent = source -- dies with a one-shot's player
end

local function emitter(parent: Instance, curve: { [number]: number }): AudioEmitter
	local e = Instance.new("AudioEmitter")
	e:SetDistanceAttenuation(curve)
	e.Parent = parent
	return e
end

-- 3D hearing: the place has SoundService.DefaultListenerLocation = Camera, so the engine makes the
-- camera's AudioListener (and its output) itself. Keep that setting; this file adds no listener.
-- 2D sounds go to our own device output.
local output = Instance.new("AudioDeviceOutput")
output.Parent = SoundService

local ONE_SHOT_CURVE = { [0] = 1, [15] = 0.6, [120] = 0 }

-- A one-shot: 3D at `at` (a part or attachment), or 2D when `at` is nil.
local function play(id: number, at: Instance?, volume: number?)
	local p = Instance.new("AudioPlayer")
	p.Asset = asset(id)
	p.Volume = volume or 1
	local target: Instance = output
	if at then
		target = emitter(at, ONE_SHOT_CURVE)
		Debris:AddItem(target, 10)
	end
	wire(p, target)
	p.Parent = at or SoundService
	p:Play()
	Debris:AddItem(p, 10)
end

-- A looping player; many emitters can be wired to one.
local function loop(id: number, volume: number): AudioPlayer
	local p = Instance.new("AudioPlayer")
	p.Asset = asset(id)
	p.Volume = volume
	p.Looping = true
	p.Parent = SoundService
	p:Play()
	return p
end

-- Ambience: wind everywhere (2D), fire at shrines and keep torches, the river along its course.
wire(loop(SOUNDS.wind, 0.25), output)

local fire = loop(SOUNDS.fire, 0.8)
local FIRE_CURVE = { [0] = 1, [8] = 0.6, [40] = 0 }
local function addFire(inst: Instance)
	if inst:IsA("BasePart") and (inst.Name == "Embers" or inst.Name == "TorchFlame") then
		wire(fire, emitter(inst, FIRE_CURVE))
	end
end
for _, name in { "Shrines", "LastwatchKeep" } do
	task.spawn(function()
		local folder = workspace:WaitForChild(name)
		for _, inst in folder:GetDescendants() do addFire(inst) end
		folder.DescendantAdded:Connect(addFire) -- streamed-in parts
	end)
end

-- shortcut: river path copied from the terrain generator's formula, update here if the river moves.
local river = loop(SOUNDS.river, 0.6)
local RIVER_CURVE = { [0] = 1, [25] = 0.6, [90] = 0 }
for z = -700, 90, 60 do
	local spot = Instance.new("Attachment")
	spot.Name = "RiverAudio"
	spot.Position = Vector3.new(130 + 70 * math.sin(z / 95) + 25 * math.sin(z / 37), 1, z)
	spot.Parent = workspace.Terrain -- attachments in Terrain sit at world positions
	wire(river, emitter(spot, RIVER_CURVE))
end

-- Last values seen, to spot new swings, hits and parries (same helper as CombatView).
local lastSeen: { [Instance]: { [string]: number } } = setmetatable({}, { __mode = "k" }) :: any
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

local weak = { __mode = "k" }
local stamina: { [BasePart]: number } = setmetatable({}, weak) :: any
local alive: { [BasePart]: boolean } = setmetatable({}, weak) :: any
local heavyPending: { [BasePart]: boolean } = setmetatable({}, weak) :: any
local phases: { [BasePart]: string } = setmetatable({}, weak) :: any
local nextGrowl: { [BasePart]: number } = setmetatable({}, weak) :: any
local heads: { [BasePart]: Attachment } = setmetatable({}, weak) :: any

local function headOf(root: BasePart): Attachment
	local head = heads[root]
	if head == nil then
		head = Instance.new("Attachment")
		head.Name = "HeadAudio"
		head.Position = Vector3.new(0, 0, -11) -- the jaws, HEAD_FORWARD ahead of the root
		head.Parent = root
		heads[root] = head
	end
	return head
end

RunService.Heartbeat:Connect(function()
	local now = time()

	-- Every player's character, so co-op partners are heard too.
	for _, other in Players:GetPlayers() do
		local root = other.Character and other.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root == nil then continue end
		local kind = root:GetAttribute("AtkKind")
		-- Holding a heavy also pushes AtkStart up each frame; a new swing starts with zero charge.
		if changed(root, "AtkStart") and (root:GetAttribute("AtkCharge") or 0) == 0 then
			if kind == "heavy" then heavyPending[root] = true else play(SOUNDS.whoosh, root, 0.8) end
		end
		-- The heavy whooshes as the blade comes down, after any charge is released.
		local atkT = now - (root:GetAttribute("AtkStart") or -10)
		if heavyPending[root] and (kind ~= "heavy" or atkT > 2) then
			heavyPending[root] = nil -- interrupted
		elseif heavyPending[root] and atkT >= HEAVY_HIT_AT - 0.2 then
			heavyPending[root] = nil
			play(SOUNDS.heavyWhoosh, root)
		end
		if changed(root, "RollUntil") then play(SOUNDS.roll, root, 0.7) end
		if changed(root, "FlaskStart") then play(SOUNDS.drink, root) end
		if changed(root, "ParryAt") then play(SOUNDS.parry, root) end
		if changed(root, "HitAt") then
			play(SOUNDS.hit, root)
			play(SOUNDS.hurt, root, 0.7)
		end
		if changed(root, "RestedAt") then play(SOUNDS.rest, root) end
		local st = root:GetAttribute("Stamina") or 0
		if root:GetAttribute("Blocking") == true and stamina[root] and st < stamina[root] then
			play(SOUNDS.block, root)
		end
		stamina[root] = st
		local living = (root:GetAttribute("Health") or 1) > 0
		if alive[root] and not living then play(SOUNDS.death, root) end
		alive[root] = living
	end

	if changed(player, "Level") then play(SOUNDS.rest, nil, 0.6) end -- level up (ProgressionView's attribute)

	-- Enemies.
	local folder = workspace:FindFirstChild("Enemies")
	if folder == nil then return end
	local me = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	for _, model in folder:GetChildren() do
		local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root == nil then continue end
		if changed(root, "LastHitAt") then play(SOUNDS.hit, root) end
		local phase = root:GetAttribute("EPhase")
		local before = phases[root]
		phases[root] = phase
		local beast = root:GetAttribute("Kind") == "beast"
		if before ~= nil and phase ~= before then
			if phase == "windup" then
				play(SOUNDS.hollowRasp, root)
			elseif beast and phase == "bite" then
				play(SOUNDS.houndBite, headOf(root))
			elseif beast and phase == "lunge" then
				play(SOUNDS.houndGrowl, headOf(root))
				task.delay(0.6, function()
					if root.Parent then play(SOUNDS.houndLand, root, 1.2) end
				end)
			elseif beast and phase == "howl" then
				play(SOUNDS.houndHowl, headOf(root), 1.2)
			end
		end
		-- A running hound growls every few seconds when it's near.
		if beast and root:GetAttribute("Anim") == "run" and me and (me.Position - root.Position).Magnitude < 50
			and now >= (nextGrowl[root] or 0) then
			nextGrowl[root] = now + 5
			play(SOUNDS.houndGrowl, headOf(root), 0.8)
		end
	end
end)

return {}

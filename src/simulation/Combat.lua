-- Combat group (slice 1): stamina, light attack combo, dodge roll, block/parry, lock-on,
-- and the "Hollow" test enemy.
-- Everything in SimulatePlayer/Simulate runs INSIDE the simulation on both sides:
-- changing state lives in attributes, time comes from time(), no yields/Health writes/Destroy.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local NONE = Enum.PredictionStatus.None

-- Player tuning
local MAX_HEALTH = 100
local MAX_STAMINA = 100
local STAMINA_REGEN = 35 -- per second
local REGEN_DELAY = 0.6 -- pause after spending stamina
local BLOCK_REGEN_MULT = 0.3
local WINDED_TIME = 1.2
local HITSTUN = 0.4
local WALK, BLOCK_WALK, ATTACK_WALK, WINDED_WALK, STUN_WALK = 14, 7, 3, 8, 4
local TURN_RATE = 12 -- radians per second

local ATTACK_COST = 18
local ATTACK_TIME = 0.6 -- whole swing, wind-up to recovery
local ATTACK_HIT_AT = 0.22 -- the moment the blade connects
local ATTACK_CANCEL_AT = 0.3 -- a dodge may cancel only the second half of a swing
local ATTACK_CHAIN_AT = 0.3 -- pressing again after this queues the next combo hit
local ATTACK_RANGE = 5.5
local ATTACK_DAMAGE = { 20, 20, 32 }
local ATTACK_POISE = { 18, 18, 30 }

local ROLL_COST = 22
local ROLL_TIME = 0.45
local ROLL_IFRAMES = 0.3
local ROLL_SPEED = 30

local BLOCK_STAMINA_PER_HIT = 25
local BLOCK_DAMAGE_TAKEN = 0.1
local PARRY_WINDOW = 0.25 -- generous on purpose: it has to survive ping

local LOCK_RANGE = 35

-- Enemy tuning
local ENEMY_HEALTH = 200
local ENEMY_POISE = 50
local ENEMY_AGGRO = 30
local ENEMY_START_RANGE = 7 -- starts a swing when a player is this close
local ENEMY_REACH = 7.5
local ENEMY_WINDUP = 0.9 -- the telegraph
local ENEMY_RECOVER = 0.9
local ENEMY_ATTACK_GAP = 1.2
local ENEMY_DAMAGE = 30
local ENEMY_TURN_RATE = 4
local STAGGER_TIME = 1.5
local PARRY_STAGGER_TIME = 2.5
local RESPAWN_TIME = 4

local group = {}

group.Actions = {
	{ Name = "AttackAction", Type = Enum.InputActionType.Bool, Keys = { Enum.KeyCode.MouseLeftButton, Enum.KeyCode.ButtonR1 } },
	{ Name = "BlockAction", Type = Enum.InputActionType.Bool, Keys = { Enum.KeyCode.MouseRightButton, Enum.KeyCode.ButtonL1 } },
	{ Name = "DodgeAction", Type = Enum.InputActionType.Bool, Keys = { Enum.KeyCode.Space, Enum.KeyCode.ButtonB } },
	{ Name = "LockOnAction", Type = Enum.InputActionType.Bool, Keys = { Enum.KeyCode.Q, Enum.KeyCode.MouseMiddleButton, Enum.KeyCode.ButtonR3 } },
}

local function num(inst: Instance, name: string, default: number): number
	local v = inst:GetAttribute(name)
	return if type(v) == "number" then v else default
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- Turn a root toward a flat direction at a capped rate (rate = math.huge snaps).
local function turnToward(root: BasePart, dir: Vector3, rate: number, dt: number)
	dir = flat(dir)
	if dir.Magnitude < 0.05 then return end
	local look = root.CFrame.LookVector
	local current = math.atan2(-look.X, -look.Z)
	local desired = math.atan2(-dir.X, -dir.Z)
	local delta = (desired - current + math.pi) % (2 * math.pi) - math.pi
	local step = math.clamp(delta, -rate * dt, rate * dt)
	root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, current + step, 0)
end

local function facing(root: BasePart, otherPos: Vector3, minDot: number): boolean
	local to = flat(otherPos - root.Position)
	return to.Magnitude < 0.01 or flat(root.CFrame.LookVector).Unit:Dot(to.Unit) >= minDot
end

local function enemyFolder(): Instance?
	return workspace:FindFirstChild("Enemies")
end

local function enemyRoot(model: Instance): BasePart?
	return model:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function nearestEnemy(pos: Vector3, range: number): BasePart?
	local folder = enemyFolder()
	if folder == nil then return nil end
	local best, bestDist = nil, range
	for _, model in folder:GetChildren() do
		local r = enemyRoot(model)
		if r and num(r, "Health", 0) > 0 then
			local d = (r.Position - pos).Magnitude
			if d <= bestDist then
				best, bestDist = r, d
			end
		end
	end
	return best
end

-- A player's blade connects with an enemy.
local function hitEnemy(r: BasePart, index: number, now: number)
	if RunService:GetPredictionStatus(r) == NONE then return end -- the server applies it
	local health = num(r, "Health", ENEMY_HEALTH) - ATTACK_DAMAGE[index]
	local poise = num(r, "Poise", ENEMY_POISE) - ATTACK_POISE[index]
	r:SetAttribute("LastHitAt", now)
	if health <= 0 then
		health = 0
		r:SetAttribute("EPhase", "dead")
		r:SetAttribute("EPhaseEnd", now + RESPAWN_TIME)
	elseif poise <= 0 then
		poise = ENEMY_POISE
		r:SetAttribute("EPhase", "stagger")
		r:SetAttribute("EPhaseEnd", now + STAGGER_TIME)
	end
	r:SetAttribute("Health", health)
	r:SetAttribute("Poise", poise)
end

-- An enemy's strike reaches a player. Returns "dodged", "parried", "blocked" or "hit".
-- The outcome is computed even for players this client doesn't predict, so the enemy decides
-- the same way on both sides; only predicted players are written to.
local function hitPlayer(proot: BasePart, enemy: BasePart, now: number): string
	local canWrite = RunService:GetPredictionStatus(proot) ~= NONE
	if now < num(proot, "IFrameUntil", 0) then
		return "dodged"
	end
	local health = num(proot, "Health", MAX_HEALTH)
	if proot:GetAttribute("Blocking") == true and facing(proot, enemy.Position, 0.3) then
		if now - num(proot, "BlockStart", -10) <= PARRY_WINDOW then
			if canWrite then proot:SetAttribute("ParryAt", now) end
			return "parried"
		end
		local stamina = num(proot, "Stamina", MAX_STAMINA) - BLOCK_STAMINA_PER_HIT
		local damage = ENEMY_DAMAGE * BLOCK_DAMAGE_TAKEN
		if stamina <= 0 then -- guard broken: winded and the hit lands
			stamina = 0
			damage = ENEMY_DAMAGE
			if canWrite then
				proot:SetAttribute("WindedUntil", now + WINDED_TIME)
				proot:SetAttribute("HitAt", now)
			end
		end
		if canWrite then
			proot:SetAttribute("Stamina", stamina)
			proot:SetAttribute("StaminaRegenAt", now + REGEN_DELAY)
			proot:SetAttribute("Health", math.max(0, health - damage))
		end
		return "blocked"
	end
	if canWrite then
		proot:SetAttribute("Health", math.max(0, health - ENEMY_DAMAGE))
		proot:SetAttribute("HitAt", now)
		proot:SetAttribute("AtkStart", -10) -- getting hit interrupts your swing
		proot:SetAttribute("AtkQueued", false)
	end
	return "hit"
end

function group.SimulatePlayer(player: Player, humanoid: Humanoid, root: BasePart, context: Instance, dt: number)
	local now = time()

	local function held(name: string): boolean
		local action = context:FindFirstChild(name) :: InputAction?
		return action ~= nil and action:GetState() == true
	end
	local function pressed(name: string, isHeld: boolean): boolean
		local was = root:GetAttribute(name .. "Was") == true
		root:SetAttribute(name .. "Was", isHeld)
		return isHeld and not was
	end

	-- 1. Read input and state.
	local attackHeld, blockHeld, dodgeHeld, lockHeld =
		held("AttackAction"), held("BlockAction"), held("DodgeAction"), held("LockOnAction")
	local attackPressed = pressed("Attack", attackHeld)
	local dodgePressed = pressed("Dodge", dodgeHeld)
	local lockPressed = pressed("Lock", lockHeld)
	local blockPressed = pressed("Block", blockHeld)

	local health = num(root, "Health", MAX_HEALTH)
	local stamina = num(root, "Stamina", MAX_STAMINA)
	local regenAt = num(root, "StaminaRegenAt", 0)
	local windedUntil = num(root, "WindedUntil", 0)
	local hitAt = num(root, "HitAt", -10)
	local atkStart = num(root, "AtkStart", -10)
	local atkIndex = num(root, "AtkIndex", 1)
	local atkHit = root:GetAttribute("AtkHit") == true
	local atkQueued = root:GetAttribute("AtkQueued") == true
	local rollUntil = num(root, "RollUntil", 0)
	local iframeUntil = num(root, "IFrameUntil", 0)
	local rollDir = Vector3.new(num(root, "RollDirX", 0), 0, num(root, "RollDirZ", -1))
	local blockStart = num(root, "BlockStart", -10)
	local lockName = root:GetAttribute("LockTarget")
	if type(lockName) ~= "string" then lockName = "" end

	local alive = health > 0
	local stunned = now - hitAt < HITSTUN
	local winded = now < windedUntil
	local rolling = now < rollUntil
	local atkT = now - atkStart
	local attacking = atkT < ATTACK_TIME

	local function spend(cost: number)
		stamina -= cost
		regenAt = now + REGEN_DELAY
		if stamina <= 0 then
			stamina = 0
			windedUntil = now + WINDED_TIME
		end
	end

	-- 2. Lock-on: keep a living target in range, or toggle.
	local folder = enemyFolder()
	local target: BasePart? = nil
	if lockName ~= "" then
		local model = folder and folder:FindFirstChild(lockName)
		local r = model and enemyRoot(model)
		if r and num(r, "Health", 0) > 0 and (r.Position - root.Position).Magnitude <= LOCK_RANGE + 10 then
			target = r
		end
	end
	if lockPressed then
		target = if target then nil else nearestEnemy(root.Position, LOCK_RANGE)
	end
	lockName = if target and target.Parent then target.Parent.Name else ""

	local canAct = alive and not stunned and not winded and stamina > 0

	-- 3. Dodge (can cancel the second half of a swing).
	if dodgePressed and canAct and not rolling and (not attacking or atkT >= ATTACK_CANCEL_AT) then
		local dir = flat(humanoid.MoveDirection)
		if dir.Magnitude < 0.1 then dir = flat(root.CFrame.LookVector) end
		rollDir = dir.Unit
		rollUntil = now + ROLL_TIME
		iframeUntil = now + ROLL_IFRAMES
		atkStart, atkQueued, attacking = -10, false, false
		rolling = true
		spend(ROLL_COST)
	end

	-- 4. Attack: start, queue the next combo hit, or continue a queued one.
	if attackPressed and canAct and not rolling then
		if not attacking then
			atkStart, atkIndex, atkHit, attacking, atkT = now, 1, false, true, 0
			spend(ATTACK_COST)
		elseif atkT >= ATTACK_CHAIN_AT then
			atkQueued = true
		end
	end
	if atkQueued and atkT >= ATTACK_TIME - 0.1 then
		atkQueued = false
		if canAct and not rolling then
			atkStart, atkIndex, atkHit, attacking, atkT = now, atkIndex % 3 + 1, false, true, 0
			spend(ATTACK_COST)
		end
	end
	if attacking and not atkHit and atkT >= ATTACK_HIT_AT then
		atkHit = true
		if folder then
			local look = flat(root.CFrame.LookVector).Unit
			for _, model in folder:GetChildren() do
				local r = enemyRoot(model)
				if r == nil or num(r, "Health", 0) <= 0 then continue end
				local to = flat(r.Position - root.Position)
				if to.Magnitude <= ATTACK_RANGE and (to.Magnitude < 1 or look:Dot(to.Unit) > 0.3) then
					hitEnemy(r, atkIndex, now)
				end
			end
		end
	end

	-- 5. Block. A fresh press opens the parry window.
	local blocking = blockHeld and alive and not stunned and not rolling and not attacking
	if blockPressed then blockStart = now end

	-- 6. Stamina regen.
	if now >= regenAt and not rolling and not attacking then
		stamina = math.min(MAX_STAMINA, stamina + STAMINA_REGEN * dt * (if blocking then BLOCK_REGEN_MULT else 1))
	end

	-- 7. Movement and facing.
	humanoid.WalkSpeed = if not alive or rolling then 0
		elseif attacking then ATTACK_WALK
		elseif stunned then STUN_WALK
		elseif blocking then BLOCK_WALK
		elseif now < windedUntil then WINDED_WALK
		else WALK

	if rolling then
		turnToward(root, rollDir, math.huge, dt)
		local step = rollDir * ROLL_SPEED * dt
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { root.Parent :: Instance }
		if workspace:Raycast(root.Position, rollDir * (step.Magnitude + 1.5), params) == nil then
			root.CFrame += step
		end
	elseif target then
		turnToward(root, target.Position - root.Position, TURN_RATE, dt)
	elseif not attacking and humanoid.MoveDirection.Magnitude > 0.1 then
		turnToward(root, humanoid.MoveDirection, TURN_RATE, dt)
	end

	-- 8. Write every value back.
	root:SetAttribute("Health", health)
	root:SetAttribute("Stamina", stamina)
	root:SetAttribute("StaminaRegenAt", regenAt)
	root:SetAttribute("WindedUntil", windedUntil)
	root:SetAttribute("AtkStart", atkStart)
	root:SetAttribute("AtkIndex", atkIndex)
	root:SetAttribute("AtkHit", atkHit)
	root:SetAttribute("AtkQueued", atkQueued)
	root:SetAttribute("RollUntil", rollUntil)
	root:SetAttribute("IFrameUntil", iframeUntil)
	root:SetAttribute("RollDirX", rollDir.X)
	root:SetAttribute("RollDirZ", rollDir.Z)
	root:SetAttribute("Blocking", blocking)
	root:SetAttribute("BlockStart", blockStart)
	root:SetAttribute("LockTarget", lockName)
end

local function nearestPlayer(pos: Vector3, range: number): (BasePart?, number)
	local best, bestDist = nil, range
	for _, player in Players:GetPlayers() do
		local r = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if r and num(r, "Health", MAX_HEALTH) > 0 then
			local d = (r.Position - pos).Magnitude
			if d <= bestDist then
				best, bestDist = r, d
			end
		end
	end
	return best, bestDist
end

-- The Hollow: stands its ground, telegraphs a heavy swing, can be staggered and parried.
function group.Simulate(dt: number)
	local folder = enemyFolder()
	if folder == nil then return end
	local now = time()
	for _, model in folder:GetChildren() do
		local root = enemyRoot(model)
		if root == nil or RunService:GetPredictionStatus(root) == NONE then continue end

		local phase = root:GetAttribute("EPhase")
		if type(phase) ~= "string" then phase = "idle" end
		local phaseEnd = num(root, "EPhaseEnd", 0)
		local nextAttack = num(root, "ENextAttack", 0)
		local target, dist = nearestPlayer(root.Position, ENEMY_AGGRO)

		if phase == "dead" then
			if now >= phaseEnd then
				root:SetAttribute("Health", ENEMY_HEALTH)
				root:SetAttribute("Poise", ENEMY_POISE)
				phase, nextAttack = "idle", now + 1
			end
		elseif phase == "stagger" then
			if now >= phaseEnd then phase, nextAttack = "idle", now + 0.6 end
		elseif phase == "windup" then
			if target then turnToward(root, target.Position - root.Position, ENEMY_TURN_RATE * 0.5, dt) end
			if now >= phaseEnd then
				phase, phaseEnd = "recover", now + ENEMY_RECOVER
				for _, player in Players:GetPlayers() do
					local proot = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
					if proot == nil or num(proot, "Health", MAX_HEALTH) <= 0 then continue end
					if (proot.Position - root.Position).Magnitude <= ENEMY_REACH and facing(root, proot.Position, 0.4) then
						if hitPlayer(proot, root, now) == "parried" then
							phase, phaseEnd = "stagger", now + PARRY_STAGGER_TIME
						end
					end
				end
			end
		elseif phase == "recover" then
			if now >= phaseEnd then phase, nextAttack = "idle", now + ENEMY_ATTACK_GAP end
		else -- idle
			if target then
				turnToward(root, target.Position - root.Position, ENEMY_TURN_RATE, dt)
				if dist <= ENEMY_START_RANGE and now >= nextAttack then
					phase, phaseEnd = "windup", now + ENEMY_WINDUP
				end
			end
		end

		root:SetAttribute("EPhase", phase)
		root:SetAttribute("EPhaseEnd", phaseEnd)
		root:SetAttribute("ENextAttack", nextAttack)
	end
end

-- One-time setup, OUTSIDE the simulation.
function group.Start()
	if not RunService:IsServer() then return end

	local function setupCharacter(character: Model)
		local humanoid = character:WaitForChild("Humanoid") :: Humanoid
		humanoid.AutoRotate = false -- the simulation turns the character (lock-on, rolls)
		humanoid.UseJumpPower = true
		humanoid.JumpPower = 0 -- Space is dodge; there's no jump in slice 1
		humanoid.MaxHealth = MAX_HEALTH
	end
	local function setupPlayer(player: Player)
		player.CharacterAdded:Connect(setupCharacter)
		if player.Character then setupCharacter(player.Character) end
	end
	Players.PlayerAdded:Connect(setupPlayer)
	for _, player in Players:GetPlayers() do setupPlayer(player) end

	-- The Health attribute is the source of truth; copy it to the Humanoid so death and respawn work.
	RunService.PostSimulation:Connect(function()
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if root == nil or humanoid == nil then continue end
			local health = root:GetAttribute("Health")
			if type(health) == "number" and humanoid.Health ~= health then
				humanoid.Health = health
			end
		end
	end)

	-- Spawn the test enemy. The Hollow's Humanoid health is never touched, so it never truly dies.
	local folder = Instance.new("Folder")
	folder.Name = "Enemies"
	folder.Parent = workspace
	task.spawn(function()
		local model = Players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15)
		model.Name = "Hollow"
		local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then part.Color = Color3.fromRGB(85, 90, 95) end
		end
		local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
		root:SetAttribute("Health", ENEMY_HEALTH)
		root:SetAttribute("Poise", ENEMY_POISE)
		root:SetAttribute("EPhase", "idle")
		root:SetAttribute("EPhaseEnd", 0)
		root:SetAttribute("ENextAttack", 0)
		root:SetAttribute("LastHitAt", -10)
		model:PivotTo(CFrame.new(0, 4, -20) * CFrame.Angles(0, math.pi, 0))
		model.Parent = folder
	end)
end

group.MAX_HEALTH = MAX_HEALTH
group.MAX_STAMINA = MAX_STAMINA
group.ENEMY_HEALTH = ENEMY_HEALTH
group.ATTACK_TIME = ATTACK_TIME
group.ATTACK_HIT_AT = ATTACK_HIT_AT

return group

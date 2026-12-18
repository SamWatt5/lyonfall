-- Combat group: stamina, light combo, charged heavy attack, ripostes, dodge roll, block/parry,
-- lock-on, the healing flask, and Hollow enemy camps.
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
local ATTACK_CHAIN_AT = 0.3 -- pressing again after this queues the next combo hit
local ATTACK_RANGE = 5.5
local ATTACK_DAMAGE = { 20, 20, 32 }
local ATTACK_POISE = { 18, 18, 30 }

local HEAVY_COST = 30
local HEAVY_TIME = 1.1
local HEAVY_HIT_AT = 0.55
local HEAVY_CHARGE_FROM = 0.3 -- holding the button past this point charges the swing
local HEAVY_MAX_CHARGE = 1.0 -- seconds
local HEAVY_DAMAGE, HEAVY_POISE = 40, 45
local HEAVY_CHARGE_BONUS = 0.6 -- +60% damage and poise at full charge

local RIPOSTE_TIME = 1.0
local RIPOSTE_HIT_AT = 0.35
local RIPOSTE_DAMAGE = 70
local RIPOSTE_RANGE = 4.5

local FLASK_CHARGES = 3
local FLASK_TIME = 1.0
local FLASK_HEAL_AT = 0.6 -- getting hit before this wastes the sip
local FLASK_HEAL = 45
local FLASK_WALK = 5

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
local RESPAWN_TIME = 45 -- camps come back after this, once no player is close
local RESPAWN_CLEAR = 40 -- no living player within this many studs of home
local ENEMY_SPEED = 11
local ENEMY_LEASH = 45 -- chasing farther than this from home gives up and walks back

local group = {}

group.Actions = {
	{ Name = "AttackAction", Type = Enum.InputActionType.Bool, Keys = { Enum.KeyCode.MouseLeftButton, Enum.KeyCode.ButtonR1 } },
	{ Name = "BlockAction", Type = Enum.InputActionType.Bool, Keys = { Enum.KeyCode.E, Enum.KeyCode.ButtonL1 } },
	{ Name = "DodgeAction", Type = Enum.InputActionType.Bool, Keys = { Enum.KeyCode.LeftControl, Enum.KeyCode.ButtonB } },
	{ Name = "LockOnAction", Type = Enum.InputActionType.Bool, Keys = { Enum.KeyCode.Q, Enum.KeyCode.MouseMiddleButton, Enum.KeyCode.ButtonR3 } },
	{ Name = "HeavyAction", Type = Enum.InputActionType.Bool, Keys = { Enum.KeyCode.MouseRightButton, Enum.KeyCode.ButtonR2 } },
	{ Name = "HealAction", Type = Enum.InputActionType.Bool, Keys = { Enum.KeyCode.R, Enum.KeyCode.ButtonX } },
}

-- Duration and hit moment for each attack kind.
local function attackTiming(kind: string): (number, number)
	if kind == "heavy" then return HEAVY_TIME, HEAVY_HIT_AT end
	if kind == "riposte" then return RIPOSTE_TIME, RIPOSTE_HIT_AT end
	return ATTACK_TIME, ATTACK_HIT_AT
end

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
local function hitEnemy(r: BasePart, damage: number, poiseDamage: number, now: number)
	if RunService:GetPredictionStatus(r) == NONE then return end -- the server applies it
	local health = num(r, "Health", ENEMY_HEALTH) - damage
	local poise = num(r, "Poise", ENEMY_POISE) - poiseDamage
	r:SetAttribute("LastHitAt", now)
	if health <= 0 then
		health = 0
		r:SetAttribute("EPhase", "dead")
		r:SetAttribute("EPhaseEnd", now + RESPAWN_TIME)
	elseif poise <= 0 and r:GetAttribute("EPhase") ~= "stagger" then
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
local function hitPlayer(proot: BasePart, enemy: BasePart, now: number, damageOverride: number?): string
	local enemyDamage = damageOverride or ENEMY_DAMAGE
	local canWrite = RunService:GetPredictionStatus(proot) ~= NONE
	if now < num(proot, "IFrameUntil", 0) then
		return "dodged"
	end
	local health = num(proot, "Health", num(proot, "MaxHealth", MAX_HEALTH))
	if proot:GetAttribute("Blocking") == true and facing(proot, enemy.Position, 0.3) then
		if now - num(proot, "BlockStart", -10) <= PARRY_WINDOW then
			if canWrite then proot:SetAttribute("ParryAt", now) end
			return "parried"
		end
		local stamina = num(proot, "Stamina", num(proot, "MaxStamina", MAX_STAMINA)) - BLOCK_STAMINA_PER_HIT
		local damage = enemyDamage * BLOCK_DAMAGE_TAKEN
		if stamina <= 0 then -- guard broken: winded and the hit lands
			stamina = 0
			damage = enemyDamage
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
		proot:SetAttribute("Health", math.max(0, health - enemyDamage))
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
	local attackHeld, blockHeld, dodgeHeld, lockHeld, heavyHeld, healHeld =
		held("AttackAction"), held("BlockAction"), held("DodgeAction"), held("LockOnAction"), held("HeavyAction"), held("HealAction")
	local attackPressed = pressed("Attack", attackHeld)
	local dodgePressed = pressed("Dodge", dodgeHeld)
	local lockPressed = pressed("Lock", lockHeld)
	local blockPressed = pressed("Block", blockHeld)
	local heavyPressed = pressed("Heavy", heavyHeld)
	local healPressed = pressed("Heal", healHeld)

	-- Per-player maximums and damage come from stats (server/Progression.lua).
	local maxHealth = num(root, "MaxHealth", MAX_HEALTH)
	local maxStamina = num(root, "MaxStamina", MAX_STAMINA)
	local health = num(root, "Health", maxHealth)
	local stamina = num(root, "Stamina", maxStamina)
	local regenAt = num(root, "StaminaRegenAt", 0)
	local windedUntil = num(root, "WindedUntil", 0)
	local hitAt = num(root, "HitAt", -10)
	local atkStart = num(root, "AtkStart", -10)
	local atkIndex = num(root, "AtkIndex", 1)
	local atkKind = root:GetAttribute("AtkKind")
	if type(atkKind) ~= "string" then atkKind = "light" end
	local atkCharge = num(root, "AtkCharge", 0)
	local atkHit = root:GetAttribute("AtkHit") == true
	local atkQueued = root:GetAttribute("AtkQueued") == true
	local rollUntil = num(root, "RollUntil", 0)
	local iframeUntil = num(root, "IFrameUntil", 0)
	local rollDir = Vector3.new(num(root, "RollDirX", 0), 0, num(root, "RollDirZ", -1))
	local blockStart = num(root, "BlockStart", -10)
	local flaskStart = num(root, "FlaskStart", -10)
	local flaskCharges = num(root, "FlaskCharges", FLASK_CHARGES)
	local flaskHealed = root:GetAttribute("FlaskHealed") ~= false
	local lockName = root:GetAttribute("LockTarget")
	if type(lockName) ~= "string" then lockName = "" end

	local alive = health > 0
	local stunned = now - hitAt < HITSTUN
	local winded = now < windedUntil
	local rolling = now < rollUntil
	local atkT = now - atkStart
	local atkTime, atkHitAt = attackTiming(atkKind)
	local attacking = atkT < atkTime
	if stunned and not flaskHealed then flaskStart = -10 end -- hit mid-sip: the charge is wasted
	local drinking = now - flaskStart < FLASK_TIME

	local function spend(cost: number)
		stamina -= cost
		regenAt = now + REGEN_DELAY
		if stamina <= 0 then
			stamina = 0
			windedUntil = now + WINDED_TIME
		end
	end
	local function startAttack(kind: string, index: number)
		atkKind, atkIndex, atkStart, atkHit, atkCharge, atkQueued = kind, index, now, false, 0, false
		atkT, attacking = 0, true
		atkTime, atkHitAt = attackTiming(kind)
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

	local canAct = alive and not stunned and not winded and not drinking and stamina > 0
	local look = flat(root.CFrame.LookVector).Unit

	-- An enemy in front of us that is staggered and not already being riposted.
	local function riposteTarget(): BasePart?
		if folder == nil then return nil end
		for _, model in folder:GetChildren() do
			local r = enemyRoot(model)
			if r and r:GetAttribute("EPhase") == "stagger" and r:GetAttribute("Riposted") ~= true then
				local to = flat(r.Position - root.Position)
				if to.Magnitude <= RIPOSTE_RANGE + num(r, "Radius", 0) and (to.Magnitude < 1 or look:Dot(to.Unit) > 0.5) then
					return r
				end
			end
		end
		return nil
	end

	-- 3. Dodge: can cancel an attack once its blade has connected.
	if dodgePressed and canAct and not rolling and (not attacking or atkHit) then
		local dir = flat(humanoid.MoveDirection)
		if dir.Magnitude < 0.1 then dir = look end
		rollDir = dir.Unit
		rollUntil = now + ROLL_TIME
		iframeUntil = now + ROLL_IFRAMES
		atkStart, atkQueued, attacking = -10, false, false
		rolling = true
		spend(ROLL_COST)
	end

	-- 4. Attacks.
	if attackPressed and alive and not stunned and not drinking and not rolling and not attacking then
		local victim = riposteTarget()
		if victim then
			-- Riposte: free, invulnerable, and the enemy stays down for it.
			startAttack("riposte", 1)
			iframeUntil = now + RIPOSTE_TIME
			if RunService:GetPredictionStatus(victim) ~= NONE then
				victim:SetAttribute("Riposted", true)
				victim:SetAttribute("EPhaseEnd", math.max(num(victim, "EPhaseEnd", 0), now + RIPOSTE_TIME + 0.3))
			end
		elseif canAct then
			startAttack("light", 1)
			spend(ATTACK_COST)
		end
	elseif attackPressed and attacking and atkKind == "light" and atkT >= ATTACK_CHAIN_AT then
		atkQueued = true
	elseif heavyPressed and canAct and not rolling and not attacking then
		startAttack("heavy", 1)
		spend(HEAVY_COST)
	end
	if atkQueued and atkT >= atkTime - 0.1 then
		atkQueued = false
		if canAct and not rolling then
			startAttack("light", atkIndex % 3 + 1)
			spend(ATTACK_COST)
		end
	end
	-- Holding heavy freezes the swing at the top and builds charge.
	if attacking and atkKind == "heavy" and heavyHeld and not atkHit and atkT >= HEAVY_CHARGE_FROM and atkCharge < HEAVY_MAX_CHARGE then
		local add = math.min(dt, HEAVY_MAX_CHARGE - atkCharge)
		atkCharge += add
		atkStart += add
		atkT -= add
	end
	if attacking and not atkHit and atkT >= atkHitAt then
		atkHit = true
		local damage, poise, range = ATTACK_DAMAGE[atkIndex], ATTACK_POISE[atkIndex], ATTACK_RANGE
		if atkKind == "heavy" then
			local mult = 1 + HEAVY_CHARGE_BONUS * atkCharge / HEAVY_MAX_CHARGE
			damage, poise = HEAVY_DAMAGE * mult, HEAVY_POISE * mult
		elseif atkKind == "riposte" then
			damage, poise, range = RIPOSTE_DAMAGE, 0, RIPOSTE_RANGE
		end
		damage *= num(root, "DamageMult", 1)
		if folder then
			for _, model in folder:GetChildren() do
				local r = enemyRoot(model)
				if r == nil or num(r, "Health", 0) <= 0 then continue end
				local to = flat(r.Position - root.Position)
				-- Radius: big enemies (great beasts) can be hit anywhere along their body
				if to.Magnitude <= range + num(r, "Radius", 0) and (to.Magnitude < 1 or look:Dot(to.Unit) > 0.3) then
					hitEnemy(r, damage, poise, now)
				end
			end
		end
	end

	-- Flask: sip, heal partway through, slowed while drinking.
	if healPressed and alive and not stunned and not rolling and not attacking and not drinking and flaskCharges > 0 then
		flaskStart, flaskHealed, drinking = now, false, true
		flaskCharges -= 1
	end
	if drinking and not flaskHealed and now - flaskStart >= FLASK_HEAL_AT then
		flaskHealed = true
		health = math.min(maxHealth, health + FLASK_HEAL)
	end

	-- 5. Block. A fresh press opens the parry window.
	local blocking = blockHeld and alive and not stunned and not rolling and not attacking and not drinking
	if blockPressed then blockStart = now end

	-- 6. Stamina regen.
	if now >= regenAt and not rolling and not attacking then
		stamina = math.min(maxStamina, stamina + STAMINA_REGEN * dt * (if blocking then BLOCK_REGEN_MULT else 1))
	end

	-- 7. Movement and facing.
	humanoid.WalkSpeed = if not alive or rolling then 0
		elseif attacking then ATTACK_WALK
		elseif drinking then FLASK_WALK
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
	root:SetAttribute("AtkKind", atkKind)
	root:SetAttribute("AtkCharge", atkCharge)
	root:SetAttribute("FlaskStart", flaskStart)
	root:SetAttribute("FlaskCharges", flaskCharges)
	root:SetAttribute("FlaskHealed", flaskHealed)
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

-- Hollows: chase within aggro range, telegraph a heavy swing, can be staggered and parried,
-- leash back home, and respawn once nobody is near their camp.
function group.Simulate(dt: number)
	local folder = enemyFolder()
	if folder == nil then return end
	local now = time()
	for _, model in folder:GetChildren() do
		local root = enemyRoot(model)
		if root == nil or RunService:GetPredictionStatus(root) == NONE then continue end
		if root:GetAttribute("Kind") == "beast" then continue end -- Beast.lua runs those

		local phase = root:GetAttribute("EPhase")
		if type(phase) ~= "string" then phase = "idle" end
		local phaseEnd = num(root, "EPhaseEnd", 0)
		local nextAttack = num(root, "ENextAttack", 0)
		local target, dist = nearestPlayer(root.Position, ENEMY_AGGRO)

		local home = Vector3.new(num(root, "HomeX", root.Position.X), root.Position.Y, num(root, "HomeZ", root.Position.Z))
		local fromHome = flat(root.Position - home).Magnitude
		local returning = root:GetAttribute("EReturning") == true

		if phase == "dead" then
			local _, near = nearestPlayer(home, RESPAWN_CLEAR)
			if now >= phaseEnd and near >= RESPAWN_CLEAR then
				root.CFrame = CFrame.new(home + Vector3.new(0, 3, 0)) * CFrame.Angles(0, num(root, "HomeYaw", 0), 0)
				root:SetAttribute("Health", ENEMY_HEALTH)
				root:SetAttribute("Poise", ENEMY_POISE)
				phase, nextAttack, returning = "idle", now + 1, false
				root:SetAttribute("Riposted", false)
			end
		elseif phase == "stagger" then
			if now >= phaseEnd then
				phase, nextAttack = "idle", now + 0.6
				root:SetAttribute("Riposted", false)
				root:SetAttribute("Poise", ENEMY_POISE)
			end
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
		else -- idle: chase, attack, or walk home
			if fromHome > ENEMY_LEASH then returning = true end
			local goal: Vector3? = nil
			if returning then
				if fromHome < 2 then
					returning = false
					root:SetAttribute("Health", ENEMY_HEALTH) -- a fled-from enemy heals, as in the souls games
					root:SetAttribute("Poise", ENEMY_POISE)
				else
					goal = home
				end
			elseif target then
				turnToward(root, target.Position - root.Position, ENEMY_TURN_RATE, dt)
				if dist <= ENEMY_START_RANGE and now >= nextAttack then
					phase, phaseEnd = "windup", now + ENEMY_WINDUP
				elseif dist > ENEMY_START_RANGE - 1.5 then
					goal = target.Position
				end
			elseif fromHome > 2 then
				goal = home
			end
			if goal then
				local dir = flat(goal - root.Position)
				if returning or target == nil then turnToward(root, dir, ENEMY_TURN_RATE * 2, dt) end
				local step = math.min(dir.Magnitude, ENEMY_SPEED * dt)
				if dir.Magnitude > 0.01 then root.CFrame += dir.Unit * step end
			end
		end
		root:SetAttribute("EReturning", returning)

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
		local root = character:FindFirstChild("HumanoidRootPart")
		humanoid.MaxHealth = if root then num(root, "MaxHealth", MAX_HEALTH) else MAX_HEALTH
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

	-- Enemy camps. Unique names: lock-on refers to enemies by name.
	local CAMPS = {
		{ name = "Roadside", at = Vector2.new(0, -40), count = 1 },
		{ name = "Mill", at = Vector2.new(-60, -130), count = 3 },
		{ name = "Ford", at = Vector2.new(20, -270), count = 3 },
		{ name = "Moor", at = Vector2.new(-230, -360), count = 4 },
	}
	local folder = Instance.new("Folder")
	folder.Name = "Enemies"
	folder.Parent = workspace
	task.spawn(function()
		local template = Players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15)
		local humanoid = template:FindFirstChildOfClass("Humanoid") :: Humanoid
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		for _, part in template:GetDescendants() do
			if part:IsA("BasePart") then part.Color = Color3.fromRGB(85, 90, 95) end
		end
		local down = RaycastParams.new()
		down.FilterType = Enum.RaycastFilterType.Exclude
		down.FilterDescendantsInstances = { folder }
		for _, camp in CAMPS do
			for i = 1, camp.count do
				local a = (i - 1) / camp.count * math.pi * 2
				local x, z = camp.at.X + math.cos(a) * 5 * (camp.count - 1), camp.at.Y + math.sin(a) * 5 * (camp.count - 1)
				local hit = workspace:Raycast(Vector3.new(x, 400, z), Vector3.new(0, -800, 0), down)
				local y = if hit then hit.Position.Y else 10
				local yaw = a + math.pi
				local model = template:Clone()
				model.Name = "Hollow_" .. camp.name .. i
				local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
				for k, v in {
					Health = ENEMY_HEALTH, Poise = ENEMY_POISE, EPhase = "idle", EPhaseEnd = 0, ENextAttack = 0,
					LastHitAt = -10, Riposted = false, EReturning = false, HomeX = x, HomeZ = z, HomeYaw = yaw,
				} do
					root:SetAttribute(k, v)
				end
				model:PivotTo(CFrame.new(x, y + 3, z) * CFrame.Angles(0, yaw, 0))
				model.Parent = folder
			end
		end
	end)
end

-- Outside the simulation (shrine rest): bring enemies near the shrine back to full at home,
-- except ones another player is fighting right now (the server is shared).
local RESET_RADIUS = 300
function group.ResetEnemies(shrinePos: Vector3, rester: BasePart?)
	local folder = enemyFolder()
	if folder == nil then return end
	for _, model in folder:GetChildren() do
		local root = enemyRoot(model)
		if root == nil or root:GetAttribute("Kind") == "beast" then continue end -- beasts don't reset on rest
		if flat(root.Position - shrinePos).Magnitude > RESET_RADIUS then continue end
		local other = nearestPlayer(root.Position, ENEMY_AGGRO)
		if other and other ~= rester then continue end
		root.CFrame = CFrame.new(num(root, "HomeX", 0), root.Position.Y + 2, num(root, "HomeZ", 0)) * CFrame.Angles(0, num(root, "HomeYaw", 0), 0)
		root:SetAttribute("Health", ENEMY_HEALTH)
		root:SetAttribute("Poise", ENEMY_POISE)
		root:SetAttribute("EPhase", "idle")
		root:SetAttribute("Riposted", false)
		root:SetAttribute("EReturning", false)
	end
end

group.MAX_HEALTH = MAX_HEALTH
group.FLASK_CHARGES = FLASK_CHARGES
group.MAX_STAMINA = MAX_STAMINA
group.ENEMY_HEALTH = ENEMY_HEALTH
group.attackTiming = attackTiming
group.HEAVY_CHARGE_FROM = HEAVY_CHARGE_FROM
group.FLASK_TIME = FLASK_TIME
-- Shared with Beast.lua
group.num = num
group.flat = flat
group.turnToward = turnToward
group.facing = facing
group.hitPlayer = hitPlayer
group.nearestPlayer = nearestPlayer
group.enemyFolder = enemyFolder

return group

-- The Pale Hound, the Greywater Vale's great beast.
-- Roams a route, hunts whoever comes near (health scales with the hunt circle), bites, lunges,
-- howls a shockwave at 50% and 25% health and gets faster, can be poise-broken, parried and riposted.
-- Runs inside the simulation like the Hollows (server-only in practice: clients don't predict it).
-- The root is an invisible anchored part; clients pose the mesh from Anim/AnimStart (HoundView).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Combat = require(script.Parent.Combat)
local HoundPose = require(ReplicatedStorage.Shared.HoundPose)

local num, flat, turnToward, facing = Combat.num, Combat.flat, Combat.turnToward, Combat.facing
local NONE = Enum.PredictionStatus.None

local BASE_HEALTH = 1200
local HUNT_SCALE = 0.6 -- +60% health per extra hunter
local HUNT_RADIUS = 70 -- players this close when the hunt starts join the circle
local POISE = 160
local RADIUS = 9 -- how far from the root a blade can reach the body
local ROOT_HEIGHT = 8 -- root sits this far above the hound frame's origin (the ground)
local AGGRO = 45
local LEASH = 120 -- from the point the hunt started
local TURN, RUN_SPEED, ROAM_SPEED = 2.5, 22, 8
local BITE_RANGE, BITE_HIT_AT, BITE_REACH, BITE_DAMAGE = 16, HoundPose.hitTime("bite"), 9, 35
local HEAD_FORWARD = 11 -- the jaws are this far ahead of the root
local TOO_CLOSE = 9 -- a player under its chest makes it back off
local LUNGE_MIN, LUNGE_MAX, LUNGE_HIT_AT, LUNGE_REACH, LUNGE_DAMAGE, LUNGE_TRAVEL = 20, 42, HoundPose.hitTime("lunge"), 11, 45, 1.7
local LUNGE_COOLDOWN = 6
local HOWL_HIT_AT, HOWL_REACH, HOWL_DAMAGE = HoundPose.hitTime("howl"), 18, 25
local RECOVER = 0.9
local PARRY_STAGGER = 2.5
local RESPAWN = 300
local RESPAWN_CLEAR = 90
local ROUTE = { Vector2.new(40, -430), Vector2.new(110, -540), Vector2.new(0, -620), Vector2.new(-130, -560), Vector2.new(-90, -440) }

local group = {}

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Include
groundParams.FilterDescendantsInstances = { workspace.Terrain }

local function groundY(pos: Vector3): number
	local hit = workspace:Raycast(pos + Vector3.new(0, 40, 0), Vector3.new(0, -600, 0), groundParams)
	return if hit then hit.Position.Y else pos.Y - ROOT_HEIGHT
end

local function players(): { BasePart }
	local list = {}
	for _, player in Players:GetPlayers() do
		local r = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if r and num(r, "Health", 100) > 0 then table.insert(list, r) end
	end
	return list
end

function group.Simulate(dt: number)
	local folder = Combat.enemyFolder()
	if folder == nil then return end
	local now = time()
	for _, model in folder:GetChildren() do
		local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root == nil or root:GetAttribute("Kind") ~= "beast" or RunService:GetPredictionStatus(root) == NONE then continue end

		local phase = root:GetAttribute("EPhase") or "idle"
		local phaseEnd = num(root, "EPhaseEnd", 0)
		local phaseStart = num(root, "EPhaseStart", 0)
		local anim = root:GetAttribute("Anim") or "idle"
		local animSpeed = num(root, "AnimSpeed", 1)
		local health, maxHealth = num(root, "Health", BASE_HEALTH), num(root, "MaxHealth", BASE_HEALTH)
		local stage = num(root, "Stage", 0) -- 0, then 1 after the 50% howl, 2 after the 25% howl
		local hitDone = root:GetAttribute("HitDone") == true
		local hunting = root:GetAttribute("Hunting") == true
		local huntOrigin = Vector3.new(num(root, "HuntX", root.Position.X), 0, num(root, "HuntZ", root.Position.Z))
		local routeIndex = num(root, "RouteIndex", 1)
		local nextLunge = num(root, "NextLunge", 0)
		local speedMult = 1 + 0.2 * stage
		local target, dist = Combat.nearestPlayer(root.Position, if hunting then LEASH else AGGRO)
		local prevPhase = phase

		local function start(newPhase: string, clip: string, duration: number)
			phase, phaseStart, phaseEnd, anim, hitDone = newPhase, now, now + duration, clip, false
			animSpeed = if clip == "run" or clip == "idle" then animSpeed else speedMult
		end
		local function strike(reach: number, damage: number, frontOnly: boolean, centre: Vector3?): boolean
			local parried = false
			for _, proot in players() do
				local to = proot.Position - (centre or root.Position)
				if flat(to).Magnitude <= reach and (not frontOnly or facing(root, proot.Position, 0.3)) then
					if Combat.hitPlayer(proot, root, now, damage) == "parried" then parried = true end
				end
			end
			return parried
		end

		-- Phases forced on it from outside: the players' blades (Combat.hitEnemy) set stagger and dead.
		if phase == "dead" then
			if root:GetAttribute("DeadSeen") ~= true then
				root:SetAttribute("DeadSeen", true)
				phaseEnd, anim, hunting = now + RESPAWN, "stagger", false
			elseif now >= phaseEnd then
				local _, near = Combat.nearestPlayer(root.Position, RESPAWN_CLEAR)
				if near >= RESPAWN_CLEAR then
					local p = ROUTE[1]
					root.CFrame = CFrame.new(p.X, groundY(Vector3.new(p.X, 200, p.Y)) + ROOT_HEIGHT, p.Y)
					health, maxHealth, stage, routeIndex = BASE_HEALTH, BASE_HEALTH, 0, 2
					root:SetAttribute("Poise", POISE)
					root:SetAttribute("Riposted", false)
					root:SetAttribute("DeadSeen", false)
					start("idle", "idle", 0)
				end
			end
		elseif phase == "stagger" then
			if anim ~= "stagger" then
				anim, phaseStart, animSpeed = "stagger", now, 1
			end
			if now >= phaseEnd then
				root:SetAttribute("Poise", POISE)
				root:SetAttribute("Riposted", false)
				start("recover", "idle", RECOVER * 0.5)
			end
		elseif phase == "bite" then
			local t = now - phaseStart
			if target and t < BITE_HIT_AT * 0.6 then turnToward(root, target.Position - root.Position, TURN, dt) end
			if not hitDone and t * animSpeed >= BITE_HIT_AT then
				hitDone = true
				if strike(BITE_REACH, BITE_DAMAGE, false, root.Position + root.CFrame.LookVector * HEAD_FORWARD) then start("stagger", "stagger", PARRY_STAGGER) end
			end
			if phase == "bite" and now >= phaseEnd then start("recover", "idle", RECOVER / speedMult) end
		elseif phase == "lunge" then
			local t = now - phaseStart
			if target and t < 0.3 then turnToward(root, target.Position - root.Position, TURN * 2, dt) end
			if not hitDone and t * animSpeed >= LUNGE_HIT_AT then
				hitDone = true
				strike(LUNGE_REACH, LUNGE_DAMAGE, false) -- too heavy to parry: dodge it
			end
			if now >= phaseEnd then start("recover", "idle", RECOVER / speedMult) end
		elseif phase == "howl" then
			if not hitDone and (now - phaseStart) * animSpeed >= HOWL_HIT_AT then
				hitDone = true
				strike(HOWL_REACH, HOWL_DAMAGE, false)
			end
			if now >= phaseEnd then start("recover", "idle", RECOVER) end
		elseif phase == "recover" then
			if now >= phaseEnd then start("idle", "idle", 0) end
		else -- idle: roam, hunt, choose an attack
			if health < maxHealth * (0.5 - 0.25 * stage) and stage < 2 then
				stage += 1
				speedMult = 1 + 0.2 * stage
				start("howl", "howl", HoundPose.length("howl") / speedMult)
			elseif target then
				if not hunting then
					-- The hunt circle: everyone close when the hunt begins scales its health.
					hunting = true
					huntOrigin = flat(root.Position)
					if health >= maxHealth then
						local hunters = 0
						for _, proot in players() do
							if (proot.Position - root.Position).Magnitude <= HUNT_RADIUS then hunters += 1 end
						end
						maxHealth = math.floor(BASE_HEALTH * (1 + HUNT_SCALE * math.max(0, hunters - 1)))
						health = maxHealth
					end
				end
				local to = target.Position - root.Position
				turnToward(root, to, TURN * speedMult, dt)
				if dist <= BITE_RANGE and facing(root, target.Position, 0.6) then
					start("bite", "bite", HoundPose.length("bite") / speedMult)
				elseif dist >= LUNGE_MIN and dist <= LUNGE_MAX and now >= nextLunge and facing(root, target.Position, 0.85) then
					nextLunge = now + LUNGE_COOLDOWN / speedMult
					start("lunge", "lunge", HoundPose.length("lunge") / speedMult)
				elseif dist < TOO_CLOSE then
					root.CFrame -= flat(root.CFrame.LookVector) * RUN_SPEED * 0.5 * dt
					anim, animSpeed = "run", -0.5
				elseif dist > BITE_RANGE - 3 then
					root.CFrame += flat(to).Unit * math.min(dist, RUN_SPEED * speedMult * dt)
					anim, animSpeed = "run", 1
				else
					anim, animSpeed = "idle", 1
				end
				if flat(root.Position - huntOrigin).Magnitude > LEASH then hunting = false end
			else
				hunting = false
				local wp = ROUTE[routeIndex] or ROUTE[1]
				local to = Vector3.new(wp.X, root.Position.Y, wp.Y) - root.Position
				if to.Magnitude < 4 then
					routeIndex = routeIndex % #ROUTE + 1
				else
					turnToward(root, to, TURN, dt)
					if facing(root, root.Position + to, 0.7) then
						root.CFrame += to.Unit * math.min(to.Magnitude, ROAM_SPEED * dt)
					end
				end
				anim, animSpeed = "run", ROAM_SPEED / RUN_SPEED
			end
		end
		if phase ~= prevPhase or root:GetAttribute("Anim") ~= anim then
			root:SetAttribute("AnimStart", now) -- clients restart the clip when this changes
		end

		-- Root motion of attack clips, then keep the hound on the ground.
		if phase == "bite" or phase == "lunge" or phase == "stagger" then
			local t0 = math.max(0, now - dt - phaseStart) * animSpeed
			local t1 = (now - phaseStart) * animSpeed
			local delta = HoundPose.rootMotion(anim, t1) - HoundPose.rootMotion(anim, t0)
			if phase == "lunge" then delta *= LUNGE_TRAVEL end
			root.CFrame += root.CFrame:VectorToWorldSpace(delta)
		end
		local y = groundY(root.Position) + ROOT_HEIGHT
		root.CFrame += Vector3.new(0, y - root.Position.Y, 0)

		root:SetAttribute("EPhase", phase)
		root:SetAttribute("EPhaseStart", phaseStart)
		root:SetAttribute("EPhaseEnd", phaseEnd)
		root:SetAttribute("Anim", anim)
		root:SetAttribute("AnimSpeed", animSpeed)
		root:SetAttribute("Health", health)
		root:SetAttribute("MaxHealth", maxHealth)
		root:SetAttribute("Stage", stage)
		root:SetAttribute("HitDone", hitDone)
		root:SetAttribute("Hunting", hunting)
		root:SetAttribute("HuntX", huntOrigin.X)
		root:SetAttribute("HuntZ", huntOrigin.Z)
		root:SetAttribute("RouteIndex", routeIndex)
		root:SetAttribute("NextLunge", nextLunge)
	end
end

function group.Start()
	if not RunService:IsServer() then return end
	local folder = workspace:WaitForChild("Enemies")
	local model = Instance.new("Model")
	model.Name = "Pale Hound"
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart" -- Combat finds enemies by this name
	root.Size = Vector3.new(6, 10, 20)
	root.Anchored = true
	root.CanCollide = false
	root.CanTouch = false
	root.Transparency = 1
	local p = ROUTE[1]
	root.CFrame = CFrame.new(p.X, groundY(Vector3.new(p.X, 200, p.Y)) + ROOT_HEIGHT, p.Y)
	for k, v in {
		Kind = "beast", Health = BASE_HEALTH, MaxHealth = BASE_HEALTH, Poise = POISE, Radius = RADIUS,
		EPhase = "idle", EPhaseEnd = 0, EPhaseStart = 0, Anim = "run", AnimSpeed = ROAM_SPEED / RUN_SPEED, AnimStart = 0,
		LastHitAt = -10, Riposted = false, Stage = 0, RouteIndex = 2, RootHeight = ROOT_HEIGHT,
	} do
		root:SetAttribute(k, v)
	end
	root.Parent = model
	model.PrimaryPart = root
	model.Parent = folder
end

return group

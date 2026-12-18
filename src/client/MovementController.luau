--!strict
-- Doom Sumo Physics & Movement Controller:
-- Air Steering, Punch Dash + Space Jump-Cancel, Slope Bounce, Cliff Stall, Recovery Slam Leap, & Knockback.

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage.Shared.Constants)
local CharacterConfig = require(ReplicatedStorage.Shared.CharacterConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local MovementController = {}

local localPlayer = Players.LocalPlayer
local hudController: any = nil
local cameraController: any = nil
local vfxController: any = nil
local animationController: any = nil
local currentCharacterId: any = "Luffy"

-- Sprint & WalkSpeed state (LeftShift sprint + optional Toggle mode in Settings; double-tap W removed!)
local holdingShiftSprint = false
local shiftToggleMode = false
local sprintToggledOn = false
local holdingSpaceClimb = false
local isSprintingActive = false
local isChargingState = false
local isGuardingState = false
local lastSprintDustTime = 0
local lastShieldBreakSent = 0

-- Movement state flags
local isDashing = false
local dashEndTime = 0
local dashDir = Vector3.new(0, 0, -1)
local dashSpeed = 80
local dashHitRadius = 7.0
local dashHitCallback: ((Vector3, Vector3?) -> ())? = nil
local lastDashTick = 0

local bounceWindowUntil = 0
local bounceCooldownUntil = 0

local isSlamming = false
local slamImpactCallback: ((Vector3) -> ())? = nil
local slamStartTime = 0
local slamMinFlightUntil = 0

local isUltHovering = false
local ultHoverPos = Vector3.new(0, 145, 0)
local ultSlowUntil = 0
local ultSlowSpeed = 6

local isStalling = false
local isVaulting = false
local isActivelyClimbing = false
local stallStartTime = 0
local lastStallReportTime = 0
local lastStallSpot = ""
local stallHopCooldownUntil = 0
local ledgeVaultCooldownUntil = 0
local lastClimbDustTime = 0
local climbStamina = Constants.CLIMB_MAX_STAMINA
local wallNormal = Vector3.new(0, 0, 1)

local knockbackStunUntil = 0

local function getCharacterParts(): (Model?, Humanoid?, BasePart?)
	local char = localPlayer.Character
	if not char then
		return nil, nil, nil
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	return char, hum, hrp
end

local function isAirborne(hum: Humanoid): boolean
	local state = hum:GetState()
	return state == Enum.HumanoidStateType.Freefall
		or state == Enum.HumanoidStateType.Jumping
		or state == Enum.HumanoidStateType.FallingDown
end

local function buildArenaRayParams(char: Model): RaycastParams
	local params = RaycastParams.new()
	local arena = Workspace:FindFirstChild("Arena")
	if arena then
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { arena }
	else
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { char }
	end
	return params
end

local function findClimbWall(hrp: BasePart, params: RaycastParams): (RaycastResult?, string?)
	local center = Constants.ARENA_CENTER
	if hrp.Position.Y >= center.Y + 1.5 or hrp.Position.Y <= Constants.KILL_PLANE_Y + 4 then
		return nil, nil
	end

	local toCenter = Vector3.new(center.X - hrp.Position.X, 0, center.Z - hrp.Position.Z)
	local inwardDir = if toCenter.Magnitude > 0.1 then toCenter.Unit else Vector3.new(0, 0, -1)
	local dirs = {
		inwardDir,
		hrp.CFrame.LookVector,
		-hrp.CFrame.LookVector,
		hrp.CFrame.RightVector,
		-hrp.CFrame.RightVector,
		(inwardDir + hrp.CFrame.RightVector).Unit,
		(inwardDir - hrp.CFrame.RightVector).Unit,
		(hrp.CFrame.LookVector + hrp.CFrame.RightVector).Unit,
	}

	local bestHit: RaycastResult? = nil
	local bestDist = math.huge
	local bestName: string? = nil

	for _, d in ipairs(dirs) do
		local flatD = Vector3.new(d.X, 0, d.Z)
		if flatD.Magnitude > 0.05 then
			local hit = Workspace:Raycast(hrp.Position, flatD.Unit * 5.4, params)
			if hit then
				local isClimb = hit.Instance:GetAttribute("IsClimbWall") == true
					or hit.Instance:GetAttribute("IsStallSurface") == true
				if isClimb and math.abs(hit.Normal.Y) < 0.75 and hit.Distance < bestDist then
					bestDist = hit.Distance
					bestHit = hit
					local attr = hit.Instance:GetAttribute("StallName")
					bestName = if type(attr) == "string" then attr else "Arena Cliff Wall"
				end
			end
		end
	end

	return bestHit, bestName
end

local function triggerLedgeVault(char: Model, hrp: BasePart, normal: Vector3)
	if isVaulting then
		return
	end
	isVaulting = true
	ledgeVaultCooldownUntil = os.clock() + 0.75
	isStalling = false
	isActivelyClimbing = false
	climbStamina = Constants.CLIMB_MAX_STAMINA

	local center = Constants.ARENA_CENTER
	local flatOut = Vector3.new(hrp.Position.X - center.X, 0, hrp.Position.Z - center.Z)
	local outDir = if flatOut.Magnitude > 0.1 then flatOut.Unit else Vector3.new(normal.X, 0, normal.Z)
	if outDir.Magnitude < 0.05 then
		outDir = Vector3.new(0, 0, 1)
	else
		outDir = Vector3.new(outDir.X, 0, outDir.Z).Unit
	end
	local inward = -outDir

	local startPos = hrp.Position
	-- Parabolic Bezier arc: rises cleanly UP clearing the rim (peak), then lands 6 studs INSIDE the arena deck!
	local peakPos = Vector3.new(
		center.X + outDir.X * (Constants.ARENA_RADIUS + 2.2),
		center.Y + 6.8,
		center.Z + outDir.Z * (Constants.ARENA_RADIUS + 2.2)
	)
	local landPos = Vector3.new(
		center.X + outDir.X * (Constants.ARENA_RADIUS - 6.0),
		center.Y + 4.2,
		center.Z + outDir.Z * (Constants.ARENA_RADIUS - 6.0)
	)

	if animationController then
		animationController.SetLoop(char, nil, currentCharacterId)
		animationController.PlayAction(char, "BounceFlip", currentCharacterId)
	end
	if hudController then
		hudController.SetStallIndicator(false)
		hudController.ShowTechPopup("LEDGE VAULT!", Color3.fromRGB(115, 255, 190))
	end
	Remotes.Get().TechEvent:FireServer("JumpCancel", "LedgeVault")

	local vaultDur = 0.22
	local t0 = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.Heartbeat:Connect(function()
		if not hrp or not hrp.Parent then
			isVaulting = false
			conn:Disconnect()
			return
		end
		local t = math.clamp((os.clock() - t0) / vaultDur, 0, 1)
		local u = 1 - t
		local pos = (u * u) * startPos + (2 * u * t) * peakPos + (t * t) * landPos
		hrp.AssemblyLinearVelocity = Vector3.zero
		hrp.CFrame = CFrame.lookAt(pos, pos + inward)
		if t >= 1 then
			isVaulting = false
			conn:Disconnect()
			hrp.AssemblyLinearVelocity = inward * 24 + Vector3.new(0, 8, 0)
		end
	end)
end

local function triggerBounce(hrp: BasePart, normal: Vector3, hVel: Vector3, spotName: string?)
	local now = os.clock()
	bounceCooldownUntil = now + Constants.BOUNCE_COOLDOWN
	bounceWindowUntil = 0
	isDashing = false

	local hSpeed = hVel.Magnitude
	local dir = if hSpeed > 1 then hVel.Unit else Vector3.new(normal.X, 0, normal.Z)
	if dir.Magnitude < 0.05 then
		dir = hrp.CFrame.LookVector
	end
	dir = Vector3.new(dir.X, 0, dir.Z).Unit

	-- Reflect gently outward along slope normal while preserving forward momentum
	local flatNormal = Vector3.new(normal.X, 0, normal.Z)
	local launchDir = dir
	if flatNormal.Magnitude > 0.1 then
		launchDir = (dir * 0.65 + flatNormal.Unit * 0.35).Unit
	end

	local upVel = math.clamp(hSpeed * 0.85, Constants.BOUNCE_MIN_UP, Constants.BOUNCE_MAX_UP)
	local forwardSpeed = math.max(hSpeed * 0.92, 52)
	hrp.AssemblyLinearVelocity = launchDir * forwardSpeed + Vector3.new(0, upVel, 0)

	if cameraController then
		cameraController.Shake(0.65, 0.16)
	end
	if animationController and hrp.Parent then
		animationController.PlayAction(hrp.Parent :: Model, "BounceFlip", currentCharacterId)
	end
	if hudController then
		local label = if spotName and spotName ~= "" then "BOUNCE! (" .. spotName .. ")" else "BOUNCE!"
		hudController.ShowTechPopup(label, Color3.fromRGB(95, 235, 255))
	end
	Remotes.Get().TechEvent:FireServer("Bounce", spotName or "")
end

function MovementController.SetCharacterId(charId: string)
	currentCharacterId = charId
end

function MovementController.IsInMovementLock(): boolean
	return isDashing or isSlamming or isUltHovering
end

function MovementController.ToggleSprint()
	sprintToggledOn = not sprintToggledOn
end

function MovementController.SetSprintToggleMode(useToggle: boolean)
	shiftToggleMode = useToggle
	if not useToggle then
		sprintToggledOn = false
	end
end

function MovementController.IsSprinting(): boolean
	return isSprintingActive
end

function MovementController.SetCharging(charging: boolean)
	isChargingState = charging
end

function MovementController.SetGuarding(guarding: boolean)
	isGuardingState = guarding
end

function MovementController.ApplyMicroLunge(direction: Vector3, speed: number)
	local _, _, hrp = getCharacterParts()
	if not hrp or isDashing or isUltHovering then
		return
	end
	local flat = Vector3.new(direction.X, 0, direction.Z)
	if flat.Magnitude < 0.05 then
		flat = hrp.CFrame.LookVector
	end
	flat = flat.Unit
	local cur = hrp.AssemblyLinearVelocity
	hrp.AssemblyLinearVelocity = Vector3.new(flat.X * speed, math.max(cur.Y, 4), flat.Z * speed)
end

local function findDashImpactTarget(selfChar: Model, hrp: BasePart, dir: Vector3, maxRadius: number): Vector3?
	local stopRadius = math.clamp(maxRadius - 1.2, 4.8, 6.2)
	local checkCenter = hrp.Position + dir * 2.2
	local bestPos: Vector3? = nil
	local bestDist = math.huge

	local function considerModel(model: Model?)
		if not model or model == selfChar or not model.Parent then
			return
		end
		local hum = model:FindFirstChildOfClass("Humanoid")
		local targetRoot = model:FindFirstChild("HumanoidRootPart")
		if not hum or hum.Health <= 0 or not targetRoot or not targetRoot:IsA("BasePart") then
			return
		end
		local targetPos = targetRoot.Position
		if (targetPos - hrp.Position):Dot(dir) < -1.0 then
			return
		end
		local dist = (targetPos - checkCenter).Magnitude
		if dist <= stopRadius and dist < bestDist then
			bestDist = dist
			bestPos = targetPos
		end
	end

	for _, player in ipairs(Players:GetPlayers()) do
		if player ~= localPlayer then
			considerModel(player.Character)
		end
	end

	local dummiesFolder = Workspace:FindFirstChild("TrainingDummies")
	if dummiesFolder then
		for _, child in ipairs(dummiesFolder:GetChildren()) do
			if child:IsA("Model") then
				considerModel(child)
			end
		end
	end

	return bestPos
end

function MovementController.IsDashing(): boolean
	return isDashing
end

function MovementController.StopDashOnHit(targetPos: Vector3?)
	if not isDashing then
		return
	end
	isDashing = false
	bounceWindowUntil = 0
	dashHitCallback = nil

	local char, _, hrp = getCharacterParts()
	if hrp then
		if targetPos then
			local flatLook = Vector3.new(targetPos.X - hrp.Position.X, 0, targetPos.Z - hrp.Position.Z)
			if flatLook.Magnitude > 0.1 then
				hrp.CFrame = CFrame.lookAt(hrp.Position, hrp.Position + flatLook.Unit)
			end
		end
		local curY = hrp.AssemblyLinearVelocity.Y
		hrp.AssemblyLinearVelocity = Vector3.new(dashDir.X * 5, math.clamp(curY * 0.2, -4, 6), dashDir.Z * 5)
	end

	if animationController and char then
		animationController.PlayAction(char, "PunchImpact", currentCharacterId)
	end
	if cameraController then
		cameraController.HitPunch(5.5, 0.72, 0.18)
	end
end

function MovementController.StartDash(direction: Vector3, speed: number, duration: number, onHitTick: (Vector3, Vector3?) -> (), hitboxRadius: number?)
	local _, hum, hrp = getCharacterParts()
	if not hum or not hrp then
		return
	end
	isSlamming = false
	isDashing = true
	dashDir = direction.Unit
	dashSpeed = speed
	dashHitRadius = hitboxRadius or 7.0
	dashEndTime = os.clock() + duration
	dashHitCallback = onHitTick
	lastDashTick = 0
	bounceWindowUntil = os.clock() + duration + 0.12

	hrp.AssemblyLinearVelocity = dashDir * dashSpeed
	if cameraController then
		cameraController.Shake(0.35, 0.12)
	end
end

function MovementController.SetUltCastSlow(duration: number, walkSpeed: number)
	ultSlowUntil = os.clock() + duration
	ultSlowSpeed = walkSpeed
end

function MovementController.TryTeleportBehindTarget(aimDir: Vector3, maxRange: number?, swapMode: boolean?): (boolean, Vector3?, Vector3?)
	local char, _, hrp = getCharacterParts()
	if not char or not hrp then
		return false, nil, nil
	end
	local range = maxRange or 52
	local flatAim = Vector3.new(aimDir.X, 0, aimDir.Z)
	if flatAim.Magnitude < 0.05 then
		flatAim = Vector3.new(hrp.CFrame.LookVector.X, 0, hrp.CFrame.LookVector.Z)
	end
	if flatAim.Magnitude < 0.05 then
		flatAim = Vector3.new(0, 0, -1)
	end
	flatAim = flatAim.Unit

	local bestTargetPos: Vector3? = nil
	local bestScore = -math.huge

	local function considerModel(model: Model?)
		if not model or model == char or not model.Parent then
			return
		end
		local hum = model:FindFirstChildOfClass("Humanoid")
		local targetRoot = model:FindFirstChild("HumanoidRootPart")
		if not hum or hum.Health <= 0 or not targetRoot or not targetRoot:IsA("BasePart") then
			return
		end
		local delta = targetRoot.Position - hrp.Position
		local dist = delta.Magnitude
		if dist > range or dist < 2 then
			return
		end
		local flatDelta = Vector3.new(delta.X, 0, delta.Z)
		if flatDelta.Magnitude < 0.5 then
			return
		end
		local dot = flatDelta.Unit:Dot(flatAim)
		if dot >= 0.52 then
			local score = dot * 100 - dist
			if score > bestScore then
				bestScore = score
				bestTargetPos = targetRoot.Position
			end
		end
	end

	for _, player in ipairs(Players:GetPlayers()) do
		if player ~= localPlayer then
			considerModel(player.Character)
		end
	end
	local dummiesFolder = Workspace:FindFirstChild("TrainingDummies")
	if dummiesFolder then
		for _, child in ipairs(dummiesFolder:GetChildren()) do
			if child:IsA("Model") then
				considerModel(child)
			end
		end
	end

	if not bestTargetPos then
		local blinkVec = flatAim * 16 + Vector3.new(0, 28, 0)
		local rayParams = buildArenaRayParams(char)
		local hit = Workspace:Raycast(hrp.Position, blinkVec, rayParams)
		local tpPos = if hit then (hit.Position - blinkVec.Unit * 2.5) else (hrp.Position + blinkVec)
		hrp.CFrame = CFrame.lookAt(tpPos, tpPos + flatAim)
		hrp.AssemblyLinearVelocity = flatAim * 22 + Vector3.new(0, 32, 0)
		return false, tpPos, flatAim
	end

	local toTarget = Vector3.new(bestTargetPos.X - hrp.Position.X, 0, bestTargetPos.Z - hrp.Position.Z)
	local flatDir = if toTarget.Magnitude > 0.1 then toTarget.Unit else flatAim

	if swapMode then
		if cameraController then
			cameraController.HitPunch(3.5, 0.4, 0.12)
		end
		return true, bestTargetPos, flatDir
	end

	local desiredBehind = bestTargetPos - flatDir * 4.5 + Vector3.new(0, 2.5, 0)
	local rayParams = buildArenaRayParams(char)
	local rayDelta = desiredBehind - bestTargetPos
	local hit = Workspace:Raycast(bestTargetPos, rayDelta, rayParams)
	local tpPos = if hit then (hit.Position + flatDir * 1.5) else desiredBehind

	hrp.CFrame = CFrame.lookAt(tpPos, Vector3.new(bestTargetPos.X, tpPos.Y, bestTargetPos.Z))
	hrp.AssemblyLinearVelocity = flatDir * 16 + Vector3.new(0, 12, 0)
	if cameraController then
		cameraController.HitPunch(3.8, 0.45, 0.14)
	end
	return true, bestTargetPos, flatDir
end

function MovementController.ApplyAirBoost(aimDir: Vector3, upSpeed: number, fwdSpeed: number)
	local char, hum, hrp = getCharacterParts()
	if not char or not hum or not hrp then
		return
	end
	local flat = Vector3.new(aimDir.X, 0, aimDir.Z)
	if flat.Magnitude < 0.05 then
		flat = hrp.CFrame.LookVector
	end
	flat = flat.Unit
	hrp.AssemblyLinearVelocity = flat * fwdSpeed + Vector3.new(0, upSpeed, 0)
	hum:ChangeState(Enum.HumanoidStateType.Jumping)
	if cameraController then
		cameraController.Shake(0.38, 0.12)
	end
end

function MovementController.StartMeleeFlow(
	steps: number,
	stepSpeed: number,
	stepInterval: number,
	onStep: (number, Vector3, Vector3) -> (),
	onFinish: (Vector3, Vector3) -> ()
)
	local char, _, hrp = getCharacterParts()
	if not char or not hrp then
		return
	end
	isDashing = false
	task.spawn(function()
		local lastDir = Vector3.new(0, 0, -1)
		for stepIdx = 1, steps do
			if not hrp or not hrp.Parent then
				break
			end
			local aim = if cameraController then cameraController.GetAimDirection() else hrp.CFrame.LookVector
			local flat = Vector3.new(aim.X, 0, aim.Z)
			flat = if flat.Magnitude < 0.05 then hrp.CFrame.LookVector else flat.Unit
			lastDir = flat
			hrp.CFrame = CFrame.lookAt(hrp.Position, hrp.Position + flat)
			local curY = hrp.AssemblyLinearVelocity.Y
			hrp.AssemblyLinearVelocity = flat * stepSpeed + Vector3.new(0, math.max(curY * 0.4, 8), 0)

			if animationController and char.Parent then
				animationController.PlayAction(char, "M1_" .. tostring(((stepIdx - 1) % 4) + 1), currentCharacterId, stepInterval + 0.08)
			end
			if cameraController then
				cameraController.Shake(if stepIdx == steps then 0.52 else 0.22, 0.12)
			end
			onStep(stepIdx, flat, hrp.Position)
			task.wait(stepInterval)
		end
		if hrp and hrp.Parent then
			onFinish(lastDir, hrp.Position)
		end
	end)
end

function MovementController.StartDragonCharge(
	aimDir: Vector3,
	speed: number,
	duration: number,
	weaveAmp: number,
	onTick: (Vector3, Vector3) -> (),
	onFinish: (Vector3, Vector3) -> ()
)
	local char, _, hrp = getCharacterParts()
	if not char or not hrp then
		return
	end
	isDashing = false
	isSlamming = false
	local startT = os.clock()
	local lastTick = 0
	local flatBase = Vector3.new(aimDir.X, 0, aimDir.Z)
	flatBase = if flatBase.Magnitude < 0.05 then hrp.CFrame.LookVector else flatBase.Unit

	local conn: RBXScriptConnection
	conn = RunService.Heartbeat:Connect(function()
		local elapsed = os.clock() - startT
		if not hrp or not hrp.Parent or elapsed >= duration then
			conn:Disconnect()
			if hrp and hrp.Parent then
				hrp.AssemblyLinearVelocity = flatBase * 18 + Vector3.new(0, 14, 0)
				onFinish(flatBase, hrp.Position)
			end
			return
		end

		local liveAim = if cameraController then cameraController.GetAimDirection() else flatBase
		local flat = Vector3.new(liveAim.X, 0, liveAim.Z)
		if flat.Magnitude > 0.05 then
			flatBase = flat.Unit
		end

		local right = Vector3.new(-flatBase.Z, 0, flatBase.X)
		local lateral = if weaveAmp > 0 then right * (math.cos(elapsed * 16) * weaveAmp * 3.2) else Vector3.zero
		local forwardVel = flatBase * speed + lateral
		hrp.CFrame = CFrame.lookAt(hrp.Position, hrp.Position + forwardVel.Unit)
		hrp.AssemblyLinearVelocity = Vector3.new(forwardVel.X, math.max(hrp.AssemblyLinearVelocity.Y * 0.3, 4), forwardVel.Z)

		if (elapsed - lastTick) >= 0.11 then
			lastTick = elapsed
			onTick(flatBase, hrp.Position)
		end
	end)
end

function MovementController.StartODMGrapple(aimDir: Vector3, onArrive: (Vector3) -> ()): (boolean, Vector3?)
	local char, hum, hrp = getCharacterParts()
	if not char or not hum or not hrp then
		return false, nil
	end
	local anchor: Vector3? = nil
	local bestDist = 64

	local flatAim = Vector3.new(aimDir.X, 0, aimDir.Z)
	flatAim = if flatAim.Magnitude < 0.05 then Vector3.new(0, 0, -1) else flatAim.Unit
	local function checkTarget(model: Model?)
		if not model or model == char or not model.Parent then
			return
		end
		local tr = model:FindFirstChild("HumanoidRootPart")
		if tr and tr:IsA("BasePart") then
			local delta = tr.Position - hrp.Position
			if delta.Magnitude <= bestDist and delta.Magnitude > 3 and delta.Unit:Dot(aimDir.Unit) >= 0.55 then
				bestDist = delta.Magnitude
				anchor = tr.Position + Vector3.new(0, 2.5, 0)
			end
		end
	end
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= localPlayer then
			checkTarget(p.Character)
		end
	end
	local df = Workspace:FindFirstChild("TrainingDummies")
	if df then
		for _, c in ipairs(df:GetChildren()) do
			if c:IsA("Model") then
				checkTarget(c)
			end
		end
	end

	if not anchor then
		local hit = Workspace:Raycast(hrp.Position, aimDir.Unit * 62, buildArenaRayParams(char))
		if hit then
			anchor = hit.Position + hit.Normal * 2.5
		else
			anchor = hrp.Position + aimDir.Unit * 38 + Vector3.new(0, 14, 0)
		end
	end

	local targetPt = anchor :: Vector3
	isDashing = false
	isSlamming = false
	hum:ChangeState(Enum.HumanoidStateType.Freefall)
	local startT = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.Heartbeat:Connect(function()
		if not hrp.Parent or (os.clock() - startT) > 0.40 then
			conn:Disconnect()
			if hrp.Parent then
				hrp.AssemblyLinearVelocity = flatAim * 24 + Vector3.new(0, 22, 0)
				onArrive(hrp.Position)
			end
			return
		end
		local delta = targetPt - hrp.Position
		if delta.Magnitude <= 6.0 then
			conn:Disconnect()
			hrp.AssemblyLinearVelocity = delta.Unit * 20 + Vector3.new(0, 26, 0)
			onArrive(hrp.Position)
			return
		end
		hrp.AssemblyLinearVelocity = delta.Unit * 116
	end)
	return true, targetPt
end

MovementController.TryGokuInstantTransmission = MovementController.TryTeleportBehindTarget

function MovementController.StartSlamLeap(launchUp: number, launchForward: number, direction: Vector3, onImpact: (Vector3) -> ())
	local char, hum, hrp = getCharacterParts()
	if not char or not hum or not hrp then
		return
	end
	isDashing = false
	isSlamming = true
	slamStartTime = os.clock()
	slamMinFlightUntil = slamStartTime + 0.24
	slamImpactCallback = onImpact

	local flat = Vector3.new(direction.X, 0, direction.Z)
	if flat.Magnitude < 0.05 then
		flat = hrp.CFrame.LookVector
	end
	flat = flat.Unit

	-- TeleportKick Unique E: Wall-safe Instant Transmission / Flash Step Blink (+10 forward, +12 up)!
	local def = CharacterConfig.Get(currentCharacterId)
	if def.Skills.Slam.Style == "TeleportKick" then
		local blinkVec = flat * 10 + Vector3.new(0, 12, 0)
		local rayParams = buildArenaRayParams(char)
		local hit = Workspace:Raycast(hrp.Position, blinkVec, rayParams)
		local targetPos = if hit then (hit.Position - blinkVec.Unit * 2.5) else (hrp.Position + blinkVec)
		hrp.CFrame = CFrame.lookAt(targetPos, targetPos + flat)
	end

	hrp.AssemblyLinearVelocity = flat * launchForward + Vector3.new(0, launchUp, 0)
	hum:ChangeState(Enum.HumanoidStateType.Jumping)
end

function MovementController.EnterUltHover()
	local _, hum, hrp = getCharacterParts()
	if not hum or not hrp then
		return
	end
	isDashing = false
	isSlamming = false
	isUltHovering = true

	local center = Constants.ARENA_CENTER
	ultHoverPos = Vector3.new(
		math.clamp(hrp.Position.X, center.X - 35, center.X + 35),
		center.Y + 52,
		math.clamp(hrp.Position.Z, center.Z - 35, center.Z + 35)
	)
	hrp.Anchored = true
	hrp.CFrame = CFrame.new(ultHoverPos)
end

function MovementController.ExitUltHover(targetPos: Vector3)
	local _, _, hrp = getCharacterParts()
	isUltHovering = false
	if not hrp then
		return
	end
	hrp.Anchored = false
	hrp.CFrame = CFrame.new(targetPos + Vector3.new(0, 6, 0))
	hrp.AssemblyLinearVelocity = Vector3.new(0, 18, 0)
	if cameraController then
		cameraController.Shake(1.4, 0.35)
	end
end

function MovementController.ApplyKnockback(velocity: Vector3, stunTime: number)
	local char, hum, hrp = getCharacterParts()
	if not hum or not hrp then
		return
	end
	isDashing = false
	knockbackStunUntil = os.clock() + stunTime
	hrp.AssemblyLinearVelocity = Vector3.new(velocity.X, math.max(velocity.Y, 12), velocity.Z)
	hum:ChangeState(Enum.HumanoidStateType.Freefall)

	if animationController and char then
		local animName = if velocity.Magnitude >= 85 then "KnockbackTumble" else "HurtFlinch"
		animationController.PlayAction(char, animName, currentCharacterId)
	end
	if vfxController and velocity.Magnitude >= 75 then
		vfxController.SpawnKnockbackTrail(hrp, currentCharacterId, 0.55)
	end
	if cameraController then
		local mag = math.clamp(velocity.Magnitude / 85, 0.35, 1.55)
		cameraController.Shake(mag, 0.24)
	end
end

function MovementController.Init(hudCtrl: any, camCtrl: any, vfxCtrl: any, animCtrl: any)
	hudController = hudCtrl
	cameraController = camCtrl
	vfxController = vfxCtrl
	animationController = animCtrl

	-- Sprint input (LeftShift / RightShift / Gamepad L3) + Space climb hold (NO double-tap W!)
	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if gameProcessed then
			return
		end
		if input.KeyCode == Enum.KeyCode.LeftShift or input.KeyCode == Enum.KeyCode.RightShift then
			if shiftToggleMode then
				sprintToggledOn = not sprintToggledOn
			else
				holdingShiftSprint = true
			end
		elseif input.KeyCode == Enum.KeyCode.Space then
			holdingSpaceClimb = true
		elseif input.KeyCode == Enum.KeyCode.ButtonL3 then
			sprintToggledOn = not sprintToggledOn
		end
	end)

	UserInputService.InputEnded:Connect(function(input: InputObject)
		if input.KeyCode == Enum.KeyCode.LeftShift or input.KeyCode == Enum.KeyCode.RightShift then
			holdingShiftSprint = false
		elseif input.KeyCode == Enum.KeyCode.Space then
			holdingSpaceClimb = false
		end
	end)

	-- Jump-Cancel during Punch Dash OR Stall Hop while Stalling
	UserInputService.JumpRequest:Connect(function()
		local char, hum, hrp = getCharacterParts()
		if not char or not hum or not hrp then
			return
		end
		local now = os.clock()

		if isDashing then
			-- JUMP-CANCEL TECH!
			isDashing = false
			bounceWindowUntil = now + Constants.BOUNCE_WINDOW

			local vel = hrp.AssemblyLinearVelocity
			local flat = Vector3.new(vel.X, 0, vel.Z)
			if flat.Magnitude < 5 then
				flat = Vector3.new(dashDir.X, 0, dashDir.Z) * dashSpeed
			end
			local boosted = flat * Constants.JUMP_CANCEL_SPEED_MULT
			hrp.AssemblyLinearVelocity = Vector3.new(boosted.X, Constants.JUMP_CANCEL_UP_VELOCITY, boosted.Z)

			if animationController then
				animationController.PlayAction(char, "BounceFlip", currentCharacterId)
			end
			if hudController then
				hudController.ShowTechPopup("JUMP-CANCEL!", Color3.fromRGB(255, 225, 95))
			end
			if cameraController then
				cameraController.Shake(0.32, 0.1)
			end
			Remotes.Get().TechEvent:FireServer("JumpCancel", "")
		elseif isStalling and now >= stallHopCooldownUntil and climbStamina >= Constants.CLIMB_DRAIN_HOP then
			climbStamina = math.max(0, climbStamina - Constants.CLIMB_DRAIN_HOP)
			stallHopCooldownUntil = now + Constants.STALL_HOP_COOLDOWN
			if hrp.Position.Y >= Constants.ARENA_CENTER.Y - 8.5 then
				triggerLedgeVault(char, hrp, wallNormal)
			else
				local moveDir = hum.MoveDirection
				local steer = Vector3.new(moveDir.X, 0, moveDir.Z) * 24
				-- Push cleanly UP & slightly away if steering out, NEVER glue into wall!
				local away = if moveDir:Dot(wallNormal) > 0.2 then wallNormal * 26 else Vector3.zero
				hrp.AssemblyLinearVelocity = steer + away + Vector3.new(0, Constants.STALL_HOP_UP, 0)
				if animationController then
					animationController.PlayAction(char, "BounceFlip", currentCharacterId)
				end
				if hudController then
					hudController.ShowTechPopup("WALL HOP!", Color3.fromRGB(145, 255, 170))
				end
				Remotes.Get().TechEvent:FireServer("JumpCancel", "WallHop")
			end
		end
	end)

	RunService.Heartbeat:Connect(function(dt: number)
		local char, hum, hrp = getCharacterParts()
		if not char or not hum or not hrp or hum.Health <= 0 then
			if isStalling and hudController then
				isStalling = false
				hudController.SetStallIndicator(false)
			end
			return
		end

		if isUltHovering then
			hrp.CFrame = CFrame.new(ultHoverPos)
			return
		end
		if isVaulting then
			return
		end

		local now = os.clock()
		local params = buildArenaRayParams(char)
		local vel = hrp.AssemblyLinearVelocity

		-- 1. Active Punch Dash
		if isDashing then
			local hitTargetPos = findDashImpactTarget(char, hrp, dashDir, dashHitRadius)
			if hitTargetPos then
				local cb = dashHitCallback
				local impactOrigin = hrp.Position
				MovementController.StopDashOnHit(hitTargetPos)
				if cb then
					cb(dashDir, impactOrigin)
				end
			elseif now >= dashEndTime then
				isDashing = false
			else
				hrp.AssemblyLinearVelocity = dashDir * dashSpeed
				if dashHitCallback and now - lastDashTick >= 0.06 then
					lastDashTick = now
					dashHitCallback(dashDir, hrp.Position)
				end
			end
		end

		-- 2. Recovery Slam Leap landing check
		if isSlamming then
			local downHit = Workspace:Raycast(hrp.Position, Vector3.new(0, -4.4, 0), params)
			if now >= slamMinFlightUntil and (downHit or not isAirborne(hum) or (now - slamStartTime) >= 1.55) then
				isSlamming = false
				local impactPos = if downHit then downHit.Position else hrp.Position
				if animationController then
					animationController.SetLoop(char, nil, currentCharacterId)
					animationController.PlayAction(char, "SlamImpact", currentCharacterId)
				end
				if cameraController then
					cameraController.Shake(0.75, 0.2)
				end
				if slamImpactCallback then
					local cb = slamImpactCallback
					slamImpactCallback = nil
					cb(impactPos)
				end
			end
		end

		-- 3. Slope Bounce detection (during Dash or Jump-Cancel bounceWindow)
		if (isDashing or now <= bounceWindowUntil) and now >= bounceCooldownUntil then
			local hVel = Vector3.new(vel.X, 0, vel.Z)
			if hVel.Magnitude >= Constants.BOUNCE_MIN_HSPEED then
				local probeDir = (hVel.Unit * 3.8) + Vector3.new(0, -3.4, 0)
				local bounceRay = Workspace:Raycast(hrp.Position, probeDir, params)
					or Workspace:Raycast(hrp.Position, Vector3.new(0, -4.8, 0), params)

				if bounceRay then
					local nY = bounceRay.Normal.Y
					local isRamp = bounceRay.Instance:GetAttribute("IsBounceRamp") == true
					if isRamp or (nY >= 0.22 and nY <= 0.85) then
						local spot = bounceRay.Instance:GetAttribute("StallName")
						triggerBounce(hrp, bounceRay.Normal, hVel, if type(spot) == "string" then spot else nil)
						return
					end
				end
			end
		end

		-- Instant Spawn Shield Break when the player starts moving or jumps!
		if char:GetAttribute("HasSpawnShield") == true and (hum.MoveDirection.Magnitude > 0.08 or holdingSpaceClimb) then
			if (now - lastShieldBreakSent) >= 0.25 then
				lastShieldBreakSent = now
				Remotes.Get().PlayerModeEvent:FireServer("BreakSpawnShield")
			end
		end

		-- 4. Sprint WalkSpeed, FOV & Run Animation + Air Steering (LeftShift Sprint)
		local airborne = isAirborne(hum)
		local wantsSprint = (holdingShiftSprint or sprintToggledOn)
			and hum.MoveDirection.Magnitude > 0.1
			and not isChargingState
			and not isGuardingState
			and not isDashing
			and not isSlamming
			and now >= knockbackStunUntil

		local boostUntil = tonumber(char:GetAttribute("SpeedBoostUntil")) or 0
		local speedBonus = if now < boostUntil then 9 else 0

		if now < ultSlowUntil then
			hum.WalkSpeed = ultSlowSpeed
		elseif isGuardingState then
			hum.WalkSpeed = Constants.GUARD_WALK_SPEED
		elseif isChargingState then
			hum.WalkSpeed = Constants.CHARGE_WALK_SPEED
		elseif wantsSprint then
			hum.WalkSpeed = Constants.SPRINT_WALK_SPEED + speedBonus
		else
			hum.WalkSpeed = Constants.BASE_WALK_SPEED + speedBonus
		end

		local sprintingOnGround = wantsSprint and not airborne
		if sprintingOnGround ~= isSprintingActive then
			isSprintingActive = sprintingOnGround
			if hudController then
				hudController.SetSprintIndicator(isSprintingActive)
			end
			if animationController and not isChargingState and not isGuardingState and not isSlamming then
				animationController.SetLoop(char, if isSprintingActive then "Sprint" else nil, currentCharacterId)
			end
		end

		if sprintingOnGround and vfxController and (now - lastSprintDustTime) >= 0.18 then
			lastSprintDustTime = now
			vfxController.SpawnSprintDust(hrp.Position, currentCharacterId)
		end

		if cameraController then
			if isDashing then
				cameraController.SetTargetFOV(86)
			elseif wantsSprint then
				cameraController.SetTargetFOV(Constants.SPRINT_FOV)
			else
				cameraController.SetTargetFOV(Constants.DEFAULT_FOV)
			end
		end

		if airborne and not isDashing and now >= knockbackStunUntil then
			local moveDir = hum.MoveDirection
			if moveDir.Magnitude > 0.05 then
				local curH = Vector3.new(vel.X, 0, vel.Z)
				local targetH = curH + moveDir.Unit * Constants.AIR_ACCEL * dt
				if targetH.Magnitude > Constants.MAX_AIR_SPEED and targetH.Magnitude > curH.Magnitude then
					targetH = targetH.Unit * math.max(curH.Magnitude, Constants.MAX_AIR_SPEED)
				end
				hrp.AssemblyLinearVelocity = Vector3.new(targetH.X, vel.Y, targetH.Z)
				vel = hrp.AssemblyLinearVelocity
			end
		end

		-- Non-Sticky Cliff Wall-Climb & Auto Ledge-Vault (ONLY engages when pushing INTO wall or holding Space — zero wall suction!)
		if not airborne and hrp.Position.Y >= Constants.ARENA_CENTER.Y - 2.0 then
			climbStamina = math.min(Constants.CLIMB_MAX_STAMINA, climbStamina + Constants.CLIMB_RECHARGE_RATE * dt)
		end

		local wallHit: RaycastResult? = nil
		local foundStallSpot: string? = nil
		if airborne and not isDashing and not isSlamming and now >= knockbackStunUntil and now >= ledgeVaultCooldownUntil and climbStamina > 0 then
			wallHit, foundStallSpot = findClimbWall(hrp, params)
		end

		local engagedClimb = false
		if wallHit and foundStallSpot then
			local nFlat = Vector3.new(wallHit.Normal.X, 0, wallHit.Normal.Z)
			local candidateNormal = if nFlat.Magnitude > 0.05 then nFlat.Unit else Vector3.new(0, 0, 1)
			local moveDir = hum.MoveDirection
			local intoWall = moveDir:Dot(-candidateNormal)
			local awayFromWall = moveDir:Dot(candidateNormal)

			-- ONLY cling/climb if actively pressing into the cliff or holding Space, and NEVER if pressing away!
			if awayFromWall <= 0.25 and (intoWall > 0.22 or holdingSpaceClimb) then
				engagedClimb = true
				wallNormal = candidateNormal

				-- Effortless Automatic Ledge Vault when near the top of the arena rim!
				if hrp.Position.Y >= Constants.ARENA_CENTER.Y - 6.0 and (intoWall > 0.15 or holdingSpaceClimb or vel.Y > 4) then
					triggerLedgeVault(char, hrp, wallNormal)
					return
				end

				local wallRight = Vector3.new(-wallNormal.Z, 0, wallNormal.X)
				local alongWall = moveDir:Dot(wallRight)
				local climbingNow = (intoWall > 0.22 or holdingSpaceClimb)

				local targetY: number
				if climbingNow then
					targetY = Constants.CLIMB_UP_SPEED
					climbStamina = math.max(0, climbStamina - Constants.CLIMB_DRAIN_UP * dt)
					if vfxController and (now - lastClimbDustTime) >= 0.22 then
						lastClimbDustTime = now
						vfxController.SpawnSprintDust(wallHit.Position, currentCharacterId)
					end
				else
					targetY = math.max(vel.Y, Constants.STALL_MAX_FALL_SPEED)
					climbStamina = math.max(0, climbStamina - Constants.CLIMB_DRAIN_IDLE * dt)
				end

				-- Zero suction glue! Gentle zero-pull horizontal slide + crisp vertical climb
				hrp.AssemblyLinearVelocity = (wallRight * (alongWall * Constants.CLIMB_SHIMMY_SPEED))
					+ Vector3.new(0, targetY, 0)

				if not isStalling or climbingNow ~= isActivelyClimbing then
					if not isStalling then
						stallStartTime = now
						lastStallReportTime = now
					end
					isStalling = true
					isActivelyClimbing = climbingNow
					if animationController then
						animationController.SetLoop(char, if climbingNow then "Climb" else "Stall", currentCharacterId)
					end
				end

				lastStallSpot = foundStallSpot
				local elapsed = now - stallStartTime
				if hudController then
					hudController.SetStallIndicator(true, foundStallSpot, elapsed, climbStamina / Constants.CLIMB_MAX_STAMINA)
				end
				if now - lastStallReportTime >= Constants.STALL_REWARD_INTERVAL then
					lastStallReportTime = now
					Remotes.Get().TechEvent:FireServer("Stall", lastStallSpot, elapsed)
				end
			end
		end

		if not engagedClimb then
			if isStalling then
				isStalling = false
				isActivelyClimbing = false
				if animationController and not isChargingState and not isGuardingState and not isSlamming then
					animationController.SetLoop(char, nil, currentCharacterId)
				end
				if hudController then
					hudController.SetStallIndicator(false)
				end
			end
		end
	end)
end

return MovementController

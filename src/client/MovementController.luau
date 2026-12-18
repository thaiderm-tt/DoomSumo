--!strict
-- Doom Sumo Physics & Movement Controller:
-- Air Steering, Punch Dash + Space Jump-Cancel, Slope Bounce, Cliff Stall, Recovery Slam Leap, & Knockback.

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage.Shared.Constants)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local MovementController = {}

local localPlayer = Players.LocalPlayer
local hudController: any = nil
local cameraController: any = nil
local vfxController: any = nil
local animationController: any = nil
local currentCharacterId: any = "Luffy"

-- Sprint & WalkSpeed state
local holdingCtrlSprint = false
local doubleTapSprint = false
local mobileSprintToggle = false
local lastWTapTime = 0
local isSprintingActive = false
local isChargingState = false
local isGuardingState = false
local lastSprintDustTime = 0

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

local isStalling = false
local stallStartTime = 0
local lastStallReportTime = 0
local lastStallSpot = ""
local stallHopCooldownUntil = 0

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
	mobileSprintToggle = not mobileSprintToggle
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

function MovementController.StartSlamLeap(launchUp: number, launchForward: number, direction: Vector3, onImpact: (Vector3) -> ())
	local _, hum, hrp = getCharacterParts()
	if not hum or not hrp then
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

	-- Sprint input (Double-Tap W, Hold LeftControl, Gamepad L3)
	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if gameProcessed then
			return
		end
		if input.KeyCode == Enum.KeyCode.LeftControl then
			holdingCtrlSprint = true
		elseif input.KeyCode == Enum.KeyCode.W then
			local now = os.clock()
			if (now - lastWTapTime) <= Constants.DOUBLE_TAP_W_WINDOW then
				doubleTapSprint = true
			end
			lastWTapTime = now
		elseif input.KeyCode == Enum.KeyCode.ButtonL3 then
			mobileSprintToggle = not mobileSprintToggle
		end
	end)

	UserInputService.InputEnded:Connect(function(input: InputObject)
		if input.KeyCode == Enum.KeyCode.LeftControl then
			holdingCtrlSprint = false
		elseif input.KeyCode == Enum.KeyCode.W then
			doubleTapSprint = false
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
		elseif isStalling and now >= stallHopCooldownUntil then
			stallHopCooldownUntil = now + Constants.STALL_HOP_COOLDOWN
			local vel = hrp.AssemblyLinearVelocity
			hrp.AssemblyLinearVelocity = Vector3.new(vel.X, Constants.STALL_HOP_UP, vel.Z)
			if hudController then
				hudController.ShowTechPopup("STALL HOP!", Color3.fromRGB(145, 255, 170))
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

		-- 4. Sprint WalkSpeed, FOV & Run Animation + Air Steering
		local airborne = isAirborne(hum)
		local wantsSprint = (holdingCtrlSprint or doubleTapSprint or mobileSprintToggle)
			and hum.MoveDirection.Magnitude > 0.1
			and not isChargingState
			and not isGuardingState
			and not isDashing
			and not isSlamming
			and now >= knockbackStunUntil

		if isGuardingState then
			hum.WalkSpeed = Constants.GUARD_WALK_SPEED
		elseif isChargingState then
			hum.WalkSpeed = Constants.CHARGE_WALK_SPEED
		elseif wantsSprint then
			hum.WalkSpeed = Constants.SPRINT_WALK_SPEED
		else
			hum.WalkSpeed = Constants.BASE_WALK_SPEED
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

		-- Cliff Stall check (when airborne, descending, and pressing against a Stall surface)
		local foundStallSpot: string? = nil
		if airborne and not isDashing and vel.Y < 2 then
			local checkDirs = {
				hrp.CFrame.LookVector * 3.4,
				-hrp.CFrame.LookVector * 3.2,
				hrp.CFrame.RightVector * 3.2,
				-hrp.CFrame.RightVector * 3.2,
				Vector3.new(0, -4.4, 0),
			}
			for _, offset in ipairs(checkDirs) do
				local hit = Workspace:Raycast(hrp.Position, offset + Vector3.new(0, -1.2, 0), params)
				if hit then
					local isStallAttr = hit.Instance:GetAttribute("IsStallSurface") == true
					local nY = hit.Normal.Y
					local belowRim = hrp.Position.Y < (Constants.ARENA_CENTER.Y - 1.5)
					if isStallAttr or (belowRim and nY >= 0.12 and nY <= 0.72) then
						local attrName = hit.Instance:GetAttribute("StallName")
						foundStallSpot = if type(attrName) == "string" then attrName else "Cliff Ledge"
						break
					end
				end
			end
		end

		if foundStallSpot then
			-- Cap fall speed so player grips/surfs along the cliff spot
			if vel.Y < Constants.STALL_MAX_FALL_SPEED then
				hrp.AssemblyLinearVelocity = Vector3.new(vel.X, Constants.STALL_MAX_FALL_SPEED, vel.Z)
			end
			if not isStalling then
				isStalling = true
				stallStartTime = now
				lastStallReportTime = now
				if animationController then
					animationController.SetLoop(char, "Stall", currentCharacterId)
				end
			end
			lastStallSpot = foundStallSpot
			local elapsed = now - stallStartTime
			if hudController then
				hudController.SetStallIndicator(true, foundStallSpot, elapsed)
			end
			if now - lastStallReportTime >= Constants.STALL_REWARD_INTERVAL then
				lastStallReportTime = now
				Remotes.Get().TechEvent:FireServer("Stall", lastStallSpot, elapsed)
			end
		else
			if isStalling then
				isStalling = false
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

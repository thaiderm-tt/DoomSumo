--!strict
-- Forced Over-the-Shoulder Shift-Lock + LeftAlt Mouse Unlock + Live Orbiting Arena Menu Camera + Impact Screen Shake.
-- Because Roblox's built-in EnableMouseLockOption is disabled, LeftShift is 100% dedicated to Sprint
-- while Shift-Lock is forced automatically on spawn and LeftAlt cleanly frees the mouse cursor!

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage.Shared.Constants)

local CameraController = {}

local localPlayer = Players.LocalPlayer
local shakeEndTime = 0
local shakeIntensity = 0
local shakeDuration = 0.01
local baseFOV = Constants.DEFAULT_FOV
local targetFOV = Constants.DEFAULT_FOV
local hitPunchFOV = 0

local menuCameraActive = true
local menuOrbitAngle = 0.65
local altUnlocked = false
local isUIOpenCallback: (() -> boolean)? = nil
local onMouseLockChanged: ((boolean) -> ())? = nil
local lastLockedState: boolean? = nil

function CameraController.SetMenuCamera(active: boolean)
	menuCameraActive = active
	local cam = Workspace.CurrentCamera
	if not active then
		altUnlocked = false
		if cam then
			cam.CameraType = Enum.CameraType.Custom
			local char = localPlayer.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if hum then
				cam.CameraSubject = hum
			end
		end
	end
end

function CameraController.IsMenuCameraActive(): boolean
	return menuCameraActive
end

function CameraController.SetUIOpenCheck(fn: () -> boolean)
	isUIOpenCallback = fn
end

function CameraController.SetOnMouseLockChanged(fn: (boolean) -> ())
	onMouseLockChanged = fn
end

function CameraController.IsMouseUnlocked(): boolean
	if menuCameraActive or altUnlocked then
		return true
	end
	if isUIOpenCallback and isUIOpenCallback() then
		return true
	end
	return false
end

function CameraController.SetBaseFOV(fov: number)
	baseFOV = math.clamp(fov, 60, 100)
	targetFOV = baseFOV
end

function CameraController.GetBaseFOV(): number
	return baseFOV
end

function CameraController.SetMouseSensitivity(mult: number)
	pcall(function()
		UserInputService.MouseDeltaSensitivity = math.clamp(mult, 0.2, 2.5)
	end)
end

function CameraController.GetAimDirection(): Vector3
	local cam = Workspace.CurrentCamera
	if not cam then
		return Vector3.new(0, 0, -1)
	end
	return cam.CFrame.LookVector
end

function CameraController.GetAimRaycast(maxDistance: number): Vector3
	local cam = Workspace.CurrentCamera
	if not cam then
		return Vector3.new(0, 100, 0)
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	local arena = Workspace:FindFirstChild("Arena")
	if arena then
		params.FilterDescendantsInstances = { arena }
	end

	local result = Workspace:Raycast(cam.CFrame.Position, cam.CFrame.LookVector * maxDistance, params)
	if result then
		return result.Position
	end
	return cam.CFrame.Position + cam.CFrame.LookVector * math.min(maxDistance, 75)
end

function CameraController.Shake(intensity: number, duration: number)
	shakeIntensity = math.max(shakeIntensity, intensity)
	shakeDuration = math.max(0.05, duration)
	shakeEndTime = os.clock() + shakeDuration
end

function CameraController.HitPunch(fovDip: number, shake: number, duration: number)
	hitPunchFOV = math.min(hitPunchFOV, -math.abs(fovDip))
	CameraController.Shake(shake, duration)
end

function CameraController.SetTargetFOV(fov: number)
	-- Respect user's custom baseFOV from Settings while preserving sprint/dash boost delta
	local delta = fov - Constants.DEFAULT_FOV
	targetFOV = math.clamp(baseFOV + delta, 55, 110)
end

function CameraController.Init()
	-- LeftAlt (or RightAlt) toggles mouse unlock cleanly!
	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if gameProcessed then
			return
		end
		if input.KeyCode == Enum.KeyCode.LeftAlt or input.KeyCode == Enum.KeyCode.RightAlt then
			if not menuCameraActive then
				altUnlocked = not altUnlocked
			end
		end
	end)

	localPlayer.CharacterAdded:Connect(function()
		if not menuCameraActive then
			altUnlocked = false
		end
	end)

	RunService.RenderStepped:Connect(function(dt: number)
		local cam = Workspace.CurrentCamera
		if not cam then
			return
		end

		-- 1. Live Orbiting Arena Menu / AFK Camera pointing at the active tournament ring!
		if menuCameraActive then
			cam.CameraType = Enum.CameraType.Scriptable
			menuOrbitAngle += dt * 0.14
			local center = Constants.ARENA_CENTER
			local eye = center + Vector3.new(
				math.cos(menuOrbitAngle) * 142,
				76 + math.sin(menuOrbitAngle * 1.5) * 8,
				math.sin(menuOrbitAngle) * 142
			)
			cam.CFrame = CFrame.lookAt(eye, center + Vector3.new(0, 6, 0))
			cam.FieldOfView = 62
			if UserInputService.MouseEnabled then
				UserInputService.MouseBehavior = Enum.MouseBehavior.Default
				UserInputService.MouseIconEnabled = true
			end
			if lastLockedState ~= false then
				lastLockedState = false
				if onMouseLockChanged then
					onMouseLockChanged(false)
				end
			end
			return
		end

		if cam.CameraType ~= Enum.CameraType.Custom then
			cam.CameraType = Enum.CameraType.Custom
		end

		-- 2. Forced Smooth Over-the-Shoulder Shift-Lock (unless LeftAlt or any UI is open!)
		local uiOpen = (isUIOpenCallback ~= nil and isUIOpenCallback())
		local shouldLock = (not altUnlocked) and (not uiOpen) and UserInputService.MouseEnabled

		if UserInputService.MouseEnabled then
			if shouldLock then
				UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
				UserInputService.MouseIconEnabled = false
			else
				UserInputService.MouseBehavior = Enum.MouseBehavior.Default
				UserInputService.MouseIconEnabled = true
			end
		end

		if lastLockedState ~= shouldLock then
			lastLockedState = shouldLock
			if onMouseLockChanged then
				onMouseLockChanged(shouldLock)
			end
		end

		local char = localPlayer.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if hum and hrp and hrp:IsA("BasePart") and hum.Health > 0 then
			if cam.CameraSubject ~= hum then
				cam.CameraSubject = hum
			end
			if shouldLock then
				hum.AutoRotate = false
				hum.CameraOffset = hum.CameraOffset:Lerp(Vector3.new(1.75, 0.35, 0), math.min(1, dt * 14))
				local look = cam.CFrame.LookVector
				local flat = Vector3.new(look.X, 0, look.Z)
				if flat.Magnitude > 0.05 and not hrp.Anchored then
					local desiredCF = CFrame.lookAt(hrp.Position, hrp.Position + flat.Unit)
					hrp.CFrame = hrp.CFrame:Lerp(desiredCF, math.min(1, dt * 24))
				end
			else
				hum.AutoRotate = true
				hum.CameraOffset = hum.CameraOffset:Lerp(Vector3.zero, math.min(1, dt * 12))
			end
		end

		-- 3. Smooth FOV & Impact Screen Shake
		hitPunchFOV = hitPunchFOV + (0 - hitPunchFOV) * math.min(1, dt * 16)
		local desired = targetFOV + hitPunchFOV
		cam.FieldOfView = cam.FieldOfView + (desired - cam.FieldOfView) * math.min(1, dt * 12)
		local now = os.clock()
		if now < shakeEndTime then
			local remaining = (shakeEndTime - now) / shakeDuration
			local mag = shakeIntensity * remaining
			local offset = Vector3.new(
				(math.random() * 2 - 1) * mag,
				(math.random() * 2 - 1) * mag,
				0
			)
			cam.CFrame = cam.CFrame * CFrame.new(offset)
		else
			shakeIntensity = 0
		end
	end)
end

return CameraController

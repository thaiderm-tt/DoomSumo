--!strict
-- Third-Person + Shift-Lock & First-Person zoom camera helper + impact screen shake.

local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Constants = require(ReplicatedStorage.Shared.Constants)

local CameraController = {}

local shakeEndTime = 0
local shakeIntensity = 0
local shakeDuration = 0.01
local targetFOV = Constants.DEFAULT_FOV
local hitPunchFOV = 0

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
	targetFOV = fov
end

function CameraController.Init()
	RunService.RenderStepped:Connect(function(dt: number)
		local cam = Workspace.CurrentCamera
		if not cam then
			return
		end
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

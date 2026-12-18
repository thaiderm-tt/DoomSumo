--!strict
-- Spawns and manages Sumo Training Dummies for Solo Practice & Lobby Warmup.

local Workspace = game:GetService("Workspace")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage.Shared.Constants)

local DummyService = {}

local dummiesFolder: Folder? = nil
local dummiesActive = false
local respawningSlots: { [number]: boolean } = {}
local onDummyRingOutCallback: ((Player?, string) -> ())? = nil

local DUMMY_OFFSETS = {
	Vector3.new(24, 4.5, -20),
	Vector3.new(-26, 4.5, -14),
	Vector3.new(0, 4.5, 28),
}

local function buildDummyRig(slotIndex: number): Model
	local model = Instance.new("Model")
	model.Name = "SumoDummy_" .. tostring(slotIndex)
	model:SetAttribute("IsDummy", true)
	model:SetAttribute("DummySlot", slotIndex)
	model:SetAttribute("DisplayName", "Sumo Dummy #" .. tostring(slotIndex))
	model:SetAttribute("HP", Constants.MAX_HP)
	model:SetAttribute("MaxHP", Constants.MAX_HP)
	model:SetAttribute("LastDamagedTime", 0)

	local spawnPos = Constants.ARENA_CENTER + DUMMY_OFFSETS[slotIndex]

	local hrp = Instance.new("Part")
	hrp.Name = "HumanoidRootPart"
	hrp.Size = Vector3.new(2.2, 2.2, 1.2)
	hrp.CFrame = CFrame.new(spawnPos)
	hrp.Color = Color3.fromRGB(235, 205, 165)
	hrp.Material = Enum.Material.SmoothPlastic
	hrp.Parent = model

	local torso = Instance.new("Part")
	torso.Name = "Torso"
	torso.Size = Vector3.new(2.4, 2.2, 1.3)
	torso.CFrame = hrp.CFrame
	torso.Color = Color3.fromRGB(220, 175, 130)
	torso.Material = Enum.Material.SmoothPlastic
	torso.CanCollide = true
	torso.Parent = model

	local mawashi = Instance.new("Part")
	mawashi.Name = "SumoBelt"
	mawashi.Size = Vector3.new(2.55, 0.75, 1.45)
	mawashi.CFrame = torso.CFrame * CFrame.new(0, -0.75, 0)
	mawashi.Color = Color3.fromRGB(40, 48, 92)
	mawashi.Material = Enum.Material.Fabric
	mawashi.CanCollide = false
	mawashi.Massless = true
	mawashi.Parent = model

	local head = Instance.new("Part")
	head.Name = "Head"
	head.Size = Vector3.new(1.5, 1.5, 1.5)
	head.Shape = Enum.PartType.Ball
	head.CFrame = torso.CFrame * CFrame.new(0, 1.85, 0)
	head.Color = Color3.fromRGB(235, 195, 150)
	head.Material = Enum.Material.SmoothPlastic
	head.CanCollide = false
	head.Massless = true
	head.Parent = model

	local leftArm = Instance.new("Part")
	leftArm.Name = "Left Arm"
	leftArm.Size = Vector3.new(0.9, 2.0, 0.9)
	leftArm.CFrame = torso.CFrame * CFrame.new(-1.65, 0.05, 0)
	leftArm.Color = Color3.fromRGB(225, 180, 135)
	leftArm.CanCollide = false
	leftArm.Massless = true
	leftArm.Parent = model

	local rightArm = Instance.new("Part")
	rightArm.Name = "Right Arm"
	rightArm.Size = Vector3.new(0.9, 2.0, 0.9)
	rightArm.CFrame = torso.CFrame * CFrame.new(1.65, 0.05, 0)
	rightArm.Color = Color3.fromRGB(225, 180, 135)
	rightArm.CanCollide = false
	rightArm.Massless = true
	rightArm.Parent = model

	local leftLeg = Instance.new("Part")
	leftLeg.Name = "Left Leg"
	leftLeg.Size = Vector3.new(1.0, 2.0, 1.0)
	leftLeg.CFrame = torso.CFrame * CFrame.new(-0.62, -2.0, 0)
	leftLeg.Color = Color3.fromRGB(225, 180, 135)
	leftLeg.CanCollide = true
	leftLeg.Parent = model

	local rightLeg = Instance.new("Part")
	rightLeg.Name = "Right Leg"
	rightLeg.Size = Vector3.new(1.0, 2.0, 1.0)
	rightLeg.CFrame = torso.CFrame * CFrame.new(0.62, -2.0, 0)
	rightLeg.Color = Color3.fromRGB(225, 180, 135)
	rightLeg.CanCollide = true
	rightLeg.Parent = model

	for _, limb in ipairs({ hrp, torso, mawashi, head, leftArm, rightArm, leftLeg, rightLeg }) do
		limb.CollisionGroup = "SumoDummy"
	end

	for _, limb in ipairs({ torso, mawashi, head, leftArm, rightArm, leftLeg, rightLeg }) do
		local w = Instance.new("WeldConstraint")
		w.Part0 = hrp
		w.Part1 = limb
		w.Parent = limb
	end

	local humanoid = Instance.new("Humanoid")
	humanoid.MaxHealth = Constants.MAX_HP
	humanoid.Health = Constants.MAX_HP
	humanoid.WalkSpeed = 0
	humanoid.JumpPower = 0
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.Parent = model

	model.PrimaryPart = hrp
	model.Parent = dummiesFolder

	pcall(function()
		hrp:SetNetworkOwner(nil)
	end)

	return model
end

function DummyService.SetActive(active: boolean)
	if dummiesActive == active then
		return
	end
	dummiesActive = active

	if not dummiesFolder then
		return
	end

	if active then
		for slot = 1, #DUMMY_OFFSETS do
			local name = "SumoDummy_" .. tostring(slot)
			if not dummiesFolder:FindFirstChild(name) and not respawningSlots[slot] then
				buildDummyRig(slot)
			end
		end
	else
		for _, child in ipairs(dummiesFolder:GetChildren()) do
			child:Destroy()
		end
		table.clear(respawningSlots)
	end
end

function DummyService.GetDummies(): { Model }
	local list: { Model } = {}
	if not dummiesFolder then
		return list
	end
	for _, child in ipairs(dummiesFolder:GetChildren()) do
		if child:IsA("Model") and child.PrimaryPart then
			table.insert(list, child)
		end
	end
	return list
end

function DummyService.Init(onRingOut: (Player?, string) -> ())
	onDummyRingOutCallback = onRingOut

	local existing = Workspace:FindFirstChild("TrainingDummies")
	if existing and existing:IsA("Folder") then
		dummiesFolder = existing
	else
		local f = Instance.new("Folder")
		f.Name = "TrainingDummies"
		f.Parent = Workspace
		dummiesFolder = f
	end

	RunService.Heartbeat:Connect(function(dt: number)
		if not dummiesActive or not dummiesFolder then
			return
		end
		local now = os.clock()
		for _, dummy in ipairs(dummiesFolder:GetChildren()) do
			if dummy:IsA("Model") then
				-- Out-of-combat HP regeneration on dummies
				local hp = tonumber(dummy:GetAttribute("HP")) or Constants.MAX_HP
				local maxHp = tonumber(dummy:GetAttribute("MaxHP")) or Constants.MAX_HP
				local lastDmg = tonumber(dummy:GetAttribute("LastDamagedTime")) or 0
				if hp < maxHp and (now - lastDmg) >= Constants.HP_REGEN_DELAY then
					local nextHp = math.min(maxHp, hp + Constants.HP_REGEN_PER_SEC * dt)
					dummy:SetAttribute("HP", nextHp)
					local hum = dummy:FindFirstChildOfClass("Humanoid")
					if hum then
						hum.Health = nextHp
					end
				end

				local hrp = dummy.PrimaryPart
				local timedOutOOB = false
				if hrp then
					local center = Constants.ARENA_CENTER
					local flatDist = Vector2.new(hrp.Position.X - center.X, hrp.Position.Z - center.Z).Magnitude
					local isOOB = (hrp.Position.Y < Constants.OOB_Y_THRESHOLD) or (flatDist > Constants.ARENA_RADIUS + Constants.OOB_RADIUS_BUFFER)
					if isOOB then
						local oobTime = (tonumber(dummy:GetAttribute("OOBTime")) or 0) + dt
						dummy:SetAttribute("OOBTime", oobTime)
						if oobTime >= 4.0 then
							timedOutOOB = true
						end
						if hrp.Position.Y < center.Y - 4 and flatDist > Constants.ARENA_RADIUS + 1 then
							local vel = hrp.AssemblyLinearVelocity
							if vel.Y > -35 then
								hrp.AssemblyLinearVelocity = Vector3.new(vel.X, -42, vel.Z)
							end
						end
					elseif dummy:GetAttribute("OOBTime") ~= 0 then
						dummy:SetAttribute("OOBTime", 0)
					end
				end
				if hrp and (hrp.Position.Y < Constants.KILL_PLANE_Y or timedOutOOB) then
					local slot = dummy:GetAttribute("DummySlot")
					local lastAttackerId = dummy:GetAttribute("LastAttackerUserId")
					local lastHitTime = dummy:GetAttribute("LastHitTime")
					local dummyName = "Sumo Dummy #" .. tostring(slot or 1)

					local killer: Player? = nil
					if type(lastAttackerId) == "number"
						and type(lastHitTime) == "number"
						and (os.clock() - lastHitTime) <= Constants.ASSIST_WINDOW
					then
						killer = Players:GetPlayerByUserId(lastAttackerId)
					end

					dummy:Destroy()

					if onDummyRingOutCallback then
						onDummyRingOutCallback(killer, dummyName)
					end

					if type(slot) == "number" and not respawningSlots[slot] then
						respawningSlots[slot] = true
						task.delay(2.5, function()
							respawningSlots[slot] = false
							if dummiesActive and dummiesFolder then
								buildDummyRig(slot)
							end
						end)
					end
				end
			end
		end
	end)
end

return DummyService

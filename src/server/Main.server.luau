--!strict
-- Server entry point for Anime Doom Sumo

local Players = game:GetService("Players")
local StarterPlayer = game:GetService("StarterPlayer")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Force KeyboardMouse movement on PC so ClickToMove NEVER hijacks MouseButton1 (M1)!
pcall(function()
	StarterPlayer.DevComputerMovementMode = Enum.DevComputerMovementMode.KeyboardMouse
	StarterPlayer.DevTouchMovementMode = Enum.DevTouchMovementMode.Thumbstick
end)

local Constants = require(ReplicatedStorage.Shared.Constants)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local ArenaBuilder = require(script.Parent.ArenaBuilder)
local PlayerDataService = require(script.Parent.PlayerDataService)
local WeaponService = require(script.Parent.WeaponService)
local DummyService = require(script.Parent.DummyService)
local CombatService = require(script.Parent.CombatService)
local ShopService = require(script.Parent.ShopService)
local RoundService = require(script.Parent.RoundService)

-- 1. Initialize Remotes & Arena
local remotes = Remotes.InitServer()
ArenaBuilder.Build()

-- 2. Initialize Services in strict dependency order
PlayerDataService.Init()
WeaponService.Init()

DummyService.Init(function(killer: Player?, dummyName: string)
	if killer then
		PlayerDataService.AddCoins(killer, Constants.COINS_DUMMY_RINGOUT)
		PlayerDataService.LogOnboardingStep(killer, 4, "FirstRingOut")
		CombatService.AddUltCharge(killer, Constants.ULT_GAIN_RINGOUT)
		remotes.FeedEvent:FireClient(killer, {
			Text = "Knocked out " .. dummyName .. "! (+" .. tostring(Constants.COINS_DUMMY_RINGOUT) .. " Coins)",
			Color = Color3.fromRGB(130, 235, 255),
		})
	end
end)

CombatService.Init(PlayerDataService, WeaponService, DummyService)
ShopService.Init(PlayerDataService, WeaponService, CombatService, RoundService.CanSwapWeaponLive)
RoundService.Init(ArenaBuilder, PlayerDataService, WeaponService, CombatService, DummyService)

-- 3. Equip avatar weapon & apply movement stats whenever a player character spawns
local function setupCharacter(player: Player, character: Model)
	local hum = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if hum then
		hum.WalkSpeed = Constants.BASE_WALK_SPEED
		hum.JumpPower = Constants.BASE_JUMP_POWER
		hum.UseJumpPower = true
		hum.MaxHealth = Constants.MAX_HP
		hum.Health = Constants.MAX_HP
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	end

	character:SetAttribute("HP", Constants.MAX_HP)
	character:SetAttribute("MaxHP", Constants.MAX_HP)
	character:SetAttribute("DisplayName", player.Name)

	-- Small yield so R15/R6 body parts finish assembling before welding
	task.wait(0.15)
	if character.Parent then
		local profile = PlayerDataService.GetProfile(player)
		WeaponService.EquipWeapon(character, profile.EquippedCharacter)
		CombatService.SyncCombatState(player)
	end
end

Players.PlayerAdded:Connect(function(player: Player)
	player.CharacterAdded:Connect(function(character: Model)
		setupCharacter(player, character)
	end)
	if player.Character then
		task.spawn(setupCharacter, player, player.Character)
	end
end)

for _, player in ipairs(Players:GetPlayers()) do
	player.CharacterAdded:Connect(function(character: Model)
		setupCharacter(player, character)
	end)
	if player.Character then
		task.spawn(setupCharacter, player, player.Character)
	end
end

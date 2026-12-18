--!strict
-- Client entry point for Anime Doom Sumo (v17.0 — Main Menu Live Arena Cam, Forced ShiftLock, LeftAlt, AFK, Fast Respawn)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local CharacterConfig = require(ReplicatedStorage.Shared.CharacterConfig)

local localPlayer = Players.LocalPlayer

local CameraController = require(script.Parent.CameraController)
local AnimationController = require(script.Parent.AnimationController)
local VFXController = require(script.Parent.VFXController)
local SoundController = require(script.Parent.SoundController)
local HUDController = require(script.Parent.HUDController)
local MovementController = require(script.Parent.MovementController)
local SkillController = require(script.Parent.SkillController)
local ShopUI = require(script.Parent.ShopUI)
local TitleMenuUI = require(script.Parent.TitleMenuUI)

local remotes = Remotes.Get()
local currentMode = "Menu"
local lastAliveCount = 0
local lastTotalCount = 1
local lastFighterDisplay = "Monkey D. Luffy"

-- Initialize Controllers
CameraController.Init()
AnimationController.Init()
VFXController.Init(AnimationController)
SoundController.Init()
ShopUI.Init()

-- Pause Respawn Countdown whenever Shop is open while Dead!
ShopUI.SetOnVisibilityChanged(function(isOpen: boolean)
	remotes.PlayerModeEvent:FireServer("SetShopPause", isOpen)
end)

TitleMenuUI.Init({
	OnPlay = function()
		ShopUI.SetOpen(false)
		remotes.PlayerModeEvent:FireServer("EnterPlay")
	end,
	OnOpenShop = function()
		ShopUI.Toggle()
	end,
	OnToggleAFK = function(wantAFK: boolean)
		ShopUI.SetOpen(false)
		remotes.PlayerModeEvent:FireServer("SetAFK", wantAFK)
	end,
	OnFOVChanged = function(fov: number)
		CameraController.SetBaseFOV(fov)
	end,
	OnSensChanged = function(sens: number)
		CameraController.SetMouseSensitivity(sens)
	end,
	OnSprintModeChanged = function(useToggle: boolean)
		MovementController.SetSprintToggleMode(useToggle)
	end,
})

HUDController.Init(
	function(slot: string, isDown: boolean)
		SkillController.TriggerSkill(slot, isDown)
	end,
	function()
		ShopUI.Toggle()
	end,
	function()
		MovementController.ToggleSprint()
	end,
	function()
		ShopUI.SetOpen(false)
		remotes.PlayerModeEvent:FireServer("SetAFK", currentMode ~= "AFK")
	end,
	function()
		ShopUI.SetOpen(false)
		remotes.PlayerModeEvent:FireServer("ReturnMenu")
	end,
	function()
		TitleMenuUI.ToggleSettings()
	end
)
HUDController.SetSoundController(SoundController)

CameraController.SetUIOpenCheck(function(): boolean
	return ShopUI.IsOpen() or TitleMenuUI.IsMenuOpen() or currentMode ~= "Playing"
end)
CameraController.SetOnMouseLockChanged(function(isLocked: boolean)
	HUDController.SetCrosshairVisible(isLocked)
end)

MovementController.Init(HUDController, CameraController, VFXController, AnimationController)
SkillController.Init(CameraController, MovementController, HUDController, AnimationController, VFXController, function()
	ShopUI.Toggle()
end, function()
	return ShopUI.IsOpen() or TitleMenuUI.IsMenuOpen() or currentMode ~= "Playing" or CameraController.IsMouseUnlocked()
end, SoundController)

-- Initial Menu state (orbiting live arena!)
CameraController.SetMenuCamera(true)
TitleMenuUI.SetMode("Menu")
HUDController.SetPlayerMode({ Mode = "Menu", KOs = 0, Deaths = 0 })

-- Wire Network Events
remotes.PlayerModeEvent.OnClientEvent:Connect(function(data: { [string]: any })
	if type(data) ~= "table" then
		return
	end
	local newMode = tostring(data.Mode or "Menu")
	currentMode = newMode

	local isLobbyCam = (newMode == "Menu" or newMode == "AFK")
	CameraController.SetMenuCamera(isLobbyCam)
	TitleMenuUI.SetMode(newMode)
	HUDController.SetPlayerMode(data)
	ShopUI.SetCanEquip(data.CanSwap == true, newMode)
end)

remotes.StateSync.OnClientEvent:Connect(function(data: { Profile: Types.PlayerProfile?, Combat: { [string]: any }? })
	if type(data) ~= "table" then
		return
	end
	if data.Profile then
		MovementController.SetCharacterId(data.Profile.EquippedCharacter)
		ShopUI.UpdateProfile(data.Profile)
		local def = CharacterConfig.Get(data.Profile.EquippedCharacter)
		lastFighterDisplay = def.DisplayName
		TitleMenuUI.UpdateLiveStats(lastAliveCount, lastTotalCount, lastFighterDisplay)
	end
	SkillController.UpdateState(data.Profile, data.Combat)
	HUDController.UpdateState(data.Profile, data.Combat)
end)

remotes.RoundUpdate.OnClientEvent:Connect(function(roundState: Types.RoundState)
	if type(roundState) == "table" then
		lastAliveCount = roundState.AliveCount
		lastTotalCount = roundState.TotalCount
		HUDController.UpdateRound(roundState)
		TitleMenuUI.UpdateLiveStats(lastAliveCount, lastTotalCount, lastFighterDisplay)
	end
end)

remotes.FeedEvent.OnClientEvent:Connect(function(eventData: { Text: string, Color: Color3? })
	if type(eventData) == "table" and type(eventData.Text) == "string" then
		HUDController.AddFeed(eventData.Text, eventData.Color)
	end
end)

remotes.BroadcastVFX.OnClientEvent:Connect(function(payload: Types.VFXPayload)
	if type(payload) == "table" then
		VFXController.HandlePayload(payload)
		SoundController.HandleVFX(payload, payload.UserId == localPlayer.UserId)
	end
end)

remotes.HitFeedback.OnClientEvent:Connect(function(payload: Types.HitFeedbackPayload)
	if type(payload) ~= "table" then
		return
	end
	VFXController.HandleHitFeedback(payload)
	SoundController.PlayHit(payload, payload.AttackerUserId == localPlayer.UserId or payload.TargetUserId == localPlayer.UserId)
	if payload.AttackerUserId == localPlayer.UserId then
		if MovementController.IsDashing() then
			MovementController.StopDashOnHit(payload.Position)
		end
		HUDController.OnDealtDamage(payload)
		CameraController.HitPunch(if payload.IsHeavy then 5.2 else 2.8, if payload.IsHeavy then 0.55 else 0.22, 0.14)
	end
	if payload.TargetUserId == localPlayer.UserId then
		HUDController.OnTookDamage(payload)
	end
end)

remotes.ApplyKnockback.OnClientEvent:Connect(function(velocity: Vector3, stunTime: number)
	if typeof(velocity) == "Vector3" then
		MovementController.ApplyKnockback(velocity, tonumber(stunTime) or 0.25)
	end
end)

-- Fetch initial profile & mode sync immediately
task.spawn(function()
	local ok, profile = pcall(function()
		return remotes.GetProfile:InvokeServer()
	end)
	if ok and type(profile) == "table" then
		MovementController.SetCharacterId(profile.EquippedCharacter)
		ShopUI.UpdateProfile(profile)
		SkillController.UpdateState(profile, nil)
		HUDController.UpdateState(profile, nil)
		local def = CharacterConfig.Get(profile.EquippedCharacter)
		lastFighterDisplay = def.DisplayName
		TitleMenuUI.UpdateLiveStats(lastAliveCount, lastTotalCount, lastFighterDisplay)
	end
	remotes.PlayerModeEvent:FireServer("RequestSync")
end)

--!strict
-- Client entry point for Anime Doom Sumo

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)

local localPlayer = Players.LocalPlayer

local CameraController = require(script.Parent.CameraController)
local AnimationController = require(script.Parent.AnimationController)
local VFXController = require(script.Parent.VFXController)
local HUDController = require(script.Parent.HUDController)
local MovementController = require(script.Parent.MovementController)
local SkillController = require(script.Parent.SkillController)
local ShopUI = require(script.Parent.ShopUI)

local remotes = Remotes.Get()

-- Initialize Controllers
CameraController.Init()
AnimationController.Init()
VFXController.Init(AnimationController)
ShopUI.Init()

HUDController.Init(function(slot: string, isDown: boolean)
	SkillController.TriggerSkill(slot, isDown)
end, function()
	ShopUI.Toggle()
end, function()
	MovementController.ToggleSprint()
end)

MovementController.Init(HUDController, CameraController, VFXController, AnimationController)
SkillController.Init(CameraController, MovementController, HUDController, AnimationController, VFXController, function()
	ShopUI.Toggle()
end, function()
	return ShopUI.IsOpen()
end)

-- Wire Network Events
remotes.StateSync.OnClientEvent:Connect(function(data: { Profile: Types.PlayerProfile?, Combat: { [string]: any }? })
	if type(data) ~= "table" then
		return
	end
	if data.Profile then
		MovementController.SetCharacterId(data.Profile.EquippedCharacter)
		ShopUI.UpdateProfile(data.Profile)
	end
	SkillController.UpdateState(data.Profile, data.Combat)
	HUDController.UpdateState(data.Profile, data.Combat)
end)

remotes.RoundUpdate.OnClientEvent:Connect(function(roundState: Types.RoundState)
	if type(roundState) == "table" then
		HUDController.UpdateRound(roundState)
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
	end
end)

remotes.HitFeedback.OnClientEvent:Connect(function(payload: Types.HitFeedbackPayload)
	if type(payload) ~= "table" then
		return
	end
	VFXController.HandleHitFeedback(payload)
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

-- Fetch initial profile immediately
task.spawn(function()
	local ok, profile = pcall(function()
		return remotes.GetProfile:InvokeServer()
	end)
	if ok and type(profile) == "table" then
		MovementController.SetCharacterId(profile.EquippedCharacter)
		ShopUI.UpdateProfile(profile)
		SkillController.UpdateState(profile, nil)
		HUDController.UpdateState(profile, nil)
	end
end)

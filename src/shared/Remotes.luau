--!strict
-- Centralized RemoteEvent and RemoteFunction registry

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Constants = require(script.Parent.Constants)

local Remotes = {}

export type RemoteMap = {
	UseSkill: RemoteEvent,
	ApplyKnockback: RemoteEvent,
	BroadcastVFX: RemoteEvent,
	HitFeedback: RemoteEvent,
	TechEvent: RemoteEvent,
	StateSync: RemoteEvent,
	RoundUpdate: RemoteEvent,
	FeedEvent: RemoteEvent,
	GuardState: RemoteEvent,
	UltMove: RemoteEvent,
	StudioDevAction: RemoteEvent,
	PlayerModeEvent: RemoteEvent,
	GetProfile: RemoteFunction,
	BuyCharacter: RemoteFunction,
	EquipCharacter: RemoteFunction,
	PromptGamePass: RemoteFunction,
}

local cachedRemotes: RemoteMap? = nil

function Remotes.InitServer(): RemoteMap
	local existing = ReplicatedStorage:FindFirstChild(Constants.REMOTES_FOLDER)
	local folder: Folder
	if existing and existing:IsA("Folder") then
		folder = existing
	else
		folder = Instance.new("Folder")
		folder.Name = Constants.REMOTES_FOLDER
		folder.Parent = ReplicatedStorage
	end

	local map: { [string]: Instance } = {}

	for _, eventName in ipairs(Constants.REMOTE_EVENTS) do
		local obj = folder:FindFirstChild(eventName)
		if not obj then
			local ev = Instance.new("RemoteEvent")
			ev.Name = eventName
			ev.Parent = folder
			obj = ev
		end
		map[eventName] = obj
	end

	for _, funcName in ipairs(Constants.REMOTE_FUNCTIONS) do
		local obj = folder:FindFirstChild(funcName)
		if not obj then
			local fn = Instance.new("RemoteFunction")
			fn.Name = funcName
			fn.Parent = folder
			obj = fn
		end
		map[funcName] = obj
	end

	cachedRemotes = map :: any
	return map :: any
end

function Remotes.Get(): RemoteMap
	if cachedRemotes then
		return cachedRemotes
	end

	local folder = ReplicatedStorage:WaitForChild(Constants.REMOTES_FOLDER, 15)
	assert(folder, "Remotes folder was not initialized by server")

	local map: { [string]: Instance } = {}
	for _, eventName in ipairs(Constants.REMOTE_EVENTS) do
		map[eventName] = folder:WaitForChild(eventName, 15)
	end
	for _, funcName in ipairs(Constants.REMOTE_FUNCTIONS) do
		map[funcName] = folder:WaitForChild(funcName, 15)
	end

	cachedRemotes = map :: any
	return map :: any
end

return Remotes

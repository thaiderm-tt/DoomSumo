--!strict
-- Player Data, DataStore persistence, GamePass ownership sync,
-- Pre-Roll Ad Player.Presence gating, and Creator Hub Analytics Funnels.

local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local MarketplaceService = game:GetService("MarketplaceService")
local AnalyticsService = game:GetService("AnalyticsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local CharacterConfig = require(ReplicatedStorage.Shared.CharacterConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local PlayerDataService = {}

local DATASTORE_NAME = "AnimeDoomSumo_v1"
local dataStore: DataStore? = nil
do
	local ok, ds = pcall(function()
		return DataStoreService:GetDataStore(DATASTORE_NAME)
	end)
	if ok then
		dataStore = ds
	end
end

local profiles: { [number]: Types.PlayerProfile } = {}
local readyPlayers: { [number]: boolean } = {}
local loggedSteps: { [number]: { [number]: boolean } } = {}
local readyCallbacks: { (Player) -> () } = {}

local function createDefaultProfile(): Types.PlayerProfile
	return {
		Coins = 0,
		OwnedCharacters = {
			Luffy = true,
		},
		EquippedCharacter = "Luffy",
		Wins = 0,
		RingOuts = 0,
		Deaths = 0,
		BestStallTime = 0,
		OnboardingStep = 0,
	}
end

local function sanitizeProfile(raw: any): Types.PlayerProfile
	local profile = createDefaultProfile()
	if type(raw) ~= "table" then
		return profile
	end

	if type(raw.Coins) == "number" then
		profile.Coins = math.max(0, math.floor(raw.Coins))
	end
	if type(raw.OwnedCharacters) == "table" then
		for id, owned in pairs(raw.OwnedCharacters) do
			if owned == true and CharacterConfig.IsValid(id) then
				profile.OwnedCharacters[id] = true
			end
		end
	end
	profile.OwnedCharacters.Luffy = true

	if type(raw.EquippedCharacter) == "string"
		and CharacterConfig.IsValid(raw.EquippedCharacter)
		and profile.OwnedCharacters[raw.EquippedCharacter]
	then
		profile.EquippedCharacter = raw.EquippedCharacter :: Types.CharacterId
	end
	if type(raw.Wins) == "number" then
		profile.Wins = math.max(0, math.floor(raw.Wins))
	end
	if type(raw.RingOuts) == "number" then
		profile.RingOuts = math.max(0, math.floor(raw.RingOuts))
	end
	if type(raw.Deaths) == "number" then
		profile.Deaths = math.max(0, math.floor(raw.Deaths))
	end
	if type(raw.BestStallTime) == "number" then
		profile.BestStallTime = math.max(0, raw.BestStallTime)
	end
	if type(raw.OnboardingStep) == "number" then
		profile.OnboardingStep = math.max(0, math.floor(raw.OnboardingStep))
	end

	return profile
end

local function loadProfile(player: Player): Types.PlayerProfile
	local key = "Player_" .. tostring(player.UserId)
	local rawData: any = nil
	if dataStore then
		local ok, result = pcall(function()
			return (dataStore :: DataStore):GetAsync(key)
		end)
		if ok then
			rawData = result
		end
	end

	local profile = sanitizeProfile(rawData)

	for _, charId in ipairs(CharacterConfig.Order) do
		local def = CharacterConfig.Get(charId)
		if def.GamePassId > 0 and not profile.OwnedCharacters[charId] then
			local ok, owns = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(player.UserId, def.GamePassId)
			end)
			if ok and owns then
				profile.OwnedCharacters[charId] = true
			end
		end
	end

	return profile
end

local function saveProfile(player: Player)
	local profile = profiles[player.UserId]
	if not profile or not dataStore then
		return
	end
	local key = "Player_" .. tostring(player.UserId)
	pcall(function()
		(dataStore :: DataStore):SetAsync(key, profile)
	end)
end

local function updateLeaderstats(player: Player)
	local profile = profiles[player.UserId]
	if not profile then
		return
	end
	local ls = player:FindFirstChild("leaderstats")
	if not ls then
		ls = Instance.new("Folder")
		ls.Name = "leaderstats"
		ls.Parent = player

		local koVal = Instance.new("IntValue")
		koVal.Name = "KOs"
		koVal.Parent = ls

		local deathsVal = Instance.new("IntValue")
		deathsVal.Name = "Deaths"
		deathsVal.Parent = ls

		local coinsVal = Instance.new("IntValue")
		coinsVal.Name = "Coins"
		coinsVal.Parent = ls
	end

	local koVal = ls:FindFirstChild("KOs")
	if koVal and koVal:IsA("IntValue") then
		koVal.Value = profile.RingOuts
	end
	local deathsVal = ls:FindFirstChild("Deaths")
	if deathsVal and deathsVal:IsA("IntValue") then
		deathsVal.Value = profile.Deaths
	end
	local coinsVal = ls:FindFirstChild("Coins")
	if coinsVal and coinsVal:IsA("IntValue") then
		coinsVal.Value = profile.Coins
	end
end

function PlayerDataService.LogOnboardingStep(player: Player, stepNumber: number, stepName: string)
	local userSteps = loggedSteps[player.UserId]
	if not userSteps then
		userSteps = {}
		loggedSteps[player.UserId] = userSteps
	end
	if userSteps[stepNumber] then
		return
	end
	userSteps[stepNumber] = true

	local profile = profiles[player.UserId]
	if profile and stepNumber > profile.OnboardingStep then
		profile.OnboardingStep = stepNumber
	end

	pcall(function()
		AnalyticsService:LogOnboardingFunnelStepEvent(player, stepNumber, stepName)
	end)
end

function PlayerDataService.SyncProfile(player: Player, extraCombatState: { [string]: any }?)
	local profile = profiles[player.UserId]
	if not profile then
		return
	end
	updateLeaderstats(player)
	local remotes = Remotes.Get()
	remotes.StateSync:FireClient(player, {
		Profile = profile,
		Combat = extraCombatState,
	})
end

function PlayerDataService.GetProfile(player: Player): Types.PlayerProfile
	local existing = profiles[player.UserId]
	if existing then
		return existing
	end
	local loaded = loadProfile(player)
	profiles[player.UserId] = loaded
	return loaded
end

function PlayerDataService.IsReady(player: Player): boolean
	return readyPlayers[player.UserId] == true
end

function PlayerDataService.GetReadyPlayers(): { Player }
	local list: { Player } = {}
	for _, player in ipairs(Players:GetPlayers()) do
		if readyPlayers[player.UserId] then
			table.insert(list, player)
		end
	end
	return list
end

function PlayerDataService.OnPlayerReady(callback: (Player) -> ())
	table.insert(readyCallbacks, callback)
end

function PlayerDataService.AddCoins(player: Player, amount: number): number
	if amount <= 0 then
		return PlayerDataService.GetProfile(player).Coins
	end
	local profile = PlayerDataService.GetProfile(player)
	profile.Coins += math.floor(amount)
	PlayerDataService.SyncProfile(player)
	return profile.Coins
end

function PlayerDataService.SpendCoins(player: Player, amount: number): boolean
	local profile = PlayerDataService.GetProfile(player)
	if amount < 0 or profile.Coins < amount then
		return false
	end
	profile.Coins -= math.floor(amount)
	PlayerDataService.SyncProfile(player)
	return true
end

function PlayerDataService.UnlockCharacter(player: Player, characterId: Types.CharacterId): boolean
	if not CharacterConfig.IsValid(characterId) then
		return false
	end
	local profile = PlayerDataService.GetProfile(player)
	profile.OwnedCharacters[characterId] = true
	PlayerDataService.LogOnboardingStep(player, 6, "UnlockedCharacter")
	PlayerDataService.SyncProfile(player)
	return true
end

function PlayerDataService.EquipCharacter(player: Player, characterId: Types.CharacterId): boolean
	if not CharacterConfig.IsValid(characterId) then
		return false
	end
	local profile = PlayerDataService.GetProfile(player)
	if not profile.OwnedCharacters[characterId] then
		return false
	end
	profile.EquippedCharacter = characterId
	PlayerDataService.SyncProfile(player)
	return true
end

function PlayerDataService.RecordWin(player: Player)
	local profile = PlayerDataService.GetProfile(player)
	profile.Wins += 1
	PlayerDataService.SyncProfile(player)
end

function PlayerDataService.RecordRingOut(player: Player)
	local profile = PlayerDataService.GetProfile(player)
	profile.RingOuts += 1
	PlayerDataService.LogOnboardingStep(player, 4, "FirstRingOut")
	PlayerDataService.SyncProfile(player)
end

function PlayerDataService.RecordDeath(player: Player)
	local profile = PlayerDataService.GetProfile(player)
	profile.Deaths += 1
	PlayerDataService.SyncProfile(player)
end

function PlayerDataService.RecordStall(player: Player, duration: number)
	local profile = PlayerDataService.GetProfile(player)
	if duration > profile.BestStallTime then
		profile.BestStallTime = math.floor(duration * 10) / 10
	end
end

local function markPlayerReady(player: Player)
	if not player.Parent or readyPlayers[player.UserId] then
		return
	end
	readyPlayers[player.UserId] = true
	PlayerDataService.GetProfile(player)
	PlayerDataService.LogOnboardingStep(player, 1, "Joined")
	PlayerDataService.SyncProfile(player)

	for _, cb in ipairs(readyCallbacks) do
		task.spawn(cb, player)
	end
end

-- Safe Pre-Roll Ad gating via Player.Presence (falls back cleanly if Presence is unavailable)
local function waitForPresenceConnected(player: Player)
	local ok, presence = pcall(function()
		return (player :: any).Presence
	end)

	if not ok or presence == nil or tostring(presence) == "Connected" then
		markPlayerReady(player)
		return
	end

	local conn: RBXScriptConnection? = nil
	local sigOk, signal = pcall(function()
		return player:GetPropertyChangedSignal("Presence")
	end)

	if sigOk and signal then
		conn = signal:Connect(function()
			local checkOk, current = pcall(function()
				return (player :: any).Presence
			end)
			if checkOk and tostring(current) == "Connected" then
				if conn then
					conn:Disconnect()
					conn = nil
				end
				markPlayerReady(player)
			end
		end)
	else
		markPlayerReady(player)
	end
end

function PlayerDataService.Init()
	Players.PlayerAdded:Connect(function(player: Player)
		profiles[player.UserId] = loadProfile(player)
		loggedSteps[player.UserId] = {}
		updateLeaderstats(player)
		waitForPresenceConnected(player)
	end)

	Players.PlayerRemoving:Connect(function(player: Player)
		saveProfile(player)
		profiles[player.UserId] = nil
		readyPlayers[player.UserId] = nil
		loggedSteps[player.UserId] = nil
	end)

	for _, player in ipairs(Players:GetPlayers()) do
		if not profiles[player.UserId] then
			profiles[player.UserId] = loadProfile(player)
			loggedSteps[player.UserId] = {}
			updateLeaderstats(player)
			waitForPresenceConnected(player)
		end
	end

	game:BindToClose(function()
		for _, player in ipairs(Players:GetPlayers()) do
			saveProfile(player)
		end
	end)
end

return PlayerDataService

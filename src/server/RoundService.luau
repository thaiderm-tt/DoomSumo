--!strict
-- Authoritative Arena Flow Manager for Anime Doom Sumo (v17.0):
-- • Main Menu / AFK Spectate parking (safe in Spectator Pavilion watching live arena)
-- • Fast 3s Respawn Countdown that PAUSES while choosing a character in Shop
-- • Death-only character switching (CanSwapCharacter = Menu / Dead / AFK only)
-- • Full 100% HP + Spawn Shield on spawn (breaks instantly on movement or skill use)
-- • 10-second Out-of-Bounds countdown -> death + shallower Kill Plane
-- • Real KO & Death tracking synced to leaderstats & HUD

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local Constants = require(ReplicatedStorage.Shared.Constants)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local RoundService = {}

type PlayerArenaMode = "Menu" | "Playing" | "Dead" | "AFK"

local playerMode: { [number]: PlayerArenaMode } = {}
local respawnLeft: { [number]: number } = {}
local shopPaused: { [number]: boolean } = {}
local oobRemaining: { [number]: number } = {}
local dyingPlayers: { [number]: boolean } = {}
local spawnCounter = 0

local arenaBuilder: any = nil
local playerDataService: any = nil
local weaponService: any = nil
local combatService: any = nil
local dummyService: any = nil

local function sendFeed(text: string, color: Color3?)
	Remotes.Get().FeedEvent:FireAllClients({
		Text = text,
		Color = color or Color3.fromRGB(255, 225, 130),
	})
end

local function pushPlayerMode(player: Player)
	if not player.Parent then
		return
	end
	local uid = player.UserId
	local mode = playerMode[uid] or "Menu"
	local profile = if playerDataService then playerDataService.GetProfile(player) else nil
	Remotes.Get().PlayerModeEvent:FireClient(player, {
		Mode = mode,
		RespawnLeft = math.max(0, respawnLeft[uid] or 0),
		RespawnPaused = shopPaused[uid] == true,
		CanSwap = (mode ~= "Playing"),
		HasSpawnShield = if combatService then combatService.HasSpawnShield(player) else false,
		KOs = if profile then profile.RingOuts else 0,
		Deaths = if profile then profile.Deaths else 0,
	})
end

local function countPlaying(): number
	local n = 0
	for uid, mode in pairs(playerMode) do
		if mode == "Playing" then
			local p = Players:GetPlayerByUserId(uid)
			if p and p.Parent then
				n += 1
			else
				playerMode[uid] = nil
			end
		end
	end
	return n
end

local function broadcastArenaStatus()
	local playingCount = countPlaying()
	local totalPlayers = #Players:GetPlayers()
	local phase: Types.RoundPhase = if playingCount >= 2 then "Active" else "Practice"
	local msg = if playingCount >= 2
		then ("LIVE ARENA — " .. tostring(playingCount) .. " Fighters Battling!")
		else "GRAND COLOSSEUM — Practice & Fight Friends!"
	Remotes.Get().RoundUpdate:FireAllClients({
		Phase = phase,
		Message = msg,
		TimeLeft = 0,
		AliveCount = playingCount,
		TotalCount = totalPlayers,
	})
	if dummyService then
		dummyService.SetActive(playingCount < 2)
	end
end

local function teleportPlayerToCFrame(player: Player, targetCF: CFrame)
	local char = player.Character
	if not char then
		return
	end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then
		hrp.AssemblyLinearVelocity = Vector3.zero
		hrp.AssemblyAngularVelocity = Vector3.zero
		char:PivotTo(targetCF)
	end
end

local function parkInSpectator(player: Player)
	local char = player.Character
	if not char then
		return
	end
	char:SetAttribute("OOBTimeLeft", 0)
	combatService.BreakSpawnShield(player)
	teleportPlayerToCFrame(player, CFrame.new(Constants.SPECTATOR_POS + Vector3.new(math.random(-8, 8), 2, math.random(-6, 6))))
end

local function spawnIntoArena(player: Player)
	if not player.Parent then
		return
	end
	local uid = player.UserId
	playerMode[uid] = "Playing"
	respawnLeft[uid] = nil
	shopPaused[uid] = false
	oobRemaining[uid] = nil
	dyingPlayers[uid] = nil

	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not char or not hum or hum.Health <= 0 or not hrp then
		player:LoadCharacter()
		char = player.Character or player.CharacterAdded:Wait()
		task.wait(0.15)
	end
	if not player.Parent or playerMode[uid] ~= "Playing" then
		return
	end

	spawnCounter += 1
	local cf = arenaBuilder.GetSpawnCFrame(spawnCounter)
	teleportPlayerToCFrame(player, cf)

	if player.Character then
		player.Character:SetAttribute("OOBTimeLeft", 0)
		local profile = playerDataService.GetProfile(player)
		weaponService.EquipWeapon(player.Character, profile.EquippedCharacter)
	end

	combatService.ResetPlayerCombat(player)
	combatService.GrantSpawnShield(player)
	pushPlayerMode(player)
	broadcastArenaStatus()
end

function RoundService.CanSwapCharacter(player: Player?): boolean
	if not player then
		return false
	end
	local mode = playerMode[player.UserId] or "Menu"
	return mode ~= "Playing"
end

function RoundService.GetPlayerMode(player: Player): string
	return playerMode[player.UserId] or "Menu"
end

local function handlePlayerDeath(victim: Player, cause: string)
	local uid = victim.UserId
	if dyingPlayers[uid] then
		return
	end
	if playerMode[uid] ~= "Playing" then
		return
	end

	dyingPlayers[uid] = true
	oobRemaining[uid] = nil
	playerMode[uid] = "Dead"
	respawnLeft[uid] = Constants.RESPAWN_COUNTDOWN_SECONDS
	combatService.BreakSpawnShield(victim)

	local char = victim.Character
	if char then
		char:SetAttribute("OOBTimeLeft", 0)
		local hum = char:FindFirstChildOfClass("Humanoid")
		if hum and hum.Health > 0 then
			hum.Health = 0
		end
	end

	-- Record real Death + real KO credit
	playerDataService.RecordDeath(victim)
	local killerId, killerName = combatService.ConsumeLastAttacker(victim)
	if killerId then
		local killer = Players:GetPlayerByUserId(killerId)
		if killer and killer ~= victim then
			playerDataService.AddCoins(killer, Constants.COINS_RINGOUT)
			playerDataService.RecordRingOut(killer)
			combatService.AddUltCharge(killer, Constants.ULT_GAIN_RINGOUT)
			pushPlayerMode(killer)
			sendFeed(
				killer.DisplayName .. " KO'd " .. victim.DisplayName .. "! (+" .. tostring(Constants.COINS_RINGOUT) .. " Coins)",
				Color3.fromRGB(255, 115, 92)
			)
		else
			sendFeed((killerName or "Someone") .. " KO'd " .. victim.DisplayName .. "!", Color3.fromRGB(255, 115, 92))
		end
	else
		local msg = if cause == "OOB"
			then (victim.DisplayName .. " died Out of Bounds (10s)!")
			else (victim.DisplayName .. " fell off the arena!")
		sendFeed(msg, Color3.fromRGB(185, 195, 215))
	end

	pushPlayerMode(victim)
	broadcastArenaStatus()
end

local function hookPlayerCharacter(player: Player, char: Model)
	local hum = char:WaitForChild("Humanoid", 10) :: Humanoid?
	if not hum then
		return
	end
	hum.Died:Connect(function()
		if playerMode[player.UserId] == "Playing" then
			handlePlayerDeath(player, "Died")
		end
	end)

	-- Keep newly joined / Menu / AFK players safely parked in Spectator Pavilion
	task.defer(function()
		task.wait(0.1)
		local mode = playerMode[player.UserId] or "Menu"
		if mode == "Menu" or mode == "AFK" then
			parkInSpectator(player)
		end
	end)
end

function RoundService.Init(aBuilder: any, pData: any, wService: any, cService: any, dService: any)
	arenaBuilder = aBuilder
	playerDataService = pData
	weaponService = wService
	combatService = cService
	dummyService = dService

	-- Client -> Server player mode controls (Play, Menu, AFK, Pause Respawn for Shop, Break Spawn Shield)
	Remotes.Get().PlayerModeEvent.OnServerEvent:Connect(function(player: Player, action: any, arg: any)
		if type(action) ~= "string" then
			return
		end
		local uid = player.UserId
		if action == "EnterPlay" then
			if playerMode[uid] == "Menu" or playerMode[uid] == "AFK" then
				task.spawn(spawnIntoArena, player)
			end
		elseif action == "ReturnMenu" then
			playerMode[uid] = "Menu"
			respawnLeft[uid] = nil
			shopPaused[uid] = false
			oobRemaining[uid] = nil
			dyingPlayers[uid] = nil
			parkInSpectator(player)
			pushPlayerMode(player)
			broadcastArenaStatus()
		elseif action == "SetAFK" then
			local wantAFK = (arg == true)
			if wantAFK then
				playerMode[uid] = "AFK"
				respawnLeft[uid] = nil
				shopPaused[uid] = false
				oobRemaining[uid] = nil
				dyingPlayers[uid] = nil
				parkInSpectator(player)
				pushPlayerMode(player)
				broadcastArenaStatus()
			else
				task.spawn(spawnIntoArena, player)
			end
		elseif action == "SetShopPause" then
			shopPaused[uid] = (arg == true)
			pushPlayerMode(player)
		elseif action == "BreakSpawnShield" then
			if combatService.HasSpawnShield(player) then
				combatService.BreakSpawnShield(player)
				pushPlayerMode(player)
			end
		elseif action == "RequestSync" then
			pushPlayerMode(player)
		end
	end)

	local function registerPlayer(player: Player)
		local uid = player.UserId
		playerMode[uid] = "Menu"
		respawnLeft[uid] = nil
		shopPaused[uid] = false
		oobRemaining[uid] = nil
		dyingPlayers[uid] = nil

		player.CharacterAdded:Connect(function(char: Model)
			hookPlayerCharacter(player, char)
		end)
		if player.Character then
			task.spawn(hookPlayerCharacter, player, player.Character)
		end
		task.delay(0.35, function()
			pushPlayerMode(player)
			broadcastArenaStatus()
		end)
	end

	Players.PlayerAdded:Connect(registerPlayer)
	for _, existing in ipairs(Players:GetPlayers()) do
		registerPlayer(existing)
	end

	Players.PlayerRemoving:Connect(function(player: Player)
		local uid = player.UserId
		playerMode[uid] = nil
		respawnLeft[uid] = nil
		shopPaused[uid] = nil
		oobRemaining[uid] = nil
		dyingPlayers[uid] = nil
		broadcastArenaStatus()
	end)

	-- Heartbeat monitor: Kill Plane, 10s Out-of-Bounds, Spawn Shield auto-break on move, & Respawn Countdown!
	local syncAccum = 0
	RunService.Heartbeat:Connect(function(dt: number)
		local center = Constants.ARENA_CENTER
		local maxFlat = Constants.ARENA_RADIUS + Constants.OOB_RADIUS_BUFFER
		syncAccum += dt
		local shouldPushTimer = (syncAccum >= 0.12)
		if shouldPushTimer then
			syncAccum = 0
		end

		for _, player in ipairs(Players:GetPlayers()) do
			local uid = player.UserId
			local mode = playerMode[uid] or "Menu"

			if mode == "Dead" then
				if not shopPaused[uid] then
					local rem = (respawnLeft[uid] or Constants.RESPAWN_COUNTDOWN_SECONDS) - dt
					respawnLeft[uid] = rem
					if rem <= 0 then
						respawnLeft[uid] = 0
						task.spawn(spawnIntoArena, player)
						continue
					end
				end
				if shouldPushTimer then
					pushPlayerMode(player)
				end
				continue
			end

			if mode == "Menu" or mode == "AFK" then
				local char = player.Character
				local hrp = char and char:FindFirstChild("HumanoidRootPart")
				if hrp and hrp:IsA("BasePart") then
					if (hrp.Position - Constants.SPECTATOR_POS).Magnitude > 26 then
						parkInSpectator(player)
					end
				end
				continue
			end

			if mode ~= "Playing" or dyingPlayers[uid] then
				continue
			end

			local char = player.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if not char or not hrp or not hrp:IsA("BasePart") or not hum or hum.Health <= 0 then
				continue
			end

			-- Break Spawn Shield the instant the player moves!
			if combatService.HasSpawnShield(player) then
				if hum.MoveDirection.Magnitude > 0.08 or hrp.AssemblyLinearVelocity.Y > 8 then
					combatService.BreakSpawnShield(player)
					pushPlayerMode(player)
				end
			end

			if combatService.IsPlayerInUltimate(player) then
				continue
			end

			local pos = hrp.Position
			if pos.Y < Constants.KILL_PLANE_Y then
				handlePlayerDeath(player, "Fall")
				continue
			end

			local flatDist = Vector2.new(pos.X - center.X, pos.Z - center.Z).Magnitude
			local isOOB = (pos.Y < Constants.OOB_Y_THRESHOLD) or (flatDist > maxFlat)
			if isOOB then
				local rem = oobRemaining[uid] or Constants.OOB_COUNTDOWN_SECONDS
				rem -= dt
				oobRemaining[uid] = rem
				char:SetAttribute("OOBTimeLeft", math.max(0, rem))
				if rem <= 0 then
					handlePlayerDeath(player, "OOB")
				end
			elseif oobRemaining[uid] ~= nil then
				oobRemaining[uid] = nil
				char:SetAttribute("OOBTimeLeft", 0)
			end
		end
	end)
end

return RoundService

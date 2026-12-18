--!strict
-- Manages Solo Practice Mode (< 2 ready players) and Competitive Sumo Rounds (>= 2 ready players).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local Constants = require(ReplicatedStorage.Shared.Constants)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local RoundService = {}

local currentPhase: Types.RoundPhase = "Practice"
local alivePlayers: { [number]: boolean } = {}
local roundParticipants: { [number]: boolean } = {}
local timeLeft = 0
local statusMessage = "Solo Practice — Push Dummies & Master Bounce/Stall!"

local arenaBuilder: any = nil
local playerDataService: any = nil
local weaponService: any = nil
local combatService: any = nil
local dummyService: any = nil

local function countAlive(): (number, Player?)
	local count = 0
	local lastAlive: Player? = nil
	for userId, isAlive in pairs(alivePlayers) do
		if isAlive then
			local p = Players:GetPlayerByUserId(userId)
			if p and p.Parent then
				count += 1
				lastAlive = p
			else
				alivePlayers[userId] = nil
			end
		end
	end
	return count, lastAlive
end

local function broadcastRound()
	local aliveCount = countAlive()
	local totalReady = #playerDataService.GetReadyPlayers()
	local payload: Types.RoundState = {
		Phase = currentPhase,
		Message = statusMessage,
		TimeLeft = math.max(0, math.ceil(timeLeft)),
		AliveCount = aliveCount,
		TotalCount = totalReady,
	}
	Remotes.Get().RoundUpdate:FireAllClients(payload)
end

local function sendFeed(text: string, color: Color3?)
	Remotes.Get().FeedEvent:FireAllClients({
		Text = text,
		Color = color or Color3.fromRGB(255, 225, 130),
	})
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

local function respawnOnRing(player: Player, spawnIndex: number)
	if not player.Character or not player.Character:FindFirstChild("HumanoidRootPart") then
		player:LoadCharacter()
		return
	end
	local cf = arenaBuilder.GetSpawnCFrame(spawnIndex)
	teleportPlayerToCFrame(player, cf)
	local profile = playerDataService.GetProfile(player)
	weaponService.EquipWeapon(player.Character, profile.EquippedCharacter)
	combatService.ResetPlayerCombat(player)
end

function RoundService.CanSwapWeaponLive(): boolean
	return currentPhase ~= "Active"
end

local function handlePlayerRingOut(victim: Player)
	local killerId, killerName = combatService.ConsumeLastAttacker(victim)
	if killerId then
		local killer = Players:GetPlayerByUserId(killerId)
		if killer and killer ~= victim then
			playerDataService.AddCoins(killer, Constants.COINS_RINGOUT)
			playerDataService.RecordRingOut(killer)
			combatService.AddUltCharge(killer, Constants.ULT_GAIN_RINGOUT)
			sendFeed(
				killer.Name .. " knocked out " .. victim.Name .. "! (+" .. tostring(Constants.COINS_RINGOUT) .. " Coins)",
				Color3.fromRGB(255, 120, 95)
			)
		else
			sendFeed((killerName or "Someone") .. " knocked out " .. victim.Name .. "!", Color3.fromRGB(255, 120, 95))
		end
	else
		sendFeed(victim.Name .. " fell off the ring!", Color3.fromRGB(185, 195, 215))
	end

	if currentPhase == "Active" then
		alivePlayers[victim.UserId] = nil
		teleportPlayerToCFrame(victim, CFrame.new(Constants.SPECTATOR_POS))
		broadcastRound()
	else
		-- Practice or Intermission: instant respawn back onto the ring!
		respawnOnRing(victim, math.random(1, 12))
	end
end

function RoundService.Init(aBuilder: any, pData: any, wService: any, cService: any, dService: any)
	arenaBuilder = aBuilder
	playerDataService = pData
	weaponService = wService
	combatService = cService
	dummyService = dService

	-- Handle Dummy Ring-Outs in Solo Practice / Intermission
	-- (DummyService callback is wired in Main, or via helper exposed below)

	-- Monitor Ring-Outs every Heartbeat
	RunService.Heartbeat:Connect(function()
		for _, player in ipairs(Players:GetPlayers()) do
			if not playerDataService.IsReady(player) then
				continue
			end
			if currentPhase == "Active" and not alivePlayers[player.UserId] then
				continue
			end
			if combatService.IsPlayerInUltimate(player) then
				continue
			end

			local char = player.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			if hrp and hrp:IsA("BasePart") and hrp.Position.Y < Constants.KILL_PLANE_Y then
				handlePlayerRingOut(player)
			end
		end
	end)

	Players.PlayerRemoving:Connect(function(player: Player)
		alivePlayers[player.UserId] = nil
		roundParticipants[player.UserId] = nil
	end)

	-- Main Round Loop
	task.spawn(function()
		while true do
			local ready = playerDataService.GetReadyPlayers()

			if #ready < Constants.MIN_PLAYERS_FOR_ROUND then
				currentPhase = "Practice"
				timeLeft = 0
				statusMessage = "Solo Practice — Push Dummies & Practice Bounce / Stall!"
				dummyService.SetActive(true)
				table.clear(alivePlayers)
				broadcastRound()
				task.wait(1.0)
			else
				-- Intermission
				currentPhase = "Intermission"
				dummyService.SetActive(true)
				table.clear(alivePlayers)
				timeLeft = Constants.INTERMISSION_TIME
				while timeLeft > 0 do
					local nowReady = playerDataService.GetReadyPlayers()
					if #nowReady < Constants.MIN_PLAYERS_FOR_ROUND then
						break
					end
					statusMessage = "Next Sumo Round starting in " .. tostring(math.ceil(timeLeft)) .. "s!"
					broadcastRound()
					task.wait(1.0)
					timeLeft -= 1
				end

				ready = playerDataService.GetReadyPlayers()
				if #ready < Constants.MIN_PLAYERS_FOR_ROUND then
					continue
				end

				-- Active Round
				currentPhase = "Active"
				dummyService.SetActive(false)
				table.clear(alivePlayers)
				table.clear(roundParticipants)

				for idx, p in ipairs(ready) do
					alivePlayers[p.UserId] = true
					roundParticipants[p.UserId] = true
					respawnOnRing(p, idx)
				end

				sendFeed("ROUND START! Knock everyone off the Sumo Ring!", Color3.fromRGB(255, 200, 75))
				timeLeft = Constants.ROUND_TIME_LIMIT
				while timeLeft > 0 do
					local aliveCount, _ = countAlive()
					if aliveCount <= 1 then
						break
					end
					statusMessage = "SURVIVE! " .. tostring(aliveCount) .. " Fighters Remaining"
					broadcastRound()
					task.wait(0.5)
					timeLeft -= 0.5
				end

				-- Round End
				currentPhase = "RoundEnd"
				local aliveCount, winner = countAlive()
				if aliveCount == 1 and winner then
					playerDataService.AddCoins(winner, Constants.COINS_WIN)
					playerDataService.RecordWin(winner)
					statusMessage = winner.Name .. " WINS THE SUMO RING! (+" .. tostring(Constants.COINS_WIN) .. " Coins)"
					sendFeed(statusMessage, Color3.fromRGB(120, 255, 145))
				else
					statusMessage = "Time's Up! Draw Round!"
					sendFeed(statusMessage, Color3.fromRGB(200, 200, 220))
				end

				for userId, _ in pairs(roundParticipants) do
					local p = Players:GetPlayerByUserId(userId)
					if p and p ~= winner then
						playerDataService.AddCoins(p, Constants.COINS_PARTICIPATION)
					end
				end

				timeLeft = Constants.WINNER_SHOW_TIME
				broadcastRound()
				task.wait(Constants.WINNER_SHOW_TIME)

				-- Return all ready players back to the ring for Intermission
				for idx, p in ipairs(playerDataService.GetReadyPlayers()) do
					respawnOnRing(p, idx)
				end
			end
		end
	end)
end

return RoundService

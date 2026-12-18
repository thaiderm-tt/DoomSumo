--!strict
-- Handles Anime Character unlocking (Coins & Robux GamePasses), live equipping,
-- and Studio-only test coin injection.

local MarketplaceService = game:GetService("MarketplaceService")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local CharacterConfig = require(ReplicatedStorage.Shared.CharacterConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local ShopService = {}

local OWNER_USERNAMES: { [string]: boolean } = {
	ggezlnwza = true,
}

local function isOwnerOrAdmin(player: Player): boolean
	if RunService:IsStudio() then
		return true
	end
	if game.CreatorType == Enum.CreatorType.User and game.CreatorId > 0 and player.UserId == game.CreatorId then
		return true
	end
	if OWNER_USERNAMES[string.lower(player.Name)] then
		return true
	end
	return false
end

local function resolveTargets(sender: Player, targetArg: any): { Player }
	if targetArg == nil or type(targetArg) ~= "string" then
		return { sender }
	end
	local q = string.lower(string.gsub(targetArg, "^%s*(.-)%s*$", "%1"))
	if q == "" or q == "me" or q == "self" then
		return { sender }
	end
	if q == "all" or q == "everyone" then
		return Players:GetPlayers()
	end
	-- Exact match first, then partial prefix/substring match on Name or DisplayName
	local exact: { Player } = {}
	local partial: { Player } = {}
	for _, plr in ipairs(Players:GetPlayers()) do
		local lname = string.lower(plr.Name)
		local ldname = string.lower(plr.DisplayName)
		if lname == q or ldname == q then
			table.insert(exact, plr)
		elseif string.find(lname, q, 1, true) or string.find(ldname, q, 1, true) then
			table.insert(partial, plr)
		end
	end
	if #exact > 0 then
		return exact
	end
	return partial
end

function ShopService.Init(playerDataService: any, weaponService: any, combatService: any, canSwapLiveFn: (Player?) -> boolean)
	local remotes = Remotes.Get()

	remotes.GetProfile.OnServerInvoke = function(player: Player)
		return playerDataService.GetProfile(player)
	end

	remotes.BuyCharacter.OnServerInvoke = function(player: Player, characterId: any)
		if type(characterId) ~= "string" or not CharacterConfig.IsValid(characterId) then
			return { Success = false, Message = "ตัวละครไม่ถูกต้อง" }
		end

		local id = characterId :: Types.CharacterId
		local profile = playerDataService.GetProfile(player)
		if profile.OwnedCharacters[id] then
			return { Success = false, Message = "คุณมีตัวละครนี้แล้ว" }
		end

		local def = CharacterConfig.Get(id)
		if not playerDataService.SpendCoins(player, def.Price) then
			return { Success = false, Message = "Coins ไม่พอ (ต้องการ " .. tostring(def.Price) .. " Coins)" }
		end

		playerDataService.UnlockCharacter(player, id)
		local canSwapNow = canSwapLiveFn(player)
		if canSwapNow then
			playerDataService.EquipCharacter(player, id)
			if player.Character then
				weaponService.EquipWeapon(player.Character, id)
				combatService.ResetPlayerCombat(player)
			end
		end

		return {
			Success = true,
			Message = if canSwapNow
				then ("ปลดล็อกและเลือก " .. def.DisplayName .. " สำเร็จ!")
				else ("ปลดล็อก " .. def.DisplayName .. " แล้ว! (กดสวมใส่ได้ตอนตาย / หน้าเมนู)"),
			Profile = playerDataService.GetProfile(player),
		}
	end

	remotes.EquipCharacter.OnServerInvoke = function(player: Player, characterId: any)
		if type(characterId) ~= "string" or not CharacterConfig.IsValid(characterId) then
			return { Success = false, Message = "ตัวละครไม่ถูกต้อง" }
		end

		local id = characterId :: Types.CharacterId
		local profile = playerDataService.GetProfile(player)
		if not profile.OwnedCharacters[id] then
			return { Success = false, Message = "ยังไม่ได้ปลดล็อกตัวละครนี้" }
		end

		if not canSwapLiveFn(player) then
			return {
				Success = false,
				Message = "เปลี่ยนตัวละครได้เฉพาะตอนตาย / หน้าเมนู / AFK เท่านั้น!",
			}
		end

		playerDataService.EquipCharacter(player, id)
		if player.Character then
			weaponService.EquipWeapon(player.Character, id)
			combatService.ResetPlayerCombat(player)
		end

		local def = CharacterConfig.Get(id)
		return {
			Success = true,
			Message = "เปลี่ยนเป็น " .. def.DisplayName .. " (" .. def.WeaponName .. ") แล้ว!",
			Profile = playerDataService.GetProfile(player),
		}
	end

	remotes.PromptGamePass.OnServerInvoke = function(player: Player, characterId: any)
		if type(characterId) ~= "string" or not CharacterConfig.IsValid(characterId) then
			return { Success = false, Message = "ตัวละครไม่ถูกต้อง" }
		end

		local id = characterId :: Types.CharacterId
		local def = CharacterConfig.Get(id)
		if def.GamePassId <= 0 then
			return {
				Success = false,
				Message = "ยังไม่ได้ตั้งค่า GamePassId (ตั้งค่าใน CharacterConfig.luau หรือใช้ Coins ซื้อแทน)",
			}
		end

		local ok, err = pcall(function()
			MarketplaceService:PromptGamePassPurchase(player, def.GamePassId)
		end)
		if not ok then
			return { Success = false, Message = tostring(err) }
		end

		return { Success = true, Message = "กำลังเปิดหน้าต่างซื้อ GamePass..." }
	end

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, gamePassId: number, wasPurchased: boolean)
		if not wasPurchased then
			return
		end
		for _, charId in ipairs(CharacterConfig.Order) do
			local def = CharacterConfig.Get(charId)
			if def.GamePassId == gamePassId then
				playerDataService.UnlockCharacter(player, charId)
				if canSwapLiveFn(player) then
					playerDataService.EquipCharacter(player, charId)
					if player.Character then
						weaponService.EquipWeapon(player.Character, charId)
						combatService.ResetPlayerCombat(player)
					end
				end
				remotes.FeedEvent:FireClient(player, {
					Text = "ปลดล็อก " .. def.DisplayName .. " ผ่าน Robux GamePass สำเร็จ!",
					Color = def.PrimaryColor,
				})
				break
			end
		end
	end)

	local function executeAdminAction(player: Player, action: string, targetArg: any, amountArg: any)
		if not isOwnerOrAdmin(player) then
			return
		end

		local targets = resolveTargets(player, targetArg)
		if #targets == 0 then
			remotes.FeedEvent:FireClient(player, {
				Text = "[Admin] ไม่พบผู้เล่นชื่อ: " .. tostring(targetArg),
				Color = Color3.fromRGB(255, 110, 95),
			})
			return
		end

		if action == "AddTestCoins" or action == "GiveCoins" then
			local rawAmt = tonumber(amountArg) or 50000
			local amt = math.clamp(math.floor(rawAmt), 1, 10000000)
			for _, target in ipairs(targets) do
				playerDataService.AddCoins(target, amt)
				combatService.SyncCombatState(target)
				if target ~= player then
					remotes.FeedEvent:FireClient(target, {
						Text = "👑 " .. player.DisplayName .. " เสก +" .. tostring(amt) .. " Coins ให้คุณ!",
						Color = Color3.fromRGB(255, 220, 75),
					})
				end
			end
			local label = if #targets > 1 then ("ทุกคน (" .. tostring(#targets) .. " คน)") else targets[1].DisplayName
			remotes.FeedEvent:FireClient(player, {
				Text = "[Admin] เสก +" .. tostring(amt) .. " Coins ให้ " .. label .. " แล้ว!",
				Color = Color3.fromRGB(255, 215, 70),
			})
		elseif action == "FillUlt" then
			for _, target in ipairs(targets) do
				combatService.AddUltCharge(target, 100)
			end
			local label = if #targets > 1 then ("ทุกคน (" .. tostring(#targets) .. " คน)") else targets[1].DisplayName
			remotes.FeedEvent:FireClient(player, {
				Text = "[Admin] เติมอัลติเต็ม 100% ให้ " .. label .. " แล้ว!",
				Color = Color3.fromRGB(255, 165, 65),
			})
		elseif action == "TestSelfDamage" then
			for _, target in ipairs(targets) do
				combatService.ApplyStudioSelfDamage(target, 25)
			end
		elseif action == "UnlockAllStudio" or action == "UnlockAll" then
			for _, target in ipairs(targets) do
				for _, charId in ipairs(CharacterConfig.Order) do
					playerDataService.UnlockCharacter(target, charId)
				end
				playerDataService.SyncProfile(target)
				combatService.SyncCombatState(target)
				if target ~= player then
					remotes.FeedEvent:FireClient(target, {
						Text = "👑 " .. player.DisplayName .. " ปลดล็อกครบทุก " .. tostring(#CharacterConfig.Order) .. " ตัวละครให้คุณแล้ว!",
						Color = Color3.fromRGB(95, 245, 145),
					})
				end
			end
			local label = if #targets > 1 then ("ทุกคน (" .. tostring(#targets) .. " คน)") else targets[1].DisplayName
			remotes.FeedEvent:FireClient(player, {
				Text = "[Admin] ปลดล็อกครบทุก " .. tostring(#CharacterConfig.Order) .. " ตัวละครให้ " .. label .. " แล้ว!",
				Color = Color3.fromRGB(95, 245, 145),
			})
		end
	end

	-- Owner / Studio admin panel remote (works both in Studio AND in published live games for game owner)
	remotes.StudioDevAction.OnServerEvent:Connect(function(player: Player, action: any, targetArg: any, amountArg: any)
		if type(action) ~= "string" then
			return
		end
		executeAdminAction(player, action, targetArg, amountArg)
	end)

	-- Owner Chat Commands: /coins 50000 | /coins ชื่อเพื่อน 50000 | /coins all 50000 | /unlockall [ชื่อเพื่อน|all] | /ult
	local function bindOwnerChat(player: Player)
		if not isOwnerOrAdmin(player) then
			return
		end
		player.Chatted:Connect(function(msg: string)
			local trimmed = string.gsub(msg, "^%s*(.-)%s*$", "%1")
			if string.sub(trimmed, 1, 1) ~= "/" and string.sub(trimmed, 1, 1) ~= "!" then
				return
			end
			local tokens: { string } = {}
			for word in string.gmatch(trimmed, "%S+") do
				table.insert(tokens, word)
			end
			if #tokens == 0 then
				return
			end
			local cmd = string.lower(string.sub(tokens[1], 2))
			if cmd == "coins" or cmd == "givecoins" or cmd == "money" or cmd == "addcoins" then
				if #tokens == 2 then
					local amt = tonumber(tokens[2])
					if amt then
						executeAdminAction(player, "GiveCoins", "me", amt)
					else
						executeAdminAction(player, "GiveCoins", tokens[2], 50000)
					end
				elseif #tokens >= 3 then
					local amt = tonumber(tokens[3]) or 50000
					executeAdminAction(player, "GiveCoins", tokens[2], amt)
				else
					executeAdminAction(player, "GiveCoins", "me", 50000)
				end
			elseif cmd == "unlockall" or cmd == "unlock" then
				local who = if #tokens >= 2 then tokens[2] else "me"
				executeAdminAction(player, "UnlockAll", who, nil)
			elseif cmd == "ult" or cmd == "fillult" then
				local who = if #tokens >= 2 then tokens[2] else "me"
				executeAdminAction(player, "FillUlt", who, nil)
			end
		end)
	end

	for _, existingPlr in ipairs(Players:GetPlayers()) do
		bindOwnerChat(existingPlr)
	end
	Players.PlayerAdded:Connect(bindOwnerChat)
end

return ShopService

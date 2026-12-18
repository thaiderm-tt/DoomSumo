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

function ShopService.Init(playerDataService: any, weaponService: any, combatService: any, canSwapLiveFn: () -> boolean)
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
		playerDataService.EquipCharacter(player, id)

		if canSwapLiveFn() and player.Character then
			weaponService.EquipWeapon(player.Character, id)
			combatService.ResetPlayerCombat(player)
		end

		return {
			Success = true,
			Message = "ปลดล็อกและสวมใส่อาวุธของ " .. def.DisplayName .. " สำเร็จ!",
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

		playerDataService.EquipCharacter(player, id)
		if canSwapLiveFn() and player.Character then
			weaponService.EquipWeapon(player.Character, id)
			combatService.ResetPlayerCombat(player)
		end

		local def = CharacterConfig.Get(id)
		return {
			Success = true,
			Message = if canSwapLiveFn()
				then "เปลี่ยนเป็นอาวุธ " .. def.WeaponName .. " แล้ว!"
				else "เลือก " .. def.DisplayName .. " แล้ว (จะมีผลในรอบถัดไป)",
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
				playerDataService.EquipCharacter(player, charId)
				if canSwapLiveFn() and player.Character then
					weaponService.EquipWeapon(player.Character, charId)
					combatService.ResetPlayerCombat(player)
				end
				remotes.FeedEvent:FireClient(player, {
					Text = "ปลดล็อก " .. def.DisplayName .. " ผ่าน Robux GamePass สำเร็จ!",
					Color = def.PrimaryColor,
				})
				break
			end
		end
	end)

	-- Studio-only helper so solo playtesting can test Shop unlocks effortlessly
	remotes.StudioDevAction.OnServerEvent:Connect(function(player: Player, action: string)
		if not RunService:IsStudio() then
			return
		end
		if action == "AddTestCoins" then
			playerDataService.AddCoins(player, 1000)
			remotes.FeedEvent:FireClient(player, {
				Text = "[Studio Test] +1,000 Coins!",
				Color = Color3.fromRGB(255, 215, 70),
			})
		elseif action == "FillUlt" then
			combatService.AddUltCharge(player, 100)
		elseif action == "TestSelfDamage" then
			combatService.ApplyStudioSelfDamage(player, 25)
		end
	end)
end

return ShopService

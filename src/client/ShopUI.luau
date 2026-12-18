--!strict
-- Anime Character Shop Modal UI (Luffy Free Starter, Goku & Naruto Coins/Robux Unlock).
-- Includes a Studio-only "+1,000 Coins" helper button for fast solo testing.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local CharacterConfig = require(ReplicatedStorage.Shared.CharacterConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local ShopUI = {}

local localPlayer = Players.LocalPlayer
local modalFrame: Frame? = nil
local statusBanner: TextLabel? = nil
local currentProfile: Types.PlayerProfile? = nil
local openedOnce = false

local cardRefs: {
	[string]: {
		Badge: TextLabel,
		BuyCoinsBtn: TextButton,
		BuyRobuxBtn: TextButton,
		EquipBtn: TextButton,
	},
} = {}

local function makeCorner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function makeStroke(parent: Instance, color: Color3, thickness: number)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Parent = parent
end

local function setStatus(msg: string, color: Color3?)
	if not statusBanner then
		return
	end
	statusBanner.Text = msg
	statusBanner.TextColor3 = color or Color3.fromRGB(235, 240, 255)
end

local function refreshCards()
	if not currentProfile then
		return
	end
	for _, charId in ipairs(CharacterConfig.Order) do
		local refs = cardRefs[charId]
		if not refs then
			continue
		end
		local def = CharacterConfig.Get(charId)
		local owned = currentProfile.OwnedCharacters[charId] == true
		local equipped = currentProfile.EquippedCharacter == charId

		if equipped then
			refs.Badge.Text = "EQUIPPED"
			refs.Badge.BackgroundColor3 = Color3.fromRGB(45, 165, 95)
		elseif owned then
			refs.Badge.Text = "OWNED"
			refs.Badge.BackgroundColor3 = Color3.fromRGB(60, 110, 195)
		else
			refs.Badge.Text = tostring(def.Price) .. " COINS"
			refs.Badge.BackgroundColor3 = Color3.fromRGB(58, 48, 30)
		end

		refs.BuyCoinsBtn.Visible = not owned
		refs.BuyRobuxBtn.Visible = not owned
		refs.EquipBtn.Visible = owned and not equipped
	end
end

function ShopUI.UpdateProfile(profile: Types.PlayerProfile?)
	if profile then
		currentProfile = profile
		refreshCards()
	end
end

function ShopUI.IsOpen(): boolean
	return modalFrame ~= nil and modalFrame.Visible == true
end

function ShopUI.Toggle()
	if not modalFrame then
		return
	end
	modalFrame.Visible = not modalFrame.Visible
	if modalFrame.Visible then
		if not openedOnce then
			openedOnce = true
			Remotes.Get().TechEvent:FireServer("OpenedShop", "")
		end
		refreshCards()
	end
end

function ShopUI.Init()
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local existing = playerGui:FindFirstChild("DoomSumoShopGui")
	if existing then
		existing:Destroy()
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "DoomSumoShopGui"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 10
	gui.Parent = playerGui

	local overlay = Instance.new("Frame")
	overlay.Name = "ShopModal"
	overlay.Size = UDim2.fromOffset(780, 490)
	overlay.Position = UDim2.fromScale(0.5, 0.5)
	overlay.AnchorPoint = Vector2.new(0.5, 0.5)
	overlay.BackgroundColor3 = Color3.fromRGB(14, 16, 24)
	overlay.BackgroundTransparency = 0.04
	overlay.Visible = false
	overlay.Parent = gui
	makeCorner(overlay, 16)
	makeStroke(overlay, Color3.fromRGB(95, 105, 140), 2)
	modalFrame = overlay

	-- Header
	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -180, 0, 38)
	title.Position = UDim2.fromOffset(20, 14)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBlack
	title.Text = "ANIME FIGHTER SHOP (Weapon-Only Avatar Gear)"
	title.TextColor3 = Color3.fromRGB(255, 232, 165)
	title.TextSize = 18
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Parent = overlay

	local closeBtn = Instance.new("TextButton")
	closeBtn.Size = UDim2.fromOffset(88, 32)
	closeBtn.Position = UDim2.new(1, -104, 0, 16)
	closeBtn.BackgroundColor3 = Color3.fromRGB(190, 55, 55)
	closeBtn.Font = Enum.Font.GothamBlack
	closeBtn.Text = "Close [B]"
	closeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	closeBtn.TextSize = 13
	closeBtn.Parent = overlay
	makeCorner(closeBtn, 8)
	closeBtn.Activated:Connect(function()
		overlay.Visible = false
	end)

	-- Studio-only test coin & self-damage helpers
	if RunService:IsStudio() then
		local devBtn = Instance.new("TextButton")
		devBtn.Size = UDim2.fromOffset(145, 30)
		devBtn.Position = UDim2.new(1, -260, 0, 17)
		devBtn.BackgroundColor3 = Color3.fromRGB(65, 130, 75)
		devBtn.Font = Enum.Font.GothamBold
		devBtn.Text = "[Studio] +1,000 Coins"
		devBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		devBtn.TextSize = 12
		devBtn.Parent = overlay
		makeCorner(devBtn, 8)
		devBtn.Activated:Connect(function()
			Remotes.Get().StudioDevAction:FireServer("AddTestCoins")
		end)

		local dmgBtn = Instance.new("TextButton")
		dmgBtn.Size = UDim2.fromOffset(118, 30)
		dmgBtn.Position = UDim2.new(1, -386, 0, 17)
		dmgBtn.BackgroundColor3 = Color3.fromRGB(165, 52, 58)
		dmgBtn.Font = Enum.Font.GothamBold
		dmgBtn.Text = "[Studio] -25 HP"
		dmgBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		dmgBtn.TextSize = 12
		dmgBtn.Parent = overlay
		makeCorner(dmgBtn, 8)
		dmgBtn.Activated:Connect(function()
			Remotes.Get().StudioDevAction:FireServer("TestSelfDamage")
		end)
	end

	-- Cards Container
	local cardsHolder = Instance.new("Frame")
	cardsHolder.Size = UDim2.new(1, -36, 0, 365)
	cardsHolder.Position = UDim2.fromOffset(18, 62)
	cardsHolder.BackgroundTransparency = 1
	cardsHolder.Parent = overlay

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0, 14)
	layout.Parent = cardsHolder

	for idx, charId in ipairs(CharacterConfig.Order) do
		local def = CharacterConfig.Get(charId)

		local card = Instance.new("Frame")
		card.Name = "Card_" .. charId
		card.LayoutOrder = idx
		card.Size = UDim2.fromOffset(236, 362)
		card.BackgroundColor3 = Color3.fromRGB(22, 25, 36)
		card.Parent = cardsHolder
		makeCorner(card, 12)
		makeStroke(card, def.PrimaryColor, 2)

		local badge = Instance.new("TextLabel")
		badge.Size = UDim2.new(1, -20, 0, 24)
		badge.Position = UDim2.fromOffset(10, 10)
		badge.BackgroundColor3 = Color3.fromRGB(58, 48, 30)
		badge.Font = Enum.Font.GothamBlack
		badge.Text = if def.IsStarter then "FREE STARTER" else tostring(def.Price) .. " COINS"
		badge.TextColor3 = Color3.fromRGB(255, 255, 255)
		badge.TextSize = 12
		badge.Parent = card
		makeCorner(badge, 6)

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Size = UDim2.new(1, -20, 0, 28)
		nameLbl.Position = UDim2.fromOffset(10, 40)
		nameLbl.BackgroundTransparency = 1
		nameLbl.Font = Enum.Font.GothamBlack
		nameLbl.Text = def.DisplayName
		nameLbl.TextColor3 = def.PrimaryColor
		nameLbl.TextSize = 18
		nameLbl.TextXAlignment = Enum.TextXAlignment.Left
		nameLbl.Parent = card

		local weaponLbl = Instance.new("TextLabel")
		weaponLbl.Size = UDim2.new(1, -20, 0, 20)
		weaponLbl.Position = UDim2.fromOffset(10, 68)
		weaponLbl.BackgroundTransparency = 1
		weaponLbl.Font = Enum.Font.GothamBold
		weaponLbl.Text = "Weapon: " .. def.WeaponName
		weaponLbl.TextColor3 = Color3.fromRGB(215, 222, 242)
		weaponLbl.TextSize = 12
		weaponLbl.TextXAlignment = Enum.TextXAlignment.Left
		weaponLbl.Parent = card

		local skillsText = string.format(
			"• M1: %s\n• Q/M2: %s\n• E: %s\n• F: %s\n• R (Ult): %s",
			def.Skills.Basic.Name,
			def.Skills.Punch.Name,
			def.Skills.Slam.Name,
			def.Skills.Guard.Name,
			def.Skills.Ultimate.Name
		)
		local skillLbl = Instance.new("TextLabel")
		skillLbl.Size = UDim2.new(1, -20, 0, 155)
		skillLbl.Position = UDim2.fromOffset(10, 94)
		skillLbl.BackgroundColor3 = Color3.fromRGB(16, 18, 26)
		skillLbl.Font = Enum.Font.Gotham
		skillLbl.Text = skillsText
		skillLbl.TextColor3 = Color3.fromRGB(220, 226, 240)
		skillLbl.TextSize = 12
		skillLbl.TextWrapped = true
		skillLbl.TextXAlignment = Enum.TextXAlignment.Left
		skillLbl.TextYAlignment = Enum.TextYAlignment.Top
		skillLbl.Parent = card
		makeCorner(skillLbl, 8)

		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0, 8)
		pad.PaddingRight = UDim.new(0, 8)
		pad.PaddingTop = UDim.new(0, 8)
		pad.Parent = skillLbl

		local buyCoinsBtn = Instance.new("TextButton")
		buyCoinsBtn.Size = UDim2.new(1, -20, 0, 38)
		buyCoinsBtn.Position = UDim2.new(0, 10, 1, -92)
		buyCoinsBtn.BackgroundColor3 = Color3.fromRGB(220, 155, 40)
		buyCoinsBtn.Font = Enum.Font.GothamBlack
		buyCoinsBtn.Text = "Unlock (" .. tostring(def.Price) .. " Coins)"
		buyCoinsBtn.TextColor3 = Color3.fromRGB(20, 18, 12)
		buyCoinsBtn.TextSize = 14
		buyCoinsBtn.Parent = card
		makeCorner(buyCoinsBtn, 8)

		local buyRobuxBtn = Instance.new("TextButton")
		buyRobuxBtn.Size = UDim2.new(1, -20, 0, 34)
		buyRobuxBtn.Position = UDim2.new(0, 10, 1, -46)
		buyRobuxBtn.BackgroundColor3 = Color3.fromRGB(48, 145, 72)
		buyRobuxBtn.Font = Enum.Font.GothamBold
		buyRobuxBtn.Text = if def.GamePassId > 0 then "Unlock with Robux" else "Robux GamePass (Setup ID)"
		buyRobuxBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		buyRobuxBtn.TextSize = 12
		buyRobuxBtn.Parent = card
		makeCorner(buyRobuxBtn, 8)

		local equipBtn = Instance.new("TextButton")
		equipBtn.Size = UDim2.new(1, -20, 0, 42)
		equipBtn.Position = UDim2.new(0, 10, 1, -54)
		equipBtn.BackgroundColor3 = def.PrimaryColor
		equipBtn.Font = Enum.Font.GothamBlack
		equipBtn.Text = "EQUIP WEAPON"
		equipBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		equipBtn.TextSize = 14
		equipBtn.Visible = false
		equipBtn.Parent = card
		makeCorner(equipBtn, 8)

		buyCoinsBtn.Activated:Connect(function()
			local res = Remotes.Get().BuyCharacter:InvokeServer(charId)
			if type(res) == "table" then
				setStatus(res.Message or "", if res.Success then Color3.fromRGB(130, 255, 160) else Color3.fromRGB(255, 130, 120))
				if res.Profile then
					ShopUI.UpdateProfile(res.Profile)
				end
			end
		end)

		buyRobuxBtn.Activated:Connect(function()
			local res = Remotes.Get().PromptGamePass:InvokeServer(charId)
			if type(res) == "table" then
				setStatus(res.Message or "", if res.Success then Color3.fromRGB(145, 230, 255) else Color3.fromRGB(255, 195, 95))
			end
		end)

		equipBtn.Activated:Connect(function()
			local res = Remotes.Get().EquipCharacter:InvokeServer(charId)
			if type(res) == "table" then
				setStatus(res.Message or "", if res.Success then Color3.fromRGB(130, 255, 160) else Color3.fromRGB(255, 130, 120))
				if res.Profile then
					ShopUI.UpdateProfile(res.Profile)
				end
			end
		end)

		cardRefs[charId] = {
			Badge = badge,
			BuyCoinsBtn = buyCoinsBtn,
			BuyRobuxBtn = buyRobuxBtn,
			EquipBtn = equipBtn,
		}
	end

	-- Footer Status
	local status = Instance.new("TextLabel")
	status.Size = UDim2.new(1, -40, 0, 28)
	status.Position = UDim2.new(0, 20, 1, -38)
	status.BackgroundTransparency = 1
	status.Font = Enum.Font.GothamBold
	status.Text = "เลือกตัวละครอนิเมะเพื่อรับอาวุธและสกิลเฉพาะตัว (ใช้ Avatar ของคุณเอง)"
	status.TextColor3 = Color3.fromRGB(205, 215, 235)
	status.TextSize = 13
	status.Parent = overlay
	statusBanner = status
end

return ShopUI

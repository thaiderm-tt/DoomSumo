--!strict
-- Anime Character Shop Modal UI (35 Iconic Fighters Across 8 Anime Series)
-- Includes Series Filter Tabs, Scrollable Grid, and Studio-only 1-click "Unlock All 35" tester tools.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local CharacterConfig = require(ReplicatedStorage.Shared.CharacterConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local ShopUI = {}

local localPlayer = Players.LocalPlayer
local modalFrame: Frame? = nil
local adminPanelRef: Frame? = nil
local statusBanner: TextLabel? = nil
local currentProfile: Types.PlayerProfile? = nil
local currentSeriesFilter = "All"
local openedOnce = false
local canEquipNow = true
local currentModeStr = "Menu"
local onVisibilityChanged: ((boolean) -> ())? = nil

local tabButtons: { [string]: TextButton } = {}
local scrollFrame: ScrollingFrame? = nil
local gridLayout: UIGridLayout? = nil

local cardRefs: {
	[string]: {
		Card: Frame,
		Series: string,
		Badge: TextLabel,
		BuyCoinsBtn: TextButton,
		BuyRobuxBtn: TextButton,
		EquipBtn: TextButton,
	},
} = {}

local SHORT_TAB_NAMES: { [string]: string } = {
	["All"] = "All (35)",
	["One Piece"] = "One Piece (5)",
	["Dragon Ball"] = "Dragon Ball (5)",
	["Naruto"] = "Naruto (5)",
	["Jujutsu Kaisen"] = "JJK (5)",
	["Demon Slayer"] = "Demon Slayer (4)",
	["Hunter x Hunter"] = "HxH (4)",
	["Bleach"] = "Bleach (4)",
	["Attack on Titan"] = "AoT (3)",
}

local function isOwnerOrAdmin(player: Player): boolean
	if RunService:IsStudio() then
		return true
	end
	if game.CreatorType == Enum.CreatorType.User and game.CreatorId > 0 and player.UserId == game.CreatorId then
		return true
	end
	if string.lower(player.Name) == "ggezlnwza" then
		return true
	end
	return false
end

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

local function updateCanvasSize()
	if not scrollFrame or not gridLayout then
		return
	end
	local contentY = gridLayout.AbsoluteContentSize.Y
	scrollFrame.CanvasSize = UDim2.fromOffset(0, contentY + 20)
end

local function applySeriesFilter(series: string)
	currentSeriesFilter = series
	for sName, btn in pairs(tabButtons) do
		local selected = (sName == series)
		btn.BackgroundColor3 = if selected then Color3.fromRGB(230, 165, 45) else Color3.fromRGB(30, 34, 48)
		btn.TextColor3 = if selected then Color3.fromRGB(20, 16, 12) else Color3.fromRGB(220, 228, 245)
	end
	for _, refs in pairs(cardRefs) do
		refs.Card.Visible = (series == "All" or refs.Series == series)
	end
	if scrollFrame then
		scrollFrame.CanvasPosition = Vector2.zero
	end
	task.defer(updateCanvasSize)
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
		if owned and not equipped then
			if canEquipNow then
				refs.EquipBtn.Text = "EQUIP WEAPON"
				refs.EquipBtn.BackgroundColor3 = def.PrimaryColor
			else
				refs.EquipBtn.Text = "🔒 เปลี่ยนได้เฉพาะตอนตาย"
				refs.EquipBtn.BackgroundColor3 = Color3.fromRGB(58, 62, 76)
			end
		end
	end
end

function ShopUI.SetCanEquip(canEquip: boolean, modeStr: string?)
	canEquipNow = canEquip
	if modeStr then
		currentModeStr = modeStr
	end
	refreshCards()
end

function ShopUI.SetOnVisibilityChanged(cb: (boolean) -> ())
	onVisibilityChanged = cb
end

function ShopUI.UpdateProfile(profile: Types.PlayerProfile?)
	if profile then
		currentProfile = profile
		refreshCards()
	end
end

function ShopUI.IsOpen(): boolean
	return (modalFrame ~= nil and modalFrame.Visible == true)
		or (adminPanelRef ~= nil and adminPanelRef.Visible == true)
end

function ShopUI.SetOpen(open: boolean)
	if not modalFrame then
		return
	end
	modalFrame.Visible = open
	if open then
		if not openedOnce then
			openedOnce = true
			Remotes.Get().TechEvent:FireServer("OpenedShop", "")
		end
		refreshCards()
		updateCanvasSize()
	end
	if onVisibilityChanged then
		onVisibilityChanged(open)
	end
end

function ShopUI.Toggle()
	if not modalFrame then
		return
	end
	ShopUI.SetOpen(not modalFrame.Visible)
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
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 20
	gui.Parent = playerGui

	local overlay = Instance.new("Frame")
	overlay.Name = "ShopModal"
	overlay.Size = UDim2.fromOffset(920, 560)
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
	title.Size = UDim2.fromOffset(320, 36)
	title.Position = UDim2.fromOffset(18, 12)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBlack
	title.Text = "ANIME FIGHTER SHOP (35)"
	title.TextColor3 = Color3.fromRGB(255, 232, 165)
	title.TextSize = 18
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Parent = overlay

	local closeBtn = Instance.new("TextButton")
	closeBtn.Size = UDim2.fromOffset(88, 30)
	closeBtn.Position = UDim2.new(1, -104, 0, 14)
	closeBtn.BackgroundColor3 = Color3.fromRGB(190, 55, 55)
	closeBtn.Font = Enum.Font.GothamBlack
	closeBtn.Text = "Close [B]"
	closeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	closeBtn.TextSize = 13
	closeBtn.Parent = overlay
	makeCorner(closeBtn, 8)
	closeBtn.Activated:Connect(function()
		ShopUI.SetOpen(false)
	end)

	-- Owner / Studio quick test & friend-gifting admin bar (works in BOTH Studio & live published games!)
	if isOwnerOrAdmin(localPlayer) then
		local selectedTarget = "me"
		local selectedLabel = "ตัวเอง (" .. localPlayer.DisplayName .. ")"

		-- Floating Owner Admin Panel (pick Me / ALL / any friend in server -> Give Coins / Unlock All 35 / Fill Ult)
		local adminPanel = Instance.new("Frame")
		adminPanel.Name = "OwnerAdminPanel"
		adminPanel.Size = UDim2.fromOffset(420, 380)
		adminPanel.Position = UDim2.fromScale(0.5, 0.5)
		adminPanel.AnchorPoint = Vector2.new(0.5, 0.5)
		adminPanel.BackgroundColor3 = Color3.fromRGB(18, 20, 30)
		adminPanel.BackgroundTransparency = 0.04
		adminPanel.Visible = false
		adminPanel.ZIndex = 30
		adminPanel.Parent = gui
		adminPanelRef = adminPanel
		makeCorner(adminPanel, 14)
		makeStroke(adminPanel, Color3.fromRGB(255, 205, 65), 2)

		local aTitle = Instance.new("TextLabel")
		aTitle.Size = UDim2.new(1, -90, 0, 34)
		aTitle.Position = UDim2.fromOffset(16, 10)
		aTitle.BackgroundTransparency = 1
		aTitle.Font = Enum.Font.GothamBlack
		aTitle.Text = "👑 OWNER ADMIN — เสกตัง / ปลดล็อกให้เพื่อน"
		aTitle.TextColor3 = Color3.fromRGB(255, 220, 95)
		aTitle.TextSize = 14
		aTitle.TextXAlignment = Enum.TextXAlignment.Left
		aTitle.Parent = adminPanel

		local aClose = Instance.new("TextButton")
		aClose.Size = UDim2.fromOffset(64, 26)
		aClose.Position = UDim2.new(1, -76, 0, 12)
		aClose.BackgroundColor3 = Color3.fromRGB(185, 52, 56)
		aClose.Font = Enum.Font.GothamBold
		aClose.Text = "ปิด"
		aClose.TextColor3 = Color3.fromRGB(255, 255, 255)
		aClose.TextSize = 12
		aClose.Parent = adminPanel
		makeCorner(aClose, 7)
		aClose.Activated:Connect(function()
			adminPanel.Visible = false
		end)

		local targetStatus = Instance.new("TextLabel")
		targetStatus.Size = UDim2.new(1, -32, 0, 22)
		targetStatus.Position = UDim2.fromOffset(16, 48)
		targetStatus.BackgroundTransparency = 1
		targetStatus.Font = Enum.Font.GothamBold
		targetStatus.Text = "เป้าหมายที่เลือก: " .. selectedLabel
		targetStatus.TextColor3 = Color3.fromRGB(125, 235, 255)
		targetStatus.TextSize = 13
		targetStatus.TextXAlignment = Enum.TextXAlignment.Left
		targetStatus.Parent = adminPanel

		local playerScroll = Instance.new("ScrollingFrame")
		playerScroll.Size = UDim2.new(1, -32, 0, 118)
		playerScroll.Position = UDim2.fromOffset(16, 74)
		playerScroll.BackgroundColor3 = Color3.fromRGB(12, 14, 22)
		playerScroll.BorderSizePixel = 0
		playerScroll.ScrollBarThickness = 5
		playerScroll.CanvasSize = UDim2.fromOffset(0, 0)
		playerScroll.Parent = adminPanel
		makeCorner(playerScroll, 8)

		local pGrid = Instance.new("UIGridLayout")
		pGrid.CellSize = UDim2.fromOffset(180, 28)
		pGrid.CellPadding = UDim2.fromOffset(6, 6)
		pGrid.Parent = playerScroll

		local pPad = Instance.new("UIPadding")
		pPad.PaddingLeft = UDim.new(0, 6)
		pPad.PaddingTop = UDim.new(0, 6)
		pPad.Parent = playerScroll

		local function rebuildPlayerTargets()
			for _, child in ipairs(playerScroll:GetChildren()) do
				if child:IsA("TextButton") then
					child:Destroy()
				end
			end

			local entries: { { Key: string, Label: string, Color: Color3 } } = {
				{ Key = "me", Label = "⭐ ตัวเอง (" .. localPlayer.DisplayName .. ")", Color = Color3.fromRGB(55, 130, 210) },
				{ Key = "all", Label = "🌍 ทุกคนในเซิร์ฟ (ALL)", Color = Color3.fromRGB(190, 115, 35) },
			}
			for _, plr in ipairs(Players:GetPlayers()) do
				if plr ~= localPlayer then
					table.insert(entries, {
						Key = plr.Name,
						Label = "👤 " .. plr.DisplayName .. " (@" .. plr.Name .. ")",
						Color = Color3.fromRGB(62, 74, 108),
					})
				end
			end

			for _, item in ipairs(entries) do
				local chip = Instance.new("TextButton")
				chip.BackgroundColor3 = if selectedTarget == item.Key then Color3.fromRGB(48, 175, 105) else item.Color
				chip.Font = Enum.Font.GothamBold
				chip.Text = item.Label
				chip.TextColor3 = Color3.fromRGB(255, 255, 255)
				chip.TextSize = 11
				chip.TextTruncate = Enum.TextTruncate.AtEnd
				chip.Parent = playerScroll
				makeCorner(chip, 6)
				chip.Activated:Connect(function()
					selectedTarget = item.Key
					selectedLabel = item.Label
					targetStatus.Text = "เป้าหมายที่เลือก: " .. selectedLabel
					rebuildPlayerTargets()
				end)
			end
			local rows = math.ceil(#entries / 2)
			playerScroll.CanvasSize = UDim2.fromOffset(0, rows * 34 + 12)
		end

		Players.PlayerAdded:Connect(rebuildPlayerTargets)
		Players.PlayerRemoving:Connect(rebuildPlayerTargets)

		-- Custom Coin Amount Input + Send Button
		local amtBox = Instance.new("TextBox")
		amtBox.Size = UDim2.fromOffset(230, 32)
		amtBox.Position = UDim2.fromOffset(16, 202)
		amtBox.BackgroundColor3 = Color3.fromRGB(28, 32, 46)
		amtBox.Font = Enum.Font.GothamBold
		amtBox.Text = "50000"
		amtBox.PlaceholderText = "ใส่จำนวน Coins..."
		amtBox.TextColor3 = Color3.fromRGB(255, 232, 140)
		amtBox.TextSize = 14
		amtBox.ClearTextOnFocus = false
		amtBox.Parent = adminPanel
		makeCorner(amtBox, 8)

		local sendAmtBtn = Instance.new("TextButton")
		sendAmtBtn.Size = UDim2.fromOffset(150, 32)
		sendAmtBtn.Position = UDim2.fromOffset(254, 202)
		sendAmtBtn.BackgroundColor3 = Color3.fromRGB(45, 165, 95)
		sendAmtBtn.Font = Enum.Font.GothamBlack
		sendAmtBtn.Text = "เสก Coins ตามที่พิมพ์"
		sendAmtBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		sendAmtBtn.TextSize = 12
		sendAmtBtn.Parent = adminPanel
		makeCorner(sendAmtBtn, 8)
		sendAmtBtn.Activated:Connect(function()
			local amt = tonumber(amtBox.Text) or 50000
			Remotes.Get().StudioDevAction:FireServer("GiveCoins", selectedTarget, amt)
		end)

		-- Quick Coin Preset Buttons Row
		local quickRow = Instance.new("Frame")
		quickRow.Size = UDim2.new(1, -32, 0, 32)
		quickRow.Position = UDim2.fromOffset(16, 242)
		quickRow.BackgroundTransparency = 1
		quickRow.Parent = adminPanel
		local qLayout = Instance.new("UIListLayout")
		qLayout.FillDirection = Enum.FillDirection.Horizontal
		qLayout.Padding = UDim.new(0, 8)
		qLayout.Parent = quickRow

		for _, preset in ipairs({
			{ Label = "+5,000", Amt = 5000, Col = Color3.fromRGB(65, 145, 85) },
			{ Label = "+50,000", Amt = 50000, Col = Color3.fromRGB(52, 165, 95) },
			{ Label = "+500,000", Amt = 500000, Col = Color3.fromRGB(215, 148, 35) },
		}) do
			local qb = Instance.new("TextButton")
			qb.Size = UDim2.fromOffset(124, 32)
			qb.BackgroundColor3 = preset.Col
			qb.Font = Enum.Font.GothamBlack
			qb.Text = preset.Label .. " Coins"
			qb.TextColor3 = Color3.fromRGB(255, 255, 255)
			qb.TextSize = 12
			qb.Parent = quickRow
			makeCorner(qb, 8)
			qb.Activated:Connect(function()
				Remotes.Get().StudioDevAction:FireServer("GiveCoins", selectedTarget, preset.Amt)
			end)
		end

		-- Unlock All 35 + Fill Ult Buttons
		local unlockFriendBtn = Instance.new("TextButton")
		unlockFriendBtn.Size = UDim2.fromOffset(230, 36)
		unlockFriendBtn.Position = UDim2.fromOffset(16, 284)
		unlockFriendBtn.BackgroundColor3 = Color3.fromRGB(130, 68, 220)
		unlockFriendBtn.Font = Enum.Font.GothamBlack
		unlockFriendBtn.Text = "🔓 ปลดล็อกครบ 35 ตัวให้เป้าหมาย"
		unlockFriendBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		unlockFriendBtn.TextSize = 12
		unlockFriendBtn.Parent = adminPanel
		makeCorner(unlockFriendBtn, 8)
		unlockFriendBtn.Activated:Connect(function()
			Remotes.Get().StudioDevAction:FireServer("UnlockAll", selectedTarget)
		end)

		local ultBtn = Instance.new("TextButton")
		ultBtn.Size = UDim2.fromOffset(150, 36)
		ultBtn.Position = UDim2.fromOffset(254, 284)
		ultBtn.BackgroundColor3 = Color3.fromRGB(210, 115, 38)
		ultBtn.Font = Enum.Font.GothamBlack
		ultBtn.Text = "⚡ เติมอัลติ 100%"
		ultBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		ultBtn.TextSize = 12
		ultBtn.Parent = adminPanel
		makeCorner(ultBtn, 8)
		ultBtn.Activated:Connect(function()
			Remotes.Get().StudioDevAction:FireServer("FillUlt", selectedTarget)
		end)

		local chatHint = Instance.new("TextLabel")
		chatHint.Size = UDim2.new(1, -32, 0, 34)
		chatHint.Position = UDim2.fromOffset(16, 330)
		chatHint.BackgroundTransparency = 1
		chatHint.Font = Enum.Font.GothamMedium
		chatHint.TextWrapped = true
		chatHint.Text = "คำสั่งแชท:  /coins 50000  |  /coins ชื่อเพื่อน 50000  |  /coins all 50000  |  /unlockall all"
		chatHint.TextColor3 = Color3.fromRGB(175, 185, 210)
		chatHint.TextSize = 11
		chatHint.Parent = adminPanel

		-- Always-accessible compact 👑 ADMIN pill cleanly positioned below top bar (visible ONLY to Owner / Studio)
		local adminPill = Instance.new("TextButton")
		adminPill.Name = "OwnerAdminPill"
		adminPill.Size = UDim2.fromOffset(118, 30)
		adminPill.Position = UDim2.new(1, -132, 0, 68)
		adminPill.BackgroundColor3 = Color3.fromRGB(195, 138, 32)
		adminPill.Font = Enum.Font.GothamBlack
		adminPill.Text = "👑 ADMIN"
		adminPill.TextColor3 = Color3.fromRGB(255, 255, 255)
		adminPill.TextSize = 12
		adminPill.Parent = gui
		makeCorner(adminPill, 9)
		makeStroke(adminPill, Color3.fromRGB(255, 232, 145), 1.5)
		adminPill.Activated:Connect(function()
			adminPanel.Visible = not adminPanel.Visible
			if adminPanel.Visible then
				rebuildPlayerTargets()
			end
		end)

		-- Quick bar inside the Shop modal header
		local studioBar = Instance.new("Frame")
		studioBar.Size = UDim2.fromOffset(480, 30)
		studioBar.Position = UDim2.new(1, -594, 0, 14)
		studioBar.BackgroundTransparency = 1
		studioBar.Parent = overlay

		local sLayout = Instance.new("UIListLayout")
		sLayout.FillDirection = Enum.FillDirection.Horizontal
		sLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
		sLayout.Padding = UDim.new(0, 6)
		sLayout.Parent = studioBar

		local function makeDevBtn(label: string, w: number, col: Color3, onClick: () -> ())
			local b = Instance.new("TextButton")
			b.Size = UDim2.fromOffset(w, 30)
			b.BackgroundColor3 = col
			b.Font = Enum.Font.GothamBold
			b.Text = label
			b.TextColor3 = Color3.fromRGB(255, 255, 255)
			b.TextSize = 11
			b.Parent = studioBar
			makeCorner(b, 7)
			b.Activated:Connect(onClick)
		end

		makeDevBtn("👑 เสกให้เพื่อน", 112, Color3.fromRGB(205, 142, 35), function()
			adminPanel.Visible = true
			rebuildPlayerTargets()
		end)
		makeDevBtn("Unlock All 35", 104, Color3.fromRGB(48, 165, 95), function()
			Remotes.Get().StudioDevAction:FireServer("UnlockAll", "me")
		end)
		makeDevBtn("+50k Coins", 82, Color3.fromRGB(65, 130, 75), function()
			Remotes.Get().StudioDevAction:FireServer("GiveCoins", "me", 50000)
		end)
		makeDevBtn("Fill Ult", 64, Color3.fromRGB(205, 115, 40), function()
			Remotes.Get().StudioDevAction:FireServer("FillUlt", "me")
		end)
	end

	-- 9 Anime Series Filter Tabs
	local tabHolder = Instance.new("Frame")
	tabHolder.Size = UDim2.new(1, -36, 0, 34)
	tabHolder.Position = UDim2.fromOffset(18, 52)
	tabHolder.BackgroundTransparency = 1
	tabHolder.Parent = overlay

	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Horizontal
	tabLayout.Padding = UDim.new(0, 6)
	tabLayout.Parent = tabHolder

	for idx, seriesName in ipairs(CharacterConfig.SeriesOrder) do
		local tBtn = Instance.new("TextButton")
		tBtn.Name = "Tab_" .. seriesName
		tBtn.LayoutOrder = idx
		tBtn.Size = UDim2.fromOffset(92, 32)
		tBtn.BackgroundColor3 = Color3.fromRGB(30, 34, 48)
		tBtn.Font = Enum.Font.GothamBold
		tBtn.Text = SHORT_TAB_NAMES[seriesName] or seriesName
		tBtn.TextColor3 = Color3.fromRGB(220, 228, 245)
		tBtn.TextSize = 11
		tBtn.TextWrapped = true
		tBtn.Parent = tabHolder
		makeCorner(tBtn, 8)
		tBtn.Activated:Connect(function()
			applySeriesFilter(seriesName)
		end)
		tabButtons[seriesName] = tBtn
	end

	-- Scrollable Fighter Grid
	local scroller = Instance.new("ScrollingFrame")
	scroller.Name = "FightersScroll"
	scroller.Size = UDim2.new(1, -36, 1, -142)
	scroller.Position = UDim2.fromOffset(18, 94)
	scroller.BackgroundColor3 = Color3.fromRGB(10, 12, 18)
	scroller.BackgroundTransparency = 0.25
	scroller.BorderSizePixel = 0
	scroller.ScrollBarThickness = 8
	scroller.ScrollBarImageColor3 = Color3.fromRGB(255, 195, 70)
	scroller.CanvasSize = UDim2.fromOffset(0, 0)
	scroller.Parent = overlay
	makeCorner(scroller, 10)
	scrollFrame = scroller

	local sPad = Instance.new("UIPadding")
	sPad.PaddingLeft = UDim.new(0, 10)
	sPad.PaddingRight = UDim.new(0, 10)
	sPad.PaddingTop = UDim.new(0, 10)
	sPad.Parent = scroller

	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromOffset(274, 348)
	grid.CellPadding = UDim2.fromOffset(12, 12)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = scroller
	gridLayout = grid
	grid:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(updateCanvasSize)

	for idx, charId in ipairs(CharacterConfig.Order) do
		local def = CharacterConfig.Get(charId)

		local card = Instance.new("Frame")
		card.Name = "Card_" .. charId
		card.LayoutOrder = idx
		card.BackgroundColor3 = Color3.fromRGB(22, 25, 36)
		card.Parent = scroller
		makeCorner(card, 12)
		makeStroke(card, def.PrimaryColor, 2)

		local seriesLbl = Instance.new("TextLabel")
		seriesLbl.Size = UDim2.fromOffset(130, 22)
		seriesLbl.Position = UDim2.fromOffset(10, 8)
		seriesLbl.BackgroundColor3 = Color3.fromRGB(34, 38, 54)
		seriesLbl.Font = Enum.Font.GothamBold
		seriesLbl.Text = string.upper(def.Series)
		seriesLbl.TextColor3 = def.PrimaryColor
		seriesLbl.TextSize = 10
		seriesLbl.Parent = card
		makeCorner(seriesLbl, 6)

		local badge = Instance.new("TextLabel")
		badge.Size = UDim2.fromOffset(114, 22)
		badge.Position = UDim2.new(1, -124, 0, 8)
		badge.BackgroundColor3 = Color3.fromRGB(58, 48, 30)
		badge.Font = Enum.Font.GothamBlack
		badge.Text = if def.IsStarter then "FREE STARTER" else tostring(def.Price) .. " COINS"
		badge.TextColor3 = Color3.fromRGB(255, 255, 255)
		badge.TextSize = 11
		badge.Parent = card
		makeCorner(badge, 6)

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Size = UDim2.new(1, -20, 0, 24)
		nameLbl.Position = UDim2.fromOffset(10, 34)
		nameLbl.BackgroundTransparency = 1
		nameLbl.Font = Enum.Font.GothamBlack
		nameLbl.Text = def.DisplayName
		nameLbl.TextColor3 = def.PrimaryColor
		nameLbl.TextSize = 17
		nameLbl.TextScaled = true
		nameLbl.TextXAlignment = Enum.TextXAlignment.Left
		nameLbl.Parent = card

		local weaponLbl = Instance.new("TextLabel")
		weaponLbl.Size = UDim2.new(1, -20, 0, 18)
		weaponLbl.Position = UDim2.fromOffset(10, 60)
		weaponLbl.BackgroundTransparency = 1
		weaponLbl.Font = Enum.Font.GothamBold
		weaponLbl.Text = "Weapon: " .. def.WeaponName
		weaponLbl.TextColor3 = Color3.fromRGB(215, 222, 242)
		weaponLbl.TextSize = 11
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
		skillLbl.Size = UDim2.new(1, -20, 0, 152)
		skillLbl.Position = UDim2.fromOffset(10, 84)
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
		buyCoinsBtn.Size = UDim2.new(1, -20, 0, 36)
		buyCoinsBtn.Position = UDim2.new(0, 10, 1, -86)
		buyCoinsBtn.BackgroundColor3 = Color3.fromRGB(220, 155, 40)
		buyCoinsBtn.Font = Enum.Font.GothamBlack
		buyCoinsBtn.Text = "Unlock (" .. tostring(def.Price) .. " Coins)"
		buyCoinsBtn.TextColor3 = Color3.fromRGB(20, 18, 12)
		buyCoinsBtn.TextSize = 13
		buyCoinsBtn.Parent = card
		makeCorner(buyCoinsBtn, 8)

		local buyRobuxBtn = Instance.new("TextButton")
		buyRobuxBtn.Size = UDim2.new(1, -20, 0, 32)
		buyRobuxBtn.Position = UDim2.new(0, 10, 1, -42)
		buyRobuxBtn.BackgroundColor3 = Color3.fromRGB(48, 145, 72)
		buyRobuxBtn.Font = Enum.Font.GothamBold
		buyRobuxBtn.Text = if def.GamePassId > 0 then "Unlock with Robux" else "Robux GamePass (Setup ID)"
		buyRobuxBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		buyRobuxBtn.TextSize = 11
		buyRobuxBtn.Parent = card
		makeCorner(buyRobuxBtn, 8)

		local equipBtn = Instance.new("TextButton")
		equipBtn.Size = UDim2.new(1, -20, 0, 42)
		equipBtn.Position = UDim2.new(0, 10, 1, -52)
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
				if res.Success and currentModeStr == "Dead" then
					ShopUI.SetOpen(false)
				end
			end
		end)

		cardRefs[charId] = {
			Card = card,
			Series = def.Series,
			Badge = badge,
			BuyCoinsBtn = buyCoinsBtn,
			BuyRobuxBtn = buyRobuxBtn,
			EquipBtn = equipBtn,
		}
	end

	-- Footer Status
	local status = Instance.new("TextLabel")
	status.Size = UDim2.new(1, -40, 0, 26)
	status.Position = UDim2.new(0, 20, 1, -36)
	status.BackgroundTransparency = 1
	status.Font = Enum.Font.GothamBold
	status.Text = "เลือกตัวละครจาก 8 อนิเมะ (35 ตัวละคร!) เพื่อรับอาวุธและท่าเฉพาะตัว"
	status.TextColor3 = Color3.fromRGB(205, 215, 235)
	status.TextSize = 13
	status.Parent = overlay
	statusBanner = status

	applySeriesFilter("All")
end

return ShopUI

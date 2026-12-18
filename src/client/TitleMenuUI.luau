--!strict
-- Anime Title Main Menu + Settings Panel + AFK Spectate Banner for Anime Doom Sumo (v17.0)
-- Overlays cleanly on the left side while CameraController orbits the LIVE Sumo Colosseum!

local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")

local TitleMenuUI = {}

local localPlayer = Players.LocalPlayer
local menuRoot: Frame? = nil
local settingsModal: Frame? = nil
local afkBanner: Frame? = nil
local liveCountLbl: TextLabel? = nil
local fighterPreviewLbl: TextLabel? = nil

local sfxVolume = 0.88
local mouseSens = 1.0
local camFOV = 72
local sprintToggle = false

local function makeCorner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function makeStroke(parent: Instance, color: Color3, thickness: number): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Parent = parent
	return s
end

function TitleMenuUI.SetMode(mode: string)
	if menuRoot then
		menuRoot.Visible = (mode == "Menu")
	end
	if afkBanner then
		afkBanner.Visible = (mode == "AFK")
	end
end

function TitleMenuUI.IsMenuOpen(): boolean
	return (menuRoot ~= nil and menuRoot.Visible) or (settingsModal ~= nil and settingsModal.Visible)
end

function TitleMenuUI.IsSettingsOpen(): boolean
	return settingsModal ~= nil and settingsModal.Visible
end

function TitleMenuUI.ToggleSettings()
	if settingsModal then
		settingsModal.Visible = not settingsModal.Visible
	end
end

function TitleMenuUI.UpdateLiveStats(aliveCount: number, totalCount: number, fighterName: string?)
	if liveCountLbl then
		liveCountLbl.Text = string.format("⚔ %d Fighting Now  •  %d Online", aliveCount, totalCount)
	end
	if fighterPreviewLbl and fighterName then
		fighterPreviewLbl.Text = "Selected Fighter: " .. fighterName
	end
end

function TitleMenuUI.Init(callbacks: {
	OnPlay: () -> (),
	OnOpenShop: () -> (),
	OnToggleAFK: (boolean) -> (),
	OnFOVChanged: (number) -> (),
	OnSensChanged: (number) -> (),
	OnSprintModeChanged: (boolean) -> (),
})
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local existing = playerGui:FindFirstChild("DoomSumoTitleMenuGui")
	if existing then
		existing:Destroy()
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "DoomSumoTitleMenuGui"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 12
	gui.Parent = playerGui

	local existingSet = playerGui:FindFirstChild("DoomSumoSettingsGui")
	if existingSet then
		existingSet:Destroy()
	end
	local settingsGui = Instance.new("ScreenGui")
	settingsGui.Name = "DoomSumoSettingsGui"
	settingsGui.ResetOnSpawn = false
	settingsGui.IgnoreGuiInset = true
	settingsGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	settingsGui.DisplayOrder = 30
	settingsGui.Parent = playerGui

	-- Left-Side Cinematic Main Menu Panel (leaves 65% of screen clear to watch live battles!)
	local panel = Instance.new("Frame")
	panel.Name = "MainMenuPanel"
	panel.Size = UDim2.new(0, 360, 1, 0)
	panel.Position = UDim2.fromOffset(0, 0)
	panel.BackgroundColor3 = Color3.fromRGB(10, 12, 20)
	panel.BackgroundTransparency = 0.18
	panel.BorderSizePixel = 0
	panel.Visible = true
	panel.Parent = gui
	menuRoot = panel

	local accentBar = Instance.new("Frame")
	accentBar.Size = UDim2.new(0, 5, 1, 0)
	accentBar.Position = UDim2.new(1, -5, 0, 0)
	accentBar.BackgroundColor3 = Color3.fromRGB(255, 185, 55)
	accentBar.BorderSizePixel = 0
	accentBar.Parent = panel

	local badge = Instance.new("TextLabel")
	badge.Size = UDim2.fromOffset(280, 24)
	badge.Position = UDim2.fromOffset(32, 74)
	badge.BackgroundTransparency = 1
	badge.Font = Enum.Font.GothamBlack
	badge.Text = "35 CANON ANIME FIGHTERS  •  SUMO ARENA"
	badge.TextColor3 = Color3.fromRGB(115, 225, 255)
	badge.TextSize = 11
	badge.TextXAlignment = Enum.TextXAlignment.Left
	badge.Parent = panel

	local title = Instance.new("TextLabel")
	title.Size = UDim2.fromOffset(300, 96)
	title.Position = UDim2.fromOffset(32, 98)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBlack
	title.Text = "ANIME\nDOOM SUMO"
	title.TextColor3 = Color3.fromRGB(255, 238, 185)
	title.TextSize = 42
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextYAlignment = Enum.TextYAlignment.Top
	title.Parent = panel

	local liveLbl = Instance.new("TextLabel")
	liveLbl.Size = UDim2.fromOffset(296, 26)
	liveLbl.Position = UDim2.fromOffset(32, 204)
	liveLbl.BackgroundColor3 = Color3.fromRGB(22, 26, 40)
	liveLbl.BackgroundTransparency = 0.25
	liveLbl.Font = Enum.Font.GothamBold
	liveLbl.Text = "⚔ Watching Live Colosseum..."
	liveLbl.TextColor3 = Color3.fromRGB(130, 248, 168)
	liveLbl.TextSize = 12
	liveLbl.Parent = panel
	makeCorner(liveLbl, 7)
	liveCountLbl = liveLbl

	local fighterLbl = Instance.new("TextLabel")
	fighterLbl.Size = UDim2.fromOffset(296, 24)
	fighterLbl.Position = UDim2.fromOffset(32, 236)
	fighterLbl.BackgroundTransparency = 1
	fighterLbl.Font = Enum.Font.GothamBold
	fighterLbl.Text = "Selected Fighter: Luffy"
	fighterLbl.TextColor3 = Color3.fromRGB(225, 232, 248)
	fighterLbl.TextSize = 13
	fighterLbl.TextXAlignment = Enum.TextXAlignment.Left
	fighterLbl.Parent = panel
	fighterPreviewLbl = fighterLbl

	local function makeMenuBtn(yPos: number, height: number, text: string, color: Color3, strokeCol: Color3, onClick: () -> ())
		local b = Instance.new("TextButton")
		b.Size = UDim2.fromOffset(296, height)
		b.Position = UDim2.fromOffset(32, yPos)
		b.BackgroundColor3 = color
		b.Font = Enum.Font.GothamBlack
		b.Text = text
		b.TextColor3 = Color3.fromRGB(255, 255, 255)
		b.TextSize = if height >= 54 then 22 else 15
		b.Parent = panel
		makeCorner(b, 10)
		makeStroke(b, strokeCol, 2)
		b.Activated:Connect(onClick)
		return b
	end

	makeMenuBtn(278, 58, "▶  PLAY NOW", Color3.fromRGB(46, 178, 98), Color3.fromRGB(145, 255, 185), function()
		callbacks.OnPlay()
	end)
	makeMenuBtn(348, 46, "🛒  SHOP / SELECT FIGHTER", Color3.fromRGB(58, 102, 215), Color3.fromRGB(135, 185, 255), function()
		callbacks.OnOpenShop()
	end)
	makeMenuBtn(406, 44, "⚙  SETTINGS", Color3.fromRGB(52, 56, 76), Color3.fromRGB(135, 145, 180), function()
		TitleMenuUI.ToggleSettings()
	end)
	makeMenuBtn(462, 42, "💤  AFK / SPECTATE", Color3.fromRGB(95, 62, 138), Color3.fromRGB(185, 145, 245), function()
		callbacks.OnToggleAFK(true)
	end)

	local tip = Instance.new("TextLabel")
	tip.Size = UDim2.fromOffset(296, 84)
	tip.Position = UDim2.new(0, 32, 1, -104)
	tip.BackgroundTransparency = 1
	tip.Font = Enum.Font.GothamMedium
	tip.TextWrapped = true
	tip.Text = "CONTROLS:\n• LeftShift = วิ่ง (Sprint)  |  LeftAlt = ปลดล็อกเมาส์\n• M1 = ต่อย/ฟัน  |  Q / E / F / R = สกิลอนิเมะ\n• เกิดใหม่มีโล่กันตีจนกว่าจะขยับตัว • ตกขอบ 10 วิ = ตาย!"
	tip.TextColor3 = Color3.fromRGB(180, 192, 218)
	tip.TextSize = 11
	tip.TextXAlignment = Enum.TextXAlignment.Left
	tip.Parent = panel

	-- AFK / Spectate Compact Bottom Banner
	local afk = Instance.new("Frame")
	afk.Name = "AFKSpectateBanner"
	afk.Size = UDim2.fromOffset(420, 62)
	afk.Position = UDim2.new(0.5, 0, 1, -92)
	afk.AnchorPoint = Vector2.new(0.5, 0)
	afk.BackgroundColor3 = Color3.fromRGB(18, 20, 34)
	afk.BackgroundTransparency = 0.08
	afk.Visible = false
	afk.Parent = gui
	makeCorner(afk, 14)
	makeStroke(afk, Color3.fromRGB(185, 135, 255), 2)
	afkBanner = afk

	local afkTxt = Instance.new("TextLabel")
	afkTxt.Size = UDim2.fromOffset(220, 44)
	afkTxt.Position = UDim2.fromOffset(16, 9)
	afkTxt.BackgroundTransparency = 1
	afkTxt.Font = Enum.Font.GothamBlack
	afkTxt.Text = "💤 AFK / SPECTATE MODE\nกำลังพักดูเพื่อนสู้กันอยู่"
	afkTxt.TextColor3 = Color3.fromRGB(225, 205, 255)
	afkTxt.TextSize = 13
	afkTxt.TextXAlignment = Enum.TextXAlignment.Left
	afkTxt.Parent = afk

	local resumeBtn = Instance.new("TextButton")
	resumeBtn.Size = UDim2.fromOffset(162, 40)
	resumeBtn.Position = UDim2.new(1, -174, 0, 11)
	resumeBtn.BackgroundColor3 = Color3.fromRGB(48, 178, 98)
	resumeBtn.Font = Enum.Font.GothamBlack
	resumeBtn.Text = "▶ กลับลงสนาม!"
	resumeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	resumeBtn.TextSize = 14
	resumeBtn.Parent = afk
	makeCorner(resumeBtn, 10)
	resumeBtn.Activated:Connect(function()
		callbacks.OnToggleAFK(false)
	end)

	-- Settings Modal (SFX Volume, Mouse Sensitivity, FOV, Sprint Mode)
	local sModal = Instance.new("Frame")
	sModal.Name = "SettingsModal"
	sModal.Size = UDim2.fromOffset(420, 330)
	sModal.Position = UDim2.fromScale(0.5, 0.5)
	sModal.AnchorPoint = Vector2.new(0.5, 0.5)
	sModal.BackgroundColor3 = Color3.fromRGB(16, 18, 28)
	sModal.BackgroundTransparency = 0.04
	sModal.Visible = false
	sModal.ZIndex = 25
	sModal.Parent = settingsGui
	makeCorner(sModal, 14)
	makeStroke(sModal, Color3.fromRGB(115, 195, 255), 2)
	settingsModal = sModal

	local sTitle = Instance.new("TextLabel")
	sTitle.Size = UDim2.new(1, -90, 0, 34)
	sTitle.Position = UDim2.fromOffset(18, 12)
	sTitle.BackgroundTransparency = 1
	sTitle.Font = Enum.Font.GothamBlack
	sTitle.Text = "⚙  GAME SETTINGS"
	sTitle.TextColor3 = Color3.fromRGB(255, 232, 165)
	sTitle.TextSize = 16
	sTitle.TextXAlignment = Enum.TextXAlignment.Left
	sTitle.Parent = sModal

	local sClose = Instance.new("TextButton")
	sClose.Size = UDim2.fromOffset(66, 28)
	sClose.Position = UDim2.new(1, -80, 0, 14)
	sClose.BackgroundColor3 = Color3.fromRGB(190, 52, 56)
	sClose.Font = Enum.Font.GothamBold
	sClose.Text = "ปิด"
	sClose.TextColor3 = Color3.fromRGB(255, 255, 255)
	sClose.TextSize = 12
	sClose.Parent = sModal
	makeCorner(sClose, 8)
	sClose.Activated:Connect(function()
		sModal.Visible = false
	end)

	local function makeStepperRow(yPos: number, labelText: string, getText: () -> string, onDelta: (number) -> ())
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -36, 0, 44)
		row.Position = UDim2.fromOffset(18, yPos)
		row.BackgroundColor3 = Color3.fromRGB(24, 28, 42)
		row.Parent = sModal
		makeCorner(row, 8)

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromOffset(175, 44)
		lbl.Position = UDim2.fromOffset(12, 0)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.GothamBold
		lbl.Text = labelText
		lbl.TextColor3 = Color3.fromRGB(235, 240, 252)
		lbl.TextSize = 13
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Parent = row

		local valLbl = Instance.new("TextLabel")
		valLbl.Size = UDim2.fromOffset(78, 44)
		valLbl.Position = UDim2.new(1, -138, 0, 0)
		valLbl.BackgroundTransparency = 1
		valLbl.Font = Enum.Font.GothamBlack
		valLbl.Text = getText()
		valLbl.TextColor3 = Color3.fromRGB(120, 230, 255)
		valLbl.TextSize = 14
		valLbl.Parent = row

		local minus = Instance.new("TextButton")
		minus.Size = UDim2.fromOffset(32, 30)
		minus.Position = UDim2.new(1, -172, 0, 7)
		minus.BackgroundColor3 = Color3.fromRGB(62, 68, 92)
		minus.Font = Enum.Font.GothamBlack
		minus.Text = "-"
		minus.TextColor3 = Color3.fromRGB(255, 255, 255)
		minus.TextSize = 18
		minus.Parent = row
		makeCorner(minus, 6)

		local plus = Instance.new("TextButton")
		plus.Size = UDim2.fromOffset(32, 30)
		plus.Position = UDim2.new(1, -44, 0, 7)
		plus.BackgroundColor3 = Color3.fromRGB(62, 68, 92)
		plus.Font = Enum.Font.GothamBlack
		plus.Text = "+"
		plus.TextColor3 = Color3.fromRGB(255, 255, 255)
		plus.TextSize = 18
		plus.Parent = row
		makeCorner(plus, 6)

		minus.Activated:Connect(function()
			onDelta(-1)
			valLbl.Text = getText()
		end)
		plus.Activated:Connect(function()
			onDelta(1)
			valLbl.Text = getText()
		end)
	end

	makeStepperRow(64, "🔊 เสียงเอฟเฟค (SFX)", function()
		return tostring(math.floor(sfxVolume * 100 + 0.5)) .. "%"
	end, function(dir)
		sfxVolume = math.clamp(sfxVolume + dir * 0.1, 0, 1.2)
		local g = SoundService:FindFirstChild("DoomSumoAudio")
		if g and g:IsA("SoundGroup") then
			g.Volume = sfxVolume
		end
	end)

	makeStepperRow(118, "🖱 ความไวเมาส์ (Sens)", function()
		return string.format("%.1fx", mouseSens)
	end, function(dir)
		mouseSens = math.clamp(math.floor((mouseSens + dir * 0.1) * 10 + 0.5) / 10, 0.3, 2.2)
		callbacks.OnSensChanged(mouseSens)
	end)

	makeStepperRow(172, "🎥 มุมกล้อง (FOV)", function()
		return tostring(camFOV)
	end, function(dir)
		camFOV = math.clamp(camFOV + dir * 5, 60, 95)
		callbacks.OnFOVChanged(camFOV)
	end)

	-- Sprint Mode Toggle (Hold LeftShift vs Toggle LeftShift)
	local sprintRow = Instance.new("Frame")
	sprintRow.Size = UDim2.new(1, -36, 0, 44)
	sprintRow.Position = UDim2.fromOffset(18, 226)
	sprintRow.BackgroundColor3 = Color3.fromRGB(24, 28, 42)
	sprintRow.Parent = sModal
	makeCorner(sprintRow, 8)

	local spLbl = Instance.new("TextLabel")
	spLbl.Size = UDim2.fromOffset(180, 44)
	spLbl.Position = UDim2.fromOffset(12, 0)
	spLbl.BackgroundTransparency = 1
	spLbl.Font = Enum.Font.GothamBold
	spLbl.Text = "🏃 โหมดวิ่ง (LeftShift)"
	spLbl.TextColor3 = Color3.fromRGB(235, 240, 252)
	spLbl.TextSize = 13
	spLbl.TextXAlignment = Enum.TextXAlignment.Left
	spLbl.Parent = sprintRow

	local spBtn = Instance.new("TextButton")
	spBtn.Size = UDim2.fromOffset(150, 30)
	spBtn.Position = UDim2.new(1, -162, 0, 7)
	spBtn.BackgroundColor3 = Color3.fromRGB(58, 128, 215)
	spBtn.Font = Enum.Font.GothamBlack
	spBtn.Text = "กดค้าง (Hold)"
	spBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	spBtn.TextSize = 12
	spBtn.Parent = sprintRow
	makeCorner(spBtn, 6)
	spBtn.Activated:Connect(function()
		sprintToggle = not sprintToggle
		spBtn.Text = if sprintToggle then "กดสลับ (Toggle)" else "กดค้าง (Hold)"
		callbacks.OnSprintModeChanged(sprintToggle)
	end)

	local altTip = Instance.new("TextLabel")
	altTip.Size = UDim2.new(1, -36, 0, 32)
	altTip.Position = UDim2.fromOffset(18, 282)
	altTip.BackgroundTransparency = 1
	altTip.Font = Enum.Font.GothamMedium
	altTip.Text = "Tip: กด LeftAlt ขณะสู้เพื่อปลดล็อกเมาส์ชั่วคราว และกดซ้ำเพื่อล็อกกลับ!"
	altTip.TextColor3 = Color3.fromRGB(165, 180, 210)
	altTip.TextSize = 11
	altTip.Parent = sModal
end

return TitleMenuUI

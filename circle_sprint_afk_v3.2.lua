--[[
	Circle Sprint Anti-AFK v3.1
	Advanced system with config management and Auto Press R
	
	Features:
	- Press RIGHT CTRL to toggle UI
	- Tabbed interface (Movement, Settings, Config)
	- Save/Load configurations
	- Auto-execute on teleport
	- Circle sprint with Left Shift
	- Auto Press R feature
]]

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local VirtualInputManager = game:GetService("VirtualInputManager")
local RunService = game:GetService("RunService")
local CoreGui = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer

-- Configuration
local CONFIG = {
	Enabled = true,
	CircleMode = true,
	SprintEnabled = true,
	RotationSpeed = 0.5,
	MovementInterval = 3,
	MovementDuration = 0.5,
	RandomPattern = true,
	UIVisible = true,
	AutoExecuteOnTeleport = false,
	AutoLoadConfig = "",
	CloseUIOnToggle = false,
	AutoPressR = false,
	PressRInterval = 0.1, -- How often to press R (seconds)
	AutoTeleportToScfatal = true, -- Auto teleport to scfatal on first load
	FirstLoadTeleportDone = false, -- Track if first load teleport happened
}

-- State
local AntiAFK = {
	UI = nil,
	LastMovement = 0,
	CurrentKey = 1,
	IsMoving = false,
	StatusLabel = nil,
	CircleConnection = nil,
	SprintConnection = nil,
	RPressConnection = nil,
	LastRPress = 0,
	MovementKeys = {
		Enum.KeyCode.W,
		Enum.KeyCode.A,
		Enum.KeyCode.S,
		Enum.KeyCode.D,
	},
	KeyNames = {"W", "A", "S", "D"},
	TotalMovements = 0,
	StartTime = tick(),
	CurrentDirection = 1,
	LastDirectionChange = 0,
	IsHoldingSprint = false,
	PressedKeys = {},
	CurrentTab = "Movement",
	ConfigName = "Default",
	SavedConfigs = {},
}

-- Auto Press R Function
local function PressRKey()
	if CONFIG.AutoPressR then
		VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.R, false, game)
		task.wait(0.05) -- Hold for 50ms
		VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.R, false, game)
	end
end

local function StartAutoPressR()
	if AntiAFK.RPressConnection then
		AntiAFK.RPressConnection:Disconnect()
	end
	
	AntiAFK.RPressConnection = RunService.Heartbeat:Connect(function()
		if CONFIG.AutoPressR then
			local currentTime = tick()
			if currentTime - AntiAFK.LastRPress >= CONFIG.PressRInterval then
				PressRKey()
				AntiAFK.LastRPress = currentTime
			end
		end
	end)
end

local function StopAutoPressR()
	if AntiAFK.RPressConnection then
		AntiAFK.RPressConnection:Disconnect()
		AntiAFK.RPressConnection = nil
	end
end

-- Teleport to scfatal function
local function TeleportToScfatal()
	if CONFIG.FirstLoadTeleportDone or not CONFIG.AutoTeleportToScfatal then
		return
	end
	
	-- Find player "scfatal"
	local targetPlayer = nil
	for _, player in ipairs(Players:GetPlayers()) do
		if player.Name:lower() == "scfatal" or player.DisplayName:lower() == "scfatal" then
			targetPlayer = player
			break
		end
	end
	
	if not targetPlayer then
		warn("⚠️ Player 'scfatal' not found in server")
		CONFIG.FirstLoadTeleportDone = true
		return
	end
	
	if targetPlayer == LocalPlayer then
		warn("⚠️ You are scfatal, skipping teleport")
		CONFIG.FirstLoadTeleportDone = true
		return
	end
	
	-- Wait for both characters to load
	local character = targetPlayer.Character or targetPlayer.CharacterAdded:Wait()
	local localCharacter = LocalPlayer.Character or LocalPlayer.CharacterAdded:Wait()
	
	-- Wait for HumanoidRootParts
	local targetRoot = character:WaitForChild("HumanoidRootPart", 5)
	local localRoot = localCharacter:WaitForChild("HumanoidRootPart", 5)
	
	if targetRoot and localRoot then
		-- Teleport to scfatal with offset
		local offset = Vector3.new(3, 0, 0) -- 3 studs to the side
		localRoot.CFrame = targetRoot.CFrame + offset
		print("✓ Successfully teleported to scfatal!")
		CONFIG.FirstLoadTeleportDone = true
	else
		warn("⚠️ Failed to teleport - characters not fully loaded")
		CONFIG.FirstLoadTeleportDone = true
	end
end

-- Config Management
local function SaveConfig(name)
	local configData = {
		Enabled = CONFIG.Enabled,
		CircleMode = CONFIG.CircleMode,
		SprintEnabled = CONFIG.SprintEnabled,
		RotationSpeed = CONFIG.RotationSpeed,
		MovementInterval = CONFIG.MovementInterval,
		MovementDuration = CONFIG.MovementDuration,
		RandomPattern = CONFIG.RandomPattern,
		AutoExecuteOnTeleport = CONFIG.AutoExecuteOnTeleport,
		AutoPressR = CONFIG.AutoPressR,
		PressRInterval = CONFIG.PressRInterval,
		AutoTeleportToScfatal = CONFIG.AutoTeleportToScfatal,
	}
	
	AntiAFK.SavedConfigs[name] = configData
	
	local HttpService = game:GetService("HttpService")
	local success, encoded = pcall(function()
		return HttpService:JSONEncode(AntiAFK.SavedConfigs)
	end)
	
	if success then
		writefile("AntiAFK_Configs.json", encoded)
		print("✓ Config '" .. name .. "' saved successfully!")
		return true
	else
		warn("✗ Failed to save config")
		return false
	end
end

local function LoadConfig(name)
	if AntiAFK.SavedConfigs[name] then
		local configData = AntiAFK.SavedConfigs[name]
		
		CONFIG.Enabled = configData.Enabled
		CONFIG.CircleMode = configData.CircleMode
		CONFIG.SprintEnabled = configData.SprintEnabled
		CONFIG.RotationSpeed = configData.RotationSpeed
		CONFIG.MovementInterval = configData.MovementInterval
		CONFIG.MovementDuration = configData.MovementDuration
		CONFIG.RandomPattern = configData.RandomPattern
		CONFIG.AutoExecuteOnTeleport = configData.AutoExecuteOnTeleport
		CONFIG.AutoPressR = configData.AutoPressR or false
		CONFIG.PressRInterval = configData.PressRInterval or 0.1
		CONFIG.AutoTeleportToScfatal = configData.AutoTeleportToScfatal or true
		
		-- Apply Auto Press R if enabled
		if CONFIG.AutoPressR then
			StartAutoPressR()
		else
			StopAutoPressR()
		end
		
		print("✓ Config '" .. name .. "' loaded successfully!")
		UpdateStatus()
		return true
	else
		warn("✗ Config '" .. name .. "' not found")
		return false
	end
end

local function LoadAllConfigs()
	local HttpService = game:GetService("HttpService")
	
	if isfile and isfile("AntiAFK_Configs.json") then
		local success, data = pcall(function()
			return readfile("AntiAFK_Configs.json")
		end)
		
		if success then
			local decoded = pcall(function()
				return HttpService:JSONDecode(data)
			end)
			
			if decoded then
				AntiAFK.SavedConfigs = HttpService:JSONDecode(data)
				print("✓ Loaded saved configurations")
			end
		end
	end
end

local function DeleteConfig(name)
	if AntiAFK.SavedConfigs[name] then
		AntiAFK.SavedConfigs[name] = nil
		
		local HttpService = game:GetService("HttpService")
		local success, encoded = pcall(function()
			return HttpService:JSONEncode(AntiAFK.SavedConfigs)
		end)
		
		if success then
			writefile("AntiAFK_Configs.json", encoded)
			print("✓ Config '" .. name .. "' deleted")
			return true
		end
	end
	return false
end

-- Create UI
local function CreateUI()
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "AntiAFK_UI"
	screenGui.ResetOnSpawn = false
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	
	local success = pcall(function()
		screenGui.Parent = CoreGui
	end)
	if not success then
		screenGui.Parent = LocalPlayer:WaitForChild("PlayerGui")
	end
	
	local mainFrame = Instance.new("Frame")
	mainFrame.Name = "MainFrame"
	mainFrame.Size = UDim2.new(0, 380, 0, 520)
	mainFrame.Position = UDim2.new(0.02, 0, 0.2, 0)
	mainFrame.BackgroundColor3 = Color3.fromRGB(25, 25, 30)
	mainFrame.BorderSizePixel = 0
	mainFrame.Active = true
	mainFrame.Draggable = true
	mainFrame.Parent = screenGui
	
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = mainFrame
	
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(255, 100, 100)
	stroke.Thickness = 2
	stroke.Parent = mainFrame
	
	local titleBar = Instance.new("Frame")
	titleBar.Name = "TitleBar"
	titleBar.Size = UDim2.new(1, 0, 0, 45)
	titleBar.BackgroundColor3 = Color3.fromRGB(255, 100, 100)
	titleBar.BorderSizePixel = 0
	titleBar.Parent = mainFrame
	
	local titleCorner = Instance.new("UICorner")
	titleCorner.CornerRadius = UDim.new(0, 12)
	titleCorner.Parent = titleBar
	
	local titleCover = Instance.new("Frame")
	titleCover.Size = UDim2.new(1, 0, 0, 10)
	titleCover.Position = UDim2.new(0, 0, 1, -10)
	titleCover.BackgroundColor3 = Color3.fromRGB(255, 100, 100)
	titleCover.BorderSizePixel = 0
	titleCover.Parent = titleBar
	
	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -15, 1, 0)
	title.Position = UDim2.new(0, 15, 0, 0)
	title.BackgroundTransparency = 1
	title.Text = "🏃 Circle Sprint AFK"
	title.TextColor3 = Color3.fromRGB(255, 255, 255)
	title.TextSize = 20
	title.Font = Enum.Font.GothamBold
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Parent = titleBar
	
	local version = Instance.new("TextLabel")
	version.Size = UDim2.new(0, 50, 1, 0)
	version.Position = UDim2.new(1, -60, 0, 0)
	version.BackgroundTransparency = 1
	version.Text = "v3.1"
	version.TextColor3 = Color3.fromRGB(220, 220, 220)
	version.TextSize = 12
	version.Font = Enum.Font.Gotham
	version.Parent = titleBar
	
	local tabBar = Instance.new("Frame")
	tabBar.Name = "TabBar"
	tabBar.Size = UDim2.new(1, -30, 0, 40)
	tabBar.Position = UDim2.new(0, 15, 0, 55)
	tabBar.BackgroundTransparency = 1
	tabBar.Parent = mainFrame
	
	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Horizontal
	tabLayout.Padding = UDim.new(0, 5)
	tabLayout.Parent = tabBar
	
	local tabContainer = Instance.new("Frame")
	tabContainer.Name = "TabContainer"
	tabContainer.Size = UDim2.new(1, -30, 1, -155)
	tabContainer.Position = UDim2.new(0, 15, 0, 105)
	tabContainer.BackgroundTransparency = 1
	tabContainer.Parent = mainFrame
	
	local function CreateTabButton(name, icon)
		local button = Instance.new("TextButton")
		button.Name = name .. "Tab"
		button.Size = UDim2.new(0, 110, 1, 0)
		button.BackgroundColor3 = Color3.fromRGB(35, 35, 40)
		button.Text = icon .. " " .. name
		button.TextColor3 = Color3.fromRGB(200, 200, 200)
		button.TextSize = 13
		button.Font = Enum.Font.GothamBold
		button.BorderSizePixel = 0
		button.Parent = tabBar
		
		local buttonCorner = Instance.new("UICorner")
		buttonCorner.CornerRadius = UDim.new(0, 6)
		buttonCorner.Parent = button
		
		return button
	end
	
	local function CreateTabFrame(name)
		local frame = Instance.new("ScrollingFrame")
		frame.Name = name .. "Frame"
		frame.Size = UDim2.new(1, 0, 1, 0)
		frame.BackgroundTransparency = 1
		frame.BorderSizePixel = 0
		frame.ScrollBarThickness = 4
		frame.CanvasSize = UDim2.new(0, 0, 0, 0)
		frame.Visible = false
		frame.Parent = tabContainer
		
		local layout = Instance.new("UIListLayout")
		layout.Padding = UDim.new(0, 8)
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.Parent = frame
		
		layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
			frame.CanvasSize = UDim2.new(0, 0, 0, layout.AbsoluteContentSize.Y + 10)
		end)
		
		return frame
	end
	
	local movementTab = CreateTabButton("Movement", "🏃")
	local settingsTab = CreateTabButton("Settings", "⚙️")
	local configTab = CreateTabButton("Config", "💾")
	
	local movementFrame = CreateTabFrame("Movement")
	local settingsFrame = CreateTabFrame("Settings")
	local configFrame = CreateTabFrame("Config")
	
	local function SwitchTab(tabName)
		AntiAFK.CurrentTab = tabName
		
		movementTab.BackgroundColor3 = tabName == "Movement" and Color3.fromRGB(255, 100, 100) or Color3.fromRGB(35, 35, 40)
		movementTab.TextColor3 = tabName == "Movement" and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(200, 200, 200)
		
		settingsTab.BackgroundColor3 = tabName == "Settings" and Color3.fromRGB(255, 100, 100) or Color3.fromRGB(35, 35, 40)
		settingsTab.TextColor3 = tabName == "Settings" and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(200, 200, 200)
		
		configTab.BackgroundColor3 = tabName == "Config" and Color3.fromRGB(255, 100, 100) or Color3.fromRGB(35, 35, 40)
		configTab.TextColor3 = tabName == "Config" and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(200, 200, 200)
		
		movementFrame.Visible = tabName == "Movement"
		settingsFrame.Visible = tabName == "Settings"
		configFrame.Visible = tabName == "Config"
	end
	
	movementTab.MouseButton1Click:Connect(function() SwitchTab("Movement") end)
	settingsTab.MouseButton1Click:Connect(function() SwitchTab("Settings") end)
	configTab.MouseButton1Click:Connect(function() SwitchTab("Config") end)
	
	local function CreateToggle(parent, name, defaultValue, callback)
		local toggleFrame = Instance.new("Frame")
		toggleFrame.Size = UDim2.new(1, 0, 0, 40)
		toggleFrame.BackgroundColor3 = Color3.fromRGB(35, 35, 40)
		toggleFrame.BorderSizePixel = 0
		toggleFrame.Parent = parent
		
		local toggleCorner = Instance.new("UICorner")
		toggleCorner.CornerRadius = UDim.new(0, 8)
		toggleCorner.Parent = toggleFrame
		
		local label = Instance.new("TextLabel")
		label.Size = UDim2.new(1, -80, 1, 0)
		label.Position = UDim2.new(0, 15, 0, 0)
		label.BackgroundTransparency = 1
		label.Text = name
		label.TextColor3 = Color3.fromRGB(255, 255, 255)
		label.TextSize = 13
		label.Font = Enum.Font.Gotham
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.Parent = toggleFrame
		
		local button = Instance.new("TextButton")
		button.Size = UDim2.new(0, 60, 0, 28)
		button.Position = UDim2.new(1, -70, 0.5, -14)
		button.BackgroundColor3 = defaultValue and Color3.fromRGB(255, 80, 80) or Color3.fromRGB(80, 80, 90)
		button.Text = defaultValue and "ON" or "OFF"
		button.TextColor3 = Color3.fromRGB(255, 255, 255)
		button.TextSize = 12
		button.Font = Enum.Font.GothamBold
		button.BorderSizePixel = 0
		button.Parent = toggleFrame
		
		local buttonCorner = Instance.new("UICorner")
		buttonCorner.CornerRadius = UDim.new(0, 6)
		buttonCorner.Parent = button
		
		local isOn = defaultValue
		button.MouseButton1Click:Connect(function()
			isOn = not isOn
			button.BackgroundColor3 = isOn and Color3.fromRGB(255, 80, 80) or Color3.fromRGB(80, 80, 90)
			button.Text = isOn and "ON" or "OFF"
			callback(isOn)
		end)
		
		return toggleFrame, button
	end
	
	local function CreateSlider(parent, name, minValue, maxValue, defaultValue, decimals, suffix, callback)
		local sliderFrame = Instance.new("Frame")
		sliderFrame.Size = UDim2.new(1, 0, 0, 50)
		sliderFrame.BackgroundColor3 = Color3.fromRGB(35, 35, 40)
		sliderFrame.BorderSizePixel = 0
		sliderFrame.Parent = parent
		
		local sliderCorner = Instance.new("UICorner")
		sliderCorner.CornerRadius = UDim.new(0, 8)
		sliderCorner.Parent = sliderFrame
		
		local label = Instance.new("TextLabel")
		label.Size = UDim2.new(1, -30, 0, 20)
		label.Position = UDim2.new(0, 15, 0, 5)
		label.BackgroundTransparency = 1
		label.Text = name
		label.TextColor3 = Color3.fromRGB(255, 255, 255)
		label.TextSize = 12
		label.Font = Enum.Font.Gotham
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.Parent = sliderFrame
		
		local valueLabel = Instance.new("TextLabel")
		valueLabel.Size = UDim2.new(0, 70, 0, 20)
		valueLabel.Position = UDim2.new(1, -75, 0, 5)
		valueLabel.BackgroundTransparency = 1
		valueLabel.Text = defaultValue .. suffix
		valueLabel.TextColor3 = Color3.fromRGB(255, 100, 100)
		valueLabel.TextSize = 12
		valueLabel.Font = Enum.Font.GothamBold
		valueLabel.TextXAlignment = Enum.TextXAlignment.Right
		valueLabel.Parent = sliderFrame
		
		local sliderBg = Instance.new("Frame")
		sliderBg.Size = UDim2.new(1, -30, 0, 6)
		sliderBg.Position = UDim2.new(0, 15, 1, -15)
		sliderBg.BackgroundColor3 = Color3.fromRGB(50, 50, 55)
		sliderBg.BorderSizePixel = 0
		sliderBg.Parent = sliderFrame
		
		local sliderBgCorner = Instance.new("UICorner")
		sliderBgCorner.CornerRadius = UDim.new(1, 0)
		sliderBgCorner.Parent = sliderBg
		
		local sliderFill = Instance.new("Frame")
		sliderFill.Size = UDim2.new((defaultValue - minValue) / (maxValue - minValue), 0, 1, 0)
		sliderFill.BackgroundColor3 = Color3.fromRGB(255, 100, 100)
		sliderFill.BorderSizePixel = 0
		sliderFill.Parent = sliderBg
		
		local sliderFillCorner = Instance.new("UICorner")
		sliderFillCorner.CornerRadius = UDim.new(1, 0)
		sliderFillCorner.Parent = sliderFill
		
		local sliderButton = Instance.new("TextButton")
		sliderButton.Size = UDim2.new(1, 0, 1, 0)
		sliderButton.BackgroundTransparency = 1
		sliderButton.Text = ""
		sliderButton.Parent = sliderBg
		
		local dragging = false
		
		local function updateSlider(input)
			local pos = math.clamp((input.Position.X - sliderBg.AbsolutePosition.X) / sliderBg.AbsoluteSize.X, 0, 1)
			local value = minValue + (maxValue - minValue) * pos
			
			if decimals then
				local multiplier = 10 ^ decimals
				value = math.floor(value * multiplier + 0.5) / multiplier
			else
				value = math.floor(value)
			end
			
			sliderFill.Size = UDim2.new(pos, 0, 1, 0)
			valueLabel.Text = value .. suffix
			callback(value)
		end
		
		sliderButton.MouseButton1Down:Connect(function()
			dragging = true
		end)
		
		UserInputService.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 then
				dragging = false
			end
		end)
		
		UserInputService.InputChanged:Connect(function(input)
			if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
				updateSlider(input)
			end
		end)
		
		sliderButton.MouseButton1Click:Connect(function(x, y)
			updateSlider({Position = Vector2.new(x, y)})
		end)
		
		return sliderFrame
	end
	
	local function CreateButton(parent, text, color, callback)
		local button = Instance.new("TextButton")
		button.Size = UDim2.new(1, 0, 0, 40)
		button.BackgroundColor3 = color
		button.Text = text
		button.TextColor3 = Color3.fromRGB(255, 255, 255)
		button.TextSize = 14
		button.Font = Enum.Font.GothamBold
		button.BorderSizePixel = 0
		button.Parent = parent
		
		local buttonCorner = Instance.new("UICorner")
		buttonCorner.CornerRadius = UDim.new(0, 8)
		buttonCorner.Parent = button
		
		button.MouseButton1Click:Connect(callback)
		
		return button
	end
	
	local function CreateTextBox(parent, placeholderText, defaultText)
		local textBox = Instance.new("TextBox")
		textBox.Size = UDim2.new(1, 0, 0, 40)
		textBox.BackgroundColor3 = Color3.fromRGB(35, 35, 40)
		textBox.PlaceholderText = placeholderText
		textBox.Text = defaultText or ""
		textBox.TextColor3 = Color3.fromRGB(255, 255, 255)
		textBox.PlaceholderColor3 = Color3.fromRGB(150, 150, 150)
		textBox.TextSize = 13
		textBox.Font = Enum.Font.Gotham
		textBox.BorderSizePixel = 0
		textBox.ClearTextOnFocus = false
		textBox.Parent = parent
		
		local textBoxCorner = Instance.new("UICorner")
		textBoxCorner.CornerRadius = UDim.new(0, 8)
		textBoxCorner.Parent = textBox
		
		return textBox
	end
	
	local statusFrame = Instance.new("Frame")
	statusFrame.Name = "StatusFrame"
	statusFrame.Size = UDim2.new(1, -30, 0, 60)
	statusFrame.Position = UDim2.new(0, 15, 1, -70)
	statusFrame.BackgroundColor3 = Color3.fromRGB(35, 35, 40)
	statusFrame.BorderSizePixel = 0
	statusFrame.Parent = mainFrame
	
	local statusCorner = Instance.new("UICorner")
	statusCorner.CornerRadius = UDim.new(0, 8)
	statusCorner.Parent = statusFrame
	
	local statusIndicator = Instance.new("Frame")
	statusIndicator.Name = "StatusIndicator"
	statusIndicator.Size = UDim2.new(0, 10, 0, 10)
	statusIndicator.Position = UDim2.new(0, 12, 0, 12)
	statusIndicator.BackgroundColor3 = Color3.fromRGB(0, 255, 0)
	statusIndicator.BorderSizePixel = 0
	statusIndicator.Parent = statusFrame
	
	local indicatorCorner = Instance.new("UICorner")
	indicatorCorner.CornerRadius = UDim.new(1, 0)
	indicatorCorner.Parent = statusIndicator
	
	local statusText = Instance.new("TextLabel")
	statusText.Name = "StatusText"
	statusText.Size = UDim2.new(1, -35, 1, 0)
	statusText.Position = UDim2.new(0, 30, 0, 0)
	statusText.BackgroundTransparency = 1
	statusText.Text = "Status: Running | Sprint: ON | R-Press: OFF | Uptime: 0m"
	statusText.TextColor3 = Color3.fromRGB(200, 200, 200)
	statusText.TextSize = 10
	statusText.Font = Enum.Font.Gotham
	statusText.TextXAlignment = Enum.TextXAlignment.Left
	statusText.TextWrapped = true
	statusText.Parent = statusFrame
	
	-- MOVEMENT TAB
	CreateToggle(movementFrame, "Anti-AFK System", CONFIG.Enabled, function(value)
		CONFIG.Enabled = value
		if not value then StopAllMovement() end
		UpdateStatus()
	end)
	
	CreateToggle(movementFrame, "Circle Mode", CONFIG.CircleMode, function(value)
		CONFIG.CircleMode = value
		if not value then StopAllMovement() end
		UpdateStatus()
	end)
	
	CreateToggle(movementFrame, "Sprint (Hold Shift)", CONFIG.SprintEnabled, function(value)
		CONFIG.SprintEnabled = value
		if not value then StopSprint() end
		UpdateStatus()
	end)
	
	CreateToggle(movementFrame, "Auto Press R", CONFIG.AutoPressR, function(value)
		CONFIG.AutoPressR = value
		if value then
			StartAutoPressR()
		else
			StopAutoPressR()
		end
		UpdateStatus()
	end)
	
	CreateSlider(movementFrame, "Rotation Speed", 0.1, 2, CONFIG.RotationSpeed, 1, "s", function(value)
		CONFIG.RotationSpeed = value
	end)
	
	CreateSlider(movementFrame, "R Press Interval", 0.05, 1, CONFIG.PressRInterval, 2, "s", function(value)
		CONFIG.PressRInterval = value
	end)
	
	CreateToggle(movementFrame, "Random Pattern (WASD)", CONFIG.RandomPattern, function(value)
		CONFIG.RandomPattern = value
	end)
	
	CreateSlider(movementFrame, "WASD Interval", 1, 10, CONFIG.MovementInterval, 0, "s", function(value)
		CONFIG.MovementInterval = value
	end)
	
	-- SETTINGS TAB
	CreateToggle(settingsFrame, "Auto Execute on Teleport", CONFIG.AutoExecuteOnTeleport, function(value)
		CONFIG.AutoExecuteOnTeleport = value
	end)
	
	CreateToggle(settingsFrame, "Auto TP to scfatal (First Load)", CONFIG.AutoTeleportToScfatal, function(value)
		CONFIG.AutoTeleportToScfatal = value
	end)
	
	CreateToggle(settingsFrame, "Close UI on Toggle", CONFIG.CloseUIOnToggle, function(value)
		CONFIG.CloseUIOnToggle = value
	end)
	
	CreateButton(settingsFrame, "🔄 Reset to Defaults", Color3.fromRGB(100, 100, 255), function()
		CONFIG.Enabled = true
		CONFIG.CircleMode = true
		CONFIG.SprintEnabled = true
		CONFIG.RotationSpeed = 0.5
		CONFIG.MovementInterval = 3
		CONFIG.RandomPattern = true
		CONFIG.AutoPressR = false
		CONFIG.PressRInterval = 0.1
		StopAutoPressR()
		print("✓ Settings reset to defaults")
		UpdateStatus()
	end)
	
	-- CONFIG TAB
	local configNameBox = CreateTextBox(configFrame, "Enter config name...", AntiAFK.ConfigName)
	
	configNameBox:GetPropertyChangedSignal("Text"):Connect(function()
		AntiAFK.ConfigName = configNameBox.Text
	end)
	
	CreateButton(configFrame, "💾 Save Current Config", Color3.fromRGB(0, 200, 100), function()
		if AntiAFK.ConfigName ~= "" then
			if SaveConfig(AntiAFK.ConfigName) then
				UpdateConfigList()
			end
		else
			warn("Please enter a config name")
		end
	end)
	
	CreateButton(configFrame, "📂 Load Config", Color3.fromRGB(100, 150, 255), function()
		if AntiAFK.ConfigName ~= "" then
			LoadConfig(AntiAFK.ConfigName)
		else
			warn("Please enter a config name")
		end
	end)
	
	CreateButton(configFrame, "🗑️ Delete Config", Color3.fromRGB(255, 100, 100), function()
		if AntiAFK.ConfigName ~= "" then
			if DeleteConfig(AntiAFK.ConfigName) then
				UpdateConfigList()
			end
		end
	end)
	
	local autoLoadLabel = Instance.new("TextLabel")
	autoLoadLabel.Size = UDim2.new(1, 0, 0, 30)
	autoLoadLabel.BackgroundColor3 = Color3.fromRGB(35, 35, 40)
	autoLoadLabel.Text = "Auto-Load Config: " .. (CONFIG.AutoLoadConfig ~= "" and CONFIG.AutoLoadConfig or "None")
	autoLoadLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
	autoLoadLabel.TextSize = 12
	autoLoadLabel.Font = Enum.Font.GothamBold
	autoLoadLabel.BorderSizePixel = 0
	autoLoadLabel.Parent = configFrame
	
	local autoLoadCorner = Instance.new("UICorner")
	autoLoadCorner.CornerRadius = UDim.new(0, 8)
	autoLoadCorner.Parent = autoLoadLabel
	
	CreateButton(configFrame, "🔄 Set as Auto-Load", Color3.fromRGB(150, 100, 255), function()
		if AntiAFK.ConfigName ~= "" and AntiAFK.SavedConfigs[AntiAFK.ConfigName] then
			CONFIG.AutoLoadConfig = AntiAFK.ConfigName
			autoLoadLabel.Text = "Auto-Load Config: " .. CONFIG.AutoLoadConfig
			SaveConfig("_settings")
			print("✓ Auto-load set to: " .. AntiAFK.ConfigName)
		else
			warn("Save the config first before setting auto-load")
		end
	end)
	
	local configListFrame = Instance.new("Frame")
	configListFrame.Size = UDim2.new(1, 0, 0, 150)
	configListFrame.BackgroundColor3 = Color3.fromRGB(35, 35, 40)
	configListFrame.BorderSizePixel = 0
	configListFrame.Parent = configFrame
	
	local configListCorner = Instance.new("UICorner")
	configListCorner.CornerRadius = UDim.new(0, 8)
	configListCorner.Parent = configListFrame
	
	local configListLabel = Instance.new("TextLabel")
	configListLabel.Size = UDim2.new(1, -10, 0, 25)
	configListLabel.Position = UDim2.new(0, 5, 0, 5)
	configListLabel.BackgroundTransparency = 1
	configListLabel.Text = "Saved Configs:"
	configListLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
	configListLabel.TextSize = 13
	configListLabel.Font = Enum.Font.GothamBold
	configListLabel.TextXAlignment = Enum.TextXAlignment.Left
	configListLabel.Parent = configListFrame
	
	local configList = Instance.new("ScrollingFrame")
	configList.Name = "ConfigList"
	configList.Size = UDim2.new(1, -10, 1, -35)
	configList.Position = UDim2.new(0, 5, 0, 30)
	configList.BackgroundColor3 = Color3.fromRGB(45, 45, 50)
	configList.BorderSizePixel = 0
	configList.ScrollBarThickness = 4
	configList.CanvasSize = UDim2.new(0, 0, 0, 0)
	configList.Parent = configListFrame
	
	local configListInnerCorner = Instance.new("UICorner")
	configListInnerCorner.CornerRadius = UDim.new(0, 6)
	configListInnerCorner.Parent = configList
	
	local configListLayout = Instance.new("UIListLayout")
	configListLayout.Padding = UDim.new(0, 3)
	configListLayout.Parent = configList
	
	configListLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
		configList.CanvasSize = UDim2.new(0, 0, 0, configListLayout.AbsoluteContentSize.Y + 5)
	end)
	
	function UpdateConfigList()
		for _, child in ipairs(configList:GetChildren()) do
			if child:IsA("TextButton") then
				child:Destroy()
			end
		end
		
		for name, _ in pairs(AntiAFK.SavedConfigs) do
			if name ~= "_settings" then
				local configButton = Instance.new("TextButton")
				configButton.Size = UDim2.new(1, -5, 0, 25)
				configButton.BackgroundColor3 = Color3.fromRGB(60, 60, 65)
				configButton.Text = "  📄 " .. name
				configButton.TextColor3 = Color3.fromRGB(255, 255, 255)
				configButton.TextSize = 11
				configButton.Font = Enum.Font.Gotham
				configButton.TextXAlignment = Enum.TextXAlignment.Left
				configButton.BorderSizePixel = 0
				configButton.Parent = configList
				
				local configButtonCorner = Instance.new("UICorner")
				configButtonCorner.CornerRadius = UDim.new(0, 4)
				configButtonCorner.Parent = configButton
				
				configButton.MouseButton1Click:Connect(function()
					configNameBox.Text = name
					AntiAFK.ConfigName = name
				end)
			end
		end
	end
	
	SwitchTab("Movement")
	
	AntiAFK.UI = screenGui
	AntiAFK.StatusIndicator = statusIndicator
	AntiAFK.StatusText = statusText
	AntiAFK.UpdateConfigList = UpdateConfigList
	
	return screenGui
end

function UpdateStatus()
	if not AntiAFK.StatusIndicator then return end
	
	local uptime = math.floor((tick() - AntiAFK.StartTime) / 60)
	local uptimeText = uptime < 60 and (uptime .. "m") or (math.floor(uptime / 60) .. "h " .. (uptime % 60) .. "m")
	
	if CONFIG.Enabled then
		AntiAFK.StatusIndicator.BackgroundColor3 = Color3.fromRGB(0, 255, 0)
		local modeText = CONFIG.CircleMode and "Running" or "WASD"
		local sprintText = (CONFIG.SprintEnabled and AntiAFK.IsHoldingSprint) and "ON" or "OFF"
		local rPressText = CONFIG.AutoPressR and "ON" or "OFF"
		AntiAFK.StatusText.Text = string.format("Status: %s | Sprint: %s | R-Press: %s | Uptime: %s", modeText, sprintText, rPressText, uptimeText)
	else
		AntiAFK.StatusIndicator.BackgroundColor3 = Color3.fromRGB(255, 100, 100)
		AntiAFK.StatusText.Text = "Status: Disabled | Uptime: " .. uptimeText
	end
end

local function PressKey(key)
	VirtualInputManager:SendKeyEvent(true, key, false, game)
	AntiAFK.PressedKeys[key] = true
end

local function ReleaseKey(key)
	VirtualInputManager:SendKeyEvent(false, key, false, game)
	AntiAFK.PressedKeys[key] = nil
end

function StopAllMovement()
	for key, _ in pairs(AntiAFK.PressedKeys) do
		ReleaseKey(key)
	end
	AntiAFK.PressedKeys = {}
end

local function StartSprint()
	if not AntiAFK.IsHoldingSprint then
		PressKey(Enum.KeyCode.LeftShift)
		AntiAFK.IsHoldingSprint = true
	end
end

function StopSprint()
	if AntiAFK.IsHoldingSprint then
		ReleaseKey(Enum.KeyCode.LeftShift)
		AntiAFK.IsHoldingSprint = false
	end
end

local function GetCircleKeys()
	local directions = {
		{Enum.KeyCode.W, Enum.KeyCode.D},
		{Enum.KeyCode.D, Enum.KeyCode.S},
		{Enum.KeyCode.S, Enum.KeyCode.A},
		{Enum.KeyCode.A, Enum.KeyCode.W},
	}
	return directions[AntiAFK.CurrentDirection]
end

local function CircleMovement()
	if not CONFIG.Enabled or not CONFIG.CircleMode then
		StopAllMovement()
		return
	end
	
	local currentTime = tick()
	
	if currentTime - AntiAFK.LastDirectionChange >= CONFIG.RotationSpeed then
		StopAllMovement()
		AntiAFK.CurrentDirection = AntiAFK.CurrentDirection + 1
		if AntiAFK.CurrentDirection > 4 then
			AntiAFK.CurrentDirection = 1
		end
		AntiAFK.LastDirectionChange = currentTime
	end
	
	local keys = GetCircleKeys()
	for _, key in ipairs(keys) do
		if not AntiAFK.PressedKeys[key] then
			PressKey(key)
		end
	end
	
	if CONFIG.SprintEnabled then
		StartSprint()
	else
		StopSprint()
	end
end

local function WASDMovement()
	if CONFIG.CircleMode then return end
	
	local currentTime = tick()
	local timeSinceLastMove = currentTime - AntiAFK.LastMovement
	
	if timeSinceLastMove >= CONFIG.MovementInterval then
		StopAllMovement()
		
		local keyIndex = CONFIG.RandomPattern and math.random(1, 4) or AntiAFK.CurrentKey
		local key = AntiAFK.MovementKeys[keyIndex]
		
		PressKey(key)
		task.wait(CONFIG.MovementDuration)
		ReleaseKey(key)
		
		if not CONFIG.RandomPattern then
			AntiAFK.CurrentKey = AntiAFK.CurrentKey + 1
			if AntiAFK.CurrentKey > 4 then
				AntiAFK.CurrentKey = 1
			end
		end
		
		AntiAFK.LastMovement = currentTime
		AntiAFK.TotalMovements = AntiAFK.TotalMovements + 1
	end
	
	if CONFIG.SprintEnabled then
		StartSprint()
	else
		StopSprint()
	end
end

local function MainLoop()
	while true do
		if CONFIG.Enabled then
			if CONFIG.CircleMode then
				CircleMovement()
			else
				WASDMovement()
			end
		else
			StopAllMovement()
			StopSprint()
		end
		
		UpdateStatus()
		task.wait(0.001)
	end
end

local function Initialize()
	print("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
	print("🏃 Circle Sprint Anti-AFK v3.1")
	print("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
	print("✓ Press RIGHT CTRL to toggle UI")
	print("✓ Auto Press R feature added")
	print("✓ Config system enabled")
	print("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
	
	LoadAllConfigs()
	
	if CONFIG.AutoLoadConfig ~= "" and AntiAFK.SavedConfigs[CONFIG.AutoLoadConfig] then
		LoadConfig(CONFIG.AutoLoadConfig)
		print("✓ Auto-loaded config: " .. CONFIG.AutoLoadConfig)
	end
	
	CreateUI()
	UpdateStatus()
	UpdateConfigList()
	
	task.spawn(MainLoop)
	
	if CONFIG.AutoPressR then
		StartAutoPressR()
	end
	
	-- Auto-teleport to scfatal on first load
	if CONFIG.AutoTeleportToScfatal and not CONFIG.FirstLoadTeleportDone then
		task.spawn(function()
			task.wait(2) -- Wait 2 seconds for everything to load
			print("🎯 Attempting to teleport to scfatal...")
			TeleportToScfatal()
		end)
	end
	
	UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if gameProcessed then return end
		if input.KeyCode == Enum.KeyCode.RightControl then
			if CONFIG.CloseUIOnToggle then
				AntiAFK.UI:Destroy()
				Cleanup()
			else
				CONFIG.UIVisible = not CONFIG.UIVisible
				if AntiAFK.UI then
					AntiAFK.UI.Enabled = CONFIG.UIVisible
				end
				print("UI: " .. (CONFIG.UIVisible and "Visible" or "Hidden"))
			end
		end
	end)
	
	LocalPlayer.AncestryChanged:Connect(function()
		StopAllMovement()
		StopSprint()
		StopAutoPressR()
	end)
end

local function Cleanup()
	CONFIG.Enabled = false
	StopAllMovement()
	StopSprint()
	StopAutoPressR()
	if AntiAFK.UI then
		AntiAFK.UI:Destroy()
	end
	print("🏃 Circle Sprint Anti-AFK Unloaded")
end

Initialize()

return {
	Cleanup = Cleanup,
	Config = CONFIG,
	SaveConfig = SaveConfig,
	LoadConfig = LoadConfig,
}

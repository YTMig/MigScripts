local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- Configurações e Estado
local GUI_POSITION = UDim2.new(0.5, -140, 0.05, 0)
local HOP_IMPULSE = 75

local currentSeat = nil
local renderConnection = nil
local seatCheckConnection = nil
local dragInputConnection = nil
local inputBeganConnection = nil

local cruiseEnabled = false
local targetCruiseSpeed = 80

local testArmed = false
local isMeasuring = false
local startTime = 0
local lastTime100 = 0
local bestTime100 = nil
local lastTime200 = 0
local bestTime200 = nil
local reached100 = false
local readyToStart = false
local topSpeedRecord = 0

-- Telemetria (44 e 45)
local totalDistanceMeters = 0
local speedSampleSum = 0
local speedSampleCount = 0
local lastPos = nil

local dragging, dragStart, startPos = false, nil, nil

-- Variáveis dos Sliders
local turboMultiplier = 1.0
local suspensionOffset = 0.0
local savedSuspensionOffset = 0.0
local bounceSpeed = 2.0
local bounceDistance = 0.12
local stiffnessFactor = 1.0
local dampingFactor = 1.0
local speedLimitValue = 0 -- 0 = sem limite
local isMinimized = false

-- Estados das Funções (1 a 7, 11 a 14, 16, 18 a 20, 26, 27, 30, 44, 45)
local lowEndTorqueEnabled = false     -- 1
local shortGearEnabled = false        -- 2
local topEndPushEnabled = false       -- 3
local antiLagEnabled = false          -- 4
local awdAssistEnabled = false        -- 5
local speedLimiterEnabled = false     -- 6
local reverseBoostEnabled = false     -- 7
local cornerGripEnabled = false       -- 11
local counterSteerEnabled = false     -- 12
local extraLockEnabled = false        -- 13
local autoLevelEnabled = false        -- 14
local panicStopEnabled = false        -- 16 (segurar F)
local centerSteerEnabled = false      -- 18
local softLandingEnabled = false      -- 19
local cruisingSmoothEnabled = false   -- 20
local telemetryEnabled = true         -- 44 e 45

local antiRollEnabled = false
local maybachBounceEnabled = false
local rgbHue = 0
local bounceTimer = 0
local lastAccelState = false

-- Limpeza de instância anterior
if playerGui:FindFirstChild("ZeroToHundredGui") then
	playerGui.ZeroToHundredGui:Destroy()
end

-- ==========================================
-- CONSTRUÇÃO DA INTERFACE (GUI)
-- ==========================================
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "ZeroToHundredGui"
screenGui.ResetOnSpawn = false
screenGui.Enabled = false
screenGui.Parent = playerGui

local frame = Instance.new("Frame")
frame.Name = "MainFrame"
frame.Size = UDim2.new(0, 280, 0, 640)
frame.Position = GUI_POSITION
frame.BackgroundColor3 = Color3.fromRGB(18, 18, 26)
frame.BackgroundTransparency = 0.08
frame.BorderSizePixel = 0
frame.ClipsDescendants = true
frame.Parent = screenGui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 12)
corner.Parent = frame

local stroke = Instance.new("UIStroke")
stroke.Color = Color3.fromRGB(255, 255, 255)
stroke.Transparency = 0.2
stroke.Thickness = 1.5
stroke.Parent = frame

-- BARRINHA PARA FECHAR / REABRIR
local toggleBtn = Instance.new("TextButton")
toggleBtn.Name = "ToggleBtn"
toggleBtn.Size = UDim2.new(0, 24, 0, 24)
toggleBtn.Position = UDim2.new(1, -28, 0, 6)
toggleBtn.BackgroundColor3 = Color3.fromRGB(35, 35, 50)
toggleBtn.Text = "–"
toggleBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
toggleBtn.TextSize = 14
toggleBtn.Font = Enum.Font.GothamBold
toggleBtn.BorderSizePixel = 0
toggleBtn.ZIndex = 10
toggleBtn.Parent = frame

local toggleCorner = Instance.new("UICorner")
toggleCorner.CornerRadius = UDim.new(0, 6)
toggleCorner.Parent = toggleBtn

local function createLabel(parent, name, text, size, pos, color, textSize, font)
	local lbl = Instance.new("TextLabel")
	lbl.Name = name
	lbl.Size = size
	lbl.Position = pos
	lbl.BackgroundTransparency = 1
	lbl.Text = text
	lbl.TextColor3 = color
	lbl.TextSize = textSize
	lbl.Font = font
	lbl.Parent = parent
	return lbl
end

local function createDivider(parent, yPos)
	local div = Instance.new("Frame")
	div.Size = UDim2.new(0.9, 0, 0, 1)
	div.Position = UDim2.new(0.05, 0, 0, yPos)
	div.BackgroundColor3 = Color3.fromRGB(60, 60, 80)
	div.BorderSizePixel = 0
	div.Parent = parent
end

local function createSlider(parent, yPos, defaultPct, fillColor)
	local track = Instance.new("Frame")
	track.Size = UDim2.new(0.9, 0, 0, 8)
	track.Position = UDim2.new(0.05, 0, 0, yPos)
	track.BackgroundColor3 = Color3.fromRGB(40, 40, 55)
	track.BorderSizePixel = 0
	track.Parent = parent

	local tc = Instance.new("UICorner")
	tc.CornerRadius = UDim.new(1, 0)
	tc.Parent = track

	local fill = Instance.new("Frame")
	fill.Size = UDim2.new(defaultPct, 0, 1, 0)
	fill.BackgroundColor3 = fillColor
	fill.BorderSizePixel = 0
	fill.Parent = track

	local fc = Instance.new("UICorner")
	fc.CornerRadius = UDim.new(1, 0)
	fc.Parent = fill

	local knob = Instance.new("TextButton")
	knob.Size = UDim2.new(0, 16, 0, 16)
	knob.Position = UDim2.new(defaultPct, -8, 0.5, -8)
	knob.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	knob.Text = ""
	knob.Parent = track

	local kc = Instance.new("UICorner")
	kc.CornerRadius = UDim.new(1, 0)
	kc.Parent = knob

	return track, fill, knob
end

local titleLabel = createLabel(frame, "Title", "MigScripts: A-Chassis Pro", UDim2.new(1, -35, 0, 22), UDim2.new(0, 10, 0, 6), Color3.fromRGB(160, 160, 180), 11, Enum.Font.GothamBold)
local speedLabel = createLabel(frame, "Speed", "0 km/h", UDim2.new(1, 0, 0, 28), UDim2.new(0, 0, 0, 24), Color3.fromRGB(255, 255, 255), 26, Enum.Font.GothamBlack)
local topSpeedLabel = createLabel(frame, "TopSpeed", "Top: 0 km/h", UDim2.new(0.5, -10, 0, 14), UDim2.new(0, 10, 0, 52), Color3.fromRGB(255, 190, 60), 9.5, Enum.Font.GothamBold)
local avgSpeedLabel = createLabel(frame, "AvgSpeed", "Média: 0 km/h", UDim2.new(0.5, -10, 0, 14), UDim2.new(0.5, 0, 0, 52), Color3.fromRGB(130, 220, 255), 9.5, Enum.Font.GothamBold)
local distLabel = createLabel(frame, "Distance", "Distância: 0 m", UDim2.new(1, -20, 0, 14), UDim2.new(0, 10, 0, 66), Color3.fromRGB(170, 255, 180), 9.5, Enum.Font.GothamBold)

createDivider(frame, 83)

-- ÁREA ROLÁVEL PARA SLIDERS, FUNÇÕES E TESTE
local scroll = Instance.new("ScrollingFrame")
scroll.Name = "ContentScroll"
scroll.Size = UDim2.new(1, 0, 1, -88)
scroll.Position = UDim2.new(0, 0, 0, 86)
scroll.BackgroundTransparency = 1
scroll.BorderSizePixel = 0
scroll.ScrollBarThickness = 4
scroll.ScrollBarImageColor3 = Color3.fromRGB(120, 120, 150)
scroll.CanvasSize = UDim2.new(0, 0, 0, 1100)
scroll.Parent = frame

-- SLIDER 1: TURBO (1x - 5x)
createLabel(scroll, "TurboTitle", "TURBO MULTIPLICADOR (1x - 5x)", UDim2.new(1, 0, 0, 12), UDim2.new(0, 0, 0, 4), Color3.fromRGB(180, 180, 200), 9, Enum.Font.GothamBold)
local turboValLabel = createLabel(scroll, "TurboValue", "1.0x", UDim2.new(1, 0, 0, 14), UDim2.new(0, 0, 0, 17), Color3.fromRGB(0, 220, 255), 11.5, Enum.Font.GothamBlack)
local turboTrack, turboFill, turboKnob = createSlider(scroll, 35, 0, Color3.fromRGB(0, 170, 255))

-- SLIDER 2: SUSPENSÃO (-1.0 a +1.5)
createLabel(scroll, "SuspTitle", "ALTURA DA SUSPENSÃO (-1.0 a +1.5)", UDim2.new(1, 0, 0, 12), UDim2.new(0, 0, 0, 50), Color3.fromRGB(180, 180, 200), 9, Enum.Font.GothamBold)
local suspValLabel = createLabel(scroll, "SuspValue", "0.00 (Normal)", UDim2.new(1, 0, 0, 14), UDim2.new(0, 0, 0, 63), Color3.fromRGB(100, 255, 170), 11.5, Enum.Font.GothamBlack)
local suspTrack, suspFill, suspKnob = createSlider(scroll, 81, 0.4, Color3.fromRGB(50, 210, 130))

-- SLIDER 3: VELOCIDADE DO BOUNCE (1.0x - 5.0x)
createLabel(scroll, "BounceSpeedTitle", "VELOCIDADE DO BOUNCE (1.0x - 5.0x)", UDim2.new(1, 0, 0, 12), UDim2.new(0, 0, 0, 96), Color3.fromRGB(180, 180, 200), 9, Enum.Font.GothamBold)
local bounceSpeedValLabel = createLabel(scroll, "BounceSpeedValue", "2.0x", UDim2.new(1, 0, 0, 14), UDim2.new(0, 0, 0, 109), Color3.fromRGB(255, 200, 80), 11.5, Enum.Font.GothamBlack)
local bounceSpeedTrack, bounceSpeedFill, bounceSpeedKnob = createSlider(scroll, 127, 0.25, Color3.fromRGB(225, 165, 45))

-- SLIDER 4: DISTÂNCIA DO BOUNCE (0.05 - 0.60)
createLabel(scroll, "BounceDistTitle", "DISTÂNCIA DO BOUNCE (0.05 - 0.60)", UDim2.new(1, 0, 0, 12), UDim2.new(0, 0, 0, 142), Color3.fromRGB(180, 180, 200), 9, Enum.Font.GothamBold)
local bounceDistValLabel = createLabel(scroll, "BounceDistValue", "0.12", UDim2.new(1, 0, 0, 14), UDim2.new(0, 0, 0, 155), Color3.fromRGB(255, 140, 190), 11.5, Enum.Font.GothamBlack)
local bounceDistTrack, bounceDistFill, bounceDistKnob = createSlider(scroll, 173, 0.127, Color3.fromRGB(215, 95, 155))

-- SLIDER 5: RIGIDEZ DA SUSPENSÃO (26)
createLabel(scroll, "StiffTitle", "RIGIDEZ DA SUSPENSÃO (0.5x - 2.0x)", UDim2.new(1, 0, 0, 12), UDim2.new(0, 0, 0, 188), Color3.fromRGB(180, 180, 200), 9, Enum.Font.GothamBold)
local stiffValLabel = createLabel(scroll, "StiffValue", "1.0x", UDim2.new(1, 0, 0, 14), UDim2.new(0, 0, 0, 201), Color3.fromRGB(160, 190, 255), 11.5, Enum.Font.GothamBlack)
local stiffTrack, stiffFill, stiffKnob = createSlider(scroll, 219, 0.333, Color3.fromRGB(100, 140, 240))

-- SLIDER 6: AMORTECIMENTO (27)
createLabel(scroll, "DampTitle", "AMORTECIMENTO (0.5x - 2.0x)", UDim2.new(1, 0, 0, 12), UDim2.new(0, 0, 0, 234), Color3.fromRGB(180, 180, 200), 9, Enum.Font.GothamBold)
local dampValLabel = createLabel(scroll, "DampValue", "1.0x", UDim2.new(1, 0, 0, 14), UDim2.new(0, 0, 0, 247), Color3.fromRGB(180, 240, 160), 11.5, Enum.Font.GothamBlack)
local dampTrack, dampFill, dampKnob = createSlider(scroll, 265, 0.333, Color3.fromRGB(110, 195, 110))

createDivider(scroll, 282)

-- PILOTO AUTOMÁTICO + LIMITADOR (6)
local cruiseInput = Instance.new("TextBox")
cruiseInput.Size = UDim2.new(0.28, 0, 0, 24)
cruiseInput.Position = UDim2.new(0.05, 0, 0, 289)
cruiseInput.BackgroundColor3 = Color3.fromRGB(30, 30, 42)
cruiseInput.Text = tostring(targetCruiseSpeed)
cruiseInput.TextColor3 = Color3.fromRGB(255, 255, 255)
cruiseInput.TextSize = 11
cruiseInput.Font = Enum.Font.GothamBold
cruiseInput.BorderSizePixel = 0
cruiseInput.Parent = scroll
Instance.new("UICorner", cruiseInput).CornerRadius = UDim.new(0, 6)

local cruiseBtn = Instance.new("TextButton")
cruiseBtn.Size = UDim2.new(0.60, 0, 0, 24)
cruiseBtn.Position = UDim2.new(0.35, 0, 0, 289)
cruiseBtn.BackgroundColor3 = Color3.fromRGB(40, 160, 90)
cruiseBtn.Text = "PILOTO AUTO: OFF"
cruiseBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
cruiseBtn.TextSize = 9.5
cruiseBtn.Font = Enum.Font.GothamBold
cruiseBtn.BorderSizePixel = 0
cruiseBtn.Parent = scroll
Instance.new("UICorner", cruiseBtn).CornerRadius = UDim.new(0, 6)

createDivider(scroll, 320)

-- GRADE DE FUNÇÕES
local function createGridBtn(text, row, col)
	local btn = Instance.new("TextButton")
	local xPos = (col == 1) and 0.05 or 0.51
	local yPos = 327 + ((row - 1) * 27)
	btn.Size = UDim2.new(0.44, 0, 0, 22)
	btn.Position = UDim2.new(xPos, 0, 0, yPos)
	btn.BackgroundColor3 = Color3.fromRGB(45, 45, 60)
	btn.Text = text
	btn.TextColor3 = Color3.fromRGB(200, 200, 220)
	btn.TextSize = 7.8
	btn.Font = Enum.Font.GothamBold
	btn.BorderSizePixel = 0
	btn.Parent = scroll
	Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)
	return btn
end

local antiRollBtn      = createGridBtn("ANTI-ROLL: OFF", 1, 1)
local maybachBounceBtn = createGridBtn("MAYBACH BOUNCE: OFF", 1, 2)

local hopBtn           = createGridBtn("PULAR CARRO (N)", 2, 1)
local flipBtn          = createGridBtn("DESVIRAR CARRO", 2, 2)

local resetSuspBtn     = createGridBtn("RESET SUSPENSÃO", 3, 1)
local saveHeightBtn    = createGridBtn("SALVAR ALTURA (30)", 3, 2)

local applyHeightBtn   = createGridBtn("USAR ALTURA SALVA", 4, 1)
local lowTorqueBtn     = createGridBtn("TORQUE BAIXA (1): OFF", 4, 2)

local shortGearBtn     = createGridBtn("MARCHA CURTA (2): OFF", 5, 1)
local topPushBtn       = createGridBtn("FINAL ALTA (3): OFF", 5, 2)

local antiLagBtn       = createGridBtn("ANTI-LAG (4): OFF", 6, 1)
local awdBtn           = createGridBtn("AWD ASSIST (5): OFF", 6, 2)

local limiterBtn       = createGridBtn("LIMITADOR (6): OFF", 7, 1)
local revBoostBtn      = createGridBtn("BOOST RÉ (7): OFF", 7, 2)

local cornerGripBtn    = createGridBtn("GRIP CURVA (11): OFF", 8, 1)
local counterSteerBtn  = createGridBtn("CONTRA-ESTERÇO (12): OFF", 8, 2)

local extraLockBtn     = createGridBtn("ESTERÇO EXTRA (13): OFF", 9, 1)
local autoLevelBtn     = createGridBtn("AUTO LEVEL (14): OFF", 9, 2)

local panicStopBtn     = createGridBtn("PANIC STOP [F] (16): OFF", 10, 1)
local centerSteerBtn   = createGridBtn("ALINHAR RODA (18): OFF", 10, 2)

local softLandBtn      = createGridBtn("POUSO SUAVE (19): OFF", 11, 1)
local smoothCruiseBtn  = createGridBtn("PASSEIO SUAVE (20): OFF", 11, 2)

hopBtn.BackgroundColor3 = Color3.fromRGB(80, 75, 135)
hopBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
flipBtn.BackgroundColor3 = Color3.fromRGB(65, 95, 140)
flipBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
resetSuspBtn.BackgroundColor3 = Color3.fromRGB(50, 125, 105)
resetSuspBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
saveHeightBtn.BackgroundColor3 = Color3.fromRGB(65, 110, 155)
saveHeightBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
applyHeightBtn.BackgroundColor3 = Color3.fromRGB(55, 135, 125)
applyHeightBtn.TextColor3 = Color3.fromRGB(255, 255, 255)

local testY = 327 + (11 * 27) + 8
createDivider(scroll, testY)

-- TESTE DE PERFORMANCE (0-100 & 0-200)
local startTestBtn = Instance.new("TextButton")
startTestBtn.Size = UDim2.new(0.9, 0, 0, 25)
startTestBtn.Position = UDim2.new(0.05, 0, 0, testY + 7)
startTestBtn.BackgroundColor3 = Color3.fromRGB(0, 122, 255)
startTestBtn.Text = "INICIAR TESTE 0-100 / 200"
startTestBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
startTestBtn.TextSize = 10
startTestBtn.Font = Enum.Font.GothamBold
startTestBtn.BorderSizePixel = 0
startTestBtn.Parent = scroll
Instance.new("UICorner", startTestBtn).CornerRadius = UDim.new(0, 6)

local timerLabel = createLabel(scroll, "Timer", "0.000 s", UDim2.new(1, 0, 0, 24), UDim2.new(0, 0, 0, testY + 36), Color3.fromRGB(255, 215, 0), 21, Enum.Font.GothamBlack)
local status0100Label = createLabel(scroll, "Status", "Pronto para medir", UDim2.new(1, -20, 0, 18), UDim2.new(0, 10, 0, testY + 62), Color3.fromRGB(150, 150, 165), 10.5, Enum.Font.GothamMedium)

local lastTime100Label = createLabel(scroll, "Last100", "0-100 Último: --", UDim2.new(1, 0, 0, 15), UDim2.new(0, 0, 0, testY + 84), Color3.fromRGB(180, 180, 200), 10.5, Enum.Font.Gotham)
local bestTime100Label = createLabel(scroll, "Best100", "0-100 Melhor: --", UDim2.new(1, 0, 0, 15), UDim2.new(0, 0, 0, testY + 100), Color3.fromRGB(80, 255, 140), 10.5, Enum.Font.GothamBold)

local lastTime200Label = createLabel(scroll, "Last200", "0-200 Último: --", UDim2.new(1, 0, 0, 15), UDim2.new(0, 0, 0, testY + 120), Color3.fromRGB(180, 180, 200), 10.5, Enum.Font.Gotham)
local bestTime200Label = createLabel(scroll, "Best200", "0-200 Melhor: --", UDim2.new(1, 0, 0, 15), UDim2.new(0, 0, 0, testY + 136), Color3.fromRGB(0, 210, 255), 10.5, Enum.Font.GothamBold)

local resetBtn = Instance.new("TextButton")
resetBtn.Size = UDim2.new(0.9, 0, 0, 24)
resetBtn.Position = UDim2.new(0.05, 0, 0, testY + 160)
resetBtn.BackgroundColor3 = Color3.fromRGB(45, 45, 60)
resetBtn.Text = "RESETAR TEMPOS, DISTÂNCIA E TOP"
resetBtn.TextColor3 = Color3.fromRGB(200, 200, 220)
resetBtn.TextSize = 9
resetBtn.Font = Enum.Font.GothamBold
resetBtn.BorderSizePixel = 0
resetBtn.Parent = scroll
Instance.new("UICorner", resetBtn).CornerRadius = UDim.new(0, 6)

scroll.CanvasSize = UDim2.new(0, 0, 0, testY + 196)

local EXPANDED_SIZE = UDim2.new(0, 280, 0, 640)
frame.Size = EXPANDED_SIZE

-- ==========================================
-- BARRINHA DE MINIMIZAR / REABRIR
-- ==========================================
toggleBtn.MouseButton1Click:Connect(function()
	isMinimized = not isMinimized
	if isMinimized then
		frame.Size = UDim2.new(0, 160, 0, 28)
		toggleBtn.Size = UDim2.new(1, 0, 1, 0)
		toggleBtn.Position = UDim2.new(0, 0, 0, 0)
		toggleBtn.BackgroundColor3 = Color3.fromRGB(24, 24, 36)
		toggleBtn.Text = "▼ Abrir Painel"
		toggleBtn.TextSize = 11
	else
		frame.Size = EXPANDED_SIZE
		toggleBtn.Size = UDim2.new(0, 24, 0, 24)
		toggleBtn.Position = UDim2.new(1, -28, 0, 6)
		toggleBtn.BackgroundColor3 = Color3.fromRGB(35, 35, 50)
		toggleBtn.Text = "–"
		toggleBtn.TextSize = 14
	end
end)

-- ==========================================
-- LÓGICA DOS SLIDERS E SUSPENSÃO (26, 27, 30)
-- ==========================================
local function applySuspensionProps(car, offset, stiff, damp)
	if not car then return end
	for _, inst in ipairs(car:GetDescendants()) do
		if inst:IsA("SpringConstraint") then
			if not inst:GetAttribute("OrigLength") then
				inst:SetAttribute("OrigLength", inst.FreeLength)
			end
			if not inst:GetAttribute("OrigStiffness") then
				inst:SetAttribute("OrigStiffness", inst.Stiffness)
			end
			if not inst:GetAttribute("OrigDamping") then
				inst:SetAttribute("OrigDamping", inst.Damping)
			end
			inst.FreeLength = math.max(0.15, inst:GetAttribute("OrigLength") + offset)
			inst.Stiffness = inst:GetAttribute("OrigStiffness") * stiff
			inst.Damping = inst:GetAttribute("OrigDamping") * damp
		elseif inst:IsA("CylindricalConstraint") or inst:IsA("PrismaticConstraint") then
			if not inst:GetAttribute("OrigTarget") then
				inst:SetAttribute("OrigTarget", inst.TargetPosition)
			end
			inst.TargetPosition = inst:GetAttribute("OrigTarget") + offset
		end
	end
end

local function syncSuspension(car)
	applySuspensionProps(car, suspensionOffset, stiffnessFactor, dampingFactor)
end

local function updateTurbo(percentage)
	percentage = math.clamp(percentage, 0, 1)
	turboMultiplier = 1.0 + (percentage * 4.0)
	turboValLabel.Text = string.format("%.1fx", turboMultiplier)
	turboKnob.Position = UDim2.new(percentage, -8, 0.5, -8)
	turboFill.Size = UDim2.new(percentage, 0, 1, 0)
end

local function updateSuspension(percentage)
	percentage = math.clamp(percentage, 0, 1)
	suspensionOffset = -1.0 + (percentage * 2.5)
	local tag = (math.abs(suspensionOffset) < 0.08) and " (Normal)" or (suspensionOffset < 0 and " (Baixa)" or " (Alta)")
	suspValLabel.Text = string.format("%+.2f%s", suspensionOffset, tag)
	suspKnob.Position = UDim2.new(percentage, -8, 0.5, -8)
	suspFill.Size = UDim2.new(percentage, 0, 1, 0)
	if currentSeat and currentSeat.Parent then syncSuspension(currentSeat.Parent) end
end

local function updateBounceSpeed(percentage)
	percentage = math.clamp(percentage, 0, 1)
	bounceSpeed = 1.0 + (percentage * 4.0)
	bounceSpeedValLabel.Text = string.format("%.1fx", bounceSpeed)
	bounceSpeedKnob.Position = UDim2.new(percentage, -8, 0.5, -8)
	bounceSpeedFill.Size = UDim2.new(percentage, 0, 1, 0)
end

local function updateBounceDistance(percentage)
	percentage = math.clamp(percentage, 0, 1)
	bounceDistance = 0.05 + (percentage * 0.55)
	bounceDistValLabel.Text = string.format("%.2f", bounceDistance)
	bounceDistKnob.Position = UDim2.new(percentage, -8, 0.5, -8)
	bounceDistFill.Size = UDim2.new(percentage, 0, 1, 0)
end

local function updateStiffness(percentage)
	percentage = math.clamp(percentage, 0, 1)
	stiffnessFactor = 0.5 + (percentage * 1.5)
	stiffValLabel.Text = string.format("%.1fx", stiffnessFactor)
	stiffKnob.Position = UDim2.new(percentage, -8, 0.5, -8)
	stiffFill.Size = UDim2.new(percentage, 0, 1, 0)
	if currentSeat and currentSeat.Parent then syncSuspension(currentSeat.Parent) end
end

local function updateDamping(percentage)
	percentage = math.clamp(percentage, 0, 1)
	dampingFactor = 0.5 + (percentage * 1.5)
	dampValLabel.Text = string.format("%.1fx", dampingFactor)
	dampKnob.Position = UDim2.new(percentage, -8, 0.5, -8)
	dampFill.Size = UDim2.new(percentage, 0, 1, 0)
	if currentSeat and currentSeat.Parent then syncSuspension(currentSeat.Parent) end
end

local function resetSuspension()
	updateSuspension(0.4)
end

local function bindSlider(track, knob, onDragStart, onValueUpdate)
	knob.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			onDragStart(true)
		end
	end)
	track.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			onDragStart(true)
			local size = track.AbsoluteSize.X
			if size > 0 then
				onValueUpdate((input.Position.X - track.AbsolutePosition.X) / size)
			end
		end
	end)
end

local activeDragSetter = nil
local activeDragUpdater = nil

local function registerSlider(track, knob, updater)
	local function setDragging(v)
		activeDragSetter = v and setDragging or nil
		activeDragUpdater = v and updater or nil
	end
	bindSlider(track, knob, setDragging, updater)
end

registerSlider(turboTrack, turboKnob, updateTurbo)
registerSlider(suspTrack, suspKnob, updateSuspension)
registerSlider(bounceSpeedTrack, bounceSpeedKnob, updateBounceSpeed)
registerSlider(bounceDistTrack, bounceDistKnob, updateBounceDistance)
registerSlider(stiffTrack, stiffKnob, updateStiffness)
registerSlider(dampTrack, dampKnob, updateDamping)

UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		if activeDragSetter then activeDragSetter(false) end
	end
end)

UserInputService.InputChanged:Connect(function(input)
	if activeDragUpdater and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
		local track = (activeDragUpdater == updateTurbo and turboTrack)
			or (activeDragUpdater == updateSuspension and suspTrack)
			or (activeDragUpdater == updateBounceSpeed and bounceSpeedTrack)
			or (activeDragUpdater == updateBounceDistance and bounceDistTrack)
			or (activeDragUpdater == updateStiffness and stiffTrack)
			or dampTrack
		if track.AbsoluteSize.X > 0 then
			activeDragUpdater((input.Position.X - track.AbsolutePosition.X) / track.AbsoluteSize.X)
		end
	end
end)

-- ==========================================
-- FUNÇÕES AUXILIARES DO VEÍCULO
-- ==========================================
local function getPhysicalSpeed(seat)
	if not seat then return 0 end
	local mainPart = seat.Parent and seat.Parent.PrimaryPart or seat
	return math.floor(mainPart.AssemblyLinearVelocity.Magnitude * 0.91)
end

local function hopCar()
	if not currentSeat or not currentSeat.Parent then return end
	local mainPart = currentSeat.Parent.PrimaryPart or currentSeat
	mainPart.AssemblyLinearVelocity = mainPart.AssemblyLinearVelocity + Vector3.new(0, HOP_IMPULSE, 0)
end

-- ==========================================
-- FÍSICA PRINCIPAL DO VEÍCULO
-- ==========================================
local function applyVehiclePhysics(seat, dt)
	if not seat or not seat.Parent then return end

	local car = seat.Parent
	local mainPart = car.PrimaryPart or seat
	if not mainPart then return end

	seat.MaxSpeed = 9999

	local forwardVector = seat.CFrame.LookVector
	local rightVector = seat.CFrame.RightVector
	local upVector = seat.CFrame.UpVector
	local currentVel = mainPart.AssemblyLinearVelocity
	local currentSpeedKmh = getPhysicalSpeed(seat)

	local isAccelerating = UserInputService:IsKeyDown(Enum.KeyCode.W) or UserInputService:IsKeyDown(Enum.KeyCode.Up)
	local isReversing = UserInputService:IsKeyDown(Enum.KeyCode.S) or UserInputService:IsKeyDown(Enum.KeyCode.Down)
	local isBraking = isReversing or UserInputService:IsKeyDown(Enum.KeyCode.Space)
	local holdingPanic = panicStopEnabled and UserInputService:IsKeyDown(Enum.KeyCode.F)

	local steerLeft = UserInputService:IsKeyDown(Enum.KeyCode.A) or UserInputService:IsKeyDown(Enum.KeyCode.Left)
	local steerRight = UserInputService:IsKeyDown(Enum.KeyCode.D) or UserInputService:IsKeyDown(Enum.KeyCode.Right)

	-- 16. PANIC STOP (segurar F)
	if holdingPanic then
		mainPart.AssemblyLinearVelocity = mainPart.AssemblyLinearVelocity * math.clamp(1 - (14 * dt), 0, 1)
		if currentSpeedKmh < 3 then
			mainPart.AssemblyLinearVelocity = Vector3.new(0, currentVel.Y, 0)
		end
	end

	-- MERCEDES MAYBACH BOUNCE MODE
	if maybachBounceEnabled then
		bounceTimer = bounceTimer + dt * (1.6 * bounceSpeed)
		local bounceWave = math.sin(bounceTimer)
		local rollWave = math.cos(bounceTimer * 0.5)
		applySuspensionProps(car, suspensionOffset + (bounceWave * bounceDistance), stiffnessFactor, dampingFactor)
		mainPart.AssemblyLinearVelocity = mainPart.AssemblyLinearVelocity + Vector3.new(0, bounceWave * (bounceDistance * 18) * dt, 0)
		mainPart.AssemblyAngularVelocity = mainPart.AssemblyAngularVelocity + (forwardVector * rollWave * (bounceDistance * 1.1) * dt) + (rightVector * bounceWave * (bounceDistance * 0.65) * dt)
	end

	-- ANTI-ROLL / DOWNFORCE
	if antiRollEnabled and currentVel.Magnitude > 10 then
		mainPart.AssemblyLinearVelocity = mainPart.AssemblyLinearVelocity - Vector3.new(0, 20 * dt, 0)
		local angVel = mainPart.AssemblyAngularVelocity
		mainPart.AssemblyAngularVelocity = Vector3.new(angVel.X * 0.85, angVel.Y, angVel.Z * 0.85)
	end

	-- 14. AUTO LEVEL
	if autoLevelEnabled then
		local angVel = mainPart.AssemblyAngularVelocity
		mainPart.AssemblyAngularVelocity = Vector3.new(angVel.X * 0.78, angVel.Y, angVel.Z * 0.78)
	end

	-- 18. ALINHAR RODA / DIREÇÃO
	if centerSteerEnabled and not steerLeft and not steerRight then
		local angVel = mainPart.AssemblyAngularVelocity
		mainPart.AssemblyAngularVelocity = Vector3.new(angVel.X, angVel.Y * 0.72, angVel.Z)
	end

	-- 19. POUSO SUAVE (SOFT LANDING)
	if softLandingEnabled and currentVel.Y < -25 then
		mainPart.AssemblyLinearVelocity = Vector3.new(currentVel.X, currentVel.Y * math.clamp(1 - (5 * dt), 0.2, 1), currentVel.Z)
	end

	-- 11. ESTABILIZADOR DE CURVA (CORNER GRIP)
	if cornerGripEnabled and currentSpeedKmh > 20 and (steerLeft or steerRight) then
		local lateralSpeed = currentVel:Dot(rightVector)
		mainPart.AssemblyLinearVelocity = mainPart.AssemblyLinearVelocity - (rightVector * lateralSpeed * math.clamp(4.5 * dt, 0, 0.8))
	end

	-- 12. CONTRA-ESTERÇO ASSISTIDO
	if counterSteerEnabled and currentSpeedKmh > 30 then
		local lateralSpeed = currentVel:Dot(rightVector)
		if math.abs(lateralSpeed) > 6 and not steerLeft and not steerRight then
			local corrYaw = math.clamp(-lateralSpeed * 0.04, -1.5, 1.5)
			mainPart.AssemblyAngularVelocity = mainPart.AssemblyAngularVelocity + Vector3.new(0, corrYaw * dt * 10, 0)
		end
	end

	-- 13. ÂNGULO DE ESTERÇO EXTRA
	if extraLockEnabled and currentSpeedKmh > 5 then
		if steerLeft then
			mainPart.AssemblyAngularVelocity = mainPart.AssemblyAngularVelocity + Vector3.new(0, 1.35 * dt * 10, 0)
		elseif steerRight then
			mainPart.AssemblyAngularVelocity = mainPart.AssemblyAngularVelocity - Vector3.new(0, 1.35 * dt * 10, 0)
		end
	end

	-- 5. AWD ASSIST
	if awdAssistEnabled and isAccelerating and currentVel.Y < -2 then
		mainPart.AssemblyLinearVelocity = mainPart.AssemblyLinearVelocity + (forwardVector * 18 * dt) + (upVector * 6 * dt)
	end

	-- 7. BOOST DE RÉ
	if reverseBoostEnabled and isReversing and currentSpeedKmh < 90 then
		mainPart.AssemblyLinearVelocity = mainPart.AssemblyLinearVelocity - (forwardVector * 35 * dt)
	end

	-- 4. ANTI-LAG (resposta rápida ao começar a acelerar)
	if antiLagEnabled and isAccelerating and not lastAccelState then
		mainPart.AssemblyLinearVelocity = mainPart.AssemblyLinearVelocity + (forwardVector * 16)
	end

	-- 1, 2 e 3: TORQUE EM BAIXA, MARCHA CURTA E MARCHA LONGA
	if isAccelerating and not cruiseEnabled then
		if lowEndTorqueEnabled and currentSpeedKmh < 80 then
			mainPart.AssemblyLinearVelocity = mainPart.AssemblyLinearVelocity + (forwardVector * 36 * dt)
		end
		if shortGearEnabled and currentSpeedKmh < 140 then
			mainPart.AssemblyLinearVelocity = mainPart.AssemblyLinearVelocity + (forwardVector * 28 * dt)
		end
		if topEndPushEnabled and currentSpeedKmh >= 180 then
			mainPart.AssemblyLinearVelocity = mainPart.AssemblyLinearVelocity + (forwardVector * 34 * dt)
		end
	end

	-- 20. MODO CALMO / PASSEIO SUAVE
	if cruisingSmoothEnabled and isAccelerating and not cruiseEnabled then
		local targetCap = 95 / 0.91
		local horiz = Vector3.new(currentVel.X, 0, currentVel.Z)
		if horiz.Magnitude > targetCap then
			local capped = horiz.Unit * targetCap
			mainPart.AssemblyLinearVelocity = Vector3.new(capped.X, currentVel.Y, capped.Z)
		end
	end

	-- PILOTO AUTOMÁTICO
	if cruiseEnabled then
		if isBraking then
			cruiseEnabled = false
			cruiseBtn.Text = "PILOTO AUTO: OFF"
			cruiseBtn.BackgroundColor3 = Color3.fromRGB(40, 160, 90)
		else
			local targetStuds = targetCruiseSpeed / 0.91
			local horizontalVel = Vector3.new(currentVel.X, 0, currentVel.Z)
			local currentStuds = horizontalVel.Magnitude
			local newStuds = currentStuds + (targetStuds - currentStuds) * math.clamp(4 * dt, 0, 1)
			local desiredHorizontalVel = Vector3.new(forwardVector.X, 0, forwardVector.Z).Unit * newStuds
			mainPart.AssemblyLinearVelocity = Vector3.new(desiredHorizontalVel.X, currentVel.Y, desiredHorizontalVel.Z)
		end
	end

	-- TURBO E BYPASS DE VELOCIDADE
	if isAccelerating and not cruiseEnabled then
		if turboMultiplier > 1.0 then
			local baseForce = 45
			local forceMagnitude = (turboMultiplier - 1.0) * baseForce
			mainPart.AssemblyLinearVelocity = mainPart.AssemblyLinearVelocity + (forwardVector * forceMagnitude * dt)
		elseif currentSpeedKmh >= 180 then
			mainPart.AssemblyLinearVelocity = mainPart.AssemblyLinearVelocity + (forwardVector * 2.5)
		end
	end

	-- 6. LIMITADOR DE VELOCIDADE (usa o valor do campo de km/h quando ativado)
	if speedLimiterEnabled and speedLimitValue > 0 then
		local maxStuds = speedLimitValue / 0.91
		local horiz = Vector3.new(currentVel.X, 0, currentVel.Z)
		if horiz.Magnitude > maxStuds then
			local limited = horiz.Unit * maxStuds
			mainPart.AssemblyLinearVelocity = Vector3.new(limited.X, currentVel.Y, limited.Z)
		end
	end

	lastAccelState = isAccelerating
end

-- ==========================================
-- EVENTOS DE BOTÕES E INTERAÇÃO
-- ==========================================
local function stop0100Test()
	testArmed = false
	isMeasuring = false
	readyToStart = false
	reached100 = false
	startTestBtn.Text = "INICIAR TESTE 0-100 / 200"
	startTestBtn.BackgroundColor3 = Color3.fromRGB(0, 122, 255)
	status0100Label.Text = "Pronto para medir"
	status0100Label.TextColor3 = Color3.fromRGB(150, 150, 165)
end

local function disableCruise()
	cruiseEnabled = false
	cruiseBtn.Text = "PILOTO AUTO: OFF"
	cruiseBtn.BackgroundColor3 = Color3.fromRGB(40, 160, 90)
end

flipBtn.MouseButton1Click:Connect(function()
	if not currentSeat or not currentSeat.Parent then return end
	local car = currentSeat.Parent
	local currentPos = car:GetPivot().Position
	local _, yRot, _ = car:GetPivot():ToEulerAnglesYXZ()
	car:PivotTo(CFrame.new(currentPos + Vector3.new(0, 4, 0)) * CFrame.Angles(0, yRot, 0))
	if car.PrimaryPart then
		car.PrimaryPart.AssemblyLinearVelocity = Vector3.zero
		car.PrimaryPart.AssemblyAngularVelocity = Vector3.zero
	end
end)

hopBtn.MouseButton1Click:Connect(hopCar)
resetSuspBtn.MouseButton1Click:Connect(resetSuspension)

saveHeightBtn.MouseButton1Click:Connect(function()
	savedSuspensionOffset = suspensionOffset
	saveHeightBtn.Text = string.format("SALVA: %+.2f", savedSuspensionOffset)
end)

applyHeightBtn.MouseButton1Click:Connect(function()
	local pct = math.clamp((savedSuspensionOffset + 1.0) / 2.5, 0, 1)
	updateSuspension(pct)
end)

local function setToggleVisual(btn, active, onText, offText, activeColor)
	if active then
		btn.Text = onText
		btn.BackgroundColor3 = activeColor
		btn.TextColor3 = Color3.fromRGB(255, 255, 255)
	else
		btn.Text = offText
		btn.BackgroundColor3 = Color3.fromRGB(45, 45, 60)
		btn.TextColor3 = Color3.fromRGB(200, 200, 220)
	end
end

local function bindToggle(btn, getter, setter, onText, offText, activeColor, extraFn)
	btn.MouseButton1Click:Connect(function()
		local nextVal = not getter()
		setter(nextVal)
		setToggleVisual(btn, nextVal, onText, offText, activeColor)
		if extraFn then extraFn(nextVal) end
	end)
end

bindToggle(antiRollBtn, function() return antiRollEnabled end, function(v) antiRollEnabled = v end, "ANTI-ROLL: ON", "ANTI-ROLL: OFF", Color3.fromRGB(0, 160, 130))
bindToggle(maybachBounceBtn, function() return maybachBounceEnabled end, function(v) maybachBounceEnabled = v; bounceTimer = 0 end, "MAYBACH BOUNCE: ON", "MAYBACH BOUNCE: OFF", Color3.fromRGB(215, 165, 40), function(v)
	if not v and currentSeat and currentSeat.Parent then syncSuspension(currentSeat.Parent) end
end)

bindToggle(lowTorqueBtn, function() return lowEndTorqueEnabled end, function(v) lowEndTorqueEnabled = v end, "TORQUE BAIXA (1): ON", "TORQUE BAIXA (1): OFF", Color3.fromRGB(200, 110, 40))
bindToggle(shortGearBtn, function() return shortGearEnabled end, function(v) shortGearEnabled = v end, "MARCHA CURTA (2): ON", "MARCHA CURTA (2): OFF", Color3.fromRGB(210, 140, 35))
bindToggle(topPushBtn, function() return topEndPushEnabled end, function(v) topEndPushEnabled = v end, "FINAL ALTA (3): ON", "FINAL ALTA (3): OFF", Color3.fromRGB(45, 145, 220))
bindToggle(antiLagBtn, function() return antiLagEnabled end, function(v) antiLagEnabled = v end, "ANTI-LAG (4): ON", "ANTI-LAG (4): OFF", Color3.fromRGB(165, 85, 215))
bindToggle(awdBtn, function() return awdAssistEnabled end, function(v) awdAssistEnabled = v end, "AWD ASSIST (5): ON", "AWD ASSIST (5): OFF", Color3.fromRGB(55, 165, 110))
bindToggle(limiterBtn, function() return speedLimiterEnabled end, function(v) speedLimiterEnabled = v; speedLimitValue = targetCruiseSpeed end, "LIMITADOR (6): ON", "LIMITADOR (6): OFF", Color3.fromRGB(200, 75, 75))
bindToggle(revBoostBtn, function() return reverseBoostEnabled end, function(v) reverseBoostEnabled = v end, "BOOST RÉ (7): ON", "BOOST RÉ (7): OFF", Color3.fromRGB(185, 120, 45))
bindToggle(cornerGripBtn, function() return cornerGripEnabled end, function(v) cornerGripEnabled = v end, "GRIP CURVA (11): ON", "GRIP CURVA (11): OFF", Color3.fromRGB(40, 165, 155))
bindToggle(counterSteerBtn, function() return counterSteerEnabled end, function(v) counterSteerEnabled = v end, "CONTRA-ESTERÇO (12): ON", "CONTRA-ESTERÇO (12): OFF", Color3.fromRGB(65, 130, 210))
bindToggle(extraLockBtn, function() return extraLockEnabled end, function(v) extraLockEnabled = v end, "ESTERÇO EXTRA (13): ON", "ESTERÇO EXTRA (13): OFF", Color3.fromRGB(145, 95, 210))
bindToggle(autoLevelBtn, function() return autoLevelEnabled end, function(v) autoLevelEnabled = v end, "AUTO LEVEL (14): ON", "AUTO LEVEL (14): OFF", Color3.fromRGB(70, 150, 195))
bindToggle(panicStopBtn, function() return panicStopEnabled end, function(v) panicStopEnabled = v end, "PANIC STOP [F] (16): ON", "PANIC STOP [F] (16): OFF", Color3.fromRGB(215, 55, 55))
bindToggle(centerSteerBtn, function() return centerSteerEnabled end, function(v) centerSteerEnabled = v end, "ALINHAR RODA (18): ON", "ALINHAR RODA (18): OFF", Color3.fromRGB(85, 155, 120))
bindToggle(softLandBtn, function() return softLandingEnabled end, function(v) softLandingEnabled = v end, "POUSO SUAVE (19): ON", "POUSO SUAVE (19): OFF", Color3.fromRGB(95, 125, 200))
bindToggle(smoothCruiseBtn, function() return cruisingSmoothEnabled end, function(v) cruisingSmoothEnabled = v end, "PASSEIO SUAVE (20): ON", "PASSEIO SUAVE (20): OFF", Color3.fromRGB(75, 165, 135))

startTestBtn.MouseButton1Click:Connect(function()
	if testArmed or isMeasuring then
		stop0100Test()
	else
		testArmed = true
		reached100 = false
		startTestBtn.Text = "CANCELAR TESTE"
		startTestBtn.BackgroundColor3 = Color3.fromRGB(220, 60, 60)
		status0100Label.Text = "Pare o carro completamente..."
		status0100Label.TextColor3 = Color3.fromRGB(255, 200, 50)
	end
end)

cruiseBtn.MouseButton1Click:Connect(function()
	if not currentSeat then return end
	cruiseEnabled = not cruiseEnabled
	if cruiseEnabled then
		local num = tonumber(cruiseInput.Text)
		targetCruiseSpeed = (num and num > 0 and num <= 999) and math.floor(num) or targetCruiseSpeed
		speedLimitValue = targetCruiseSpeed
		cruiseInput.Text = tostring(targetCruiseSpeed)
		cruiseBtn.Text = "PILOTO AUTO: ON"
		cruiseBtn.BackgroundColor3 = Color3.fromRGB(220, 60, 60)
	else
		disableCruise()
	end
end)

cruiseInput.FocusLost:Connect(function()
	local num = tonumber(cruiseInput.Text)
	if num and num > 0 and num <= 999 then
		targetCruiseSpeed = math.floor(num)
		speedLimitValue = targetCruiseSpeed
	else
		cruiseInput.Text = tostring(targetCruiseSpeed)
	end
end)

resetBtn.MouseButton1Click:Connect(function()
	lastTime100, bestTime100 = 0, nil
	lastTime200, bestTime200 = 0, nil
	topSpeedRecord = 0
	totalDistanceMeters = 0
	speedSampleSum = 0
	speedSampleCount = 0
	lastTime100Label.Text = "0-100 Último: --"
	bestTime100Label.Text = "0-100 Melhor: --"
	lastTime200Label.Text = "0-200 Último: --"
	bestTime200Label.Text = "0-200 Melhor: --"
	topSpeedLabel.Text = "Top: 0 km/h"
	avgSpeedLabel.Text = "Média: 0 km/h"
	distLabel.Text = "Distância: 0 m"
	timerLabel.Text = "0.000 s"
end)

-- Tecla de atalho: N (Pular)
if inputBeganConnection then inputBeganConnection:Disconnect() end
inputBeganConnection = UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed or UserInputService:GetFocusedTextBox() or not currentSeat then return end
	if input.KeyCode == Enum.KeyCode.N then
		hopCar()
	end
end)

frame.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragging = true
		dragStart = input.Position
		startPos = frame.Position

		local endConn
		endConn = input.Changed:Connect(function()
			if input.UserInputState == Enum.UserInputState.End then
				dragging = false
				endConn:Disconnect()
			end
		end)
	end
end)

if dragInputConnection then dragInputConnection:Disconnect() end
dragInputConnection = UserInputService.InputChanged:Connect(function(input)
	if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
		local delta = input.Position - dragStart
		frame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
	end
end)

-- ==========================================
-- LOOP PRINCIPAL (RENDER STEPPED)
-- ==========================================
local function onRender(dt)
	rgbHue = (rgbHue + dt * 0.25) % 1
	local rgbColor = Color3.fromHSV(rgbHue, 0.85, 1)

	-- RGB UI sempre ativo
	stroke.Color = rgbColor
	titleLabel.TextColor3 = rgbColor
	turboFill.BackgroundColor3 = rgbColor

	if not currentSeat or not currentSeat.Parent then return end

	applyVehiclePhysics(currentSeat, dt)

	local mainPart = currentSeat.Parent.PrimaryPart or currentSeat
	local nowPos = mainPart.Position
	if lastPos then
		local stepDist = (nowPos - lastPos).Magnitude * 0.28
		if stepDist < 20 then
			totalDistanceMeters = totalDistanceMeters + stepDist
		end
	end
	lastPos = nowPos

	local speedKmh = getPhysicalSpeed(currentSeat)
	speedLabel.Text = string.format("%d km/h", speedKmh)

	if telemetryEnabled then
		speedSampleSum = speedSampleSum + speedKmh
		speedSampleCount = speedSampleCount + 1
		local avgKmh = math.floor(speedSampleSum / math.max(1, speedSampleCount))
		avgSpeedLabel.Text = string.format("Média: %d km/h", avgKmh)
		distLabel.Text = string.format("Distância: %.0f m", totalDistanceMeters)
	end

	if speedKmh > topSpeedRecord then
		topSpeedRecord = speedKmh
		topSpeedLabel.Text = string.format("Top: %d km/h", topSpeedRecord)
	end

	if testArmed then
		if speedKmh == 0 then
			readyToStart = true
			if not isMeasuring then
				status0100Label.Text = "PRONTO! Acelere!"
				status0100Label.TextColor3 = Color3.fromRGB(80, 255, 120)
			end
		elseif not readyToStart and not isMeasuring then
			status0100Label.Text = "Pare o carro completamente..."
			status0100Label.TextColor3 = Color3.fromRGB(255, 200, 50)
		end

		if readyToStart and speedKmh > 1 and not isMeasuring then
			isMeasuring = true
			reached100 = false
			startTime = os.clock()
			status0100Label.Text = "Medindo 0-100 / 200..."
			status0100Label.TextColor3 = Color3.fromRGB(255, 200, 50)
		end

		if isMeasuring then
			local elapsed = os.clock() - startTime
			timerLabel.Text = string.format("%.3f s", elapsed)

			if not reached100 and speedKmh >= 100 then
				reached100 = true
				lastTime100 = elapsed
				if not bestTime100 or lastTime100 < bestTime100 then
					bestTime100 = lastTime100
				end
				lastTime100Label.Text = string.format("0-100 Último: %.3f s", lastTime100)
				bestTime100Label.Text = string.format("0-100 Melhor: %.3f s", bestTime100)
				status0100Label.Text = "100 km/h batido! Indo até 200..."
			end

			if speedKmh >= 200 then
				isMeasuring = false
				testArmed = false
				readyToStart = false
				lastTime200 = elapsed

				if not bestTime200 or lastTime200 < bestTime200 then
					bestTime200 = lastTime200
				end

				timerLabel.Text = string.format("%.3f s", lastTime200)
				lastTime200Label.Text = string.format("0-200 Último: %.3f s", lastTime200)
				bestTime200Label.Text = string.format("0-200 Melhor: %.3f s", bestTime200)

				startTestBtn.Text = "INICIAR TESTE 0-100 / 200"
				startTestBtn.BackgroundColor3 = Color3.fromRGB(0, 122, 255)
				status0100Label.Text = "Teste Concluído!"
				status0100Label.TextColor3 = Color3.fromRGB(100, 220, 255)
			end
		end
	end
end

-- ==========================================
-- CICLO DE VIDA DO ASSENTO
-- ==========================================
if seatCheckConnection then seatCheckConnection:Disconnect() end
seatCheckConnection = RunService.Heartbeat:Connect(function()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart

	if seat and seat:IsA("VehicleSeat") then
		if currentSeat ~= seat then
			currentSeat = seat
			lastPos = nil
			disableCruise()
			stop0100Test()
			screenGui.Enabled = true

			if suspensionOffset ~= 0 or stiffnessFactor ~= 1 or dampingFactor ~= 1 then
				syncSuspension(seat.Parent)
			end

			if renderConnection then renderConnection:Disconnect() end
			renderConnection = RunService.RenderStepped:Connect(onRender)
		end
	else
		if currentSeat then
			currentSeat = nil
			lastPos = nil
			disableCruise()
			stop0100Test()
			screenGui.Enabled = false

			if renderConnection then
				renderConnection:Disconnect()
				renderConnection = nil
			end
		end
	end
end)

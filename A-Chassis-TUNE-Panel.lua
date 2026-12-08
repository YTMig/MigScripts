local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local PathfindingService = game:GetService("PathfindingService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- Configurações e Estado
local GUI_POSITION = UDim2.new(0.5, -160, 0.04, 0)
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

-- Telemetria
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
local speedLimitValue = 0
local isMinimized = false

-- Estados das Funções
local lowEndTorqueEnabled = false
local shortGearEnabled = false
local topEndPushEnabled = false
local antiLagEnabled = false
local awdAssistEnabled = false
local speedLimiterEnabled = false
local reverseBoostEnabled = false
local cornerGripEnabled = false
local counterSteerEnabled = false
local extraLockEnabled = false
local autoLevelEnabled = false
local panicStopEnabled = false
local centerSteerEnabled = false
local softLandingEnabled = false
local cruisingSmoothEnabled = false
local telemetryEnabled = true

local antiRollEnabled = false
local maybachBounceEnabled = false
local rgbHue = 0
local bounceTimer = 0
local lastAccelState = false

-- ==========================================
-- SETAS (Z / C) E ALERTA (X)
-- ==========================================
local signalMode = "NONE" -- "NONE", "LEFT", "RIGHT", "HAZARD"
local blinkTimer = 0
local blinkOn = false

-- ==========================================
-- SISTEMA DE MAPEAMENTO DO MAPA + WAYPOINTS
-- ==========================================
local isMapping = false
local mapNodes = {}
local savedWaypoints = {}
local selectedWaypointIndex = 0
local autoPilotEnabled = false
local activeRoute = {}
local currentRouteStep = 1
local lastRecordedNode = nil
local autopilotSpeed = 95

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

local EXPANDED_SIZE = UDim2.new(0, 320, 0, 660)

local frame = Instance.new("Frame")
frame.Name = "MainFrame"
frame.Size = EXPANDED_SIZE
frame.Position = GUI_POSITION
frame.BackgroundColor3 = Color3.fromRGB(18, 18, 26)
frame.BackgroundTransparency = 0.06
frame.BorderSizePixel = 0
frame.ClipsDescendants = true
frame.Parent = screenGui

Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 12)

local stroke = Instance.new("UIStroke")
stroke.Color = Color3.fromRGB(255, 255, 255)
stroke.Transparency = 0.2
stroke.Thickness = 1.5
stroke.Parent = frame

-- BARRINHA PARA FECHAR / REABRIR
local toggleBtn = Instance.new("TextButton")
toggleBtn.Name = "ToggleBtn"
toggleBtn.Size = UDim2.new(0, 30, 0, 26)
toggleBtn.Position = UDim2.new(1, -36, 0, 6)
toggleBtn.BackgroundColor3 = Color3.fromRGB(35, 35, 50)
toggleBtn.Text = "–"
toggleBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
toggleBtn.TextSize = 16
toggleBtn.Font = Enum.Font.GothamBold
toggleBtn.BorderSizePixel = 0
toggleBtn.ZIndex = 10
toggleBtn.Parent = frame
Instance.new("UICorner", toggleBtn).CornerRadius = UDim.new(0, 6)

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
	div.Size = UDim2.new(0.92, 0, 0, 1)
	div.Position = UDim2.new(0.04, 0, 0, yPos)
	div.BackgroundColor3 = Color3.fromRGB(60, 60, 80)
	div.BorderSizePixel = 0
	div.Parent = parent
end

local function createSlider(parent, yPos, defaultPct, fillColor)
	local track = Instance.new("Frame")
	track.Size = UDim2.new(0.92, 0, 0, 10)
	track.Position = UDim2.new(0.04, 0, 0, yPos)
	track.BackgroundColor3 = Color3.fromRGB(40, 40, 55)
	track.BorderSizePixel = 0
	track.Parent = parent
	Instance.new("UICorner", track).CornerRadius = UDim.new(1, 0)

	local fill = Instance.new("Frame")
	fill.Size = UDim2.new(defaultPct, 0, 1, 0)
	fill.BackgroundColor3 = fillColor
	fill.BorderSizePixel = 0
	fill.Parent = track
	Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)

	local knob = Instance.new("TextButton")
	knob.Size = UDim2.new(0, 18, 0, 18)
	knob.Position = UDim2.new(defaultPct, -9, 0.5, -9)
	knob.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	knob.Text = ""
	knob.Parent = track
	Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)

	return track, fill, knob
end

local titleLabel = createLabel(frame, "Title", "MigScripts: A-Chassis Pro", UDim2.new(1, -42, 0, 22), UDim2.new(0, 10, 0, 6), Color3.fromRGB(160, 160, 180), 12, Enum.Font.GothamBold)
local speedLabel = createLabel(frame, "Speed", "0 km/h", UDim2.new(1, 0, 0, 30), UDim2.new(0, 0, 0, 24), Color3.fromRGB(255, 255, 255), 28, Enum.Font.GothamBlack)
local signalLabel = createLabel(frame, "SignalStatus", "◀ [Z]   [X] ALERTA   [C] ▶", UDim2.new(1, 0, 0, 16), UDim2.new(0, 0, 0, 53), Color3.fromRGB(140, 145, 165), 10.5, Enum.Font.GothamBold)
local topSpeedLabel = createLabel(frame, "TopSpeed", "Top: 0 km/h", UDim2.new(0.5, -10, 0, 15), UDim2.new(0, 12, 0, 70), Color3.fromRGB(255, 190, 60), 10.5, Enum.Font.GothamBold)
local avgSpeedLabel = createLabel(frame, "AvgSpeed", "Média: 0 km/h", UDim2.new(0.5, -10, 0, 15), UDim2.new(0.5, 0, 0, 70), Color3.fromRGB(130, 220, 255), 10.5, Enum.Font.GothamBold)
local distLabel = createLabel(frame, "Distance", "Distância: 0 m", UDim2.new(1, -20, 0, 15), UDim2.new(0, 10, 0, 85), Color3.fromRGB(170, 255, 180), 10.5, Enum.Font.GothamBold)

createDivider(frame, 103)

-- ÁREA ROLÁVEL
local scroll = Instance.new("ScrollingFrame")
scroll.Name = "ContentScroll"
scroll.Size = UDim2.new(1, 0, 1, -107)
scroll.Position = UDim2.new(0, 0, 0, 105)
scroll.BackgroundTransparency = 1
scroll.BorderSizePixel = 0
scroll.ScrollBarThickness = 5
scroll.ScrollBarImageColor3 = Color3.fromRGB(130, 130, 160)
scroll.Parent = frame

local function createFullBtn(text, yPos, height, bgColor)
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(0.92, 0, 0, height or 30)
	btn.Position = UDim2.new(0.04, 0, 0, yPos)
	btn.BackgroundColor3 = bgColor or Color3.fromRGB(45, 45, 62)
	btn.Text = text
	btn.TextColor3 = Color3.fromRGB(240, 240, 250)
	btn.TextSize = 11
	btn.Font = Enum.Font.GothamBold
	btn.BorderSizePixel = 0
	btn.Parent = scroll
	Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 7)
	return btn
end

-- ==========================================
-- SEÇÃO: MAPA COMPLETO & WAYPOINTS (TESLA GPS)
-- ==========================================
createLabel(scroll, "GpsHeader", "MAPA COMPLETO & WAYPOINTS", UDim2.new(1, 0, 0, 16), UDim2.new(0, 0, 0, 4), Color3.fromRGB(110, 225, 255), 11, Enum.Font.GothamBlack)
local gpsStatusLabel = createLabel(scroll, "GpsStatus", "Nós do mapa: 0 | Waypoints: 0", UDim2.new(0.92, 0, 0, 16), UDim2.new(0.04, 0, 0, 21), Color3.fromRGB(185, 195, 215), 10, Enum.Font.GothamMedium)

local scanFullMapBtn = createFullBtn("ESCANEAR MAPA INTEIRO (ESTRADAS)", 40, 32, Color3.fromRGB(35, 130, 185))
local mapRecordBtn = createFullBtn("GRAVAR ROTA AO DIRIGIR: OFF", 78, 30, Color3.fromRGB(45, 95, 160))

local wpNameInput = Instance.new("TextBox")
wpNameInput.Size = UDim2.new(0.54, 0, 0, 30)
wpNameInput.Position = UDim2.new(0.04, 0, 0, 114)
wpNameInput.BackgroundColor3 = Color3.fromRGB(30, 30, 44)
wpNameInput.Text = ""
wpNameInput.PlaceholderText = "Nome do Waypoint..."
wpNameInput.TextColor3 = Color3.fromRGB(255, 255, 255)
wpNameInput.PlaceholderColor3 = Color3.fromRGB(130, 130, 150)
wpNameInput.TextSize = 11
wpNameInput.Font = Enum.Font.GothamBold
wpNameInput.BorderSizePixel = 0
wpNameInput.Parent = scroll
Instance.new("UICorner", wpNameInput).CornerRadius = UDim.new(0, 7)

local saveWpBtn = Instance.new("TextButton")
saveWpBtn.Size = UDim2.new(0.36, 0, 0, 30)
saveWpBtn.Position = UDim2.new(0.60, 0, 0, 114)
saveWpBtn.BackgroundColor3 = Color3.fromRGB(45, 155, 95)
saveWpBtn.Text = "+ SALVAR WP"
saveWpBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
saveWpBtn.TextSize = 10.5
saveWpBtn.Font = Enum.Font.GothamBold
saveWpBtn.BorderSizePixel = 0
saveWpBtn.Parent = scroll
Instance.new("UICorner", saveWpBtn).CornerRadius = UDim.new(0, 7)

local selectWpBtn = createFullBtn("DESTINO: NENHUM WAYPOINT", 150, 30, Color3.fromRGB(55, 55, 78))
local autoPilotBtn = createFullBtn("TESLA AUTOPILOT: OFF", 186, 32, Color3.fromRGB(40, 135, 90))
local clearMapBtn = createFullBtn("LIMPAR MAPA E WAYPOINTS", 224, 28, Color3.fromRGB(120, 48, 55))

createDivider(scroll, 260)

-- ==========================================
-- SLIDERS
-- ==========================================
createLabel(scroll, "TurboTitle", "TURBO MULTIPLICADOR (1x - 5x)", UDim2.new(1, 0, 0, 13), UDim2.new(0, 0, 0, 268), Color3.fromRGB(180, 180, 200), 9.5, Enum.Font.GothamBold)
local turboValLabel = createLabel(scroll, "TurboValue", "1.0x", UDim2.new(1, 0, 0, 15), UDim2.new(0, 0, 0, 282), Color3.fromRGB(0, 220, 255), 12, Enum.Font.GothamBlack)
local turboTrack, turboFill, turboKnob = createSlider(scroll, 301, 0, Color3.fromRGB(0, 170, 255))

createLabel(scroll, "SuspTitle", "ALTURA DA SUSPENSÃO (-1.0 a +1.5)", UDim2.new(1, 0, 0, 13), UDim2.new(0, 0, 0, 318), Color3.fromRGB(180, 180, 200), 9.5, Enum.Font.GothamBold)
local suspValLabel = createLabel(scroll, "SuspValue", "0.00 (Normal)", UDim2.new(1, 0, 0, 15), UDim2.new(0, 0, 0, 332), Color3.fromRGB(100, 255, 170), 12, Enum.Font.GothamBlack)
local suspTrack, suspFill, suspKnob = createSlider(scroll, 351, 0.4, Color3.fromRGB(50, 210, 130))

createLabel(scroll, "BounceSpeedTitle", "VELOCIDADE DO BOUNCE (1.0x - 5.0x)", UDim2.new(1, 0, 0, 13), UDim2.new(0, 0, 0, 368), Color3.fromRGB(180, 180, 200), 9.5, Enum.Font.GothamBold)
local bounceSpeedValLabel = createLabel(scroll, "BounceSpeedValue", "2.0x", UDim2.new(1, 0, 0, 15), UDim2.new(0, 0, 0, 382), Color3.fromRGB(255, 200, 80), 12, Enum.Font.GothamBlack)
local bounceSpeedTrack, bounceSpeedFill, bounceSpeedKnob = createSlider(scroll, 401, 0.25, Color3.fromRGB(225, 165, 45))

createLabel(scroll, "BounceDistTitle", "DISTÂNCIA DO BOUNCE (0.05 - 0.60)", UDim2.new(1, 0, 0, 13), UDim2.new(0, 0, 0, 418), Color3.fromRGB(180, 180, 200), 9.5, Enum.Font.GothamBold)
local bounceDistValLabel = createLabel(scroll, "BounceDistValue", "0.12", UDim2.new(1, 0, 0, 15), UDim2.new(0, 0, 0, 432), Color3.fromRGB(255, 140, 190), 12, Enum.Font.GothamBlack)
local bounceDistTrack, bounceDistFill, bounceDistKnob = createSlider(scroll, 451, 0.127, Color3.fromRGB(215, 95, 155))

createLabel(scroll, "StiffTitle", "RIGIDEZ DA SUSPENSÃO (0.5x - 2.0x)", UDim2.new(1, 0, 0, 13), UDim2.new(0, 0, 0, 468), Color3.fromRGB(180, 180, 200), 9.5, Enum.Font.GothamBold)
local stiffValLabel = createLabel(scroll, "StiffValue", "1.0x", UDim2.new(1, 0, 0, 15), UDim2.new(0, 0, 0, 482), Color3.fromRGB(160, 190, 255), 12, Enum.Font.GothamBlack)
local stiffTrack, stiffFill, stiffKnob = createSlider(scroll, 501, 0.333, Color3.fromRGB(100, 140, 240))

createLabel(scroll, "DampTitle", "AMORTECIMENTO (0.5x - 2.0x)", UDim2.new(1, 0, 0, 13), UDim2.new(0, 0, 0, 518), Color3.fromRGB(180, 180, 200), 9.5, Enum.Font.GothamBold)
local dampValLabel = createLabel(scroll, "DampValue", "1.0x", UDim2.new(1, 0, 0, 15), UDim2.new(0, 0, 0, 532), Color3.fromRGB(180, 240, 160), 12, Enum.Font.GothamBlack)
local dampTrack, dampFill, dampKnob = createSlider(scroll, 551, 0.333, Color3.fromRGB(110, 195, 110))

createDivider(scroll, 570)

-- CRUISE / VELOCIDADE DO AUTOPILOT
local cruiseInput = Instance.new("TextBox")
cruiseInput.Size = UDim2.new(0.28, 0, 0, 30)
cruiseInput.Position = UDim2.new(0.04, 0, 0, 578)
cruiseInput.BackgroundColor3 = Color3.fromRGB(30, 30, 42)
cruiseInput.Text = tostring(targetCruiseSpeed)
cruiseInput.TextColor3 = Color3.fromRGB(255, 255, 255)
cruiseInput.TextSize = 12
cruiseInput.Font = Enum.Font.GothamBold
cruiseInput.BorderSizePixel = 0
cruiseInput.Parent = scroll
Instance.new("UICorner", cruiseInput).CornerRadius = UDim.new(0, 7)

local cruiseBtn = Instance.new("TextButton")
cruiseBtn.Size = UDim2.new(0.62, 0, 0, 30)
cruiseBtn.Position = UDim2.new(0.34, 0, 0, 578)
cruiseBtn.BackgroundColor3 = Color3.fromRGB(40, 160, 90)
cruiseBtn.Text = "CRUISE VELOCIDADE: OFF"
cruiseBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
cruiseBtn.TextSize = 11
cruiseBtn.Font = Enum.Font.GothamBold
cruiseBtn.BorderSizePixel = 0
cruiseBtn.Parent = scroll
Instance.new("UICorner", cruiseBtn).CornerRadius = UDim.new(0, 7)

createDivider(scroll, 616)

-- BOTÕES GRANDES
local btnY = 624
local function nextFullBtn(text, bgColor)
	local b = createFullBtn(text, btnY, 31, bgColor)
	btnY = btnY + 36
	return b
end

local antiRollBtn      = nextFullBtn("ANTI-ROLL: OFF")
local maybachBounceBtn = nextFullBtn("MAYBACH BOUNCE: OFF")
local hopBtn           = nextFullBtn("PULAR CARRO (TECLA N)", Color3.fromRGB(80, 75, 135))
local flipBtn          = nextFullBtn("DESVIRAR CARRO", Color3.fromRGB(65, 95, 140))
local resetSuspBtn     = nextFullBtn("RESETAR SUSPENSÃO", Color3.fromRGB(50, 125, 105))
local saveHeightBtn    = nextFullBtn("SALVAR ALTURA ATUAL", Color3.fromRGB(65, 110, 155))
local applyHeightBtn   = nextFullBtn("APLICAR ALTURA SALVA", Color3.fromRGB(55, 135, 125))
local lowTorqueBtn     = nextFullBtn("TORQUE EXTRA EM BAIXA: OFF")
local shortGearBtn     = nextFullBtn("MARCHA CURTA (ARRANCADA): OFF")
local topPushBtn       = nextFullBtn("MARCHA LONGA (FINAL ALTA): OFF")
local antiLagBtn       = nextFullBtn("ANTI-LAG (RESPOSTA RÁPIDA): OFF")
local awdBtn           = nextFullBtn("AWD ASSIST (TRAÇÃO): OFF")
local limiterBtn       = nextFullBtn("LIMITADOR DE VELOCIDADE: OFF")
local revBoostBtn      = nextFullBtn("BOOST DE RÉ: OFF")
local cornerGripBtn    = nextFullBtn("ESTABILIZADOR DE CURVA: OFF")
local counterSteerBtn  = nextFullBtn("CONTRA-ESTERÇO ASSISTIDO: OFF")
local extraLockBtn     = nextFullBtn("ÂNGULO DE ESTERÇO EXTRA: OFF")
local autoLevelBtn     = nextFullBtn("NIVELAMENTO AUTOMÁTICO: OFF")
local panicStopBtn     = nextFullBtn("FRENAGEM EMERGÊNCIA [F]: OFF")
local centerSteerBtn   = nextFullBtn("ALINHAR DIREÇÃO: OFF")
local softLandBtn      = nextFullBtn("POUSO SUAVE: OFF")
local smoothCruiseBtn  = nextFullBtn("MODO PASSEIO SUAVE: OFF")

createDivider(scroll, btnY + 4)
local testY = btnY + 12

-- TESTE DE PERFORMANCE (0-100 & 0-200)
local startTestBtn = createFullBtn("INICIAR TESTE 0-100 / 200", testY, 32, Color3.fromRGB(0, 122, 255))

local timerLabel = createLabel(scroll, "Timer", "0.000 s", UDim2.new(1, 0, 0, 26), UDim2.new(0, 0, 0, testY + 38), Color3.fromRGB(255, 215, 0), 22, Enum.Font.GothamBlack)
local status0100Label = createLabel(scroll, "Status", "Pronto para medir", UDim2.new(1, -20, 0, 18), UDim2.new(0, 10, 0, testY + 66), Color3.fromRGB(150, 150, 165), 11, Enum.Font.GothamMedium)

local lastTime100Label = createLabel(scroll, "Last100", "0-100 Último: --", UDim2.new(1, 0, 0, 16), UDim2.new(0, 0, 0, testY + 88), Color3.fromRGB(180, 180, 200), 11, Enum.Font.Gotham)
local bestTime100Label = createLabel(scroll, "Best100", "0-100 Melhor: --", UDim2.new(1, 0, 0, 16), UDim2.new(0, 0, 0, testY + 105), Color3.fromRGB(80, 255, 140), 11, Enum.Font.GothamBold)

local lastTime200Label = createLabel(scroll, "Last200", "0-200 Último: --", UDim2.new(1, 0, 0, 16), UDim2.new(0, 0, 0, testY + 125), Color3.fromRGB(180, 180, 200), 11, Enum.Font.Gotham)
local bestTime200Label = createLabel(scroll, "Best200", "0-200 Melhor: --", UDim2.new(1, 0, 0, 16), UDim2.new(0, 0, 0, testY + 142), Color3.fromRGB(0, 210, 255), 11, Enum.Font.GothamBold)

local resetBtn = createFullBtn("RESETAR TEMPOS, DISTÂNCIA E TOP", testY + 166, 30, Color3.fromRGB(45, 45, 60))

scroll.CanvasSize = UDim2.new(0, 0, 0, testY + 210)
frame.Size = EXPANDED_SIZE

-- ==========================================
-- BARRINHA DE MINIMIZAR / REABRIR
-- ==========================================
toggleBtn.MouseButton1Click:Connect(function()
	isMinimized = not isMinimized
	if isMinimized then
		frame.Size = UDim2.new(0, 175, 0, 30)
		toggleBtn.Size = UDim2.new(1, 0, 1, 0)
		toggleBtn.Position = UDim2.new(0, 0, 0, 0)
		toggleBtn.BackgroundColor3 = Color3.fromRGB(24, 24, 36)
		toggleBtn.Text = "▼ Abrir Painel"
		toggleBtn.TextSize = 12
	else
		frame.Size = EXPANDED_SIZE
		toggleBtn.Size = UDim2.new(0, 30, 0, 26)
		toggleBtn.Position = UDim2.new(1, -36, 0, 6)
		toggleBtn.BackgroundColor3 = Color3.fromRGB(35, 35, 50)
		toggleBtn.Text = "–"
		toggleBtn.TextSize = 16
	end
end)

-- ==========================================
-- SETAS (Z / C) E ALERTA (X) — LUZES NO CARRO
-- ==========================================
local function setSignalMode(mode)
	if signalMode == mode then
		signalMode = "NONE"
		blinkOn = false
		blinkTimer = 0
	else
		signalMode = mode
		blinkTimer = 0.45
		blinkOn = true
	end
end

local function updateCarTurnLights(car, showLeft, showRight)
	if not car then return end
	local amber = Color3.fromRGB(255, 155, 0)
	local offColor = Color3.fromRGB(60, 60, 65)

	for _, part in ipairs(car:GetDescendants()) do
		if part:IsA("BasePart") then
			local n = string.lower(part.Name)
			local isLeft = string.find(n, "left") or string.find(n, "esq") or string.find(n, "_l") or string.find(n, "turnl")
			local isRight = string.find(n, "right") or string.find(n, "dir") or string.find(n, "_r") or string.find(n, "turnr")
			local isTurn = string.find(n, "blinker") or string.find(n, "indicator") or string.find(n, "seta") or string.find(n, "turn") or string.find(n, "hazard")

			if isTurn and (isLeft or isRight) then
				local active = (isLeft and showLeft) or (isRight and showRight)
				part.Color = active and amber or offColor
				if part.Material == Enum.Material.Neon then
					part.Material = active and Enum.Material.Neon or Enum.Material.SmoothPlastic
				end
			end
		end
	end
end

local function updateSignalHud(dt, car)
	if signalMode == "NONE" then
		blinkOn = false
		blinkTimer = 0
		signalLabel.Text = "◀ [Z]   [X] ALERTA   [C] ▶"
		signalLabel.TextColor3 = Color3.fromRGB(140, 145, 165)
		updateCarTurnLights(car, false, false)
		return
	end

	blinkTimer = blinkTimer + dt
	if blinkTimer >= 0.45 then
		blinkTimer = 0
		blinkOn = not blinkOn
	end

	local leftActive = (signalMode == "LEFT" or signalMode == "HAZARD") and blinkOn
	local rightActive = (signalMode == "RIGHT" or signalMode == "HAZARD") and blinkOn

	if signalMode == "LEFT" then
		signalLabel.Text = (blinkOn and "◀◀ SETA ESQUERDA [Z]" or "◀  seta esquerda [Z]") .. "   [X] ALERTA   [C] ▶"
		signalLabel.TextColor3 = blinkOn and Color3.fromRGB(255, 185, 30) or Color3.fromRGB(160, 130, 60)
	elseif signalMode == "RIGHT" then
		signalLabel.Text = "◀ [Z]   [X] ALERTA   " .. (blinkOn and "SETA DIREITA [C] ▶▶" or "seta direita [C]  ▶")
		signalLabel.TextColor3 = blinkOn and Color3.fromRGB(255, 185, 30) or Color3.fromRGB(160, 130, 60)
	elseif signalMode == "HAZARD" then
		signalLabel.Text = blinkOn and "◀◀ [X] ALERTA LIGADO ▶▶" or "◀  [X] alerta ligado  ▶"
		signalLabel.TextColor3 = blinkOn and Color3.fromRGB(255, 140, 20) or Color3.fromRGB(170, 110, 45)
	end

	updateCarTurnLights(car, leftActive, rightActive)
end

-- ==========================================
-- MAPEAMENTO AUTOMÁTICO DO MAPA + WAYPOINTS
-- ==========================================
local function updateGpsLabel(customMsg)
	if customMsg then
		gpsStatusLabel.Text = customMsg
		return
	end
	gpsStatusLabel.Text = string.format("Nós do mapa: %d | Waypoints: %d", #mapNodes, #savedWaypoints)
end

local function findNearestNodeIndex(pos)
	local bestIdx = nil
	local bestDist = math.huge
	for i, nodePos in ipairs(mapNodes) do
		local d = (nodePos - pos).Magnitude
		if d < bestDist then
			bestDist = d
			bestIdx = i
		end
	end
	return bestIdx, bestDist
end

local function addMapNodeIfSpaced(pos, minSpacing)
	local spacing = minSpacing or 22
	for _, existing in ipairs(mapNodes) do
		if (existing - pos).Magnitude < spacing then
			return false
		end
	end
	table.insert(mapNodes, pos)
	return true
end

-- Escaneia Organizamento (Mapa Completo) / Estradas/EnfeitesEstrada e gera nós da malha viária
local function scanFullMapRoads()
	local orgFolder = Workspace:FindFirstChild("Organizamento (Mapa Completo)")
	local roadsFolder = orgFolder and orgFolder:FindFirstChild("Estradas/EnfeitesEstrada")

	if not roadsFolder then
		updateGpsLabel("Pasta Estradas/EnfeitesEstrada não encontrada!")
		return
	end

	local addedCount = 0
	for _, desc in ipairs(roadsFolder:GetDescendants()) do
		if desc:IsA("BasePart") then
			-- Ignora muros e partes finas/verticais demais (postes, muros, paredes)
			local isInsideMuros = desc:FindFirstAncestor("MUROS") ~= nil
			local sz = desc.Size
			local isRoadLike = (not isInsideMuros) and (math.max(sz.X, sz.Z) >= 8) and (sz.Y <= 12)

			if isRoadLike then
				local center = desc.Position + Vector3.new(0, math.max(1.5, sz.Y * 0.5 + 1.5), 0)
				if addMapNodeIfSpaced(center, 24) then
					addedCount = addedCount + 1
				end

				-- Se a peça de estrada/avenida for comprida, adiciona nós nas extremidades também
				local len = math.max(sz.X, sz.Z)
				if len >= 36 then
					local half = (len * 0.5) - 6
					local axisVec = (sz.X >= sz.Z) and desc.CFrame.RightVector or desc.CFrame.LookVector
					local pA = center + (axisVec * half)
					local pB = center - (axisVec * half)
					if addMapNodeIfSpaced(pA, 22) then addedCount = addedCount + 1 end
					if addMapNodeIfSpaced(pB, 22) then addedCount = addedCount + 1 end
				end
			end
		end
	end

	updateGpsLabel(string.format("Mapa escaneado! +%d nós (%d total)", addedCount, #mapNodes))
end

local function buildRouteToWaypoint(startPosVec, goalPosVec)
	local route = {}

	if #mapNodes >= 2 then
		local startIdx, startDist = findNearestNodeIndex(startPosVec)
		local goalIdx, goalDist = findNearestNodeIndex(goalPosVec)

		if startIdx and goalIdx and startDist < 260 and goalDist < 260 then
			local n = #mapNodes
			local dist = {}
			local prev = {}
			local visited = {}
			for i = 1, n do dist[i] = math.huge end
			dist[startIdx] = 0

			for _ = 1, n do
				local u = nil
				local best = math.huge
				for i = 1, n do
					if not visited[i] and dist[i] < best then
						best = dist[i]
						u = i
					end
				end
				if not u or u == goalIdx then break end
				visited[u] = true

				for v = 1, n do
					if not visited[v] then
						local edgeLen = (mapNodes[u] - mapNodes[v]).Magnitude
						if edgeLen <= 95 then
							local alt = dist[u] + edgeLen
							if alt < dist[v] then
								dist[v] = alt
								prev[v] = u
							end
						end
					end
				end
			end

			if dist[goalIdx] < math.huge then
				local curr = goalIdx
				while curr do
					table.insert(route, 1, mapNodes[curr])
					curr = prev[curr]
				end
				table.insert(route, goalPosVec)
				return route
			end
		end
	end

	local path = PathfindingService:CreatePath({
		AgentRadius = 4,
		AgentHeight = 5,
		AgentCanJump = false,
	})
	local ok = pcall(function()
		path:ComputeAsync(startPosVec, goalPosVec)
	end)
	if ok and path.Status == Enum.PathStatus.Success then
		for _, wp in ipairs(path:GetWaypoints()) do
			table.insert(route, wp.Position)
		end
	else
		table.insert(route, goalPosVec)
	end

	return route
end

scanFullMapBtn.MouseButton1Click:Connect(function()
	scanFullMapRoads()
end)

mapRecordBtn.MouseButton1Click:Connect(function()
	isMapping = not isMapping
	if isMapping then
		lastRecordedNode = nil
		mapRecordBtn.Text = "GRAVAR ROTA AO DIRIGIR: ON"
		mapRecordBtn.BackgroundColor3 = Color3.fromRGB(215, 70, 70)
	else
		mapRecordBtn.Text = "GRAVAR ROTA AO DIRIGIR: OFF"
		mapRecordBtn.BackgroundColor3 = Color3.fromRGB(45, 95, 160)
	end
	updateGpsLabel()
end)

saveWpBtn.MouseButton1Click:Connect(function()
	if not currentSeat or not currentSeat.Parent then return end
	local mainPart = currentSeat.Parent.PrimaryPart or currentSeat
	local wpName = wpNameInput.Text
	if wpName == "" then
		wpName = "Destino " .. tostring(#savedWaypoints + 1)
	end
	table.insert(savedWaypoints, { name = wpName, pos = mainPart.Position })
	addMapNodeIfSpaced(mainPart.Position, 10)
	selectedWaypointIndex = #savedWaypoints
	selectWpBtn.Text = "DESTINO: " .. wpName
	wpNameInput.Text = ""
	updateGpsLabel()
end)

selectWpBtn.MouseButton1Click:Connect(function()
	if #savedWaypoints == 0 then
		selectWpBtn.Text = "DESTINO: NENHUM WAYPOINT"
		return
	end
	selectedWaypointIndex = (selectedWaypointIndex % #savedWaypoints) + 1
	local wp = savedWaypoints[selectedWaypointIndex]
	selectWpBtn.Text = "DESTINO: " .. wp.name
end)

local function disableAutoPilot(msg)
	autoPilotEnabled = false
	activeRoute = {}
	currentRouteStep = 1
	if signalMode == "LEFT" or signalMode == "RIGHT" then
		signalMode = "NONE"
		blinkOn = false
	end
	autoPilotBtn.Text = "TESLA AUTOPILOT: OFF"
	autoPilotBtn.BackgroundColor3 = Color3.fromRGB(40, 135, 90)
	if currentSeat then
		currentSeat.SteerFloat = 0
		currentSeat.ThrottleFloat = 0
	end
	updateGpsLabel(msg)
end

autoPilotBtn.MouseButton1Click:Connect(function()
	if autoPilotEnabled then
		disableAutoPilot()
		return
	end
	if not currentSeat or not currentSeat.Parent then return end
	if selectedWaypointIndex == 0 or not savedWaypoints[selectedWaypointIndex] then
		updateGpsLabel("Salve e selecione um Waypoint primeiro!")
		return
	end

	if #mapNodes == 0 then
		scanFullMapRoads()
	end

	local mainPart = currentSeat.Parent.PrimaryPart or currentSeat
	local targetWp = savedWaypoints[selectedWaypointIndex]
	activeRoute = buildRouteToWaypoint(mainPart.Position, targetWp.pos)
	currentRouteStep = 1
	autoPilotEnabled = true
	cruiseEnabled = false
	cruiseBtn.Text = "CRUISE VELOCIDADE: OFF"
	cruiseBtn.BackgroundColor3 = Color3.fromRGB(40, 160, 90)

	autoPilotBtn.Text = "TESLA AUTOPILOT: ON"
	autoPilotBtn.BackgroundColor3 = Color3.fromRGB(220, 120, 30)
	updateGpsLabel("Tesla Autopilot -> " .. targetWp.name .. " (" .. #activeRoute .. " pts)")
end)

clearMapBtn.MouseButton1Click:Connect(function()
	disableAutoPilot()
	mapNodes = {}
	savedWaypoints = {}
	selectedWaypointIndex = 0
	lastRecordedNode = nil
	selectWpBtn.Text = "DESTINO: NENHUM WAYPOINT"
	updateGpsLabel("Mapa e Waypoints limpos.")
end)

-- ==========================================
-- LÓGICA DOS SLIDERS E SUSPENSÃO
-- ==========================================
local function applySuspensionProps(car, offset, stiff, damp)
	if not car then return end
	for _, inst in ipairs(car:GetDescendants()) do
		if inst:IsA("SpringConstraint") then
			if not inst:GetAttribute("OrigLength") then inst:SetAttribute("OrigLength", inst.FreeLength) end
			if not inst:GetAttribute("OrigStiffness") then inst:SetAttribute("OrigStiffness", inst.Stiffness) end
			if not inst:GetAttribute("OrigDamping") then inst:SetAttribute("OrigDamping", inst.Damping) end
			inst.FreeLength = math.max(0.15, inst:GetAttribute("OrigLength") + offset)
			inst.Stiffness = inst:GetAttribute("OrigStiffness") * stiff
			inst.Damping = inst:GetAttribute("OrigDamping") * damp
		elseif inst:IsA("CylindricalConstraint") or inst:IsA("PrismaticConstraint") then
			if not inst:GetAttribute("OrigTarget") then inst:SetAttribute("OrigTarget", inst.TargetPosition) end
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
	turboKnob.Position = UDim2.new(percentage, -9, 0.5, -9)
	turboFill.Size = UDim2.new(percentage, 0, 1, 0)
end

local function updateSuspension(percentage)
	percentage = math.clamp(percentage, 0, 1)
	suspensionOffset = -1.0 + (percentage * 2.5)
	local tag = (math.abs(suspensionOffset) < 0.08) and " (Normal)" or (suspensionOffset < 0 and " (Baixa)" or " (Alta)")
	suspValLabel.Text = string.format("%+.2f%s", suspensionOffset, tag)
	suspKnob.Position = UDim2.new(percentage, -9, 0.5, -9)
	suspFill.Size = UDim2.new(percentage, 0, 1, 0)
	if currentSeat and currentSeat.Parent then syncSuspension(currentSeat.Parent) end
end

local function updateBounceSpeed(percentage)
	percentage = math.clamp(percentage, 0, 1)
	bounceSpeed = 1.0 + (percentage * 4.0)
	bounceSpeedValLabel.Text = string.format("%.1fx", bounceSpeed)
	bounceSpeedKnob.Position = UDim2.new(percentage, -9, 0.5, -9)
	bounceSpeedFill.Size = UDim2.new(percentage, 0, 1, 0)
end

local function updateBounceDistance(percentage)
	percentage = math.clamp(percentage, 0, 1)
	bounceDistance = 0.05 + (percentage * 0.55)
	bounceDistValLabel.Text = string.format("%.2f", bounceDistance)
	bounceDistKnob.Position = UDim2.new(percentage, -9, 0.5, -9)
	bounceDistFill.Size = UDim2.new(percentage, 0, 1, 0)
end

local function updateStiffness(percentage)
	percentage = math.clamp(percentage, 0, 1)
	stiffnessFactor = 0.5 + (percentage * 1.5)
	stiffValLabel.Text = string.format("%.1fx", stiffnessFactor)
	stiffKnob.Position = UDim2.new(percentage, -9, 0.5, -9)
	stiffFill.Size = UDim2.new(percentage, 0, 1, 0)
	if currentSeat and currentSeat.Parent then syncSuspension(currentSeat.Parent) end
end

local function updateDamping(percentage)
	percentage = math.clamp(percentage, 0, 1)
	dampingFactor = 0.5 + (percentage * 1.5)
	dampValLabel.Text = string.format("%.1fx", dampingFactor)
	dampKnob.Position = UDim2.new(percentage, -9, 0.5, -9)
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
-- FÍSICA PRINCIPAL DO VEÍCULO + TESLA AUTOPILOT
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

	-- GRAVAÇÃO MANUAL DE PONTOS AO DIRIGIR
	if isMapping then
		local nowPos = mainPart.Position
		if not lastRecordedNode or (nowPos - lastRecordedNode).Magnitude >= 25 then
			if addMapNodeIfSpaced(nowPos, 18) then
				updateGpsLabel()
			end
			lastRecordedNode = nowPos
		end
	end

	-- TESLA AUTOPILOT ATÉ O WAYPOINT
	if autoPilotEnabled then
		if isBraking then
			disableAutoPilot("Tesla Autopilot cancelado pelo freio.")
		elseif #activeRoute == 0 or currentRouteStep > #activeRoute then
			mainPart.AssemblyLinearVelocity = Vector3.new(0, currentVel.Y, 0)
			disableAutoPilot("Chegou ao destino! Alerta ligado.")
			signalMode = "HAZARD"
		else
			local targetPos = activeRoute[currentRouteStep]
			local toTarget = Vector3.new(targetPos.X - mainPart.Position.X, 0, targetPos.Z - mainPart.Position.Z)
			local distToNode = toTarget.Magnitude

			if distToNode < 16 then
				currentRouteStep = currentRouteStep + 1
				if currentRouteStep > #activeRoute then
					mainPart.AssemblyLinearVelocity = Vector3.new(0, currentVel.Y, 0)
					disableAutoPilot("Chegou ao destino! Alerta ligado.")
					signalMode = "HAZARD"
					return
				end
				targetPos = activeRoute[currentRouteStep]
				toTarget = Vector3.new(targetPos.X - mainPart.Position.X, 0, targetPos.Z - mainPart.Position.Z)
			end

			if toTarget.Magnitude > 0.1 then
				local desiredDir = toTarget.Unit
				local flatForward = Vector3.new(forwardVector.X, 0, forwardVector.Z).Unit
				local flatRight = Vector3.new(rightVector.X, 0, rightVector.Z).Unit

				local sideDot = flatRight:Dot(desiredDir)
				local forwardDot = flatForward:Dot(desiredDir)

				if signalMode ~= "HAZARD" then
					if sideDot < -0.18 then
						signalMode = "LEFT"
					elseif sideDot > 0.18 then
						signalMode = "RIGHT"
					elseif math.abs(sideDot) < 0.08 then
						signalMode = "NONE"
					end
				end

				local steerCmd = math.clamp(sideDot * 2.4, -1, 1)
				if forwardDot < 0 then
					steerCmd = (sideDot >= 0) and 1 or -1
				end
				seat.SteerFloat = steerCmd
				seat.ThrottleFloat = 1

				local turnFactor = math.clamp(math.abs(sideDot) * 1.35, 0, 0.72)
				local curveTargetKmh = math.max(30, autopilotSpeed * (1 - turnFactor))
				local targetStuds = curveTargetKmh / 0.91

				local currentCFrame = car:GetPivot()
				local lookCFrame = CFrame.lookAt(currentCFrame.Position, currentCFrame.Position + desiredDir)
				local turnAlpha = math.clamp(3.6 * dt, 0, 1)
				local blendedCFrame = currentCFrame:Lerp(lookCFrame, turnAlpha)
				local _, yYaw, _ = blendedCFrame:ToEulerAnglesYXZ()
				local _, xPitch, zRoll = currentCFrame:ToEulerAnglesYXZ()
				car:PivotTo(CFrame.new(currentCFrame.Position) * CFrame.Angles(xPitch, yYaw, zRoll))

				local horizontalVel = Vector3.new(currentVel.X, 0, currentVel.Z)
				local accelRate = (targetStuds > horizontalVel.Magnitude) and 4.2 or 6.5
				local newSpeed = horizontalVel.Magnitude + (targetStuds - horizontalVel.Magnitude) * math.clamp(accelRate * dt, 0, 1)
				local moveVec = desiredDir * newSpeed
				mainPart.AssemblyLinearVelocity = Vector3.new(moveVec.X, currentVel.Y, moveVec.Z)
				mainPart.AssemblyAngularVelocity = Vector3.zero
			end
		end
	end

	-- PANIC STOP (segurar F)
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

	-- AUTO LEVEL
	if autoLevelEnabled then
		local angVel = mainPart.AssemblyAngularVelocity
		mainPart.AssemblyAngularVelocity = Vector3.new(angVel.X * 0.78, angVel.Y, angVel.Z * 0.78)
	end

	-- ALINHAR RODA / DIREÇÃO
	if centerSteerEnabled and not steerLeft and not steerRight and not autoPilotEnabled then
		local angVel = mainPart.AssemblyAngularVelocity
		mainPart.AssemblyAngularVelocity = Vector3.new(angVel.X, angVel.Y * 0.72, angVel.Z)
	end

	-- POUSO SUAVE
	if softLandingEnabled and currentVel.Y < -25 then
		mainPart.AssemblyLinearVelocity = Vector3.new(currentVel.X, currentVel.Y * math.clamp(1 - (5 * dt), 0.2, 1), currentVel.Z)
	end

	-- ESTABILIZADOR DE CURVA
	if cornerGripEnabled and currentSpeedKmh > 20 and (steerLeft or steerRight) then
		local lateralSpeed = currentVel:Dot(rightVector)
		mainPart.AssemblyLinearVelocity = mainPart.AssemblyLinearVelocity - (rightVector * lateralSpeed * math.clamp(4.5 * dt, 0, 0.8))
	end

	-- CONTRA-ESTERÇO ASSISTIDO
	if counterSteerEnabled and currentSpeedKmh > 30 and not autoPilotEnabled then
		local lateralSpeed = currentVel:Dot(rightVector)
		if math.abs(lateralSpeed) > 6 and not steerLeft and not steerRight then
			local corrYaw = math.clamp(-lateralSpeed * 0.04, -1.5, 1.5)
			mainPart.AssemblyAngularVelocity = mainPart.AssemblyAngularVelocity + Vector3.new(0, corrYaw * dt * 10, 0)
		end
	end

	-- ÂNGULO DE ESTERÇO EXTRA
	if extraLockEnabled and currentSpeedKmh > 5 and not autoPilotEnabled then
		if steerLeft then
			mainPart.AssemblyAngularVelocity = mainPart.AssemblyAngularVelocity + Vector3.new(0, 1.35 * dt * 10, 0)
		elseif steerRight then
			mainPart.AssemblyAngularVelocity = mainPart.AssemblyAngularVelocity - Vector3.new(0, 1.35 * dt * 10, 0)
		end
	end

	-- AWD ASSIST
	if awdAssistEnabled and isAccelerating and currentVel.Y < -2 then
		mainPart.AssemblyLinearVelocity = mainPart.AssemblyLinearVelocity + (forwardVector * 18 * dt) + (upVector * 6 * dt)
	end

	-- BOOST DE RÉ
	if reverseBoostEnabled and isReversing and currentSpeedKmh < 90 then
		mainPart.AssemblyLinearVelocity = mainPart.AssemblyLinearVelocity - (forwardVector * 35 * dt)
	end

	-- ANTI-LAG
	if antiLagEnabled and isAccelerating and not lastAccelState then
		mainPart.AssemblyLinearVelocity = mainPart.AssemblyLinearVelocity + (forwardVector * 16)
	end

	-- TORQUE EM BAIXA, MARCHA CURTA E MARCHA LONGA
	if isAccelerating and not cruiseEnabled and not autoPilotEnabled then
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

	-- MODO PASSEIO SUAVE
	if cruisingSmoothEnabled and isAccelerating and not cruiseEnabled and not autoPilotEnabled then
		local targetCap = 95 / 0.91
		local horiz = Vector3.new(currentVel.X, 0, currentVel.Z)
		if horiz.Magnitude > targetCap then
			local capped = horiz.Unit * targetCap
			mainPart.AssemblyLinearVelocity = Vector3.new(capped.X, currentVel.Y, capped.Z)
		end
	end

	-- CRUISE DE VELOCIDADE
	if cruiseEnabled and not autoPilotEnabled then
		if isBraking then
			cruiseEnabled = false
			cruiseBtn.Text = "CRUISE VELOCIDADE: OFF"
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
	if isAccelerating and not cruiseEnabled and not autoPilotEnabled then
		if turboMultiplier > 1.0 then
			local baseForce = 45
			local forceMagnitude = (turboMultiplier - 1.0) * baseForce
			mainPart.AssemblyLinearVelocity = mainPart.AssemblyLinearVelocity + (forwardVector * forceMagnitude * dt)
		elseif currentSpeedKmh >= 180 then
			mainPart.AssemblyLinearVelocity = mainPart.AssemblyLinearVelocity + (forwardVector * 2.5)
		end
	end

	-- LIMITADOR DE VELOCIDADE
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
	cruiseBtn.Text = "CRUISE VELOCIDADE: OFF"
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
	saveHeightBtn.Text = string.format("ALTURA SALVA: %+.2f", savedSuspensionOffset)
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
		btn.BackgroundColor3 = Color3.fromRGB(45, 45, 62)
		btn.TextColor3 = Color3.fromRGB(220, 220, 235)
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

bindToggle(lowTorqueBtn, function() return lowEndTorqueEnabled end, function(v) lowEndTorqueEnabled = v end, "TORQUE EXTRA EM BAIXA: ON", "TORQUE EXTRA EM BAIXA: OFF", Color3.fromRGB(200, 110, 40))
bindToggle(shortGearBtn, function() return shortGearEnabled end, function(v) shortGearEnabled = v end, "MARCHA CURTA (ARRANCADA): ON", "MARCHA CURTA (ARRANCADA): OFF", Color3.fromRGB(210, 140, 35))
bindToggle(topPushBtn, function() return topEndPushEnabled end, function(v) topEndPushEnabled = v end, "MARCHA LONGA (FINAL ALTA): ON", "MARCHA LONGA (FINAL ALTA): OFF", Color3.fromRGB(45, 145, 220))
bindToggle(antiLagBtn, function() return antiLagEnabled end, function(v) antiLagEnabled = v end, "ANTI-LAG (RESPOSTA RÁPIDA): ON", "ANTI-LAG (RESPOSTA RÁPIDA): OFF", Color3.fromRGB(165, 85, 215))
bindToggle(awdBtn, function() return awdAssistEnabled end, function(v) awdAssistEnabled = v end, "AWD ASSIST (TRAÇÃO): ON", "AWD ASSIST (TRAÇÃO): OFF", Color3.fromRGB(55, 165, 110))
bindToggle(limiterBtn, function() return speedLimiterEnabled end, function(v) speedLimiterEnabled = v; speedLimitValue = targetCruiseSpeed end, "LIMITADOR DE VELOCIDADE: ON", "LIMITADOR DE VELOCIDADE: OFF", Color3.fromRGB(200, 75, 75))
bindToggle(revBoostBtn, function() return reverseBoostEnabled end, function(v) reverseBoostEnabled = v end, "BOOST DE RÉ: ON", "BOOST DE RÉ: OFF", Color3.fromRGB(185, 120, 45))
bindToggle(cornerGripBtn, function() return cornerGripEnabled end, function(v) cornerGripEnabled = v end, "ESTABILIZADOR DE CURVA: ON", "ESTABILIZADOR DE CURVA: OFF", Color3.fromRGB(40, 165, 155))
bindToggle(counterSteerBtn, function() return counterSteerEnabled end, function(v) counterSteerEnabled = v end, "CONTRA-ESTERÇO ASSISTIDO: ON", "CONTRA-ESTERÇO ASSISTIDO: OFF", Color3.fromRGB(65, 130, 210))
bindToggle(extraLockBtn, function() return extraLockEnabled end, function(v) extraLockEnabled = v end, "ÂNGULO DE ESTERÇO EXTRA: ON", "ÂNGULO DE ESTERÇO EXTRA: OFF", Color3.fromRGB(145, 95, 210))
bindToggle(autoLevelBtn, function() return autoLevelEnabled end, function(v) autoLevelEnabled = v end, "NIVELAMENTO AUTOMÁTICO: ON", "NIVELAMENTO AUTOMÁTICO: OFF", Color3.fromRGB(70, 150, 195))
bindToggle(panicStopBtn, function() return panicStopEnabled end, function(v) panicStopEnabled = v end, "FRENAGEM EMERGÊNCIA [F]: ON", "FRENAGEM EMERGÊNCIA [F]: OFF", Color3.fromRGB(215, 55, 55))
bindToggle(centerSteerBtn, function() return centerSteerEnabled end, function(v) centerSteerEnabled = v end, "ALINHAR DIREÇÃO: ON", "ALINHAR DIREÇÃO: OFF", Color3.fromRGB(85, 155, 120))
bindToggle(softLandBtn, function() return softLandingEnabled end, function(v) softLandingEnabled = v end, "POUSO SUAVE: ON", "POUSO SUAVE: OFF", Color3.fromRGB(95, 125, 200))
bindToggle(smoothCruiseBtn, function() return cruisingSmoothEnabled end, function(v) cruisingSmoothEnabled = v end, "MODO PASSEIO SUAVE: ON", "MODO PASSEIO SUAVE: OFF", Color3.fromRGB(75, 165, 135))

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
		autopilotSpeed = targetCruiseSpeed
		cruiseInput.Text = tostring(targetCruiseSpeed)
		cruiseBtn.Text = "CRUISE VELOCIDADE: ON"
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
		autopilotSpeed = targetCruiseSpeed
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

-- Teclas de atalho: N (Pular), Z (Seta Esq), C (Seta Dir), X (Alerta)
if inputBeganConnection then inputBeganConnection:Disconnect() end
inputBeganConnection = UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed or UserInputService:GetFocusedTextBox() or not currentSeat then return end
	if input.KeyCode == Enum.KeyCode.N then
		hopCar()
	elseif input.KeyCode == Enum.KeyCode.Z then
		setSignalMode("LEFT")
	elseif input.KeyCode == Enum.KeyCode.C then
		setSignalMode("RIGHT")
	elseif input.KeyCode == Enum.KeyCode.X then
		setSignalMode("HAZARD")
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

	if not currentSeat or not currentSeat.Parent then
		updateSignalHud(dt, nil)
		return
	end

	updateSignalHud(dt, currentSeat.Parent)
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
			disableAutoPilot()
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
			disableAutoPilot()
			stop0100Test()
			screenGui.Enabled = false

			if renderConnection then
				renderConnection:Disconnect()
				renderConnection = nil
			end
		end
	end
end)

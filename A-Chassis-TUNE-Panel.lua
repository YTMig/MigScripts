local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- Limpeza segura de execução anterior (evita duplicar teclas e loops)
if _G.MigScriptsAChassisCleanup then
	pcall(_G.MigScriptsAChassisCleanup)
end

-- Configurações e Estado
local GUI_POSITION = UDim2.new(0.5, -160, 0.04, 0)
local HOP_IMPULSE = 75

local currentSeat = nil
local renderConnection = nil
local seatCheckConnection = nil
local guiChildAddedConnection = nil
local dragInputConnection = nil
local inputBeganConnection = nil
local inputEndedConnection = nil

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
local reachedLaunchSpeed = false
local topSpeedRecord = 0

-- Telemetria
local totalDistanceMeters = 0
local speedSampleSum = 0
local speedSampleCount = 0
local lastPos = nil

local dragging, dragStart, startPos = false, nil, nil
local isDraggingSlider = false
local activeSliderUpdater = nil
local activeSliderTrack = nil

-- Variáveis dos Sliders
local topSpeedMultiplier = 1.0
local turboMultiplier = 1.0
local suspensionOffset = 0.0
local savedSuspensionOffset = 0.0
local bounceSpeed = 2.0
local bounceDistance = 0.12
local stiffnessFactor = 1.0
local dampingFactor = 1.0
local speedLimitValue = targetCruiseSpeed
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
local speedFovEnabled = false
local telemetryEnabled = true

local antiRollEnabled = false
local maybachBounceEnabled = false
local rgbHue = 0
local bounceTimer = 0
local lastAccelState = false
local antiLagCooldown = 0
local defaultFov = (workspace.CurrentCamera and workspace.CurrentCamera.FieldOfView) or 70

-- Cache de peças e Tune do veículo atual
local originalTuneMap = setmetatable({}, { __mode = "k" })
local carCache = {
	car = nil,
	springs = {},
	constraints = {},
	turnLights = {},
	tuneTables = {}
}

-- ==========================================
-- SETAS (Z / C) E ALERTA (X)
-- ==========================================
local signalMode = "NONE" -- "NONE", "LEFT", "RIGHT", "HAZARD"
local blinkTimer = 0
local blinkOn = false
local lastAppliedLeft = nil
local lastAppliedRight = nil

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
	btn.Size = UDim2.new(0.92, 0, 0, height or 31)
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
-- SLIDERS
-- ==========================================
createLabel(scroll, "TopMultTitle", "VELOCIDADE MÁXIMA DO CARRO (1.0x - 3.0x)", UDim2.new(1, 0, 0, 13), UDim2.new(0, 0, 0, 6), Color3.fromRGB(180, 180, 200), 9.5, Enum.Font.GothamBold)
local topMultValLabel = createLabel(scroll, "TopMultValue", "1.0x (Original)", UDim2.new(1, 0, 0, 15), UDim2.new(0, 0, 0, 20), Color3.fromRGB(255, 110, 110), 12, Enum.Font.GothamBlack)
local topMultTrack, topMultFill, topMultKnob = createSlider(scroll, 39, 0, Color3.fromRGB(235, 75, 85))

createLabel(scroll, "TurboTitle", "TURBO / POTÊNCIA DO MOTOR (1x - 5x)", UDim2.new(1, 0, 0, 13), UDim2.new(0, 0, 0, 56), Color3.fromRGB(180, 180, 200), 9.5, Enum.Font.GothamBold)
local turboValLabel = createLabel(scroll, "TurboValue", "1.0x", UDim2.new(1, 0, 0, 15), UDim2.new(0, 0, 0, 70), Color3.fromRGB(0, 220, 255), 12, Enum.Font.GothamBlack)
local turboTrack, turboFill, turboKnob = createSlider(scroll, 89, 0, Color3.fromRGB(0, 170, 255))

createLabel(scroll, "SuspTitle", "ALTURA DA SUSPENSÃO (-1.0 a +1.5)", UDim2.new(1, 0, 0, 13), UDim2.new(0, 0, 0, 106), Color3.fromRGB(180, 180, 200), 9.5, Enum.Font.GothamBold)
local suspValLabel = createLabel(scroll, "SuspValue", "0.00 (Normal)", UDim2.new(1, 0, 0, 15), UDim2.new(0, 0, 0, 120), Color3.fromRGB(100, 255, 170), 12, Enum.Font.GothamBlack)
local suspTrack, suspFill, suspKnob = createSlider(scroll, 139, 0.4, Color3.fromRGB(50, 210, 130))

createLabel(scroll, "BounceSpeedTitle", "VELOCIDADE DO BOUNCE (1.0x - 5.0x)", UDim2.new(1, 0, 0, 13), UDim2.new(0, 0, 0, 156), Color3.fromRGB(180, 180, 200), 9.5, Enum.Font.GothamBold)
local bounceSpeedValLabel = createLabel(scroll, "BounceSpeedValue", "2.0x", UDim2.new(1, 0, 0, 15), UDim2.new(0, 0, 0, 170), Color3.fromRGB(255, 200, 80), 12, Enum.Font.GothamBlack)
local bounceSpeedTrack, bounceSpeedFill, bounceSpeedKnob = createSlider(scroll, 189, 0.25, Color3.fromRGB(225, 165, 45))

createLabel(scroll, "BounceDistTitle", "DISTÂNCIA DO BOUNCE (0.05 - 0.60)", UDim2.new(1, 0, 0, 13), UDim2.new(0, 0, 0, 206), Color3.fromRGB(180, 180, 200), 9.5, Enum.Font.GothamBold)
local bounceDistValLabel = createLabel(scroll, "BounceDistValue", "0.12", UDim2.new(1, 0, 0, 15), UDim2.new(0, 0, 0, 220), Color3.fromRGB(255, 140, 190), 12, Enum.Font.GothamBlack)
local bounceDistTrack, bounceDistFill, bounceDistKnob = createSlider(scroll, 239, 0.127, Color3.fromRGB(215, 95, 155))

createLabel(scroll, "StiffTitle", "RIGIDEZ DA SUSPENSÃO (0.5x - 2.0x)", UDim2.new(1, 0, 0, 13), UDim2.new(0, 0, 0, 256), Color3.fromRGB(180, 180, 200), 9.5, Enum.Font.GothamBold)
local stiffValLabel = createLabel(scroll, "StiffValue", "1.0x", UDim2.new(1, 0, 0, 15), UDim2.new(0, 0, 0, 270), Color3.fromRGB(160, 190, 255), 12, Enum.Font.GothamBlack)
local stiffTrack, stiffFill, stiffKnob = createSlider(scroll, 289, 0.333, Color3.fromRGB(100, 140, 240))

createLabel(scroll, "DampTitle", "AMORTECIMENTO (0.5x - 2.0x)", UDim2.new(1, 0, 0, 13), UDim2.new(0, 0, 0, 306), Color3.fromRGB(180, 180, 200), 9.5, Enum.Font.GothamBold)
local dampValLabel = createLabel(scroll, "DampValue", "1.0x", UDim2.new(1, 0, 0, 15), UDim2.new(0, 0, 0, 320), Color3.fromRGB(180, 240, 160), 12, Enum.Font.GothamBlack)
local dampTrack, dampFill, dampKnob = createSlider(scroll, 339, 0.333, Color3.fromRGB(110, 195, 110))

createDivider(scroll, 358)

-- CRUISE DE VELOCIDADE + LIMITADOR
local cruiseInput = Instance.new("TextBox")
cruiseInput.Size = UDim2.new(0.28, 0, 0, 30)
cruiseInput.Position = UDim2.new(0.04, 0, 0, 366)
cruiseInput.BackgroundColor3 = Color3.fromRGB(30, 30, 42)
cruiseInput.PlaceholderText = "km/h"
cruiseInput.Text = tostring(targetCruiseSpeed)
cruiseInput.TextColor3 = Color3.fromRGB(255, 255, 255)
cruiseInput.TextSize = 12
cruiseInput.Font = Enum.Font.GothamBold
cruiseInput.ClearTextOnFocus = false
cruiseInput.BorderSizePixel = 0
cruiseInput.Parent = scroll
Instance.new("UICorner", cruiseInput).CornerRadius = UDim.new(0, 7)

local cruiseBtn = Instance.new("TextButton")
cruiseBtn.Size = UDim2.new(0.62, 0, 0, 30)
cruiseBtn.Position = UDim2.new(0.34, 0, 0, 366)
cruiseBtn.BackgroundColor3 = Color3.fromRGB(40, 160, 90)
cruiseBtn.Text = "CRUISE VELOCIDADE: OFF"
cruiseBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
cruiseBtn.TextSize = 11
cruiseBtn.Font = Enum.Font.GothamBold
cruiseBtn.BorderSizePixel = 0
cruiseBtn.Parent = scroll
Instance.new("UICorner", cruiseBtn).CornerRadius = UDim.new(0, 7)

createDivider(scroll, 404)

-- BOTÕES GRANDES
local btnY = 412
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
local speedFovBtn      = nextFullBtn("FOV DINÂMICO VELOCIDADE: OFF")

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

scroll.CanvasSize = UDim2.new(0, 0, 0, testY + 215)
frame.Size = EXPANDED_SIZE

-- ==========================================
-- MODIFICAÇÃO DIRETA DO A-CHASSIS TUNE
-- ==========================================
local TUNE_NUMERIC_FIELDS = {
	"Horsepower", "PeakTorque", "IdleTorque", "RevAccel",
	"Redline", "PeakRPM", "ShiftRPM", "FinalDrive",
	"BrakeForce", "FBrakeForce", "RBrakeForce", "PBrakeForce",
	"SteerInner", "SteerOuter"
}

local function snapshotTuneTable(tune)
	if originalTuneMap[tune] then return originalTuneMap[tune] end
	local snap = {}
	for _, field in ipairs(TUNE_NUMERIC_FIELDS) do
		if type(tune[field]) == "number" then
			snap[field] = tune[field]
		end
	end
	if type(tune.Ratios) == "table" then
		snap.Ratios = {}
		for i, v in ipairs(tune.Ratios) do
			snap.Ratios[i] = v
		end
	end
	originalTuneMap[tune] = snap
	return snap
end

local function collectTuneTables(car)
	local found = {}
	local seenMods = {}
	local seenTables = {}

	local function tryLoad(mod)
		if mod and mod:IsA("ModuleScript") and not seenMods[mod] then
			seenMods[mod] = true
			local ok, res = pcall(require, mod)
			if ok and type(res) == "table" and not seenTables[res] then
				if res.FinalDrive or res.Horsepower or res.PeakTorque or res.Redline or res.Ratios then
					seenTables[res] = true
					snapshotTuneTable(res)
					table.insert(found, res)
				end
			end
		end
	end

	if car then
		tryLoad(car:FindFirstChild("A-Chassis Tune", true))
		for _, d in ipairs(car:GetDescendants()) do
			if d:IsA("ModuleScript") then
				local n = string.lower(d.Name)
				if string.find(n, "tune") or string.find(n, "chassis") then
					tryLoad(d)
				end
			end
		end
	end

	local interface = playerGui:FindFirstChild("A-Chassis Interface")
	if interface then
		tryLoad(interface:FindFirstChild("A-Chassis Tune", true))
		for _, d in ipairs(interface:GetDescendants()) do
			if d:IsA("ModuleScript") then
				local n = string.lower(d.Name)
				if string.find(n, "tune") or string.find(n, "chassis") then
					tryLoad(d)
				end
			end
		end
	end

	return found
end

local function syncVehicleTune(currentSpeedKmh)
	if not currentSeat or not currentSeat.Parent then return end
	if #carCache.tuneTables == 0 then
		carCache.tuneTables = collectTuneTables(currentSeat.Parent)
	end

	local spd = currentSpeedKmh or 0

	-- Divide o ganho de velocidade máxima entre RPM (raiz) e FinalDrive (1 / raiz)
	-- Assim a velocidade final sobe exatamente em `topSpeedMultiplier` sem distorcer o som do motor
	local rpmMult = math.sqrt(topSpeedMultiplier)
	local driveDivisor = math.sqrt(topSpeedMultiplier)

	-- Potência total combinando Turbo + compensação para empurrar a nova final + modos de torque
	local powerMult = turboMultiplier * (1 + (topSpeedMultiplier - 1) * 0.65)
	if lowEndTorqueEnabled and spd < 80 then
		powerMult = powerMult * 1.45
	end
	if topEndPushEnabled and spd >= 160 then
		powerMult = powerMult * 1.40
	end
	if reverseBoostEnabled then
		-- Só aplica ganho extra de ré se estiver em marcha ré
		local interface = playerGui:FindFirstChild("A-Chassis Interface")
		local gearObj = interface and interface:FindFirstChild("Values") and interface.Values:FindFirstChild("Gear")
		if gearObj and gearObj.Value < 0 then
			powerMult = powerMult * 1.8
		end
	end

	-- Relação do diferencial (FinalDrive)
	local finalDriveMult = 1 / driveDivisor
	if shortGearEnabled then
		finalDriveMult = finalDriveMult * 1.25
	end
	if topEndPushEnabled then
		finalDriveMult = finalDriveMult * 0.78
	end

	-- Freios (Panic Stop)
	local holdingPanic = panicStopEnabled and UserInputService:IsKeyDown(Enum.KeyCode.F)
	local brakeMult = holdingPanic and 3.5 or 1.0

	-- Esterço extra
	local steerMult = extraLockEnabled and 1.35 or 1.0

	for _, tune in ipairs(carCache.tuneTables) do
		local orig = originalTuneMap[tune]
		if orig then
			if orig.Horsepower then tune.Horsepower = orig.Horsepower * powerMult end
			if orig.PeakTorque then tune.PeakTorque = orig.PeakTorque * powerMult end
			if orig.IdleTorque then tune.IdleTorque = orig.IdleTorque * math.max(1, powerMult * 0.7) end
			if orig.RevAccel then tune.RevAccel = orig.RevAccel * math.max(1, turboMultiplier * 0.85) end

			if orig.Redline then tune.Redline = orig.Redline * rpmMult end
			if orig.PeakRPM then tune.PeakRPM = orig.PeakRPM * rpmMult end
			if orig.ShiftRPM then tune.ShiftRPM = orig.ShiftRPM * rpmMult end

			if orig.FinalDrive then tune.FinalDrive = orig.FinalDrive * finalDriveMult end

			if orig.Ratios and type(tune.Ratios) == "table" then
				for i, origRatio in ipairs(orig.Ratios) do
					if i == 1 and reverseBoostEnabled then
						-- Índice 1 no A-Chassis é a marcha Ré: relação mais longa = ré mais rápida
						tune.Ratios[i] = origRatio * 0.65
					else
						tune.Ratios[i] = origRatio
					end
				end
			end

			if orig.BrakeForce then tune.BrakeForce = orig.BrakeForce * brakeMult end
			if orig.FBrakeForce then tune.FBrakeForce = orig.FBrakeForce * brakeMult end
			if orig.RBrakeForce then tune.RBrakeForce = orig.RBrakeForce * brakeMult end
			if orig.PBrakeForce then tune.PBrakeForce = orig.PBrakeForce * brakeMult end

			if orig.SteerInner then tune.SteerInner = math.min(75, orig.SteerInner * steerMult) end
			if orig.SteerOuter then tune.SteerOuter = math.min(70, orig.SteerOuter * steerMult) end
		end
	end
end

-- ==========================================
-- CACHE DE PEÇAS DO VEÍCULO (ZERO LAG)
-- ==========================================
local function buildCarCache(car)
	carCache.car = car
	table.clear(carCache.springs)
	table.clear(carCache.constraints)
	table.clear(carCache.turnLights)
	carCache.tuneTables = collectTuneTables(car)
	lastAppliedLeft = nil
	lastAppliedRight = nil

	if not car then return end

	for _, inst in ipairs(car:GetDescendants()) do
		if inst:IsA("SpringConstraint") then
			if not inst:GetAttribute("OrigLength") then inst:SetAttribute("OrigLength", inst.FreeLength) end
			if not inst:GetAttribute("OrigStiffness") then inst:SetAttribute("OrigStiffness", inst.Stiffness) end
			if not inst:GetAttribute("OrigDamping") then inst:SetAttribute("OrigDamping", inst.Damping) end
			table.insert(carCache.springs, inst)
		elseif inst:IsA("CylindricalConstraint") or inst:IsA("PrismaticConstraint") then
			if not inst:GetAttribute("OrigTarget") then inst:SetAttribute("OrigTarget", inst.TargetPosition) end
			table.insert(carCache.constraints, inst)
		elseif inst:IsA("BasePart") then
			local n = string.lower(inst.Name)
			local isTurn = string.find(n, "blinker") or string.find(n, "indicator") or string.find(n, "seta") or string.find(n, "turn") or string.find(n, "hazard")
			if isTurn then
				local isLeft = string.find(n, "left") or string.find(n, "esq") or string.find(n, "turnl") or (string.match(n, "_l$") ~= nil) or (string.find(n, "_l_") ~= nil)
				local isRight = string.find(n, "right") or string.find(n, "dir") or string.find(n, "turnr") or (string.match(n, "_r$") ~= nil) or (string.find(n, "_r_") ~= nil)
				if isLeft or isRight then
					table.insert(carCache.turnLights, {
						part = inst,
						isLeft = isLeft,
						isRight = isRight,
						origColor = inst.Color,
						origMaterial = inst.Material
					})
				end
			end
		end
	end
end

local function ensureCarCache(car)
	if car and carCache.car ~= car then
		buildCarCache(car)
	end
end

-- ==========================================
-- LEITURA DO ESTADO DO A-CHASSIS (MOTOR E MARCHA)
-- ==========================================
local function getVehicleDriveState(seat)
	local interface = playerGui:FindFirstChild("A-Chassis Interface")
	local values = interface and interface:FindFirstChild("Values")

	if values then
		local isOnObj = values:FindFirstChild("IsOn")
		local rpmObj = values:FindFirstChild("RPM")
		local gearObj = values:FindFirstChild("Gear")
		local throttleObj = values:FindFirstChild("Throttle")

		local engineOn = true
		if isOnObj and isOnObj:IsA("BoolValue") then
			engineOn = isOnObj.Value
		elseif rpmObj and rpmObj:IsA("NumberValue") then
			engineOn = rpmObj.Value > 50
		end

		local gear = 1
		if gearObj and (gearObj:IsA("IntValue") or gearObj:IsA("NumberValue")) then
			gear = gearObj.Value
		end

		local throttle = 0
		if throttleObj and throttleObj:IsA("NumberValue") then
			throttle = throttleObj.Value
		end

		return true, engineOn, gear, throttle
	end

	return false, true, nil, seat and seat.ThrottleFloat or 0
end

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
		blinkTimer = 0
		blinkOn = true
	end
	lastAppliedLeft = nil
	lastAppliedRight = nil
end

local function updateCarTurnLights(car, showLeft, showRight)
	if not car then return end
	ensureCarCache(car)
	if lastAppliedLeft == showLeft and lastAppliedRight == showRight then return end
	lastAppliedLeft = showLeft
	lastAppliedRight = showRight

	local amber = Color3.fromRGB(255, 155, 0)
	for _, item in ipairs(carCache.turnLights) do
		local part = item.part
		if part and part.Parent then
			local active = (item.isLeft and showLeft) or (item.isRight and showRight)
			if active then
				part.Color = amber
				part.Material = Enum.Material.Neon
			else
				part.Color = item.origColor
				part.Material = item.origMaterial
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
-- LÓGICA DOS SLIDERS E SUSPENSÃO
-- ==========================================
local function applySuspensionProps(car, offset, stiff, damp)
	if not car then return end
	ensureCarCache(car)

	for _, inst in ipairs(carCache.springs) do
		if inst and inst.Parent then
			inst.FreeLength = math.max(0.15, (inst:GetAttribute("OrigLength") or inst.FreeLength) + offset)
			inst.Stiffness = (inst:GetAttribute("OrigStiffness") or inst.Stiffness) * stiff
			inst.Damping = (inst:GetAttribute("OrigDamping") or inst.Damping) * damp
		end
	end

	for _, inst in ipairs(carCache.constraints) do
		if inst and inst.Parent then
			inst.TargetPosition = (inst:GetAttribute("OrigTarget") or inst.TargetPosition) + offset
		end
	end
end

local function syncSuspension(car)
	applySuspensionProps(car, suspensionOffset, stiffnessFactor, dampingFactor)
end

local function updateTopSpeedMult(percentage)
	percentage = math.clamp(percentage, 0, 1)
	topSpeedMultiplier = 1.0 + (percentage * 2.0)
	local tag = (topSpeedMultiplier <= 1.02) and " (Original)" or ""
	topMultValLabel.Text = string.format("%.2fx%s", topSpeedMultiplier, tag)
	topMultKnob.Position = UDim2.new(percentage, -9, 0.5, -9)
	topMultFill.Size = UDim2.new(percentage, 0, 1, 0)
	syncVehicleTune()
end

local function updateTurbo(percentage)
	percentage = math.clamp(percentage, 0, 1)
	turboMultiplier = 1.0 + (percentage * 4.0)
	turboValLabel.Text = string.format("%.1fx", turboMultiplier)
	turboKnob.Position = UDim2.new(percentage, -9, 0.5, -9)
	turboFill.Size = UDim2.new(percentage, 0, 1, 0)
	syncVehicleTune()
end

local function updateSuspension(percentage)
	percentage = math.clamp(percentage, 0, 1)
	suspensionOffset = -1.0 + (percentage * 2.5)
	local tag = (math.abs(suspensionOffset) < 0.08) and " (Normal)" or (suspensionOffset < 0 and " (Baixa)" or " (Alta)")
	suspValLabel.Text = string.format("%+.2f%s", suspensionOffset, tag)
	suspKnob.Position = UDim2.new(percentage, -9, 0.5, -9)
	suspFill.Size = UDim2.new(percentage, 0, 1, 0)
	if currentSeat and currentSeat.Parent and not maybachBounceEnabled then
		syncSuspension(currentSeat.Parent)
	end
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
	if currentSeat and currentSeat.Parent and not maybachBounceEnabled then
		syncSuspension(currentSeat.Parent)
	end
end

local function updateDamping(percentage)
	percentage = math.clamp(percentage, 0, 1)
	dampingFactor = 0.5 + (percentage * 1.5)
	dampValLabel.Text = string.format("%.1fx", dampingFactor)
	dampKnob.Position = UDim2.new(percentage, -9, 0.5, -9)
	dampFill.Size = UDim2.new(percentage, 0, 1, 0)
	if currentSeat and currentSeat.Parent and not maybachBounceEnabled then
		syncSuspension(currentSeat.Parent)
	end
end

local function resetSuspension()
	updateSuspension(0.4)
	updateStiffness(0.333)
	updateDamping(0.333)
end

local function applySliderAtPosition(track, updater, posX)
	if not track or track.AbsoluteSize.X <= 0 then return end
	local pct = (posX - track.AbsolutePosition.X) / track.AbsoluteSize.X
	updater(pct)
end

local function registerSlider(track, knob, updater)
	knob.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			isDraggingSlider = true
			activeSliderUpdater = updater
			activeSliderTrack = track
		end
	end)
	track.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			isDraggingSlider = true
			activeSliderUpdater = updater
			activeSliderTrack = track
			applySliderAtPosition(track, updater, input.Position.X)
		end
	end)
end

registerSlider(topMultTrack, topMultKnob, updateTopSpeedMult)
registerSlider(turboTrack, turboKnob, updateTurbo)
registerSlider(suspTrack, suspKnob, updateSuspension)
registerSlider(bounceSpeedTrack, bounceSpeedKnob, updateBounceSpeed)
registerSlider(bounceDistTrack, bounceDistKnob, updateBounceDistance)
registerSlider(stiffTrack, stiffKnob, updateStiffness)
registerSlider(dampTrack, dampKnob, updateDamping)

inputEndedConnection = UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		isDraggingSlider = false
		activeSliderUpdater = nil
		activeSliderTrack = nil
		dragging = false
	end
end)

dragInputConnection = UserInputService.InputChanged:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
		if isDraggingSlider and activeSliderUpdater and activeSliderTrack then
			applySliderAtPosition(activeSliderTrack, activeSliderUpdater, input.Position.X)
		elseif dragging and dragStart and startPos then
			local delta = input.Position - dragStart
			frame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
		end
	end
end)

-- ==========================================
-- FUNÇÕES AUXILIARES DO VEÍCULO
-- ==========================================
local function getMainPart(seat)
	if not seat then return nil end
	if seat.Parent and seat.Parent:IsA("Model") and seat.Parent.PrimaryPart then
		return seat.Parent.PrimaryPart
	end
	return seat
end

local function getPhysicalSpeed(seat)
	local mainPart = getMainPart(seat)
	if not mainPart then return 0 end
	local vel = mainPart.AssemblyLinearVelocity
	local horizontalMag = Vector3.new(vel.X, 0, vel.Z).Magnitude
	return math.floor(horizontalMag * 0.91)
end

local function hopCar()
	local mainPart = getMainPart(currentSeat)
	if not mainPart then return end
	local vel = mainPart.AssemblyLinearVelocity
	mainPart.AssemblyLinearVelocity = Vector3.new(vel.X, math.max(vel.Y, 0) + HOP_IMPULSE, vel.Z)
end

local function resetCameraFov(dt)
	local cam = workspace.CurrentCamera
	if not cam then return end
	if dt then
		cam.FieldOfView = cam.FieldOfView + (defaultFov - cam.FieldOfView) * math.clamp(10 * dt, 0, 1)
	else
		cam.FieldOfView = defaultFov
	end
end

local function updateLimiterVisual()
	if speedLimiterEnabled then
		limiterBtn.Text = string.format("LIMITADOR (%d km/h): ON", speedLimitValue)
		limiterBtn.BackgroundColor3 = Color3.fromRGB(200, 75, 75)
		limiterBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	else
		limiterBtn.Text = "LIMITADOR DE VELOCIDADE: OFF"
		limiterBtn.BackgroundColor3 = Color3.fromRGB(45, 45, 62)
		limiterBtn.TextColor3 = Color3.fromRGB(220, 220, 235)
	end
end

local function disableCruise()
	cruiseEnabled = false
	cruiseBtn.Text = "CRUISE VELOCIDADE: OFF"
	cruiseBtn.BackgroundColor3 = Color3.fromRGB(40, 160, 90)
end

-- ==========================================
-- FÍSICA PRINCIPAL DO VEÍCULO
-- ==========================================
local function applyVehiclePhysics(seat, dt)
	if not seat or not seat.Parent then return end

	local car = seat.Parent
	local mainPart = getMainPart(seat)
	if not mainPart then return end

	if antiLagCooldown > 0 then
		antiLagCooldown = math.max(0, antiLagCooldown - dt)
	end

	seat.MaxSpeed = 9999

	local forwardVector = seat.CFrame.LookVector
	local rightVector = seat.CFrame.RightVector
	local upVector = seat.CFrame.UpVector
	local currentVel = mainPart.AssemblyLinearVelocity
	local currentSpeedKmh = getPhysicalSpeed(seat)

	-- Atualiza os parâmetros do A-Chassis Tune em tempo real
	syncVehicleTune(currentSpeedKmh)

	local hasAChassis, engineOn, gear, throttleVal = getVehicleDriveState(seat)

	local keyW = UserInputService:IsKeyDown(Enum.KeyCode.W) or UserInputService:IsKeyDown(Enum.KeyCode.Up)
	local keyS = UserInputService:IsKeyDown(Enum.KeyCode.S) or UserInputService:IsKeyDown(Enum.KeyCode.Down)
	local isBraking = UserInputService:IsKeyDown(Enum.KeyCode.Space) or (keyS and (not hasAChassis or gear >= 0))
	local holdingPanic = panicStopEnabled and UserInputService:IsKeyDown(Enum.KeyCode.F)

	local steerLeft = UserInputService:IsKeyDown(Enum.KeyCode.A) or UserInputService:IsKeyDown(Enum.KeyCode.Left)
	local steerRight = UserInputService:IsKeyDown(Enum.KeyCode.D) or UserInputService:IsKeyDown(Enum.KeyCode.Right)

	local isForwardDrive = false
	local isReverseDrive = false

	if hasAChassis then
		if engineOn and gear ~= 0 then
			if gear > 0 then
				isForwardDrive = (throttleVal > 0.05) or keyW
			elseif gear < 0 then
				isReverseDrive = (throttleVal > 0.05) or keyW or keyS
			end
		end
	else
		isForwardDrive = (throttleVal > 0.05) or (keyW and not keyS)
		isReverseDrive = (throttleVal < -0.05) or (keyS and not keyW)
	end

	local vel = currentVel

	-- PANIC STOP (segurar F)
	if holdingPanic then
		vel = vel * math.clamp(1 - (14 * dt), 0, 1)
		if vel.Magnitude < 2 then
			vel = Vector3.new(0, vel.Y, 0)
		end
	end

	-- MERCEDES MAYBACH BOUNCE MODE
	if maybachBounceEnabled then
		bounceTimer = bounceTimer + dt * (1.6 * bounceSpeed)
		local bounceWave = math.sin(bounceTimer)
		local rollWave = math.cos(bounceTimer * 0.5)
		applySuspensionProps(car, suspensionOffset + (bounceWave * bounceDistance), stiffnessFactor, dampingFactor)
		vel = vel + Vector3.new(0, bounceWave * (bounceDistance * 18) * dt, 0)
		mainPart.AssemblyAngularVelocity = mainPart.AssemblyAngularVelocity
			+ (forwardVector * rollWave * (bounceDistance * 1.1) * dt)
			+ (rightVector * bounceWave * (bounceDistance * 0.65) * dt)
	end

	-- ANTI-ROLL / DOWNFORCE
	if antiRollEnabled and vel.Magnitude > 10 then
		vel = vel - Vector3.new(0, 20 * dt, 0)
		local angVel = mainPart.AssemblyAngularVelocity
		mainPart.AssemblyAngularVelocity = Vector3.new(angVel.X * 0.85, angVel.Y, angVel.Z * 0.85)
	end

	-- AUTO LEVEL
	if autoLevelEnabled then
		local angVel = mainPart.AssemblyAngularVelocity
		mainPart.AssemblyAngularVelocity = Vector3.new(angVel.X * 0.78, angVel.Y, angVel.Z * 0.78)
	end

	-- ALINHAR RODA / DIREÇÃO
	if centerSteerEnabled and not steerLeft and not steerRight then
		local angVel = mainPart.AssemblyAngularVelocity
		mainPart.AssemblyAngularVelocity = Vector3.new(angVel.X, angVel.Y * 0.72, angVel.Z)
	end

	-- POUSO SUAVE
	if softLandingEnabled and vel.Y < -25 then
		vel = Vector3.new(vel.X, vel.Y * math.clamp(1 - (5 * dt), 0.2, 1), vel.Z)
	end

	-- ESTABILIZADOR DE CURVA
	if cornerGripEnabled and currentSpeedKmh > 20 and (steerLeft or steerRight) then
		local lateralSpeed = vel:Dot(rightVector)
		vel = vel - (rightVector * lateralSpeed * math.clamp(4.5 * dt, 0, 0.8))
	end

	-- CONTRA-ESTERÇO ASSISTIDO
	if counterSteerEnabled and currentSpeedKmh > 30 then
		local lateralSpeed = vel:Dot(rightVector)
		if math.abs(lateralSpeed) > 6 and not steerLeft and not steerRight then
			local corrYaw = math.clamp(-lateralSpeed * 0.04, -1.5, 1.5)
			mainPart.AssemblyAngularVelocity = mainPart.AssemblyAngularVelocity + (upVector * corrYaw * dt * 10)
		end
	end

	-- ÂNGULO DE ESTERÇO EXTRA
	if extraLockEnabled and currentSpeedKmh > 5 then
		if steerLeft then
			mainPart.AssemblyAngularVelocity = mainPart.AssemblyAngularVelocity + (upVector * 1.1 * dt * 10)
		elseif steerRight then
			mainPart.AssemblyAngularVelocity = mainPart.AssemblyAngularVelocity - (upVector * 1.1 * dt * 10)
		end
	end

	-- AWD ASSIST (apenas com motor ligado e marcha engatada)
	if awdAssistEnabled and vel.Y < -2 then
		if isForwardDrive then
			vel = vel + (forwardVector * 18 * dt) + (upVector * 6 * dt)
		elseif isReverseDrive then
			vel = vel - (forwardVector * 18 * dt) + (upVector * 6 * dt)
		end
	end

	-- ANTI-LAG (apenas com motor ligado e marcha engatada para frente)
	if antiLagEnabled and isForwardDrive and not lastAccelState and antiLagCooldown <= 0 then
		vel = vel + (forwardVector * 10)
		antiLagCooldown = 0.6
	end

	-- CRUISE DE VELOCIDADE vs FALLBACK PARA CARROS SEM A-CHASSIS TUNE
	if cruiseEnabled then
		if isBraking or (hasAChassis and (not engineOn or gear <= 0)) then
			disableCruise()
		else
			local targetStuds = targetCruiseSpeed / 0.91
			local horizontalVel = Vector3.new(vel.X, 0, vel.Z)
			local currentStuds = horizontalVel.Magnitude
			local newStuds = currentStuds + (targetStuds - currentStuds) * math.clamp(4 * dt, 0, 1)
			local flatForward = Vector3.new(forwardVector.X, 0, forwardVector.Z)
			if flatForward.Magnitude > 0.001 then
				local desiredHorizontalVel = flatForward.Unit * newStuds
				vel = Vector3.new(desiredHorizontalVel.X, vel.Y, desiredHorizontalVel.Z)
			end
		end
	elseif #carCache.tuneTables == 0 and isForwardDrive then
		-- Fallback apenas se o carro não tiver módulo A-Chassis Tune
		local accelRate = (turboMultiplier - 1.0) * 45 + (topSpeedMultiplier - 1.0) * 35
		if accelRate > 0 then
			vel = vel + (forwardVector * accelRate * dt)
		end
	end

	-- MODO PASSEIO SUAVE
	if cruisingSmoothEnabled and isForwardDrive then
		local targetCap = 95 / 0.91
		local horiz = Vector3.new(vel.X, 0, vel.Z)
		if horiz.Magnitude > targetCap then
			local capped = horiz.Unit * targetCap
			vel = Vector3.new(capped.X, vel.Y, capped.Z)
		end
	end

	-- LIMITADOR DE VELOCIDADE
	if speedLimiterEnabled and speedLimitValue > 0 then
		local maxStuds = speedLimitValue / 0.91
		local horiz = Vector3.new(vel.X, 0, vel.Z)
		if horiz.Magnitude > maxStuds then
			local limited = horiz.Unit * maxStuds
			vel = Vector3.new(limited.X, vel.Y, limited.Z)
		end
	end

	mainPart.AssemblyLinearVelocity = vel

	-- FOV DINÂMICO DE VELOCIDADE
	local cam = workspace.CurrentCamera
	if cam then
		if speedFovEnabled then
			local boostFov = math.clamp(currentSpeedKmh * 0.08, 0, 22)
			local targetFov = defaultFov + boostFov
			cam.FieldOfView = cam.FieldOfView + (targetFov - cam.FieldOfView) * math.clamp(6 * dt, 0, 1)
		else
			resetCameraFov(dt)
		end
	end

	lastAccelState = isForwardDrive
end

-- ==========================================
-- EVENTOS DE BOTÕES E INTERAÇÃO
-- ==========================================
local function stop0100Test()
	testArmed = false
	isMeasuring = false
	readyToStart = false
	reached100 = false
	reachedLaunchSpeed = false
	startTestBtn.Text = "INICIAR TESTE 0-100 / 200"
	startTestBtn.BackgroundColor3 = Color3.fromRGB(0, 122, 255)
	status0100Label.Text = "Pronto para medir"
	status0100Label.TextColor3 = Color3.fromRGB(150, 150, 165)
end

flipBtn.MouseButton1Click:Connect(function()
	if not currentSeat or not currentSeat.Parent then return end
	local car = currentSeat.Parent
	local currentPos = car:GetPivot().Position
	local _, yRot, _ = car:GetPivot():ToEulerAnglesYXZ()
	car:PivotTo(CFrame.new(currentPos + Vector3.new(0, 5, 0)) * CFrame.Angles(0, yRot, 0))
	for _, part in ipairs(car:GetDescendants()) do
		if part:IsA("BasePart") then
			part.AssemblyLinearVelocity = Vector3.zero
			part.AssemblyAngularVelocity = Vector3.zero
		end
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
		syncVehicleTune()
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
bindToggle(limiterBtn, function() return speedLimiterEnabled end, function(v)
	speedLimiterEnabled = v
	local num = tonumber(cruiseInput.Text)
	if num and num > 0 and num <= 999 then
		targetCruiseSpeed = math.floor(num)
	end
	speedLimitValue = targetCruiseSpeed
end, "LIMITADOR DE VELOCIDADE: ON", "LIMITADOR DE VELOCIDADE: OFF", Color3.fromRGB(200, 75, 75), function()
	updateLimiterVisual()
end)
bindToggle(revBoostBtn, function() return reverseBoostEnabled end, function(v) reverseBoostEnabled = v end, "BOOST DE RÉ: ON", "BOOST DE RÉ: OFF", Color3.fromRGB(185, 120, 45))
bindToggle(cornerGripBtn, function() return cornerGripEnabled end, function(v) cornerGripEnabled = v end, "ESTABILIZADOR DE CURVA: ON", "ESTABILIZADOR DE CURVA: OFF", Color3.fromRGB(40, 165, 155))
bindToggle(counterSteerBtn, function() return counterSteerEnabled end, function(v) counterSteerEnabled = v end, "CONTRA-ESTERÇO ASSISTIDO: ON", "CONTRA-ESTERÇO ASSISTIDO: OFF", Color3.fromRGB(65, 130, 210))
bindToggle(extraLockBtn, function() return extraLockEnabled end, function(v) extraLockEnabled = v end, "ÂNGULO DE ESTERÇO EXTRA: ON", "ÂNGULO DE ESTERÇO EXTRA: OFF", Color3.fromRGB(145, 95, 210))
bindToggle(autoLevelBtn, function() return autoLevelEnabled end, function(v) autoLevelEnabled = v end, "NIVELAMENTO AUTOMÁTICO: ON", "NIVELAMENTO AUTOMÁTICO: OFF", Color3.fromRGB(70, 150, 195))
bindToggle(panicStopBtn, function() return panicStopEnabled end, function(v) panicStopEnabled = v end, "FRENAGEM EMERGÊNCIA [F]: ON", "FRENAGEM EMERGÊNCIA [F]: OFF", Color3.fromRGB(215, 55, 55))
bindToggle(centerSteerBtn, function() return centerSteerEnabled end, function(v) centerSteerEnabled = v end, "ALINHAR DIREÇÃO: ON", "ALINHAR DIREÇÃO: OFF", Color3.fromRGB(85, 155, 120))
bindToggle(softLandBtn, function() return softLandingEnabled end, function(v) softLandingEnabled = v end, "POUSO SUAVE: ON", "POUSO SUAVE: OFF", Color3.fromRGB(95, 125, 200))
bindToggle(smoothCruiseBtn, function() return cruisingSmoothEnabled end, function(v) cruisingSmoothEnabled = v end, "MODO PASSEIO SUAVE: ON", "MODO PASSEIO SUAVE: OFF", Color3.fromRGB(75, 165, 135))
bindToggle(speedFovBtn, function() return speedFovEnabled end, function(v) speedFovEnabled = v end, "FOV DINÂMICO VELOCIDADE: ON", "FOV DINÂMICO VELOCIDADE: OFF", Color3.fromRGB(60, 145, 205), function(v)
	if not v then
		resetCameraFov()
	end
end)

startTestBtn.MouseButton1Click:Connect(function()
	if testArmed or isMeasuring then
		stop0100Test()
	else
		testArmed = true
		reached100 = false
		readyToStart = false
		reachedLaunchSpeed = false
		timerLabel.Text = "0.000 s"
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
		cruiseBtn.Text = "CRUISE VELOCIDADE: ON"
		cruiseBtn.BackgroundColor3 = Color3.fromRGB(220, 60, 60)
		updateLimiterVisual()
	else
		disableCruise()
	end
end)

cruiseInput:GetPropertyChangedSignal("Text"):Connect(function()
	local num = tonumber(cruiseInput.Text)
	if num and num > 0 and num <= 999 then
		targetCruiseSpeed = math.floor(num)
		speedLimitValue = targetCruiseSpeed
		if speedLimiterEnabled then
			updateLimiterVisual()
		end
	end
end)

cruiseInput.FocusLost:Connect(function()
	local num = tonumber(cruiseInput.Text)
	if num and num > 0 and num <= 999 then
		targetCruiseSpeed = math.floor(num)
		speedLimitValue = targetCruiseSpeed
		cruiseInput.Text = tostring(targetCruiseSpeed)
	else
		cruiseInput.Text = tostring(targetCruiseSpeed)
	end
	updateLimiterVisual()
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
	end
end)

-- Detecta quando o painel A-Chassis Interface aparece no PlayerGui após sentar
guiChildAddedConnection = playerGui.ChildAdded:Connect(function(child)
	if child.Name == "A-Chassis Interface" and currentSeat and currentSeat.Parent then
		task.defer(function()
			carCache.tuneTables = collectTuneTables(currentSeat.Parent)
			syncVehicleTune()
		end)
	end
end)

-- ==========================================
-- LOOP PRINCIPAL (RENDER STEPPED)
-- ==========================================
local function onRender(rawDt)
	local dt = math.clamp(rawDt, 0.001, 0.05)

	rgbHue = (rgbHue + dt * 0.25) % 1
	local rgbColor = Color3.fromHSV(rgbHue, 0.85, 1)

	-- RGB UI sempre ativo
	stroke.Color = rgbColor
	titleLabel.TextColor3 = rgbColor
	turboFill.BackgroundColor3 = rgbColor

	if not currentSeat or not currentSeat.Parent then
		updateSignalHud(dt, nil)
		resetCameraFov(dt)
		return
	end

	updateSignalHud(dt, currentSeat.Parent)
	applyVehiclePhysics(currentSeat, dt)

	local mainPart = getMainPart(currentSeat)
	local nowPos = mainPart and mainPart.Position
	if nowPos then
		if lastPos then
			local stepDist = (nowPos - lastPos).Magnitude * 0.28
			if stepDist < 20 then
				totalDistanceMeters = totalDistanceMeters + stepDist
			end
		end
		lastPos = nowPos
	end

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
			if isMeasuring and reachedLaunchSpeed then
				isMeasuring = false
				reached100 = false
				reachedLaunchSpeed = false
				timerLabel.Text = "0.000 s"
			end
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
			reachedLaunchSpeed = false
			startTime = os.clock()
			status0100Label.Text = "Medindo 0-100 / 200..."
			status0100Label.TextColor3 = Color3.fromRGB(255, 200, 50)
		end

		if isMeasuring then
			if speedKmh >= 10 then
				reachedLaunchSpeed = true
			end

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
				reachedLaunchSpeed = false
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
seatCheckConnection = RunService.Heartbeat:Connect(function()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart

	if seat and seat:IsA("VehicleSeat") then
		if currentSeat ~= seat then
			currentSeat = seat
			lastPos = nil
			antiLagCooldown = 0
			buildCarCache(seat.Parent)
			syncVehicleTune()
			disableCruise()
			stop0100Test()
			screenGui.Enabled = true

			if workspace.CurrentCamera then
				defaultFov = workspace.CurrentCamera.FieldOfView
			end

			if suspensionOffset ~= 0 or stiffnessFactor ~= 1 or dampingFactor ~= 1 then
				syncSuspension(seat.Parent)
			end

			if renderConnection then renderConnection:Disconnect() end
			renderConnection = RunService.RenderStepped:Connect(onRender)
		end
	else
		if currentSeat then
			updateCarTurnLights(currentSeat.Parent, false, false)
			currentSeat = nil
			lastPos = nil
			antiLagCooldown = 0
			isDraggingSlider = false
			activeSliderUpdater = nil
			activeSliderTrack = nil
			dragging = false
			disableCruise()
			stop0100Test()
			resetCameraFov()
			screenGui.Enabled = false

			if renderConnection then
				renderConnection:Disconnect()
				renderConnection = nil
			end
		end
	end
end)

_G.MigScriptsAChassisCleanup = function()
	if renderConnection then renderConnection:Disconnect() end
	if seatCheckConnection then seatCheckConnection:Disconnect() end
	if guiChildAddedConnection then guiChildAddedConnection:Disconnect() end
	if dragInputConnection then dragInputConnection:Disconnect() end
	if inputBeganConnection then inputBeganConnection:Disconnect() end
	if inputEndedConnection then inputEndedConnection:Disconnect() end
	if screenGui then screenGui:Destroy() end
endlocal Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- Limpeza segura de execução anterior (evita duplicar teclas e loops)
if _G.MigScriptsAChassisCleanup then
	pcall(_G.MigScriptsAChassisCleanup)
end

-- Configurações e Estado
local GUI_POSITION = UDim2.new(0.5, -160, 0.04, 0)
local HOP_IMPULSE = 75

local currentSeat = nil
local renderConnection = nil
local seatCheckConnection = nil
local guiChildAddedConnection = nil
local dragInputConnection = nil
local inputBeganConnection = nil
local inputEndedConnection = nil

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
local reachedLaunchSpeed = false
local topSpeedRecord = 0

-- Telemetria
local totalDistanceMeters = 0
local speedSampleSum = 0
local speedSampleCount = 0
local lastPos = nil

local dragging, dragStart, startPos = false, nil, nil
local isDraggingSlider = false
local activeSliderUpdater = nil
local activeSliderTrack = nil

-- Variáveis dos Sliders
local topSpeedMultiplier = 1.0
local turboMultiplier = 1.0
local suspensionOffset = 0.0
local savedSuspensionOffset = 0.0
local bounceSpeed = 2.0
local bounceDistance = 0.12
local stiffnessFactor = 1.0
local dampingFactor = 1.0
local speedLimitValue = targetCruiseSpeed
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
local speedFovEnabled = false
local telemetryEnabled = true

local antiRollEnabled = false
local maybachBounceEnabled = false
local rgbHue = 0
local bounceTimer = 0
local lastAccelState = false
local antiLagCooldown = 0
local defaultFov = (workspace.CurrentCamera and workspace.CurrentCamera.FieldOfView) or 70

-- Cache de peças e Tune do veículo atual
local originalTuneMap = setmetatable({}, { __mode = "k" })
local carCache = {
	car = nil,
	springs = {},
	constraints = {},
	turnLights = {},
	tuneTables = {}
}

-- ==========================================
-- SETAS (Z / C) E ALERTA (X)
-- ==========================================
local signalMode = "NONE" -- "NONE", "LEFT", "RIGHT", "HAZARD"
local blinkTimer = 0
local blinkOn = false
local lastAppliedLeft = nil
local lastAppliedRight = nil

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
	btn.Size = UDim2.new(0.92, 0, 0, height or 31)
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
-- SLIDERS
-- ==========================================
createLabel(scroll, "TopMultTitle", "VELOCIDADE MÁXIMA DO CARRO (1.0x - 3.0x)", UDim2.new(1, 0, 0, 13), UDim2.new(0, 0, 0, 6), Color3.fromRGB(180, 180, 200), 9.5, Enum.Font.GothamBold)
local topMultValLabel = createLabel(scroll, "TopMultValue", "1.0x (Original)", UDim2.new(1, 0, 0, 15), UDim2.new(0, 0, 0, 20), Color3.fromRGB(255, 110, 110), 12, Enum.Font.GothamBlack)
local topMultTrack, topMultFill, topMultKnob = createSlider(scroll, 39, 0, Color3.fromRGB(235, 75, 85))

createLabel(scroll, "TurboTitle", "TURBO / POTÊNCIA DO MOTOR (1x - 5x)", UDim2.new(1, 0, 0, 13), UDim2.new(0, 0, 0, 56), Color3.fromRGB(180, 180, 200), 9.5, Enum.Font.GothamBold)
local turboValLabel = createLabel(scroll, "TurboValue", "1.0x", UDim2.new(1, 0, 0, 15), UDim2.new(0, 0, 0, 70), Color3.fromRGB(0, 220, 255), 12, Enum.Font.GothamBlack)
local turboTrack, turboFill, turboKnob = createSlider(scroll, 89, 0, Color3.fromRGB(0, 170, 255))

createLabel(scroll, "SuspTitle", "ALTURA DA SUSPENSÃO (-1.0 a +1.5)", UDim2.new(1, 0, 0, 13), UDim2.new(0, 0, 0, 106), Color3.fromRGB(180, 180, 200), 9.5, Enum.Font.GothamBold)
local suspValLabel = createLabel(scroll, "SuspValue", "0.00 (Normal)", UDim2.new(1, 0, 0, 15), UDim2.new(0, 0, 0, 120), Color3.fromRGB(100, 255, 170), 12, Enum.Font.GothamBlack)
local suspTrack, suspFill, suspKnob = createSlider(scroll, 139, 0.4, Color3.fromRGB(50, 210, 130))

createLabel(scroll, "BounceSpeedTitle", "VELOCIDADE DO BOUNCE (1.0x - 5.0x)", UDim2.new(1, 0, 0, 13), UDim2.new(0, 0, 0, 156), Color3.fromRGB(180, 180, 200), 9.5, Enum.Font.GothamBold)
local bounceSpeedValLabel = createLabel(scroll, "BounceSpeedValue", "2.0x", UDim2.new(1, 0, 0, 15), UDim2.new(0, 0, 0, 170), Color3.fromRGB(255, 200, 80), 12, Enum.Font.GothamBlack)
local bounceSpeedTrack, bounceSpeedFill, bounceSpeedKnob = createSlider(scroll, 189, 0.25, Color3.fromRGB(225, 165, 45))

createLabel(scroll, "BounceDistTitle", "DISTÂNCIA DO BOUNCE (0.05 - 0.60)", UDim2.new(1, 0, 0, 13), UDim2.new(0, 0, 0, 206), Color3.fromRGB(180, 180, 200), 9.5, Enum.Font.GothamBold)
local bounceDistValLabel = createLabel(scroll, "BounceDistValue", "0.12", UDim2.new(1, 0, 0, 15), UDim2.new(0, 0, 0, 220), Color3.fromRGB(255, 140, 190), 12, Enum.Font.GothamBlack)
local bounceDistTrack, bounceDistFill, bounceDistKnob = createSlider(scroll, 239, 0.127, Color3.fromRGB(215, 95, 155))

createLabel(scroll, "StiffTitle", "RIGIDEZ DA SUSPENSÃO (0.5x - 2.0x)", UDim2.new(1, 0, 0, 13), UDim2.new(0, 0, 0, 256), Color3.fromRGB(180, 180, 200), 9.5, Enum.Font.GothamBold)
local stiffValLabel = createLabel(scroll, "StiffValue", "1.0x", UDim2.new(1, 0, 0, 15), UDim2.new(0, 0, 0, 270), Color3.fromRGB(160, 190, 255), 12, Enum.Font.GothamBlack)
local stiffTrack, stiffFill, stiffKnob = createSlider(scroll, 289, 0.333, Color3.fromRGB(100, 140, 240))

createLabel(scroll, "DampTitle", "AMORTECIMENTO (0.5x - 2.0x)", UDim2.new(1, 0, 0, 13), UDim2.new(0, 0, 0, 306), Color3.fromRGB(180, 180, 200), 9.5, Enum.Font.GothamBold)
local dampValLabel = createLabel(scroll, "DampValue", "1.0x", UDim2.new(1, 0, 0, 15), UDim2.new(0, 0, 0, 320), Color3.fromRGB(180, 240, 160), 12, Enum.Font.GothamBlack)
local dampTrack, dampFill, dampKnob = createSlider(scroll, 339, 0.333, Color3.fromRGB(110, 195, 110))

createDivider(scroll, 358)

-- CRUISE DE VELOCIDADE + LIMITADOR
local cruiseInput = Instance.new("TextBox")
cruiseInput.Size = UDim2.new(0.28, 0, 0, 30)
cruiseInput.Position = UDim2.new(0.04, 0, 0, 366)
cruiseInput.BackgroundColor3 = Color3.fromRGB(30, 30, 42)
cruiseInput.PlaceholderText = "km/h"
cruiseInput.Text = tostring(targetCruiseSpeed)
cruiseInput.TextColor3 = Color3.fromRGB(255, 255, 255)
cruiseInput.TextSize = 12
cruiseInput.Font = Enum.Font.GothamBold
cruiseInput.ClearTextOnFocus = false
cruiseInput.BorderSizePixel = 0
cruiseInput.Parent = scroll
Instance.new("UICorner", cruiseInput).CornerRadius = UDim.new(0, 7)

local cruiseBtn = Instance.new("TextButton")
cruiseBtn.Size = UDim2.new(0.62, 0, 0, 30)
cruiseBtn.Position = UDim2.new(0.34, 0, 0, 366)
cruiseBtn.BackgroundColor3 = Color3.fromRGB(40, 160, 90)
cruiseBtn.Text = "CRUISE VELOCIDADE: OFF"
cruiseBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
cruiseBtn.TextSize = 11
cruiseBtn.Font = Enum.Font.GothamBold
cruiseBtn.BorderSizePixel = 0
cruiseBtn.Parent = scroll
Instance.new("UICorner", cruiseBtn).CornerRadius = UDim.new(0, 7)

createDivider(scroll, 404)

-- BOTÕES GRANDES
local btnY = 412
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
local speedFovBtn      = nextFullBtn("FOV DINÂMICO VELOCIDADE: OFF")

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

scroll.CanvasSize = UDim2.new(0, 0, 0, testY + 215)
frame.Size = EXPANDED_SIZE

-- ==========================================
-- MODIFICAÇÃO DIRETA DO A-CHASSIS TUNE
-- ==========================================
local TUNE_NUMERIC_FIELDS = {
	"Horsepower", "PeakTorque", "IdleTorque", "RevAccel",
	"Redline", "PeakRPM", "ShiftRPM", "FinalDrive",
	"BrakeForce", "FBrakeForce", "RBrakeForce", "PBrakeForce",
	"SteerInner", "SteerOuter"
}

local function snapshotTuneTable(tune)
	if originalTuneMap[tune] then return originalTuneMap[tune] end
	local snap = {}
	for _, field in ipairs(TUNE_NUMERIC_FIELDS) do
		if type(tune[field]) == "number" then
			snap[field] = tune[field]
		end
	end
	if type(tune.Ratios) == "table" then
		snap.Ratios = {}
		for i, v in ipairs(tune.Ratios) do
			snap.Ratios[i] = v
		end
	end
	originalTuneMap[tune] = snap
	return snap
end

local function collectTuneTables(car)
	local found = {}
	local seenMods = {}
	local seenTables = {}

	local function tryLoad(mod)
		if mod and mod:IsA("ModuleScript") and not seenMods[mod] then
			seenMods[mod] = true
			local ok, res = pcall(require, mod)
			if ok and type(res) == "table" and not seenTables[res] then
				if res.FinalDrive or res.Horsepower or res.PeakTorque or res.Redline or res.Ratios then
					seenTables[res] = true
					snapshotTuneTable(res)
					table.insert(found, res)
				end
			end
		end
	end

	if car then
		tryLoad(car:FindFirstChild("A-Chassis Tune", true))
		for _, d in ipairs(car:GetDescendants()) do
			if d:IsA("ModuleScript") then
				local n = string.lower(d.Name)
				if string.find(n, "tune") or string.find(n, "chassis") then
					tryLoad(d)
				end
			end
		end
	end

	local interface = playerGui:FindFirstChild("A-Chassis Interface")
	if interface then
		tryLoad(interface:FindFirstChild("A-Chassis Tune", true))
		for _, d in ipairs(interface:GetDescendants()) do
			if d:IsA("ModuleScript") then
				local n = string.lower(d.Name)
				if string.find(n, "tune") or string.find(n, "chassis") then
					tryLoad(d)
				end
			end
		end
	end

	return found
end

local function syncVehicleTune(currentSpeedKmh)
	if not currentSeat or not currentSeat.Parent then return end
	if #carCache.tuneTables == 0 then
		carCache.tuneTables = collectTuneTables(currentSeat.Parent)
	end

	local spd = currentSpeedKmh or 0

	-- Divide o ganho de velocidade máxima entre RPM (raiz) e FinalDrive (1 / raiz)
	-- Assim a velocidade final sobe exatamente em `topSpeedMultiplier` sem distorcer o som do motor
	local rpmMult = math.sqrt(topSpeedMultiplier)
	local driveDivisor = math.sqrt(topSpeedMultiplier)

	-- Potência total combinando Turbo + compensação para empurrar a nova final + modos de torque
	local powerMult = turboMultiplier * (1 + (topSpeedMultiplier - 1) * 0.65)
	if lowEndTorqueEnabled and spd < 80 then
		powerMult = powerMult * 1.45
	end
	if topEndPushEnabled and spd >= 160 then
		powerMult = powerMult * 1.40
	end
	if reverseBoostEnabled then
		-- Só aplica ganho extra de ré se estiver em marcha ré
		local interface = playerGui:FindFirstChild("A-Chassis Interface")
		local gearObj = interface and interface:FindFirstChild("Values") and interface.Values:FindFirstChild("Gear")
		if gearObj and gearObj.Value < 0 then
			powerMult = powerMult * 1.8
		end
	end

	-- Relação do diferencial (FinalDrive)
	local finalDriveMult = 1 / driveDivisor
	if shortGearEnabled then
		finalDriveMult = finalDriveMult * 1.25
	end
	if topEndPushEnabled then
		finalDriveMult = finalDriveMult * 0.78
	end

	-- Freios (Panic Stop)
	local holdingPanic = panicStopEnabled and UserInputService:IsKeyDown(Enum.KeyCode.F)
	local brakeMult = holdingPanic and 3.5 or 1.0

	-- Esterço extra
	local steerMult = extraLockEnabled and 1.35 or 1.0

	for _, tune in ipairs(carCache.tuneTables) do
		local orig = originalTuneMap[tune]
		if orig then
			if orig.Horsepower then tune.Horsepower = orig.Horsepower * powerMult end
			if orig.PeakTorque then tune.PeakTorque = orig.PeakTorque * powerMult end
			if orig.IdleTorque then tune.IdleTorque = orig.IdleTorque * math.max(1, powerMult * 0.7) end
			if orig.RevAccel then tune.RevAccel = orig.RevAccel * math.max(1, turboMultiplier * 0.85) end

			if orig.Redline then tune.Redline = orig.Redline * rpmMult end
			if orig.PeakRPM then tune.PeakRPM = orig.PeakRPM * rpmMult end
			if orig.ShiftRPM then tune.ShiftRPM = orig.ShiftRPM * rpmMult end

			if orig.FinalDrive then tune.FinalDrive = orig.FinalDrive * finalDriveMult end

			if orig.Ratios and type(tune.Ratios) == "table" then
				for i, origRatio in ipairs(orig.Ratios) do
					if i == 1 and reverseBoostEnabled then
						-- Índice 1 no A-Chassis é a marcha Ré: relação mais longa = ré mais rápida
						tune.Ratios[i] = origRatio * 0.65
					else
						tune.Ratios[i] = origRatio
					end
				end
			end

			if orig.BrakeForce then tune.BrakeForce = orig.BrakeForce * brakeMult end
			if orig.FBrakeForce then tune.FBrakeForce = orig.FBrakeForce * brakeMult end
			if orig.RBrakeForce then tune.RBrakeForce = orig.RBrakeForce * brakeMult end
			if orig.PBrakeForce then tune.PBrakeForce = orig.PBrakeForce * brakeMult end

			if orig.SteerInner then tune.SteerInner = math.min(75, orig.SteerInner * steerMult) end
			if orig.SteerOuter then tune.SteerOuter = math.min(70, orig.SteerOuter * steerMult) end
		end
	end
end

-- ==========================================
-- CACHE DE PEÇAS DO VEÍCULO (ZERO LAG)
-- ==========================================
local function buildCarCache(car)
	carCache.car = car
	table.clear(carCache.springs)
	table.clear(carCache.constraints)
	table.clear(carCache.turnLights)
	carCache.tuneTables = collectTuneTables(car)
	lastAppliedLeft = nil
	lastAppliedRight = nil

	if not car then return end

	for _, inst in ipairs(car:GetDescendants()) do
		if inst:IsA("SpringConstraint") then
			if not inst:GetAttribute("OrigLength") then inst:SetAttribute("OrigLength", inst.FreeLength) end
			if not inst:GetAttribute("OrigStiffness") then inst:SetAttribute("OrigStiffness", inst.Stiffness) end
			if not inst:GetAttribute("OrigDamping") then inst:SetAttribute("OrigDamping", inst.Damping) end
			table.insert(carCache.springs, inst)
		elseif inst:IsA("CylindricalConstraint") or inst:IsA("PrismaticConstraint") then
			if not inst:GetAttribute("OrigTarget") then inst:SetAttribute("OrigTarget", inst.TargetPosition) end
			table.insert(carCache.constraints, inst)
		elseif inst:IsA("BasePart") then
			local n = string.lower(inst.Name)
			local isTurn = string.find(n, "blinker") or string.find(n, "indicator") or string.find(n, "seta") or string.find(n, "turn") or string.find(n, "hazard")
			if isTurn then
				local isLeft = string.find(n, "left") or string.find(n, "esq") or string.find(n, "turnl") or (string.match(n, "_l$") ~= nil) or (string.find(n, "_l_") ~= nil)
				local isRight = string.find(n, "right") or string.find(n, "dir") or string.find(n, "turnr") or (string.match(n, "_r$") ~= nil) or (string.find(n, "_r_") ~= nil)
				if isLeft or isRight then
					table.insert(carCache.turnLights, {
						part = inst,
						isLeft = isLeft,
						isRight = isRight,
						origColor = inst.Color,
						origMaterial = inst.Material
					})
				end
			end
		end
	end
end

local function ensureCarCache(car)
	if car and carCache.car ~= car then
		buildCarCache(car)
	end
end

-- ==========================================
-- LEITURA DO ESTADO DO A-CHASSIS (MOTOR E MARCHA)
-- ==========================================
local function getVehicleDriveState(seat)
	local interface = playerGui:FindFirstChild("A-Chassis Interface")
	local values = interface and interface:FindFirstChild("Values")

	if values then
		local isOnObj = values:FindFirstChild("IsOn")
		local rpmObj = values:FindFirstChild("RPM")
		local gearObj = values:FindFirstChild("Gear")
		local throttleObj = values:FindFirstChild("Throttle")

		local engineOn = true
		if isOnObj and isOnObj:IsA("BoolValue") then
			engineOn = isOnObj.Value
		elseif rpmObj and rpmObj:IsA("NumberValue") then
			engineOn = rpmObj.Value > 50
		end

		local gear = 1
		if gearObj and (gearObj:IsA("IntValue") or gearObj:IsA("NumberValue")) then
			gear = gearObj.Value
		end

		local throttle = 0
		if throttleObj and throttleObj:IsA("NumberValue") then
			throttle = throttleObj.Value
		end

		return true, engineOn, gear, throttle
	end

	return false, true, nil, seat and seat.ThrottleFloat or 0
end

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
		blinkTimer = 0
		blinkOn = true
	end
	lastAppliedLeft = nil
	lastAppliedRight = nil
end

local function updateCarTurnLights(car, showLeft, showRight)
	if not car then return end
	ensureCarCache(car)
	if lastAppliedLeft == showLeft and lastAppliedRight == showRight then return end
	lastAppliedLeft = showLeft
	lastAppliedRight = showRight

	local amber = Color3.fromRGB(255, 155, 0)
	for _, item in ipairs(carCache.turnLights) do
		local part = item.part
		if part and part.Parent then
			local active = (item.isLeft and showLeft) or (item.isRight and showRight)
			if active then
				part.Color = amber
				part.Material = Enum.Material.Neon
			else
				part.Color = item.origColor
				part.Material = item.origMaterial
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
-- LÓGICA DOS SLIDERS E SUSPENSÃO
-- ==========================================
local function applySuspensionProps(car, offset, stiff, damp)
	if not car then return end
	ensureCarCache(car)

	for _, inst in ipairs(carCache.springs) do
		if inst and inst.Parent then
			inst.FreeLength = math.max(0.15, (inst:GetAttribute("OrigLength") or inst.FreeLength) + offset)
			inst.Stiffness = (inst:GetAttribute("OrigStiffness") or inst.Stiffness) * stiff
			inst.Damping = (inst:GetAttribute("OrigDamping") or inst.Damping) * damp
		end
	end

	for _, inst in ipairs(carCache.constraints) do
		if inst and inst.Parent then
			inst.TargetPosition = (inst:GetAttribute("OrigTarget") or inst.TargetPosition) + offset
		end
	end
end

local function syncSuspension(car)
	applySuspensionProps(car, suspensionOffset, stiffnessFactor, dampingFactor)
end

local function updateTopSpeedMult(percentage)
	percentage = math.clamp(percentage, 0, 1)
	topSpeedMultiplier = 1.0 + (percentage * 2.0)
	local tag = (topSpeedMultiplier <= 1.02) and " (Original)" or ""
	topMultValLabel.Text = string.format("%.2fx%s", topSpeedMultiplier, tag)
	topMultKnob.Position = UDim2.new(percentage, -9, 0.5, -9)
	topMultFill.Size = UDim2.new(percentage, 0, 1, 0)
	syncVehicleTune()
end

local function updateTurbo(percentage)
	percentage = math.clamp(percentage, 0, 1)
	turboMultiplier = 1.0 + (percentage * 4.0)
	turboValLabel.Text = string.format("%.1fx", turboMultiplier)
	turboKnob.Position = UDim2.new(percentage, -9, 0.5, -9)
	turboFill.Size = UDim2.new(percentage, 0, 1, 0)
	syncVehicleTune()
end

local function updateSuspension(percentage)
	percentage = math.clamp(percentage, 0, 1)
	suspensionOffset = -1.0 + (percentage * 2.5)
	local tag = (math.abs(suspensionOffset) < 0.08) and " (Normal)" or (suspensionOffset < 0 and " (Baixa)" or " (Alta)")
	suspValLabel.Text = string.format("%+.2f%s", suspensionOffset, tag)
	suspKnob.Position = UDim2.new(percentage, -9, 0.5, -9)
	suspFill.Size = UDim2.new(percentage, 0, 1, 0)
	if currentSeat and currentSeat.Parent and not maybachBounceEnabled then
		syncSuspension(currentSeat.Parent)
	end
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
	if currentSeat and currentSeat.Parent and not maybachBounceEnabled then
		syncSuspension(currentSeat.Parent)
	end
end

local function updateDamping(percentage)
	percentage = math.clamp(percentage, 0, 1)
	dampingFactor = 0.5 + (percentage * 1.5)
	dampValLabel.Text = string.format("%.1fx", dampingFactor)
	dampKnob.Position = UDim2.new(percentage, -9, 0.5, -9)
	dampFill.Size = UDim2.new(percentage, 0, 1, 0)
	if currentSeat and currentSeat.Parent and not maybachBounceEnabled then
		syncSuspension(currentSeat.Parent)
	end
end

local function resetSuspension()
	updateSuspension(0.4)
	updateStiffness(0.333)
	updateDamping(0.333)
end

local function applySliderAtPosition(track, updater, posX)
	if not track or track.AbsoluteSize.X <= 0 then return end
	local pct = (posX - track.AbsolutePosition.X) / track.AbsoluteSize.X
	updater(pct)
end

local function registerSlider(track, knob, updater)
	knob.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			isDraggingSlider = true
			activeSliderUpdater = updater
			activeSliderTrack = track
		end
	end)
	track.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			isDraggingSlider = true
			activeSliderUpdater = updater
			activeSliderTrack = track
			applySliderAtPosition(track, updater, input.Position.X)
		end
	end)
end

registerSlider(topMultTrack, topMultKnob, updateTopSpeedMult)
registerSlider(turboTrack, turboKnob, updateTurbo)
registerSlider(suspTrack, suspKnob, updateSuspension)
registerSlider(bounceSpeedTrack, bounceSpeedKnob, updateBounceSpeed)
registerSlider(bounceDistTrack, bounceDistKnob, updateBounceDistance)
registerSlider(stiffTrack, stiffKnob, updateStiffness)
registerSlider(dampTrack, dampKnob, updateDamping)

inputEndedConnection = UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		isDraggingSlider = false
		activeSliderUpdater = nil
		activeSliderTrack = nil
		dragging = false
	end
end)

dragInputConnection = UserInputService.InputChanged:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
		if isDraggingSlider and activeSliderUpdater and activeSliderTrack then
			applySliderAtPosition(activeSliderTrack, activeSliderUpdater, input.Position.X)
		elseif dragging and dragStart and startPos then
			local delta = input.Position - dragStart
			frame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
		end
	end
end)

-- ==========================================
-- FUNÇÕES AUXILIARES DO VEÍCULO
-- ==========================================
local function getMainPart(seat)
	if not seat then return nil end
	if seat.Parent and seat.Parent:IsA("Model") and seat.Parent.PrimaryPart then
		return seat.Parent.PrimaryPart
	end
	return seat
end

local function getPhysicalSpeed(seat)
	local mainPart = getMainPart(seat)
	if not mainPart then return 0 end
	local vel = mainPart.AssemblyLinearVelocity
	local horizontalMag = Vector3.new(vel.X, 0, vel.Z).Magnitude
	return math.floor(horizontalMag * 0.91)
end

local function hopCar()
	local mainPart = getMainPart(currentSeat)
	if not mainPart then return end
	local vel = mainPart.AssemblyLinearVelocity
	mainPart.AssemblyLinearVelocity = Vector3.new(vel.X, math.max(vel.Y, 0) + HOP_IMPULSE, vel.Z)
end

local function resetCameraFov(dt)
	local cam = workspace.CurrentCamera
	if not cam then return end
	if dt then
		cam.FieldOfView = cam.FieldOfView + (defaultFov - cam.FieldOfView) * math.clamp(10 * dt, 0, 1)
	else
		cam.FieldOfView = defaultFov
	end
end

local function updateLimiterVisual()
	if speedLimiterEnabled then
		limiterBtn.Text = string.format("LIMITADOR (%d km/h): ON", speedLimitValue)
		limiterBtn.BackgroundColor3 = Color3.fromRGB(200, 75, 75)
		limiterBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	else
		limiterBtn.Text = "LIMITADOR DE VELOCIDADE: OFF"
		limiterBtn.BackgroundColor3 = Color3.fromRGB(45, 45, 62)
		limiterBtn.TextColor3 = Color3.fromRGB(220, 220, 235)
	end
end

local function disableCruise()
	cruiseEnabled = false
	cruiseBtn.Text = "CRUISE VELOCIDADE: OFF"
	cruiseBtn.BackgroundColor3 = Color3.fromRGB(40, 160, 90)
end

-- ==========================================
-- FÍSICA PRINCIPAL DO VEÍCULO
-- ==========================================
local function applyVehiclePhysics(seat, dt)
	if not seat or not seat.Parent then return end

	local car = seat.Parent
	local mainPart = getMainPart(seat)
	if not mainPart then return end

	if antiLagCooldown > 0 then
		antiLagCooldown = math.max(0, antiLagCooldown - dt)
	end

	seat.MaxSpeed = 9999

	local forwardVector = seat.CFrame.LookVector
	local rightVector = seat.CFrame.RightVector
	local upVector = seat.CFrame.UpVector
	local currentVel = mainPart.AssemblyLinearVelocity
	local currentSpeedKmh = getPhysicalSpeed(seat)

	-- Atualiza os parâmetros do A-Chassis Tune em tempo real
	syncVehicleTune(currentSpeedKmh)

	local hasAChassis, engineOn, gear, throttleVal = getVehicleDriveState(seat)

	local keyW = UserInputService:IsKeyDown(Enum.KeyCode.W) or UserInputService:IsKeyDown(Enum.KeyCode.Up)
	local keyS = UserInputService:IsKeyDown(Enum.KeyCode.S) or UserInputService:IsKeyDown(Enum.KeyCode.Down)
	local isBraking = UserInputService:IsKeyDown(Enum.KeyCode.Space) or (keyS and (not hasAChassis or gear >= 0))
	local holdingPanic = panicStopEnabled and UserInputService:IsKeyDown(Enum.KeyCode.F)

	local steerLeft = UserInputService:IsKeyDown(Enum.KeyCode.A) or UserInputService:IsKeyDown(Enum.KeyCode.Left)
	local steerRight = UserInputService:IsKeyDown(Enum.KeyCode.D) or UserInputService:IsKeyDown(Enum.KeyCode.Right)

	local isForwardDrive = false
	local isReverseDrive = false

	if hasAChassis then
		if engineOn and gear ~= 0 then
			if gear > 0 then
				isForwardDrive = (throttleVal > 0.05) or keyW
			elseif gear < 0 then
				isReverseDrive = (throttleVal > 0.05) or keyW or keyS
			end
		end
	else
		isForwardDrive = (throttleVal > 0.05) or (keyW and not keyS)
		isReverseDrive = (throttleVal < -0.05) or (keyS and not keyW)
	end

	local vel = currentVel

	-- PANIC STOP (segurar F)
	if holdingPanic then
		vel = vel * math.clamp(1 - (14 * dt), 0, 1)
		if vel.Magnitude < 2 then
			vel = Vector3.new(0, vel.Y, 0)
		end
	end

	-- MERCEDES MAYBACH BOUNCE MODE
	if maybachBounceEnabled then
		bounceTimer = bounceTimer + dt * (1.6 * bounceSpeed)
		local bounceWave = math.sin(bounceTimer)
		local rollWave = math.cos(bounceTimer * 0.5)
		applySuspensionProps(car, suspensionOffset + (bounceWave * bounceDistance), stiffnessFactor, dampingFactor)
		vel = vel + Vector3.new(0, bounceWave * (bounceDistance * 18) * dt, 0)
		mainPart.AssemblyAngularVelocity = mainPart.AssemblyAngularVelocity
			+ (forwardVector * rollWave * (bounceDistance * 1.1) * dt)
			+ (rightVector * bounceWave * (bounceDistance * 0.65) * dt)
	end

	-- ANTI-ROLL / DOWNFORCE
	if antiRollEnabled and vel.Magnitude > 10 then
		vel = vel - Vector3.new(0, 20 * dt, 0)
		local angVel = mainPart.AssemblyAngularVelocity
		mainPart.AssemblyAngularVelocity = Vector3.new(angVel.X * 0.85, angVel.Y, angVel.Z * 0.85)
	end

	-- AUTO LEVEL
	if autoLevelEnabled then
		local angVel = mainPart.AssemblyAngularVelocity
		mainPart.AssemblyAngularVelocity = Vector3.new(angVel.X * 0.78, angVel.Y, angVel.Z * 0.78)
	end

	-- ALINHAR RODA / DIREÇÃO
	if centerSteerEnabled and not steerLeft and not steerRight then
		local angVel = mainPart.AssemblyAngularVelocity
		mainPart.AssemblyAngularVelocity = Vector3.new(angVel.X, angVel.Y * 0.72, angVel.Z)
	end

	-- POUSO SUAVE
	if softLandingEnabled and vel.Y < -25 then
		vel = Vector3.new(vel.X, vel.Y * math.clamp(1 - (5 * dt), 0.2, 1), vel.Z)
	end

	-- ESTABILIZADOR DE CURVA
	if cornerGripEnabled and currentSpeedKmh > 20 and (steerLeft or steerRight) then
		local lateralSpeed = vel:Dot(rightVector)
		vel = vel - (rightVector * lateralSpeed * math.clamp(4.5 * dt, 0, 0.8))
	end

	-- CONTRA-ESTERÇO ASSISTIDO
	if counterSteerEnabled and currentSpeedKmh > 30 then
		local lateralSpeed = vel:Dot(rightVector)
		if math.abs(lateralSpeed) > 6 and not steerLeft and not steerRight then
			local corrYaw = math.clamp(-lateralSpeed * 0.04, -1.5, 1.5)
			mainPart.AssemblyAngularVelocity = mainPart.AssemblyAngularVelocity + (upVector * corrYaw * dt * 10)
		end
	end

	-- ÂNGULO DE ESTERÇO EXTRA
	if extraLockEnabled and currentSpeedKmh > 5 then
		if steerLeft then
			mainPart.AssemblyAngularVelocity = mainPart.AssemblyAngularVelocity + (upVector * 1.1 * dt * 10)
		elseif steerRight then
			mainPart.AssemblyAngularVelocity = mainPart.AssemblyAngularVelocity - (upVector * 1.1 * dt * 10)
		end
	end

	-- AWD ASSIST (apenas com motor ligado e marcha engatada)
	if awdAssistEnabled and vel.Y < -2 then
		if isForwardDrive then
			vel = vel + (forwardVector * 18 * dt) + (upVector * 6 * dt)
		elseif isReverseDrive then
			vel = vel - (forwardVector * 18 * dt) + (upVector * 6 * dt)
		end
	end

	-- ANTI-LAG (apenas com motor ligado e marcha engatada para frente)
	if antiLagEnabled and isForwardDrive and not lastAccelState and antiLagCooldown <= 0 then
		vel = vel + (forwardVector * 10)
		antiLagCooldown = 0.6
	end

	-- CRUISE DE VELOCIDADE vs FALLBACK PARA CARROS SEM A-CHASSIS TUNE
	if cruiseEnabled then
		if isBraking or (hasAChassis and (not engineOn or gear <= 0)) then
			disableCruise()
		else
			local targetStuds = targetCruiseSpeed / 0.91
			local horizontalVel = Vector3.new(vel.X, 0, vel.Z)
			local currentStuds = horizontalVel.Magnitude
			local newStuds = currentStuds + (targetStuds - currentStuds) * math.clamp(4 * dt, 0, 1)
			local flatForward = Vector3.new(forwardVector.X, 0, forwardVector.Z)
			if flatForward.Magnitude > 0.001 then
				local desiredHorizontalVel = flatForward.Unit * newStuds
				vel = Vector3.new(desiredHorizontalVel.X, vel.Y, desiredHorizontalVel.Z)
			end
		end
	elseif #carCache.tuneTables == 0 and isForwardDrive then
		-- Fallback apenas se o carro não tiver módulo A-Chassis Tune
		local accelRate = (turboMultiplier - 1.0) * 45 + (topSpeedMultiplier - 1.0) * 35
		if accelRate > 0 then
			vel = vel + (forwardVector * accelRate * dt)
		end
	end

	-- MODO PASSEIO SUAVE
	if cruisingSmoothEnabled and isForwardDrive then
		local targetCap = 95 / 0.91
		local horiz = Vector3.new(vel.X, 0, vel.Z)
		if horiz.Magnitude > targetCap then
			local capped = horiz.Unit * targetCap
			vel = Vector3.new(capped.X, vel.Y, capped.Z)
		end
	end

	-- LIMITADOR DE VELOCIDADE
	if speedLimiterEnabled and speedLimitValue > 0 then
		local maxStuds = speedLimitValue / 0.91
		local horiz = Vector3.new(vel.X, 0, vel.Z)
		if horiz.Magnitude > maxStuds then
			local limited = horiz.Unit * maxStuds
			vel = Vector3.new(limited.X, vel.Y, limited.Z)
		end
	end

	mainPart.AssemblyLinearVelocity = vel

	-- FOV DINÂMICO DE VELOCIDADE
	local cam = workspace.CurrentCamera
	if cam then
		if speedFovEnabled then
			local boostFov = math.clamp(currentSpeedKmh * 0.08, 0, 22)
			local targetFov = defaultFov + boostFov
			cam.FieldOfView = cam.FieldOfView + (targetFov - cam.FieldOfView) * math.clamp(6 * dt, 0, 1)
		else
			resetCameraFov(dt)
		end
	end

	lastAccelState = isForwardDrive
end

-- ==========================================
-- EVENTOS DE BOTÕES E INTERAÇÃO
-- ==========================================
local function stop0100Test()
	testArmed = false
	isMeasuring = false
	readyToStart = false
	reached100 = false
	reachedLaunchSpeed = false
	startTestBtn.Text = "INICIAR TESTE 0-100 / 200"
	startTestBtn.BackgroundColor3 = Color3.fromRGB(0, 122, 255)
	status0100Label.Text = "Pronto para medir"
	status0100Label.TextColor3 = Color3.fromRGB(150, 150, 165)
end

flipBtn.MouseButton1Click:Connect(function()
	if not currentSeat or not currentSeat.Parent then return end
	local car = currentSeat.Parent
	local currentPos = car:GetPivot().Position
	local _, yRot, _ = car:GetPivot():ToEulerAnglesYXZ()
	car:PivotTo(CFrame.new(currentPos + Vector3.new(0, 5, 0)) * CFrame.Angles(0, yRot, 0))
	for _, part in ipairs(car:GetDescendants()) do
		if part:IsA("BasePart") then
			part.AssemblyLinearVelocity = Vector3.zero
			part.AssemblyAngularVelocity = Vector3.zero
		end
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
		syncVehicleTune()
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
bindToggle(limiterBtn, function() return speedLimiterEnabled end, function(v)
	speedLimiterEnabled = v
	local num = tonumber(cruiseInput.Text)
	if num and num > 0 and num <= 999 then
		targetCruiseSpeed = math.floor(num)
	end
	speedLimitValue = targetCruiseSpeed
end, "LIMITADOR DE VELOCIDADE: ON", "LIMITADOR DE VELOCIDADE: OFF", Color3.fromRGB(200, 75, 75), function()
	updateLimiterVisual()
end)
bindToggle(revBoostBtn, function() return reverseBoostEnabled end, function(v) reverseBoostEnabled = v end, "BOOST DE RÉ: ON", "BOOST DE RÉ: OFF", Color3.fromRGB(185, 120, 45))
bindToggle(cornerGripBtn, function() return cornerGripEnabled end, function(v) cornerGripEnabled = v end, "ESTABILIZADOR DE CURVA: ON", "ESTABILIZADOR DE CURVA: OFF", Color3.fromRGB(40, 165, 155))
bindToggle(counterSteerBtn, function() return counterSteerEnabled end, function(v) counterSteerEnabled = v end, "CONTRA-ESTERÇO ASSISTIDO: ON", "CONTRA-ESTERÇO ASSISTIDO: OFF", Color3.fromRGB(65, 130, 210))
bindToggle(extraLockBtn, function() return extraLockEnabled end, function(v) extraLockEnabled = v end, "ÂNGULO DE ESTERÇO EXTRA: ON", "ÂNGULO DE ESTERÇO EXTRA: OFF", Color3.fromRGB(145, 95, 210))
bindToggle(autoLevelBtn, function() return autoLevelEnabled end, function(v) autoLevelEnabled = v end, "NIVELAMENTO AUTOMÁTICO: ON", "NIVELAMENTO AUTOMÁTICO: OFF", Color3.fromRGB(70, 150, 195))
bindToggle(panicStopBtn, function() return panicStopEnabled end, function(v) panicStopEnabled = v end, "FRENAGEM EMERGÊNCIA [F]: ON", "FRENAGEM EMERGÊNCIA [F]: OFF", Color3.fromRGB(215, 55, 55))
bindToggle(centerSteerBtn, function() return centerSteerEnabled end, function(v) centerSteerEnabled = v end, "ALINHAR DIREÇÃO: ON", "ALINHAR DIREÇÃO: OFF", Color3.fromRGB(85, 155, 120))
bindToggle(softLandBtn, function() return softLandingEnabled end, function(v) softLandingEnabled = v end, "POUSO SUAVE: ON", "POUSO SUAVE: OFF", Color3.fromRGB(95, 125, 200))
bindToggle(smoothCruiseBtn, function() return cruisingSmoothEnabled end, function(v) cruisingSmoothEnabled = v end, "MODO PASSEIO SUAVE: ON", "MODO PASSEIO SUAVE: OFF", Color3.fromRGB(75, 165, 135))
bindToggle(speedFovBtn, function() return speedFovEnabled end, function(v) speedFovEnabled = v end, "FOV DINÂMICO VELOCIDADE: ON", "FOV DINÂMICO VELOCIDADE: OFF", Color3.fromRGB(60, 145, 205), function(v)
	if not v then
		resetCameraFov()
	end
end)

startTestBtn.MouseButton1Click:Connect(function()
	if testArmed or isMeasuring then
		stop0100Test()
	else
		testArmed = true
		reached100 = false
		readyToStart = false
		reachedLaunchSpeed = false
		timerLabel.Text = "0.000 s"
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
		cruiseBtn.Text = "CRUISE VELOCIDADE: ON"
		cruiseBtn.BackgroundColor3 = Color3.fromRGB(220, 60, 60)
		updateLimiterVisual()
	else
		disableCruise()
	end
end)

cruiseInput:GetPropertyChangedSignal("Text"):Connect(function()
	local num = tonumber(cruiseInput.Text)
	if num and num > 0 and num <= 999 then
		targetCruiseSpeed = math.floor(num)
		speedLimitValue = targetCruiseSpeed
		if speedLimiterEnabled then
			updateLimiterVisual()
		end
	end
end)

cruiseInput.FocusLost:Connect(function()
	local num = tonumber(cruiseInput.Text)
	if num and num > 0 and num <= 999 then
		targetCruiseSpeed = math.floor(num)
		speedLimitValue = targetCruiseSpeed
		cruiseInput.Text = tostring(targetCruiseSpeed)
	else
		cruiseInput.Text = tostring(targetCruiseSpeed)
	end
	updateLimiterVisual()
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
	end
end)

-- Detecta quando o painel A-Chassis Interface aparece no PlayerGui após sentar
guiChildAddedConnection = playerGui.ChildAdded:Connect(function(child)
	if child.Name == "A-Chassis Interface" and currentSeat and currentSeat.Parent then
		task.defer(function()
			carCache.tuneTables = collectTuneTables(currentSeat.Parent)
			syncVehicleTune()
		end)
	end
end)

-- ==========================================
-- LOOP PRINCIPAL (RENDER STEPPED)
-- ==========================================
local function onRender(rawDt)
	local dt = math.clamp(rawDt, 0.001, 0.05)

	rgbHue = (rgbHue + dt * 0.25) % 1
	local rgbColor = Color3.fromHSV(rgbHue, 0.85, 1)

	-- RGB UI sempre ativo
	stroke.Color = rgbColor
	titleLabel.TextColor3 = rgbColor
	turboFill.BackgroundColor3 = rgbColor

	if not currentSeat or not currentSeat.Parent then
		updateSignalHud(dt, nil)
		resetCameraFov(dt)
		return
	end

	updateSignalHud(dt, currentSeat.Parent)
	applyVehiclePhysics(currentSeat, dt)

	local mainPart = getMainPart(currentSeat)
	local nowPos = mainPart and mainPart.Position
	if nowPos then
		if lastPos then
			local stepDist = (nowPos - lastPos).Magnitude * 0.28
			if stepDist < 20 then
				totalDistanceMeters = totalDistanceMeters + stepDist
			end
		end
		lastPos = nowPos
	end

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
			if isMeasuring and reachedLaunchSpeed then
				isMeasuring = false
				reached100 = false
				reachedLaunchSpeed = false
				timerLabel.Text = "0.000 s"
			end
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
			reachedLaunchSpeed = false
			startTime = os.clock()
			status0100Label.Text = "Medindo 0-100 / 200..."
			status0100Label.TextColor3 = Color3.fromRGB(255, 200, 50)
		end

		if isMeasuring then
			if speedKmh >= 10 then
				reachedLaunchSpeed = true
			end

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
				reachedLaunchSpeed = false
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
seatCheckConnection = RunService.Heartbeat:Connect(function()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart

	if seat and seat:IsA("VehicleSeat") then
		if currentSeat ~= seat then
			currentSeat = seat
			lastPos = nil
			antiLagCooldown = 0
			buildCarCache(seat.Parent)
			syncVehicleTune()
			disableCruise()
			stop0100Test()
			screenGui.Enabled = true

			if workspace.CurrentCamera then
				defaultFov = workspace.CurrentCamera.FieldOfView
			end

			if suspensionOffset ~= 0 or stiffnessFactor ~= 1 or dampingFactor ~= 1 then
				syncSuspension(seat.Parent)
			end

			if renderConnection then renderConnection:Disconnect() end
			renderConnection = RunService.RenderStepped:Connect(onRender)
		end
	else
		if currentSeat then
			updateCarTurnLights(currentSeat.Parent, false, false)
			currentSeat = nil
			lastPos = nil
			antiLagCooldown = 0
			isDraggingSlider = false
			activeSliderUpdater = nil
			activeSliderTrack = nil
			dragging = false
			disableCruise()
			stop0100Test()
			resetCameraFov()
			screenGui.Enabled = false

			if renderConnection then
				renderConnection:Disconnect()
				renderConnection = nil
			end
		end
	end
end)

_G.MigScriptsAChassisCleanup = function()
	if renderConnection then renderConnection:Disconnect() end
	if seatCheckConnection then seatCheckConnection:Disconnect() end
	if guiChildAddedConnection then guiChildAddedConnection:Disconnect() end
	if dragInputConnection then dragInputConnection:Disconnect() end
	if inputBeganConnection then inputBeganConnection:Disconnect() end
	if inputEndedConnection then inputEndedConnection:Disconnect() end
	if screenGui then screenGui:Destroy() end
end

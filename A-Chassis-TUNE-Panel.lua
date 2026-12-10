local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

if _G.MigScriptsAChassisCleanup then
	pcall(_G.MigScriptsAChassisCleanup)
end

-- ==========================================
-- ESTADO CENTRALIZADO (EVITA LIMITE DE LOCAIS DO LUAU)
-- ==========================================
local State = {
	GUI_POSITION = UDim2.new(0.5, -160, 0.04, 0),
	EXPANDED_SIZE = UDim2.new(0, 320, 0, 660),
	HOP_IMPULSE = 75,

	currentSeat = nil,
	renderConn = nil,
	seatCheckConn = nil,
	guiAddedConn = nil,
	dragInputConn = nil,
	inputBeganConn = nil,
	inputEndedConn = nil,

	cruiseEnabled = false,
	targetCruiseSpeed = 80,

	testArmed = false,
	isMeasuring = false,
	startTime = 0,
	lastTime100 = 0,
	bestTime100 = nil,
	lastTime200 = 0,
	bestTime200 = nil,
	reached100 = false,
	readyToStart = false,
	reachedLaunchSpeed = false,
	topSpeedRecord = 0,

	totalDistanceMeters = 0,
	speedSampleSum = 0,
	speedSampleCount = 0,
	lastPos = nil,

	dragging = false,
	dragStart = nil,
	startPos = nil,
	isDraggingSlider = false,
	activeSliderUpdater = nil,
	activeSliderTrack = nil,

	topSpeedMultiplier = 1.0,
	turboMultiplier = 1.0,
	suspensionOffset = 0.0,
	savedSuspensionOffset = 0.0,
	bounceSpeed = 2.0,
	bounceDistance = 0.12,
	stiffnessFactor = 1.0,
	dampingFactor = 1.0,
	speedLimitValue = 80,
	isMinimized = false,

	lowEndTorqueEnabled = false,
	shortGearEnabled = false,
	topEndPushEnabled = false,
	antiLagEnabled = false,
	awdAssistEnabled = false,
	speedLimiterEnabled = false,
	reverseBoostEnabled = false,
	cornerGripEnabled = false,
	counterSteerEnabled = false,
	extraLockEnabled = false,
	autoLevelEnabled = false,
	panicStopEnabled = false,
	centerSteerEnabled = false,
	softLandingEnabled = false,
	cruisingSmoothEnabled = false,
	speedFovEnabled = false,
	telemetryEnabled = true,

	antiRollEnabled = false,
	maybachBounceEnabled = false,
	rgbHue = 0,
	bounceTimer = 0,
	lastAccelState = false,
	antiLagCooldown = 0,
	defaultFov = (workspace.CurrentCamera and workspace.CurrentCamera.FieldOfView) or 70,

	signalMode = "NONE",
	blinkTimer = 0,
	blinkOn = false,
	lastAppliedLeft = nil,
	lastAppliedRight = nil
}

local UI = {}

local originalTuneMap = setmetatable({}, { __mode = "k" })
local CarCache = {
	car = nil,
	springs = {},
	constraints = {},
	turnLights = {},
	tuneTables = {}
}

local TUNE_NUMERIC_FIELDS = {
	"Horsepower", "PeakTorque", "IdleTorque", "RevAccel",
	"Redline", "PeakRPM", "ShiftRPM", "FinalDrive",
	"TopSpeed", "MaxSpeed",
	"BrakeForce", "FBrakeForce", "RBrakeForce", "PBrakeForce",
	"SteerInner", "SteerOuter"
}

if playerGui:FindFirstChild("ZeroToHundredGui") then
	playerGui.ZeroToHundredGui:Destroy()
end

-- ==========================================
-- CONSTRUÇÃO DA INTERFACE (GUI)
-- ==========================================
UI.screenGui = Instance.new("ScreenGui")
UI.screenGui.Name = "ZeroToHundredGui"
UI.screenGui.ResetOnSpawn = false
UI.screenGui.Enabled = false
UI.screenGui.Parent = playerGui

UI.frame = Instance.new("Frame")
UI.frame.Name = "MainFrame"
UI.frame.Size = State.EXPANDED_SIZE
UI.frame.Position = State.GUI_POSITION
UI.frame.BackgroundColor3 = Color3.fromRGB(18, 18, 26)
UI.frame.BackgroundTransparency = 0.06
UI.frame.BorderSizePixel = 0
UI.frame.ClipsDescendants = true
UI.frame.Parent = UI.screenGui

Instance.new("UICorner", UI.frame).CornerRadius = UDim.new(0, 12)

UI.stroke = Instance.new("UIStroke")
UI.stroke.Color = Color3.fromRGB(255, 255, 255)
UI.stroke.Transparency = 0.2
UI.stroke.Thickness = 1.5
UI.stroke.Parent = UI.frame

UI.toggleBtn = Instance.new("TextButton")
UI.toggleBtn.Name = "ToggleBtn"
UI.toggleBtn.Size = UDim2.new(0, 30, 0, 26)
UI.toggleBtn.Position = UDim2.new(1, -36, 0, 6)
UI.toggleBtn.BackgroundColor3 = Color3.fromRGB(35, 35, 50)
UI.toggleBtn.Text = "–"
UI.toggleBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
UI.toggleBtn.TextSize = 16
UI.toggleBtn.Font = Enum.Font.GothamBold
UI.toggleBtn.BorderSizePixel = 0
UI.toggleBtn.ZIndex = 10
UI.toggleBtn.Parent = UI.frame
Instance.new("UICorner", UI.toggleBtn).CornerRadius = UDim.new(0, 6)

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

UI.titleLabel = createLabel(UI.frame, "Title", "MigScripts: A-Chassis Pro", UDim2.new(1, -42, 0, 22), UDim2.new(0, 10, 0, 6), Color3.fromRGB(160, 160, 180), 12, Enum.Font.GothamBold)
UI.speedLabel = createLabel(UI.frame, "Speed", "0 km/h", UDim2.new(1, 0, 0, 30), UDim2.new(0, 0, 0, 24), Color3.fromRGB(255, 255, 255), 28, Enum.Font.GothamBlack)
UI.signalLabel = createLabel(UI.frame, "SignalStatus", "◀ [Z]   [X] ALERTA   [C] ▶", UDim2.new(1, 0, 0, 16), UDim2.new(0, 0, 0, 53), Color3.fromRGB(140, 145, 165), 10.5, Enum.Font.GothamBold)
UI.topSpeedLabel = createLabel(UI.frame, "TopSpeed", "Top: 0 km/h", UDim2.new(0.5, -10, 0, 15), UDim2.new(0, 12, 0, 70), Color3.fromRGB(255, 190, 60), 10.5, Enum.Font.GothamBold)
UI.avgSpeedLabel = createLabel(UI.frame, "AvgSpeed", "Média: 0 km/h", UDim2.new(0.5, -10, 0, 15), UDim2.new(0.5, 0, 0, 70), Color3.fromRGB(130, 220, 255), 10.5, Enum.Font.GothamBold)
UI.distLabel = createLabel(UI.frame, "Distance", "Distância: 0 m", UDim2.new(1, -20, 0, 15), UDim2.new(0, 10, 0, 85), Color3.fromRGB(170, 255, 180), 10.5, Enum.Font.GothamBold)

createDivider(UI.frame, 103)

UI.scroll = Instance.new("ScrollingFrame")
UI.scroll.Name = "ContentScroll"
UI.scroll.Size = UDim2.new(1, 0, 1, -107)
UI.scroll.Position = UDim2.new(0, 0, 0, 105)
UI.scroll.BackgroundTransparency = 1
UI.scroll.BorderSizePixel = 0
UI.scroll.ScrollBarThickness = 5
UI.scroll.ScrollBarImageColor3 = Color3.fromRGB(130, 130, 160)
UI.scroll.Parent = UI.frame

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
	btn.Parent = UI.scroll
	Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 7)
	return btn
end

-- ==========================================
-- SLIDERS
-- ==========================================
createLabel(UI.scroll, "TopMultTitle", "VELOCIDADE MÁXIMA DO CARRO (1.0x - 3.0x)", UDim2.new(1, 0, 0, 13), UDim2.new(0, 0, 0, 6), Color3.fromRGB(180, 180, 200), 9.5, Enum.Font.GothamBold)
UI.topMultValLabel = createLabel(UI.scroll, "TopMultValue", "1.00x (Original)", UDim2.new(1, 0, 0, 15), UDim2.new(0, 0, 0, 20), Color3.fromRGB(255, 110, 110), 12, Enum.Font.GothamBlack)
UI.topMultTrack, UI.topMultFill, UI.topMultKnob = createSlider(UI.scroll, 39, 0, Color3.fromRGB(235, 75, 85))

createLabel(UI.scroll, "TurboTitle", "TURBO / POTÊNCIA DO MOTOR (1x - 5x)", UDim2.new(1, 0, 0, 13), UDim2.new(0, 0, 0, 56), Color3.fromRGB(180, 180, 200), 9.5, Enum.Font.GothamBold)
UI.turboValLabel = createLabel(UI.scroll, "TurboValue", "1.0x", UDim2.new(1, 0, 0, 15), UDim2.new(0, 0, 0, 70), Color3.fromRGB(0, 220, 255), 12, Enum.Font.GothamBlack)
UI.turboTrack, UI.turboFill, UI.turboKnob = createSlider(UI.scroll, 89, 0, Color3.fromRGB(0, 170, 255))

createLabel(UI.scroll, "SuspTitle", "ALTURA DA SUSPENSÃO (-1.0 a +1.5)", UDim2.new(1, 0, 0, 13), UDim2.new(0, 0, 0, 106), Color3.fromRGB(180, 180, 200), 9.5, Enum.Font.GothamBold)
UI.suspValLabel = createLabel(UI.scroll, "SuspValue", "0.00 (Normal)", UDim2.new(1, 0, 0, 15), UDim2.new(0, 0, 0, 120), Color3.fromRGB(100, 255, 170), 12, Enum.Font.GothamBlack)
UI.suspTrack, UI.suspFill, UI.suspKnob = createSlider(UI.scroll, 139, 0.4, Color3.fromRGB(50, 210, 130))

createLabel(UI.scroll, "BounceSpeedTitle", "VELOCIDADE DO BOUNCE (1.0x - 5.0x)", UDim2.new(1, 0, 0, 13), UDim2.new(0, 0, 0, 156), Color3.fromRGB(180, 180, 200), 9.5, Enum.Font.GothamBold)
UI.bounceSpeedValLabel = createLabel(UI.scroll, "BounceSpeedValue", "2.0x", UDim2.new(1, 0, 0, 15), UDim2.new(0, 0, 0, 170), Color3.fromRGB(255, 200, 80), 12, Enum.Font.GothamBlack)
UI.bounceSpeedTrack, UI.bounceSpeedFill, UI.bounceSpeedKnob = createSlider(UI.scroll, 189, 0.25, Color3.fromRGB(225, 165, 45))

createLabel(UI.scroll, "BounceDistTitle", "DISTÂNCIA DO BOUNCE (0.05 - 0.60)", UDim2.new(1, 0, 0, 13), UDim2.new(0, 0, 0, 206), Color3.fromRGB(180, 180, 200), 9.5, Enum.Font.GothamBold)
UI.bounceDistValLabel = createLabel(UI.scroll, "BounceDistValue", "0.12", UDim2.new(1, 0, 0, 15), UDim2.new(0, 0, 0, 220), Color3.fromRGB(255, 140, 190), 12, Enum.Font.GothamBlack)
UI.bounceDistTrack, UI.bounceDistFill, UI.bounceDistKnob = createSlider(UI.scroll, 239, 0.127, Color3.fromRGB(215, 95, 155))

createLabel(UI.scroll, "StiffTitle", "RIGIDEZ DA SUSPENSÃO (0.5x - 2.0x)", UDim2.new(1, 0, 0, 13), UDim2.new(0, 0, 0, 256), Color3.fromRGB(180, 180, 200), 9.5, Enum.Font.GothamBold)
UI.stiffValLabel = createLabel(UI.scroll, "StiffValue", "1.0x", UDim2.new(1, 0, 0, 15), UDim2.new(0, 0, 0, 270), Color3.fromRGB(160, 190, 255), 12, Enum.Font.GothamBlack)
UI.stiffTrack, UI.stiffFill, UI.stiffKnob = createSlider(UI.scroll, 289, 0.333, Color3.fromRGB(100, 140, 240))

createLabel(UI.scroll, "DampTitle", "AMORTECIMENTO (0.5x - 2.0x)", UDim2.new(1, 0, 0, 13), UDim2.new(0, 0, 0, 306), Color3.fromRGB(180, 180, 200), 9.5, Enum.Font.GothamBold)
UI.dampValLabel = createLabel(UI.scroll, "DampValue", "1.0x", UDim2.new(1, 0, 0, 15), UDim2.new(0, 0, 0, 320), Color3.fromRGB(180, 240, 160), 12, Enum.Font.GothamBlack)
UI.dampTrack, UI.dampFill, UI.dampKnob = createSlider(UI.scroll, 339, 0.333, Color3.fromRGB(110, 195, 110))

createDivider(UI.scroll, 358)

-- CRUISE DE VELOCIDADE + LIMITADOR
UI.cruiseInput = Instance.new("TextBox")
UI.cruiseInput.Size = UDim2.new(0.28, 0, 0, 30)
UI.cruiseInput.Position = UDim2.new(0.04, 0, 0, 366)
UI.cruiseInput.BackgroundColor3 = Color3.fromRGB(30, 30, 42)
UI.cruiseInput.PlaceholderText = "km/h"
UI.cruiseInput.Text = tostring(State.targetCruiseSpeed)
UI.cruiseInput.TextColor3 = Color3.fromRGB(255, 255, 255)
UI.cruiseInput.TextSize = 12
UI.cruiseInput.Font = Enum.Font.GothamBold
UI.cruiseInput.ClearTextOnFocus = false
UI.cruiseInput.BorderSizePixel = 0
UI.cruiseInput.Parent = UI.scroll
Instance.new("UICorner", UI.cruiseInput).CornerRadius = UDim.new(0, 7)

UI.cruiseBtn = Instance.new("TextButton")
UI.cruiseBtn.Size = UDim2.new(0.62, 0, 0, 30)
UI.cruiseBtn.Position = UDim2.new(0.34, 0, 0, 366)
UI.cruiseBtn.BackgroundColor3 = Color3.fromRGB(40, 160, 90)
UI.cruiseBtn.Text = "CRUISE VELOCIDADE: OFF"
UI.cruiseBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
UI.cruiseBtn.TextSize = 11
UI.cruiseBtn.Font = Enum.Font.GothamBold
UI.cruiseBtn.BorderSizePixel = 0
UI.cruiseBtn.Parent = UI.scroll
Instance.new("UICorner", UI.cruiseBtn).CornerRadius = UDim.new(0, 7)

createDivider(UI.scroll, 404)

-- BOTÕES GRANDES
do
	local btnY = 412
	local function nextFullBtn(text, bgColor)
		local b = createFullBtn(text, btnY, 31, bgColor)
		btnY = btnY + 36
		return b
	end

	UI.antiRollBtn      = nextFullBtn("ANTI-ROLL: OFF")
	UI.maybachBounceBtn = nextFullBtn("MAYBACH BOUNCE: OFF")
	UI.hopBtn           = nextFullBtn("PULAR CARRO (TECLA N)", Color3.fromRGB(80, 75, 135))
	UI.flipBtn          = nextFullBtn("DESVIRAR CARRO", Color3.fromRGB(65, 95, 140))
	UI.resetSuspBtn     = nextFullBtn("RESETAR SUSPENSÃO", Color3.fromRGB(50, 125, 105))
	UI.saveHeightBtn    = nextFullBtn("SALVAR ALTURA ATUAL", Color3.fromRGB(65, 110, 155))
	UI.applyHeightBtn   = nextFullBtn("APLICAR ALTURA SALVA", Color3.fromRGB(55, 135, 125))
	UI.lowTorqueBtn     = nextFullBtn("TORQUE EXTRA EM BAIXA: OFF")
	UI.shortGearBtn     = nextFullBtn("MARCHA CURTA (ARRANCADA): OFF")
	UI.topPushBtn       = nextFullBtn("MARCHA LONGA (FINAL ALTA): OFF")
	UI.antiLagBtn       = nextFullBtn("ANTI-LAG (RESPOSTA RÁPIDA): OFF")
	UI.awdBtn           = nextFullBtn("AWD ASSIST (TRAÇÃO): OFF")
	UI.limiterBtn       = nextFullBtn("LIMITADOR DE VELOCIDADE: OFF")
	UI.revBoostBtn      = nextFullBtn("BOOST DE RÉ: OFF")
	UI.cornerGripBtn    = nextFullBtn("ESTABILIZADOR DE CURVA: OFF")
	UI.counterSteerBtn  = nextFullBtn("CONTRA-ESTERÇO ASSISTIDO: OFF")
	UI.extraLockBtn     = nextFullBtn("ÂNGULO DE ESTERÇO EXTRA: OFF")
	UI.autoLevelBtn     = nextFullBtn("NIVELAMENTO AUTOMÁTICO: OFF")
	UI.panicStopBtn     = nextFullBtn("FRENAGEM EMERGÊNCIA [F]: OFF")
	UI.centerSteerBtn   = nextFullBtn("ALINHAR DIREÇÃO: OFF")
	UI.softLandBtn      = nextFullBtn("POUSO SUAVE: OFF")
	UI.smoothCruiseBtn  = nextFullBtn("MODO PASSEIO SUAVE: OFF")
	UI.speedFovBtn      = nextFullBtn("FOV DINÂMICO VELOCIDADE: OFF")

	createDivider(UI.scroll, btnY + 4)
	local testY = btnY + 12

	UI.startTestBtn = createFullBtn("INICIAR TESTE 0-100 / 200", testY, 32, Color3.fromRGB(0, 122, 255))

	UI.timerLabel = createLabel(UI.scroll, "Timer", "0.000 s", UDim2.new(1, 0, 0, 26), UDim2.new(0, 0, 0, testY + 38), Color3.fromRGB(255, 215, 0), 22, Enum.Font.GothamBlack)
	UI.status0100Label = createLabel(UI.scroll, "Status", "Pronto para medir", UDim2.new(1, -20, 0, 18), UDim2.new(0, 10, 0, testY + 66), Color3.fromRGB(150, 150, 165), 11, Enum.Font.GothamMedium)

	UI.lastTime100Label = createLabel(UI.scroll, "Last100", "0-100 Último: --", UDim2.new(1, 0, 0, 16), UDim2.new(0, 0, 0, testY + 88), Color3.fromRGB(180, 180, 200), 11, Enum.Font.Gotham)
	UI.bestTime100Label = createLabel(UI.scroll, "Best100", "0-100 Melhor: --", UDim2.new(1, 0, 0, 16), UDim2.new(0, 0, 0, testY + 105), Color3.fromRGB(80, 255, 140), 11, Enum.Font.GothamBold)

	UI.lastTime200Label = createLabel(UI.scroll, "Last200", "0-200 Último: --", UDim2.new(1, 0, 0, 16), UDim2.new(0, 0, 0, testY + 125), Color3.fromRGB(180, 180, 200), 11, Enum.Font.Gotham)
	UI.bestTime200Label = createLabel(UI.scroll, "Best200", "0-200 Melhor: --", UDim2.new(1, 0, 0, 16), UDim2.new(0, 0, 0, testY + 142), Color3.fromRGB(0, 210, 255), 11, Enum.Font.GothamBold)

	UI.resetBtn = createFullBtn("RESETAR TEMPOS, DISTÂNCIA E TOP", testY + 166, 30, Color3.fromRGB(45, 45, 60))

	UI.scroll.CanvasSize = UDim2.new(0, 0, 0, testY + 215)
end

-- ==========================================
-- MODIFICAÇÃO DIRETA DO A-CHASSIS TUNE
-- ==========================================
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
			if d:IsA("ModuleScript") and string.find(string.lower(d.Name), "tune") then
				tryLoad(d)
			end
		end
	end

	local interface = playerGui:FindFirstChild("A-Chassis Interface")
	if interface then
		tryLoad(interface:FindFirstChild("A-Chassis Tune", true))
		local carVal = interface:FindFirstChild("Car")
		if carVal and carVal:IsA("ObjectValue") and carVal.Value then
			tryLoad(carVal.Value:FindFirstChild("A-Chassis Tune", true))
		end
	end

	return found
end

local function syncVehicleTune(currentSpeedKmh)
	if not State.currentSeat or not State.currentSeat.Parent then return end
	if #CarCache.tuneTables == 0 then
		CarCache.tuneTables = collectTuneTables(State.currentSeat.Parent)
	end

	local spd = currentSpeedKmh or 0
	local rpmMult = math.sqrt(State.topSpeedMultiplier)
	local driveDivisor = math.sqrt(State.topSpeedMultiplier)

	local powerMult = State.turboMultiplier * (1 + (State.topSpeedMultiplier - 1) * 0.65)
	if State.lowEndTorqueEnabled and spd < 80 then
		powerMult = powerMult * 1.45
	end
	if State.topEndPushEnabled and spd >= 160 then
		powerMult = powerMult * 1.40
	end
	if State.reverseBoostEnabled then
		local interface = playerGui:FindFirstChild("A-Chassis Interface")
		local gearObj = interface and interface:FindFirstChild("Values") and interface.Values:FindFirstChild("Gear")
		if gearObj and gearObj.Value < 0 then
			powerMult = powerMult * 1.8
		end
	end

	local finalDriveMult = 1 / driveDivisor
	if State.shortGearEnabled then
		finalDriveMult = finalDriveMult * 1.25
	end
	if State.topEndPushEnabled then
		finalDriveMult = finalDriveMult * 0.78
	end

	local holdingPanic = State.panicStopEnabled and UserInputService:IsKeyDown(Enum.KeyCode.F)
	local brakeMult = holdingPanic and 3.5 or 1.0
	local steerMult = State.extraLockEnabled and 1.35 or 1.0

	for _, tune in ipairs(CarCache.tuneTables) do
		local orig = originalTuneMap[tune]
		if orig then
			if orig.Horsepower then tune.Horsepower = orig.Horsepower * powerMult end
			if orig.PeakTorque then tune.PeakTorque = orig.PeakTorque * powerMult end
			if orig.IdleTorque then tune.IdleTorque = orig.IdleTorque * math.max(1, powerMult * 0.7) end
			if orig.RevAccel then tune.RevAccel = orig.RevAccel * math.max(1, State.turboMultiplier * 0.85) end

			if orig.Redline then tune.Redline = orig.Redline * rpmMult end
			if orig.PeakRPM then tune.PeakRPM = orig.PeakRPM * rpmMult end
			if orig.ShiftRPM then tune.ShiftRPM = orig.ShiftRPM * rpmMult end

			if orig.FinalDrive then tune.FinalDrive = orig.FinalDrive * finalDriveMult end
			if orig.TopSpeed then tune.TopSpeed = orig.TopSpeed * State.topSpeedMultiplier end
			if orig.MaxSpeed then tune.MaxSpeed = orig.MaxSpeed * State.topSpeedMultiplier end

			if orig.Ratios and type(tune.Ratios) == "table" then
				for i, origRatio in ipairs(orig.Ratios) do
					if i == 1 and State.reverseBoostEnabled then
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
	CarCache.car = car
	table.clear(CarCache.springs)
	table.clear(CarCache.constraints)
	table.clear(CarCache.turnLights)
	CarCache.tuneTables = collectTuneTables(car)
	State.lastAppliedLeft = nil
	State.lastAppliedRight = nil

	if not car then return end

	for _, inst in ipairs(car:GetDescendants()) do
		if inst:IsA("SpringConstraint") then
			if not inst:GetAttribute("OrigLength") then inst:SetAttribute("OrigLength", inst.FreeLength) end
			if not inst:GetAttribute("OrigStiffness") then inst:SetAttribute("OrigStiffness", inst.Stiffness) end
			if not inst:GetAttribute("OrigDamping") then inst:SetAttribute("OrigDamping", inst.Damping) end
			table.insert(CarCache.springs, inst)
		elseif inst:IsA("CylindricalConstraint") or inst:IsA("PrismaticConstraint") then
			if not inst:GetAttribute("OrigTarget") then inst:SetAttribute("OrigTarget", inst.TargetPosition) end
			table.insert(CarCache.constraints, inst)
		elseif inst:IsA("BasePart") then
			local n = string.lower(inst.Name)
			local isTurn = string.find(n, "blinker") or string.find(n, "indicator") or string.find(n, "seta") or string.find(n, "turn") or string.find(n, "hazard")
			if isTurn then
				local isLeft = string.find(n, "left") or string.find(n, "esq") or string.find(n, "turnl") or (string.match(n, "_l$") ~= nil) or (string.find(n, "_l_") ~= nil)
				local isRight = string.find(n, "right") or string.find(n, "dir") or string.find(n, "turnr") or (string.match(n, "_r$") ~= nil) or (string.find(n, "_r_") ~= nil)
				if isLeft or isRight then
					table.insert(CarCache.turnLights, {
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
	if car and CarCache.car ~= car then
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
UI.toggleBtn.MouseButton1Click:Connect(function()
	State.isMinimized = not State.isMinimized
	if State.isMinimized then
		UI.frame.Size = UDim2.new(0, 175, 0, 30)
		UI.toggleBtn.Size = UDim2.new(1, 0, 1, 0)
		UI.toggleBtn.Position = UDim2.new(0, 0, 0, 0)
		UI.toggleBtn.BackgroundColor3 = Color3.fromRGB(24, 24, 36)
		UI.toggleBtn.Text = "▼ Abrir Painel"
		UI.toggleBtn.TextSize = 12
	else
		UI.frame.Size = State.EXPANDED_SIZE
		UI.toggleBtn.Size = UDim2.new(0, 30, 0, 26)
		UI.toggleBtn.Position = UDim2.new(1, -36, 0, 6)
		UI.toggleBtn.BackgroundColor3 = Color3.fromRGB(35, 35, 50)
		UI.toggleBtn.Text = "–"
		UI.toggleBtn.TextSize = 16
	end
end)

-- ==========================================
-- SETAS (Z / C) E ALERTA (X)
-- ==========================================
local function setSignalMode(mode)
	if State.signalMode == mode then
		State.signalMode = "NONE"
		State.blinkOn = false
		State.blinkTimer = 0
	else
		State.signalMode = mode
		State.blinkTimer = 0
		State.blinkOn = true
	end
	State.lastAppliedLeft = nil
	State.lastAppliedRight = nil
end

local function updateCarTurnLights(car, showLeft, showRight)
	if not car then return end
	ensureCarCache(car)
	if State.lastAppliedLeft == showLeft and State.lastAppliedRight == showRight then return end
	State.lastAppliedLeft = showLeft
	State.lastAppliedRight = showRight

	local amber = Color3.fromRGB(255, 155, 0)
	for _, item in ipairs(CarCache.turnLights) do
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
	if State.signalMode == "NONE" then
		State.blinkOn = false
		State.blinkTimer = 0
		UI.signalLabel.Text = "◀ [Z]   [X] ALERTA   [C] ▶"
		UI.signalLabel.TextColor3 = Color3.fromRGB(140, 145, 165)
		updateCarTurnLights(car, false, false)
		return
	end

	State.blinkTimer = State.blinkTimer + dt
	if State.blinkTimer >= 0.45 then
		State.blinkTimer = 0
		State.blinkOn = not State.blinkOn
	end

	local leftActive = (State.signalMode == "LEFT" or State.signalMode == "HAZARD") and State.blinkOn
	local rightActive = (State.signalMode == "RIGHT" or State.signalMode == "HAZARD") and State.blinkOn

	if State.signalMode == "LEFT" then
		UI.signalLabel.Text = (State.blinkOn and "◀◀ SETA ESQUERDA [Z]" or "◀  seta esquerda [Z]") .. "   [X] ALERTA   [C] ▶"
		UI.signalLabel.TextColor3 = State.blinkOn and Color3.fromRGB(255, 185, 30) or Color3.fromRGB(160, 130, 60)
	elseif State.signalMode == "RIGHT" then
		UI.signalLabel.Text = "◀ [Z]   [X] ALERTA   " .. (State.blinkOn and "SETA DIREITA [C] ▶▶" or "seta direita [C]  ▶")
		UI.signalLabel.TextColor3 = State.blinkOn and Color3.fromRGB(255, 185, 30) or Color3.fromRGB(160, 130, 60)
	elseif State.signalMode == "HAZARD" then
		UI.signalLabel.Text = State.blinkOn and "◀◀ [X] ALERTA LIGADO ▶▶" or "◀  [X] alerta ligado  ▶"
		UI.signalLabel.TextColor3 = State.blinkOn and Color3.fromRGB(255, 140, 20) or Color3.fromRGB(170, 110, 45)
	end

	updateCarTurnLights(car, leftActive, rightActive)
end

-- ==========================================
-- LÓGICA DOS SLIDERS E SUSPENSÃO
-- ==========================================
local function applySuspensionProps(car, offset, stiff, damp)
	if not car then return end
	ensureCarCache(car)

	for _, inst in ipairs(CarCache.springs) do
		if inst and inst.Parent then
			inst.FreeLength = math.max(0.15, (inst:GetAttribute("OrigLength") or inst.FreeLength) + offset)
			inst.Stiffness = (inst:GetAttribute("OrigStiffness") or inst.Stiffness) * stiff
			inst.Damping = (inst:GetAttribute("OrigDamping") or inst.Damping) * damp
		end
	end

	for _, inst in ipairs(CarCache.constraints) do
		if inst and inst.Parent then
			inst.TargetPosition = (inst:GetAttribute("OrigTarget") or inst.TargetPosition) + offset
		end
	end
end

local function syncSuspension(car)
	applySuspensionProps(car, State.suspensionOffset, State.stiffnessFactor, State.dampingFactor)
end

local function updateTopSpeedMult(percentage)
	percentage = math.clamp(percentage, 0, 1)
	State.topSpeedMultiplier = 1.0 + (percentage * 2.0)
	local tag = (State.topSpeedMultiplier <= 1.02) and " (Original)" or ""
	UI.topMultValLabel.Text = string.format("%.2fx%s", State.topSpeedMultiplier, tag)
	UI.topMultKnob.Position = UDim2.new(percentage, -9, 0.5, -9)
	UI.topMultFill.Size = UDim2.new(percentage, 0, 1, 0)
	syncVehicleTune()
end

local function updateTurbo(percentage)
	percentage = math.clamp(percentage, 0, 1)
	State.turboMultiplier = 1.0 + (percentage * 4.0)
	UI.turboValLabel.Text = string.format("%.1fx", State.turboMultiplier)
	UI.turboKnob.Position = UDim2.new(percentage, -9, 0.5, -9)
	UI.turboFill.Size = UDim2.new(percentage, 0, 1, 0)
	syncVehicleTune()
end

local function updateSuspension(percentage)
	percentage = math.clamp(percentage, 0, 1)
	State.suspensionOffset = -1.0 + (percentage * 2.5)
	local tag = (math.abs(State.suspensionOffset) < 0.08) and " (Normal)" or (State.suspensionOffset < 0 and " (Baixa)" or " (Alta)")
	UI.suspValLabel.Text = string.format("%+.2f%s", State.suspensionOffset, tag)
	UI.suspKnob.Position = UDim2.new(percentage, -9, 0.5, -9)
	UI.suspFill.Size = UDim2.new(percentage, 0, 1, 0)
	if State.currentSeat and State.currentSeat.Parent and not State.maybachBounceEnabled then
		syncSuspension(State.currentSeat.Parent)
	end
end

local function updateBounceSpeed(percentage)
	percentage = math.clamp(percentage, 0, 1)
	State.bounceSpeed = 1.0 + (percentage * 4.0)
	UI.bounceSpeedValLabel.Text = string.format("%.1fx", State.bounceSpeed)
	UI.bounceSpeedKnob.Position = UDim2.new(percentage, -9, 0.5, -9)
	UI.bounceSpeedFill.Size = UDim2.new(percentage, 0, 1, 0)
end

local function updateBounceDistance(percentage)
	percentage = math.clamp(percentage, 0, 1)
	State.bounceDistance = 0.05 + (percentage * 0.55)
	UI.bounceDistValLabel.Text = string.format("%.2f", State.bounceDistance)
	UI.bounceDistKnob.Position = UDim2.new(percentage, -9, 0.5, -9)
	UI.bounceDistFill.Size = UDim2.new(percentage, 0, 1, 0)
end

local function updateStiffness(percentage)
	percentage = math.clamp(percentage, 0, 1)
	State.stiffnessFactor = 0.5 + (percentage * 1.5)
	UI.stiffValLabel.Text = string.format("%.1fx", State.stiffnessFactor)
	UI.stiffKnob.Position = UDim2.new(percentage, -9, 0.5, -9)
	UI.stiffFill.Size = UDim2.new(percentage, 0, 1, 0)
	if State.currentSeat and State.currentSeat.Parent and not State.maybachBounceEnabled then
		syncSuspension(State.currentSeat.Parent)
	end
end

local function updateDamping(percentage)
	percentage = math.clamp(percentage, 0, 1)
	State.dampingFactor = 0.5 + (percentage * 1.5)
	UI.dampValLabel.Text = string.format("%.1fx", State.dampingFactor)
	UI.dampKnob.Position = UDim2.new(percentage, -9, 0.5, -9)
	UI.dampFill.Size = UDim2.new(percentage, 0, 1, 0)
	if State.currentSeat and State.currentSeat.Parent and not State.maybachBounceEnabled then
		syncSuspension(State.currentSeat.Parent)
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
			State.isDraggingSlider = true
			State.activeSliderUpdater = updater
			State.activeSliderTrack = track
		end
	end)
	track.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			State.isDraggingSlider = true
			State.activeSliderUpdater = updater
			State.activeSliderTrack = track
			applySliderAtPosition(track, updater, input.Position.X)
		end
	end)
end

registerSlider(UI.topMultTrack, UI.topMultKnob, updateTopSpeedMult)
registerSlider(UI.turboTrack, UI.turboKnob, updateTurbo)
registerSlider(UI.suspTrack, UI.suspKnob, updateSuspension)
registerSlider(UI.bounceSpeedTrack, UI.bounceSpeedKnob, updateBounceSpeed)
registerSlider(UI.bounceDistTrack, UI.bounceDistKnob, updateBounceDistance)
registerSlider(UI.stiffTrack, UI.stiffKnob, updateStiffness)
registerSlider(UI.dampTrack, UI.dampKnob, updateDamping)

State.inputEndedConn = UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		State.isDraggingSlider = false
		State.activeSliderUpdater = nil
		State.activeSliderTrack = nil
		State.dragging = false
	end
end)

State.dragInputConn = UserInputService.InputChanged:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
		if State.isDraggingSlider and State.activeSliderUpdater and State.activeSliderTrack then
			applySliderAtPosition(State.activeSliderTrack, State.activeSliderUpdater, input.Position.X)
		elseif State.dragging and State.dragStart and State.startPos then
			local delta = input.Position - State.dragStart
			UI.frame.Position = UDim2.new(State.startPos.X.Scale, State.startPos.X.Offset + delta.X, State.startPos.Y.Scale, State.startPos.Y.Offset + delta.Y)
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
	local mainPart = getMainPart(State.currentSeat)
	if not mainPart then return end
	local vel = mainPart.AssemblyLinearVelocity
	mainPart.AssemblyLinearVelocity = Vector3.new(vel.X, math.max(vel.Y, 0) + State.HOP_IMPULSE, vel.Z)
end

local function resetCameraFov(dt)
	local cam = workspace.CurrentCamera
	if not cam then return end
	if dt then
		cam.FieldOfView = cam.FieldOfView + (State.defaultFov - cam.FieldOfView) * math.clamp(10 * dt, 0, 1)
	else
		cam.FieldOfView = State.defaultFov
	end
end

local function updateLimiterVisual()
	if State.speedLimiterEnabled then
		UI.limiterBtn.Text = string.format("LIMITADOR (%d km/h): ON", State.speedLimitValue)
		UI.limiterBtn.BackgroundColor3 = Color3.fromRGB(200, 75, 75)
		UI.limiterBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	else
		UI.limiterBtn.Text = "LIMITADOR DE VELOCIDADE: OFF"
		UI.limiterBtn.BackgroundColor3 = Color3.fromRGB(45, 45, 62)
		UI.limiterBtn.TextColor3 = Color3.fromRGB(220, 220, 235)
	end
end

local function disableCruise()
	State.cruiseEnabled = false
	UI.cruiseBtn.Text = "CRUISE VELOCIDADE: OFF"
	UI.cruiseBtn.BackgroundColor3 = Color3.fromRGB(40, 160, 90)
end

-- ==========================================
-- FÍSICA PRINCIPAL DO VEÍCULO
-- ==========================================
local function applyVehiclePhysics(seat, dt)
	if not seat or not seat.Parent then return end

	local car = seat.Parent
	local mainPart = getMainPart(seat)
	if not mainPart then return end

	if State.antiLagCooldown > 0 then
		State.antiLagCooldown = math.max(0, State.antiLagCooldown - dt)
	end

	seat.MaxSpeed = 9999

	local forwardVector = seat.CFrame.LookVector
	local rightVector = seat.CFrame.RightVector
	local upVector = seat.CFrame.UpVector
	local currentVel = mainPart.AssemblyLinearVelocity
	local currentSpeedKmh = getPhysicalSpeed(seat)

	syncVehicleTune(currentSpeedKmh)

	local hasAChassis, engineOn, gear, throttleVal = getVehicleDriveState(seat)

	local keyW = UserInputService:IsKeyDown(Enum.KeyCode.W) or UserInputService:IsKeyDown(Enum.KeyCode.Up)
	local keyS = UserInputService:IsKeyDown(Enum.KeyCode.S) or UserInputService:IsKeyDown(Enum.KeyCode.Down)
	local isBraking = UserInputService:IsKeyDown(Enum.KeyCode.Space) or (keyS and (not hasAChassis or gear >= 0))
	local holdingPanic = State.panicStopEnabled and UserInputService:IsKeyDown(Enum.KeyCode.F)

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

	if holdingPanic then
		vel = vel * math.clamp(1 - (14 * dt), 0, 1)
		if vel.Magnitude < 2 then
			vel = Vector3.new(0, vel.Y, 0)
		end
	end

	if State.maybachBounceEnabled then
		State.bounceTimer = State.bounceTimer + dt * (1.6 * State.bounceSpeed)
		local bounceWave = math.sin(State.bounceTimer)
		local rollWave = math.cos(State.bounceTimer * 0.5)
		applySuspensionProps(car, State.suspensionOffset + (bounceWave * State.bounceDistance), State.stiffnessFactor, State.dampingFactor)
		vel = vel + Vector3.new(0, bounceWave * (State.bounceDistance * 18) * dt, 0)
		mainPart.AssemblyAngularVelocity = mainPart.AssemblyAngularVelocity
			+ (forwardVector * rollWave * (State.bounceDistance * 1.1) * dt)
			+ (rightVector * bounceWave * (State.bounceDistance * 0.65) * dt)
	end

	if State.antiRollEnabled and vel.Magnitude > 10 then
		vel = vel - Vector3.new(0, 20 * dt, 0)
		local angVel = mainPart.AssemblyAngularVelocity
		mainPart.AssemblyAngularVelocity = Vector3.new(angVel.X * 0.85, angVel.Y, angVel.Z * 0.85)
	end

	if State.autoLevelEnabled then
		local angVel = mainPart.AssemblyAngularVelocity
		mainPart.AssemblyAngularVelocity = Vector3.new(angVel.X * 0.78, angVel.Y, angVel.Z * 0.78)
	end

	if State.centerSteerEnabled and not steerLeft and not steerRight then
		local angVel = mainPart.AssemblyAngularVelocity
		mainPart.AssemblyAngularVelocity = Vector3.new(angVel.X, angVel.Y * 0.72, angVel.Z)
	end

	if State.softLandingEnabled and vel.Y < -25 then
		vel = Vector3.new(vel.X, vel.Y * math.clamp(1 - (5 * dt), 0.2, 1), vel.Z)
	end

	if State.cornerGripEnabled and currentSpeedKmh > 20 and (steerLeft or steerRight) then
		local lateralSpeed = vel:Dot(rightVector)
		vel = vel - (rightVector * lateralSpeed * math.clamp(4.5 * dt, 0, 0.8))
	end

	if State.counterSteerEnabled and currentSpeedKmh > 30 then
		local lateralSpeed = vel:Dot(rightVector)
		if math.abs(lateralSpeed) > 6 and not steerLeft and not steerRight then
			local corrYaw = math.clamp(-lateralSpeed * 0.04, -1.5, 1.5)
			mainPart.AssemblyAngularVelocity = mainPart.AssemblyAngularVelocity + (upVector * corrYaw * dt * 10)
		end
	end

	if State.extraLockEnabled and currentSpeedKmh > 5 then
		if steerLeft then
			mainPart.AssemblyAngularVelocity = mainPart.AssemblyAngularVelocity + (upVector * 1.1 * dt * 10)
		elseif steerRight then
			mainPart.AssemblyAngularVelocity = mainPart.AssemblyAngularVelocity - (upVector * 1.1 * dt * 10)
		end
	end

	if State.awdAssistEnabled and vel.Y < -2 then
		if isForwardDrive then
			vel = vel + (forwardVector * 18 * dt) + (upVector * 6 * dt)
		elseif isReverseDrive then
			vel = vel - (forwardVector * 18 * dt) + (upVector * 6 * dt)
		end
	end

	if State.antiLagEnabled and isForwardDrive and not State.lastAccelState and State.antiLagCooldown <= 0 then
		vel = vel + (forwardVector * 10)
		State.antiLagCooldown = 0.6
	end

	if State.cruiseEnabled then
		if isBraking or (hasAChassis and (not engineOn or gear <= 0)) then
			disableCruise()
		else
			local targetStuds = State.targetCruiseSpeed / 0.91
			local horizontalVel = Vector3.new(vel.X, 0, vel.Z)
			local currentStuds = horizontalVel.Magnitude
			local newStuds = currentStuds + (targetStuds - currentStuds) * math.clamp(4 * dt, 0, 1)
			local flatForward = Vector3.new(forwardVector.X, 0, forwardVector.Z)
			if flatForward.Magnitude > 0.001 then
				local desiredHorizontalVel = flatForward.Unit * newStuds
				vel = Vector3.new(desiredHorizontalVel.X, vel.Y, desiredHorizontalVel.Z)
			end
		end
	elseif #CarCache.tuneTables == 0 and isForwardDrive then
		local accelRate = (State.turboMultiplier - 1.0) * 45 + (State.topSpeedMultiplier - 1.0) * 35
		if accelRate > 0 then
			vel = vel + (forwardVector * accelRate * dt)
		end
	end

	if State.cruisingSmoothEnabled and isForwardDrive then
		local targetCap = 95 / 0.91
		local horiz = Vector3.new(vel.X, 0, vel.Z)
		if horiz.Magnitude > targetCap then
			local capped = horiz.Unit * targetCap
			vel = Vector3.new(capped.X, vel.Y, capped.Z)
		end
	end

	if State.speedLimiterEnabled and State.speedLimitValue > 0 then
		local maxStuds = State.speedLimitValue / 0.91
		local horiz = Vector3.new(vel.X, 0, vel.Z)
		if horiz.Magnitude > maxStuds then
			local limited = horiz.Unit * maxStuds
			vel = Vector3.new(limited.X, vel.Y, limited.Z)
		end
	end

	mainPart.AssemblyLinearVelocity = vel

	local cam = workspace.CurrentCamera
	if cam then
		if State.speedFovEnabled then
			local boostFov = math.clamp(currentSpeedKmh * 0.08, 0, 22)
			local targetFov = State.defaultFov + boostFov
			cam.FieldOfView = cam.FieldOfView + (targetFov - cam.FieldOfView) * math.clamp(6 * dt, 0, 1)
		else
			resetCameraFov(dt)
		end
	end

	State.lastAccelState = isForwardDrive
end

-- ==========================================
-- EVENTOS DE BOTÕES E INTERAÇÃO
-- ==========================================
local function stop0100Test()
	State.testArmed = false
	State.isMeasuring = false
	State.readyToStart = false
	State.reached100 = false
	State.reachedLaunchSpeed = false
	UI.startTestBtn.Text = "INICIAR TESTE 0-100 / 200"
	UI.startTestBtn.BackgroundColor3 = Color3.fromRGB(0, 122, 255)
	UI.status0100Label.Text = "Pronto para medir"
	UI.status0100Label.TextColor3 = Color3.fromRGB(150, 150, 165)
end

UI.flipBtn.MouseButton1Click:Connect(function()
	if not State.currentSeat or not State.currentSeat.Parent then return end
	local car = State.currentSeat.Parent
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

UI.hopBtn.MouseButton1Click:Connect(hopCar)
UI.resetSuspBtn.MouseButton1Click:Connect(resetSuspension)

UI.saveHeightBtn.MouseButton1Click:Connect(function()
	State.savedSuspensionOffset = State.suspensionOffset
	UI.saveHeightBtn.Text = string.format("ALTURA SALVA: %+.2f", State.savedSuspensionOffset)
end)

UI.applyHeightBtn.MouseButton1Click:Connect(function()
	local pct = math.clamp((State.savedSuspensionOffset + 1.0) / 2.5, 0, 1)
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

local function bindToggle(btn, stateKey, onText, offText, activeColor, extraFn)
	btn.MouseButton1Click:Connect(function()
		local nextVal = not State[stateKey]
		State[stateKey] = nextVal
		setToggleVisual(btn, nextVal, onText, offText, activeColor)
		syncVehicleTune()
		if extraFn then extraFn(nextVal) end
	end)
end

bindToggle(UI.antiRollBtn, "antiRollEnabled", "ANTI-ROLL: ON", "ANTI-ROLL: OFF", Color3.fromRGB(0, 160, 130))
bindToggle(UI.maybachBounceBtn, "maybachBounceEnabled", "MAYBACH BOUNCE: ON", "MAYBACH BOUNCE: OFF", Color3.fromRGB(215, 165, 40), function(v)
	State.bounceTimer = 0
	if not v and State.currentSeat and State.currentSeat.Parent then
		syncSuspension(State.currentSeat.Parent)
	end
end)

bindToggle(UI.lowTorqueBtn, "lowEndTorqueEnabled", "TORQUE EXTRA EM BAIXA: ON", "TORQUE EXTRA EM BAIXA: OFF", Color3.fromRGB(200, 110, 40))
bindToggle(UI.shortGearBtn, "shortGearEnabled", "MARCHA CURTA (ARRANCADA): ON", "MARCHA CURTA (ARRANCADA): OFF", Color3.fromRGB(210, 140, 35))
bindToggle(UI.topPushBtn, "topEndPushEnabled", "MARCHA LONGA (FINAL ALTA): ON", "MARCHA LONGA (FINAL ALTA): OFF", Color3.fromRGB(45, 145, 220))
bindToggle(UI.antiLagBtn, "antiLagEnabled", "ANTI-LAG (RESPOSTA RÁPIDA): ON", "ANTI-LAG (RESPOSTA RÁPIDA): OFF", Color3.fromRGB(165, 85, 215))
bindToggle(UI.awdBtn, "awdAssistEnabled", "AWD ASSIST (TRAÇÃO): ON", "AWD ASSIST (TRAÇÃO): OFF", Color3.fromRGB(55, 165, 110))
bindToggle(UI.limiterBtn, "speedLimiterEnabled", "LIMITADOR DE VELOCIDADE: ON", "LIMITADOR DE VELOCIDADE: OFF", Color3.fromRGB(200, 75, 75), function()
	local num = tonumber(UI.cruiseInput.Text)
	if num and num > 0 and num <= 999 then
		State.targetCruiseSpeed = math.floor(num)
	end
	State.speedLimitValue = State.targetCruiseSpeed
	updateLimiterVisual()
end)
bindToggle(UI.revBoostBtn, "reverseBoostEnabled", "BOOST DE RÉ: ON", "BOOST DE RÉ: OFF", Color3.fromRGB(185, 120, 45))
bindToggle(UI.cornerGripBtn, "cornerGripEnabled", "ESTABILIZADOR DE CURVA: ON", "ESTABILIZADOR DE CURVA: OFF", Color3.fromRGB(40, 165, 155))
bindToggle(UI.counterSteerBtn, "counterSteerEnabled", "CONTRA-ESTERÇO ASSISTIDO: ON", "CONTRA-ESTERÇO ASSISTIDO: OFF", Color3.fromRGB(65, 130, 210))
bindToggle(UI.extraLockBtn, "extraLockEnabled", "ÂNGULO DE ESTERÇO EXTRA: ON", "ÂNGULO DE ESTERÇO EXTRA: OFF", Color3.fromRGB(145, 95, 210))
bindToggle(UI.autoLevelBtn, "autoLevelEnabled", "NIVELAMENTO AUTOMÁTICO: ON", "NIVELAMENTO AUTOMÁTICO: OFF", Color3.fromRGB(70, 150, 195))
bindToggle(UI.panicStopBtn, "panicStopEnabled", "FRENAGEM EMERGÊNCIA [F]: ON", "FRENAGEM EMERGÊNCIA [F]: OFF", Color3.fromRGB(215, 55, 55))
bindToggle(UI.centerSteerBtn, "centerSteerEnabled", "ALINHAR DIREÇÃO: ON", "ALINHAR DIREÇÃO: OFF", Color3.fromRGB(85, 155, 120))
bindToggle(UI.softLandBtn, "softLandingEnabled", "POUSO SUAVE: ON", "POUSO SUAVE: OFF", Color3.fromRGB(95, 125, 200))
bindToggle(UI.smoothCruiseBtn, "cruisingSmoothEnabled", "MODO PASSEIO SUAVE: ON", "MODO PASSEIO SUAVE: OFF", Color3.fromRGB(75, 165, 135))
bindToggle(UI.speedFovBtn, "speedFovEnabled", "FOV DINÂMICO VELOCIDADE: ON", "FOV DINÂMICO VELOCIDADE: OFF", Color3.fromRGB(60, 145, 205), function(v)
	if not v then resetCameraFov() end
end)

UI.startTestBtn.MouseButton1Click:Connect(function()
	if State.testArmed or State.isMeasuring then
		stop0100Test()
	else
		State.testArmed = true
		State.reached100 = false
		State.readyToStart = false
		State.reachedLaunchSpeed = false
		UI.timerLabel.Text = "0.000 s"
		UI.startTestBtn.Text = "CANCELAR TESTE"
		UI.startTestBtn.BackgroundColor3 = Color3.fromRGB(220, 60, 60)
		UI.status0100Label.Text = "Pare o carro completamente..."
		UI.status0100Label.TextColor3 = Color3.fromRGB(255, 200, 50)
	end
end)

UI.cruiseBtn.MouseButton1Click:Connect(function()
	if not State.currentSeat then return end
	State.cruiseEnabled = not State.cruiseEnabled
	if State.cruiseEnabled then
		local num = tonumber(UI.cruiseInput.Text)
		State.targetCruiseSpeed = (num and num > 0 and num <= 999) and math.floor(num) or State.targetCruiseSpeed
		State.speedLimitValue = State.targetCruiseSpeed
		UI.cruiseInput.Text = tostring(State.targetCruiseSpeed)
		UI.cruiseBtn.Text = "CRUISE VELOCIDADE: ON"
		UI.cruiseBtn.BackgroundColor3 = Color3.fromRGB(220, 60, 60)
		updateLimiterVisual()
	else
		disableCruise()
	end
end)

UI.cruiseInput:GetPropertyChangedSignal("Text"):Connect(function()
	local num = tonumber(UI.cruiseInput.Text)
	if num and num > 0 and num <= 999 then
		State.targetCruiseSpeed = math.floor(num)
		State.speedLimitValue = State.targetCruiseSpeed
		if State.speedLimiterEnabled then
			updateLimiterVisual()
		end
	end
end)

UI.cruiseInput.FocusLost:Connect(function()
	local num = tonumber(UI.cruiseInput.Text)
	if num and num > 0 and num <= 999 then
		State.targetCruiseSpeed = math.floor(num)
		State.speedLimitValue = State.targetCruiseSpeed
		UI.cruiseInput.Text = tostring(State.targetCruiseSpeed)
	else
		UI.cruiseInput.Text = tostring(State.targetCruiseSpeed)
	end
	updateLimiterVisual()
end)

UI.resetBtn.MouseButton1Click:Connect(function()
	State.lastTime100, State.bestTime100 = 0, nil
	State.lastTime200, State.bestTime200 = 0, nil
	State.topSpeedRecord = 0
	State.totalDistanceMeters = 0
	State.speedSampleSum = 0
	State.speedSampleCount = 0
	UI.lastTime100Label.Text = "0-100 Último: --"
	UI.bestTime100Label.Text = "0-100 Melhor: --"
	UI.lastTime200Label.Text = "0-200 Último: --"
	UI.bestTime200Label.Text = "0-200 Melhor: --"
	UI.topSpeedLabel.Text = "Top: 0 km/h"
	UI.avgSpeedLabel.Text = "Média: 0 km/h"
	UI.distLabel.Text = "Distância: 0 m"
	UI.timerLabel.Text = "0.000 s"
end)

State.inputBeganConn = UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed or UserInputService:GetFocusedTextBox() or not State.currentSeat then return end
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

UI.frame.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		State.dragging = true
		State.dragStart = input.Position
		State.startPos = UI.frame.Position
	end
end)

State.guiAddedConn = playerGui.ChildAdded:Connect(function(child)
	if child.Name == "A-Chassis Interface" and State.currentSeat and State.currentSeat.Parent then
		task.defer(function()
			CarCache.tuneTables = collectTuneTables(State.currentSeat.Parent)
			syncVehicleTune()
		end)
	end
end)

-- ==========================================
-- LOOP PRINCIPAL (RENDER STEPPED)
-- ==========================================
local function onRender(rawDt)
	local dt = math.clamp(rawDt, 0.001, 0.05)

	State.rgbHue = (State.rgbHue + dt * 0.25) % 1
	local rgbColor = Color3.fromHSV(State.rgbHue, 0.85, 1)

	UI.stroke.Color = rgbColor
	UI.titleLabel.TextColor3 = rgbColor
	UI.turboFill.BackgroundColor3 = rgbColor

	if not State.currentSeat or not State.currentSeat.Parent then
		updateSignalHud(dt, nil)
		resetCameraFov(dt)
		return
	end

	updateSignalHud(dt, State.currentSeat.Parent)
	applyVehiclePhysics(State.currentSeat, dt)

	local mainPart = getMainPart(State.currentSeat)
	local nowPos = mainPart and mainPart.Position
	if nowPos then
		if State.lastPos then
			local stepDist = (nowPos - State.lastPos).Magnitude * 0.28
			if stepDist < 20 then
				State.totalDistanceMeters = State.totalDistanceMeters + stepDist
			end
		end
		State.lastPos = nowPos
	end

	local speedKmh = getPhysicalSpeed(State.currentSeat)
	UI.speedLabel.Text = string.format("%d km/h", speedKmh)

	if State.telemetryEnabled then
		State.speedSampleSum = State.speedSampleSum + speedKmh
		State.speedSampleCount = State.speedSampleCount + 1
		local avgKmh = math.floor(State.speedSampleSum / math.max(1, State.speedSampleCount))
		UI.avgSpeedLabel.Text = string.format("Média: %d km/h", avgKmh)
		UI.distLabel.Text = string.format("Distância: %.0f m", State.totalDistanceMeters)
	end

	if speedKmh > State.topSpeedRecord then
		State.topSpeedRecord = speedKmh
		UI.topSpeedLabel.Text = string.format("Top: %d km/h", State.topSpeedRecord)
	end

	if State.testArmed then
		if speedKmh == 0 then
			if State.isMeasuring and State.reachedLaunchSpeed then
				State.isMeasuring = false
				State.reached100 = false
				State.reachedLaunchSpeed = false
				UI.timerLabel.Text = "0.000 s"
			end
			State.readyToStart = true
			if not State.isMeasuring then
				UI.status0100Label.Text = "PRONTO! Acelere!"
				UI.status0100Label.TextColor3 = Color3.fromRGB(80, 255, 120)
			end
		elseif not State.readyToStart and not State.isMeasuring then
			UI.status0100Label.Text = "Pare o carro completamente..."
			UI.status0100Label.TextColor3 = Color3.fromRGB(255, 200, 50)
		end

		if State.readyToStart and speedKmh > 1 and not State.isMeasuring then
			State.isMeasuring = true
			State.reached100 = false
			State.reachedLaunchSpeed = false
			State.startTime = os.clock()
			UI.status0100Label.Text = "Medindo 0-100 / 200..."
			UI.status0100Label.TextColor3 = Color3.fromRGB(255, 200, 50)
		end

		if State.isMeasuring then
			if speedKmh >= 10 then
				State.reachedLaunchSpeed = true
			end

			local elapsed = os.clock() - State.startTime
			UI.timerLabel.Text = string.format("%.3f s", elapsed)

			if not State.reached100 and speedKmh >= 100 then
				State.reached100 = true
				State.lastTime100 = elapsed
				if not State.bestTime100 or State.lastTime100 < State.bestTime100 then
					State.bestTime100 = State.lastTime100
				end
				UI.lastTime100Label.Text = string.format("0-100 Último: %.3f s", State.lastTime100)
				UI.bestTime100Label.Text = string.format("0-100 Melhor: %.3f s", State.bestTime100)
				UI.status0100Label.Text = "100 km/h batido! Indo até 200..."
			end

			if speedKmh >= 200 then
				State.isMeasuring = false
				State.testArmed = false
				State.readyToStart = false
				State.reachedLaunchSpeed = false
				State.lastTime200 = elapsed

				if not State.bestTime200 or State.lastTime200 < State.bestTime200 then
					State.bestTime200 = State.lastTime200
				end

				UI.timerLabel.Text = string.format("%.3f s", State.lastTime200)
				UI.lastTime200Label.Text = string.format("0-200 Último: %.3f s", State.lastTime200)
				UI.bestTime200Label.Text = string.format("0-200 Melhor: %.3f s", State.bestTime200)

				UI.startTestBtn.Text = "INICIAR TESTE 0-100 / 200"
				UI.startTestBtn.BackgroundColor3 = Color3.fromRGB(0, 122, 255)
				UI.status0100Label.Text = "Teste Concluído!"
				UI.status0100Label.TextColor3 = Color3.fromRGB(100, 220, 255)
			end
		end
	end
end

-- ==========================================
-- CICLO DE VIDA DO ASSENTO
-- ==========================================
State.seatCheckConn = RunService.Heartbeat:Connect(function()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart

	if seat and seat:IsA("VehicleSeat") then
		if State.currentSeat ~= seat then
			State.currentSeat = seat
			State.lastPos = nil
			State.antiLagCooldown = 0
			buildCarCache(seat.Parent)
			syncVehicleTune()
			disableCruise()
			stop0100Test()
			UI.screenGui.Enabled = true

			if workspace.CurrentCamera then
				State.defaultFov = workspace.CurrentCamera.FieldOfView
			end

			if State.suspensionOffset ~= 0 or State.stiffnessFactor ~= 1 or State.dampingFactor ~= 1 then
				syncSuspension(seat.Parent)
			end

			if State.renderConn then State.renderConn:Disconnect() end
			State.renderConn = RunService.RenderStepped:Connect(onRender)
		end
	else
		if State.currentSeat then
			updateCarTurnLights(State.currentSeat.Parent, false, false)
			State.currentSeat = nil
			State.lastPos = nil
			State.antiLagCooldown = 0
			State.isDraggingSlider = false
			State.activeSliderUpdater = nil
			State.activeSliderTrack = nil
			State.dragging = false
			disableCruise()
			stop0100Test()
			resetCameraFov()
			UI.screenGui.Enabled = false

			if State.renderConn then
				State.renderConn:Disconnect()
				State.renderConn = nil
			end
		end
	end
end)

_G.MigScriptsAChassisCleanup = function()
	if State.renderConn then State.renderConn:Disconnect() end
	if State.seatCheckConn then State.seatCheckConn:Disconnect() end
	if State.guiAddedConn then State.guiAddedConn:Disconnect() end
	if State.dragInputConn then State.dragInputConn:Disconnect() end
	if State.inputBeganConn then State.inputBeganConn:Disconnect() end
	if State.inputEndedConn then State.inputEndedConn:Disconnect() end
	if UI.screenGui then UI.screenGui:Destroy() end
end

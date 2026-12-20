--[[
	Templo Maya — prototipo 0.1
	Va en: ServerScriptService (como Script normal, NO LocalScript)

	Este script construye TODO el nivel al darle Play:
	  pasillo del templo + antorchas + spawn + checkpoint de jade
	  + trampa de lanzas + cofre del tesoro.
	Así el nivel vive en el código (fácil de guardar en GitHub).

	Para ajustar la dificultad, cambia los valores de CONFIG.
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local Debris = game:GetService("Debris")

local CONFIG = {
	LARGO = 160, -- largo del pasillo (studs)
	ANCHO = 16,
	ALTO = 18,

	X_CHECKPOINT = 50,
	FILAS_LANZAS = { 80, 92, 104 }, -- posición X de cada fila de lanzas
	LANZAS_ARRIBA = 1.2, -- segundos que las lanzas se quedan arriba
	LANZAS_ABAJO = 1.8, -- segundos que se quedan escondidas
	DESFASE_FILAS = 1.0, -- retraso entre una fila y la siguiente

	X_ACERTIJO = 116, -- donde están las losas con números mayas
	X_PUERTA = 128, -- puerta de piedra que bloquea el tesoro
	DANO_PIEDRAS = 20, -- daño de cada piedra que cae si fallas

	X_TESORO = 145,
	ORO_DEL_TESORO = 100,
}

local COLOR_PIEDRA = Color3.fromRGB(176, 150, 110)
local COLOR_PIEDRA_OSCURA = Color3.fromRGB(120, 100, 75)
local COLOR_GLIFO = Color3.fromRGB(230, 160, 50) -- oro/ámbar del checkpoint
local COLOR_TEXTO = Color3.fromRGB(255, 215, 120)
local COLOR_ORO = Color3.fromRGB(255, 200, 60)

----------------------------------------------------------------------
-- Utilidades
----------------------------------------------------------------------

local templo = Instance.new("Folder")
templo.Name = "Templo"
templo.Parent = workspace

local function crearPieza(nombre: string, tamano: Vector3, cframe: CFrame, color: Color3, material: Enum.Material)
	local p = Instance.new("Part")
	p.Name = nombre
	p.Anchored = true
	p.Size = tamano -- primero el tamaño, luego la posición
	p.CFrame = cframe
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = templo
	return p
end

local function humanoideDe(parte: BasePart): Humanoid?
	local modelo = parte:FindFirstAncestorOfClass("Model")
	return modelo and modelo:FindFirstChildOfClass("Humanoid")
end

local function etiqueta(parte: BasePart, texto: string, color: Color3)
	local gui = Instance.new("BillboardGui")
	-- Tamaño en studs (no en píxeles): se ve chico de lejos y normal de cerca
	gui.Size = UDim2.fromScale(5, 1)
	gui.StudsOffset = Vector3.new(0, 2.5, 0)
	gui.MaxDistance = 40
	gui.LightInfluence = 0
	gui.Parent = parte
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = texto
	label.TextColor3 = color
	label.TextStrokeColor3 = Color3.fromRGB(40, 20, 5)
	label.TextStrokeTransparency = 0
	label.Font = Enum.Font.Fantasy
	label.TextScaled = true
	label.Parent = gui
end

----------------------------------------------------------------------
-- Ambiente: de noche, para que se luzcan las antorchas
----------------------------------------------------------------------

Lighting.ClockTime = 20
Lighting.Brightness = 1
Lighting.Ambient = Color3.fromRGB(35, 28, 22)
Lighting.OutdoorAmbient = Color3.fromRGB(55, 45, 35)

----------------------------------------------------------------------
-- El pasillo
----------------------------------------------------------------------

local L, W, H = CONFIG.LARGO, CONFIG.ANCHO, CONFIG.ALTO

crearPieza("Piso", Vector3.new(L, 1, W), CFrame.new(L / 2, 0.5, 0), COLOR_PIEDRA_OSCURA, Enum.Material.Limestone)
crearPieza("MuroIzq", Vector3.new(L, H, 2), CFrame.new(L / 2, H / 2 + 1, -W / 2 - 1), COLOR_PIEDRA, Enum.Material.Sandstone)
crearPieza("MuroDer", Vector3.new(L, H, 2), CFrame.new(L / 2, H / 2 + 1, W / 2 + 1), COLOR_PIEDRA, Enum.Material.Sandstone)
crearPieza("Techo", Vector3.new(L + 4, 2, W + 4), CFrame.new(L / 2, H + 2, 0), COLOR_PIEDRA_OSCURA, Enum.Material.Sandstone)
crearPieza("MuroInicio", Vector3.new(2, H, W + 4), CFrame.new(-1, H / 2 + 1, 0), COLOR_PIEDRA, Enum.Material.Sandstone)
crearPieza("MuroFinal", Vector3.new(2, H, W + 4), CFrame.new(L + 1, H / 2 + 1, 0), COLOR_PIEDRA, Enum.Material.Sandstone)

-- Antorchas en ambos muros: soporte en la pared, palo inclinado
-- hacia el pasillo y el fuego en la punta.
local INCLINACION = math.rad(25) -- qué tanto se ladea la antorcha
local LARGO_PALO = 2.4
local ALTURA_SOPORTE = 8

for x = 10, L - 10, 20 do
	for _, lado in ipairs({ -1, 1 }) do
		local carpeta = Instance.new("Model")
		carpeta.Name = "Antorcha"
		carpeta.Parent = templo

		-- Soporte de metal pegado al muro
		local soporte = crearPieza(
			"Soporte",
			Vector3.new(0.5, 0.4, 0.6),
			CFrame.new(x, ALTURA_SOPORTE, lado * (W / 2 - 0.3)),
			Color3.fromRGB(50, 45, 40),
			Enum.Material.Metal
		)
		soporte.Parent = carpeta

		-- El palo sale del soporte y se ladea hacia el centro del pasillo
		local base = Vector3.new(x, ALTURA_SOPORTE, lado * (W / 2 - 0.45))
		local direccion = Vector3.new(0, math.cos(INCLINACION), -lado * math.sin(INCLINACION))
		local giro = CFrame.Angles(-lado * INCLINACION, 0, 0)

		local palo = crearPieza(
			"Palo",
			Vector3.new(0.3, LARGO_PALO, 0.3),
			CFrame.new(base + direccion * (LARGO_PALO / 2)) * giro,
			Color3.fromRGB(90, 60, 30),
			Enum.Material.Wood
		)
		palo.Parent = carpeta

		-- Cabeza quemada en la punta
		local punta = base + direccion * LARGO_PALO
		local cabeza = crearPieza(
			"Cabeza",
			Vector3.new(0.45, 0.5, 0.45),
			CFrame.new(punta) * giro,
			Color3.fromRGB(40, 25, 15),
			Enum.Material.Slate
		)
		cabeza.Parent = carpeta

		-- Pieza invisible donde nacen el fuego y la luz
		local llama = crearPieza(
			"Llama",
			Vector3.new(0.2, 0.2, 0.2),
			CFrame.new(punta + Vector3.new(0, 0.35, 0)),
			Color3.new(1, 1, 1),
			Enum.Material.SmoothPlastic
		)
		llama.Transparency = 1
		llama.Parent = carpeta

		for _, p in ipairs(carpeta:GetChildren()) do
			p.CanCollide = false
			p.CanQuery = false
		end

		local luz = Instance.new("PointLight")
		luz.Color = Color3.fromRGB(255, 170, 80)
		-- Alcance corto para que cada antorcha haga su propio charco de luz;
		-- con más alcance se suman entre ellas y el pasillo se ve de día.
		luz.Range = 9
		luz.Brightness = 1.5
		luz.Shadows = true
		luz.Parent = llama

		local fuego = Instance.new("Fire")
		fuego.Size = 2
		fuego.Heat = 6
		fuego.Parent = llama
	end
end

----------------------------------------------------------------------
-- Spawn (desactiva el SpawnLocation que trae la plantilla)
----------------------------------------------------------------------

for _, obj in ipairs(workspace:GetDescendants()) do
	if obj:IsA("SpawnLocation") then
		obj.Enabled = false
	end
end

local spawn = Instance.new("SpawnLocation")
spawn.Name = "EntradaTemplo"
spawn.Anchored = true
spawn.Size = Vector3.new(6, 1, 6)
spawn.CFrame = CFrame.lookAt(Vector3.new(6, 1.5, 0), Vector3.new(7, 1.5, 0)) -- mira hacia el fondo
spawn.Color = COLOR_PIEDRA
spawn.Material = Enum.Material.Slate
spawn.Duration = 0 -- sin escudo al aparecer
spawn.Neutral = true
spawn.Parent = templo

----------------------------------------------------------------------
-- Jugadores: oro, etapa y reaparecer en el checkpoint
----------------------------------------------------------------------

-- etapa -> lugar donde reapareces
local PUNTOS_DE_REAPARICION = {
	[1] = CFrame.lookAt(
		Vector3.new(CONFIG.X_CHECKPOINT, 4, 0),
		Vector3.new(CONFIG.X_CHECKPOINT + 1, 4, 0)
	),
}

local function alAparecer(jugador: Player, personaje: Model)
	local etapa = jugador:WaitForChild("leaderstats"):WaitForChild("Etapa")
	local destino = PUNTOS_DE_REAPARICION[etapa.Value]
	if destino then
		personaje:WaitForChild("HumanoidRootPart")
		task.wait() -- deja que Roblox termine de colocarlo en el spawn
		personaje:PivotTo(destino)
	end
end

local function alEntrar(jugador: Player)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats" -- este nombre exacto hace que salga en la lista de jugadores
	stats.Parent = jugador

	local oro = Instance.new("IntValue")
	oro.Name = "Oro"
	oro.Parent = stats

	local etapa = Instance.new("IntValue")
	etapa.Name = "Etapa"
	etapa.Parent = stats

	jugador.CharacterAdded:Connect(function(personaje)
		alAparecer(jugador, personaje)
	end)
	if jugador.Character then
		task.spawn(alAparecer, jugador, jugador.Character)
	end
end

Players.PlayerAdded:Connect(alEntrar)
for _, jugador in ipairs(Players:GetPlayers()) do
	task.spawn(alEntrar, jugador)
end

----------------------------------------------------------------------
-- Checkpoint: glifo de oro en el piso
----------------------------------------------------------------------

local checkpoint = crearPieza(
	"Checkpoint",
	Vector3.new(6, 0.4, 10),
	CFrame.new(CONFIG.X_CHECKPOINT, 1.2, 0),
	COLOR_GLIFO,
	Enum.Material.Neon
)
checkpoint.CanCollide = false
etiqueta(checkpoint, "Checkpoint", COLOR_TEXTO)

checkpoint.Touched:Connect(function(parte)
	local humanoide = humanoideDe(parte)
	if not humanoide then
		return
	end
	local jugador = Players:GetPlayerFromCharacter(humanoide.Parent)
	if not jugador then
		return
	end
	local etapa = jugador.leaderstats.Etapa
	if etapa.Value < 1 then
		etapa.Value = 1
	end
end)

----------------------------------------------------------------------
-- Trampa: filas de lanzas que salen del piso
----------------------------------------------------------------------

local filtro = OverlapParams.new()
filtro.FilterType = Enum.RaycastFilterType.Exclude
filtro.FilterDescendantsInstances = { templo }

local SUBIR = TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local BAJAR = TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In)

local function matarDentroDe(cframe: CFrame, tamano: Vector3)
	for _, parte in ipairs(workspace:GetPartBoundsInBox(cframe, tamano, filtro)) do
		local humanoide = humanoideDe(parte)
		if humanoide and humanoide.Health > 0 then
			humanoide.Health = 0
		end
	end
end

local function crearFilaDeLanzas(x: number, desfase: number)
	local lanzas = {}
	for z = -W / 2 + 1.5, W / 2 - 1.5, 2 do
		for _, dx in ipairs({ -0.8, 0.8 }) do
			local abajo = CFrame.new(x + dx, -1.2, z) -- escondida bajo el piso
			local lanza = crearPieza("Lanza", Vector3.new(0.5, 4, 0.5), abajo, Color3.fromRGB(70, 70, 75), Enum.Material.Slate)
			lanza.CanCollide = false
			lanza.CanTouch = false
			lanza.CanQuery = false
			table.insert(lanzas, { parte = lanza, abajo = abajo, arriba = abajo + Vector3.new(0, 3.4, 0) })
		end
	end

	-- Marca en el piso para que el jugador vea dónde está la trampa
	local marca = crearPieza(
		"MarcaTrampa",
		Vector3.new(3, 0.1, W),
		CFrame.new(x, 1.05, 0),
		Color3.fromRGB(90, 30, 25),
		Enum.Material.Slate
	)
	marca.CanCollide = false

	local zonaMortal = CFrame.new(x, 2.5, 0)
	local tamanoZona = Vector3.new(3, 3, W - 1)

	task.spawn(function()
		task.wait(desfase)
		while true do
			for _, l in ipairs(lanzas) do
				TweenService:Create(l.parte, SUBIR, { CFrame = l.arriba }):Play()
			end
			task.wait(0.15)
			local t = 0
			while t < CONFIG.LANZAS_ARRIBA do
				matarDentroDe(zonaMortal, tamanoZona)
				t += task.wait(0.1)
			end
			for _, l in ipairs(lanzas) do
				TweenService:Create(l.parte, BAJAR, { CFrame = l.abajo }):Play()
			end
			task.wait(CONFIG.LANZAS_ABAJO)
		end
	end)
end

for i, x in ipairs(CONFIG.FILAS_LANZAS) do
	crearFilaDeLanzas(x, (i - 1) * CONFIG.DESFASE_FILAS)
end

----------------------------------------------------------------------
-- Acertijo: números mayas (un punto vale 1, una barra vale 5)
-- Hay que pisar las losas del menor al mayor para abrir la puerta.
----------------------------------------------------------------------

local COLOR_ERROR = Color3.fromRGB(170, 40, 30)
local COLOR_TRAZO = Color3.fromRGB(35, 22, 10)
local ORDEN = { 1, 3, 5, 7 } -- orden correcto
local LOSAS = { 5, 1, 7, 3 } -- cómo quedan acomodadas en el piso

-- Dibuja un número maya con puntos y barras (puntos arriba, barras abajo)
local function dibujarNumeroMaya(gui: SurfaceGui, valor: number)
	local barras = valor // 5
	local puntos = valor % 5
	local ALTO, HUECO, SEPARACION = 0.16, 0.08, 0.06
	local filas = barras + (if puntos > 0 then 1 else 0)
	local y = (1 - (filas * ALTO + (filas - 1) * HUECO)) / 2

	local function trazo(posicion: UDim2, tamano: UDim2, redondo: boolean)
		local f = Instance.new("Frame")
		f.BackgroundColor3 = COLOR_TRAZO
		f.BorderSizePixel = 0
		f.Position = posicion
		f.Size = tamano
		f.Parent = gui
		if redondo then
			local esquina = Instance.new("UICorner")
			esquina.CornerRadius = UDim.new(0.5, 0)
			esquina.Parent = f
		end
	end

	if puntos > 0 then
		local ancho = puntos * ALTO + (puntos - 1) * SEPARACION
		local x = (1 - ancho) / 2
		for i = 0, puntos - 1 do
			trazo(UDim2.fromScale(x + i * (ALTO + SEPARACION), y), UDim2.fromScale(ALTO, ALTO), true)
		end
		y += ALTO + HUECO
	end
	for _ = 1, barras do
		trazo(UDim2.fromScale(0.15, y), UDim2.fromScale(0.7, ALTO * 0.8), false)
		y += ALTO + HUECO
	end
end

-- Mural con la pista, en el muro izquierdo
local mural = crearPieza(
	"Mural",
	Vector3.new(10, 5, 0.2),
	CFrame.new(CONFIG.X_ACERTIJO, 7, -W / 2 + 0.1),
	COLOR_PIEDRA,
	Enum.Material.Limestone
)
mural.CanCollide = false
local guiMural = Instance.new("SurfaceGui")
guiMural.Face = Enum.NormalId.Back -- la cara que mira hacia el pasillo
guiMural.LightInfluence = 0.3
guiMural.Parent = mural
local textoMural = Instance.new("TextLabel")
textoMural.Size = UDim2.fromScale(0.9, 0.8)
textoMural.Position = UDim2.fromScale(0.05, 0.1)
textoMural.BackgroundTransparency = 1
textoMural.Font = Enum.Font.Fantasy
textoMural.TextScaled = true
textoMural.TextColor3 = Color3.fromRGB(70, 40, 15)
textoMural.Text = "Los antiguos contaban con puntos y barras.\nUn punto vale 1. Una barra vale 5.\nPisa las losas del menor al mayor."
textoMural.Parent = guiMural

-- Puerta de piedra que bloquea el tesoro
local puerta = crearPieza(
	"PuertaDePiedra",
	Vector3.new(2, H, W),
	CFrame.new(CONFIG.X_PUERTA, H / 2 + 1, 0),
	COLOR_PIEDRA_OSCURA,
	Enum.Material.Sandstone
)

local losasPartes: { BasePart } = {}
local progreso = 0
local bloqueado = false
local resuelto = false
local losaIgnorada: BasePart? = nil -- la que causó el error, para no fallar en bucle

local function abrirPuerta()
	resuelto = true
	local bajar = TweenService:Create(
		puerta,
		TweenInfo.new(3, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
		{ CFrame = puerta.CFrame - Vector3.new(0, H, 0) }
	)
	bajar:Play()
	bajar.Completed:Wait()
	puerta.CanCollide = false
	print("Puerta abierta ✔")
end

local function caenPiedras()
	for _ = 1, 6 do
		local roca = Instance.new("Part")
		roca.Name = "Piedra"
		roca.Shape = Enum.PartType.Ball
		roca.Size = Vector3.one * (math.random(8, 14) / 10)
		roca.Color = COLOR_PIEDRA_OSCURA
		roca.Material = Enum.Material.Slate
		roca.Position = Vector3.new(CONFIG.X_ACERTIJO + math.random(-3, 3), H - 1, math.random(-6, 6))
		roca.Parent = templo

		local golpeados: { [Humanoid]: boolean } = {}
		roca.Touched:Connect(function(parte)
			local humanoide = humanoideDe(parte)
			if humanoide and not golpeados[humanoide] then
				golpeados[humanoide] = true
				humanoide:TakeDamage(CONFIG.DANO_PIEDRAS)
			end
		end)
		Debris:AddItem(roca, 4)
		task.wait(0.1)
	end
end

local function fallar()
	bloqueado = true
	progreso = 0
	for _, losa in ipairs(losasPartes) do
		losa.Color = COLOR_ERROR
		losa.Material = Enum.Material.Neon
	end
	task.spawn(caenPiedras)
	task.wait(1.2)
	for _, losa in ipairs(losasPartes) do
		losa.Color = COLOR_PIEDRA
		losa.Material = Enum.Material.Slate
		losa:SetAttribute("Encendida", false)
	end
	bloqueado = false
end

local function alPisar(losa: BasePart, valor: number, parte: BasePart)
	if resuelto or bloqueado or losa:GetAttribute("Encendida") or losa == losaIgnorada then
		return
	end
	local humanoide = humanoideDe(parte)
	if not humanoide or not Players:GetPlayerFromCharacter(humanoide.Parent) then
		return
	end
	losaIgnorada = nil

	if valor == ORDEN[progreso + 1] then
		progreso += 1
		losa:SetAttribute("Encendida", true)
		losa.Color = COLOR_GLIFO
		losa.Material = Enum.Material.Neon
		if progreso == #ORDEN then
			abrirPuerta()
		end
	else
		losaIgnorada = losa
		fallar()
	end
end

for i, valor in ipairs(LOSAS) do
	local z = -W / 2 + 2 + (i - 1) * 4
	local losa = crearPieza(
		"Losa" .. valor,
		Vector3.new(3, 0.3, 3),
		CFrame.new(CONFIG.X_ACERTIJO, 1.15, z),
		COLOR_PIEDRA,
		Enum.Material.Slate
	)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Top
	gui.Parent = losa
	dibujarNumeroMaya(gui, valor)

	losa.Touched:Connect(function(parte)
		alPisar(losa, valor, parte)
	end)
	table.insert(losasPartes, losa)
end

----------------------------------------------------------------------
-- Tesoro
----------------------------------------------------------------------

local xT = CONFIG.X_TESORO
crearPieza("Altar", Vector3.new(8, 1.5, 8), CFrame.new(xT, 1.75, 0), COLOR_PIEDRA, Enum.Material.Sandstone)
local cofre = crearPieza("Cofre", Vector3.new(4, 2.5, 3), CFrame.new(xT, 3.75, 0), Color3.fromRGB(110, 70, 35), Enum.Material.Wood)
crearPieza("Tapa", Vector3.new(4.2, 0.6, 3.2), CFrame.new(xT, 5.3, 0), COLOR_ORO, Enum.Material.Metal)

local brillo = Instance.new("Sparkles")
brillo.SparkleColor = COLOR_ORO
brillo.Parent = cofre

local prompt = Instance.new("ProximityPrompt")
prompt.ActionText = "Abrir"
prompt.ObjectText = "Tesoro maya"
prompt.HoldDuration = 0.5
prompt.MaxActivationDistance = 10
prompt.Parent = cofre

local yaAbrieron: { [Player]: boolean } = {}

prompt.Triggered:Connect(function(jugador)
	if yaAbrieron[jugador] then
		return
	end
	yaAbrieron[jugador] = true
	jugador.leaderstats.Oro.Value += CONFIG.ORO_DEL_TESORO
	print(jugador.Name .. " encontró el tesoro (+" .. CONFIG.ORO_DEL_TESORO .. " oro)")
end)

Players.PlayerRemoving:Connect(function(jugador)
	yaAbrieron[jugador] = nil
end)

print("Templo construido ✔")

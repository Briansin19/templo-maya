--[[
	Util: piezas, colores y ayudas que usan todos los cuartos.
]]

local Players = game:GetService("Players")
local Debris = game:GetService("Debris")
local Sonidos = require(script.Parent.Sonidos)

local Util = {}

-- Medidas del pasillo (todos los cuartos comparten ancho y alto)
Util.ANCHO = 16
Util.ALTO = 18

Util.COLOR = {
	PIEDRA = Color3.fromRGB(176, 150, 110),
	PIEDRA_OSCURA = Color3.fromRGB(120, 100, 75),
	GLIFO = Color3.fromRGB(230, 160, 50), -- oro/ámbar
	TEXTO = Color3.fromRGB(255, 215, 120),
	CONTORNO = Color3.fromRGB(40, 20, 5),
	ERROR = Color3.fromRGB(170, 40, 30),
	TRAZO = Color3.fromRGB(35, 22, 10),
	AGUA = Color3.fromRGB(15, 75, 90),
	MADERA = Color3.fromRGB(90, 60, 30),
}

function Util.pieza(padre: Instance, nombre: string, tamano: Vector3, cframe: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = nombre
	p.Anchored = true
	p.Size = tamano -- primero el tamaño, luego la posición
	p.CFrame = cframe
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = padre
	return p
end

function Util.humanoideDe(parte: BasePart): Humanoid?
	local modelo = parte:FindFirstAncestorOfClass("Model")
	return modelo and modelo:FindFirstChildOfClass("Humanoid")
end

-- Devuelve el jugador (vivo) dueño de la parte que tocó algo, o nil
function Util.jugadorDe(parte: BasePart): Player?
	local humanoide = Util.humanoideDe(parte)
	if not humanoide or humanoide.Health <= 0 then
		return nil
	end
	return Players:GetPlayerFromCharacter(humanoide.Parent)
end

-- Letrero flotante sobre una parte (tamaño en studs)
function Util.etiqueta(parte: BasePart, texto: string)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(5, 1)
	gui.StudsOffset = Vector3.new(0, 2.5, 0)
	gui.MaxDistance = 40
	gui.LightInfluence = 0
	gui.Parent = parte
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = texto
	label.TextColor3 = Util.COLOR.TEXTO
	label.TextStrokeColor3 = Util.COLOR.CONTORNO
	label.TextStrokeTransparency = 0
	label.Font = Enum.Font.Fantasy
	label.TextScaled = true
	label.Parent = gui
end

-- Antorcha con soporte en el muro, palo ladeado y fuego en la punta
local INCLINACION = math.rad(25)
local LARGO_PALO = 2.4
local ALTURA_SOPORTE = 8

function Util.antorcha(padre: Instance, x: number, lado: number)
	local W = Util.ANCHO
	local modelo = Instance.new("Model")
	modelo.Name = "Antorcha"
	modelo.Parent = padre

	Util.pieza(
		modelo,
		"Soporte",
		Vector3.new(0.5, 0.4, 0.6),
		CFrame.new(x, ALTURA_SOPORTE, lado * (W / 2 - 0.3)),
		Color3.fromRGB(50, 45, 40),
		Enum.Material.Metal
	)

	local base = Vector3.new(x, ALTURA_SOPORTE, lado * (W / 2 - 0.45))
	local direccion = Vector3.new(0, math.cos(INCLINACION), -lado * math.sin(INCLINACION))
	local giro = CFrame.Angles(-lado * INCLINACION, 0, 0)
	local punta = base + direccion * LARGO_PALO

	Util.pieza(modelo, "Palo", Vector3.new(0.3, LARGO_PALO, 0.3), CFrame.new(base + direccion * (LARGO_PALO / 2)) * giro, Util.COLOR.MADERA, Enum.Material.Wood)
	Util.pieza(modelo, "Cabeza", Vector3.new(0.45, 0.5, 0.45), CFrame.new(punta) * giro, Color3.fromRGB(40, 25, 15), Enum.Material.Slate)
	local llama = Util.pieza(modelo, "Llama", Vector3.new(0.2, 0.2, 0.2), CFrame.new(punta + Vector3.new(0, 0.35, 0)), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic)
	llama.Transparency = 1

	for _, p in ipairs(modelo:GetChildren()) do
		p.CanCollide = false
		p.CanQuery = false
	end

	local luz = Instance.new("PointLight")
	luz.Color = Color3.fromRGB(255, 170, 80)
	-- Alcance corto: cada antorcha hace su propio charco de luz
	luz.Range = 9
	luz.Brightness = 1.5
	luz.Shadows = true
	luz.Parent = llama

	local fuego = Instance.new("Fire")
	fuego.Size = 2
	fuego.Heat = 6
	fuego.Parent = llama

	Sonidos.bucle(llama, "antorcha")
end

-- Detalles que no estorban: no chocan, no se tocan y los rayos los ignoran
local function soloAdorno(p: BasePart)
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
end

-- Glifo tallado en un panel de piedra: marco, un círculo con punto, una fila de puntos y barras
-- (trazo semitransparente para que parezca tallado y no pintado)
local function dibujarGlifo(gui: SurfaceGui, rng: Random)
	local trazo = Util.COLOR.TRAZO
	local OPACIDAD = 0.45
	local function cuadro(pos: UDim2, tam: UDim2, redondo: boolean, soloBorde: boolean)
		local f = Instance.new("Frame")
		f.Position = pos
		f.Size = tam
		f.BorderSizePixel = 0
		f.BackgroundColor3 = trazo
		f.BackgroundTransparency = if soloBorde then 1 else OPACIDAD
		f.Parent = gui
		if redondo then
			local esquina = Instance.new("UICorner")
			esquina.CornerRadius = UDim.new(0.5, 0)
			esquina.Parent = f
		end
		if soloBorde then
			local borde = Instance.new("UIStroke")
			borde.Color = trazo
			borde.Thickness = 6
			borde.Transparency = OPACIDAD
			borde.Parent = f
			if not redondo then
				local esquina = Instance.new("UICorner")
				esquina.CornerRadius = UDim.new(0.15, 0)
				esquina.Parent = f
			end
		end
	end

	cuadro(UDim2.fromScale(0.1, 0.1), UDim2.fromScale(0.8, 0.8), false, true)
	-- Círculo arriba con un punto al centro
	cuadro(UDim2.fromScale(0.34, 0.18), UDim2.fromScale(0.32, 0.32), true, true)
	cuadro(UDim2.fromScale(0.45, 0.29), UDim2.fromScale(0.1, 0.1), true, false)
	-- Fila de puntos (como en los números mayas)
	local puntos = rng:NextInteger(0, 4)
	for i = 0, puntos - 1 do
		local ancho = puntos * 0.09 + (puntos - 1) * 0.05
		cuadro(UDim2.fromScale(0.5 - ancho / 2 + i * 0.14, 0.56), UDim2.fromScale(0.09, 0.09), true, false)
	end
	-- Barras
	for i = 0, rng:NextInteger(1, 2) - 1 do
		cuadro(UDim2.fromScale(0.22, 0.7 + i * 0.09), UDim2.fromScale(0.56, 0.05), false, false)
	end
end

-- Polvo que flota en el aire; solo se ve donde lo alumbran las antorchas
function Util.polvo(padre: Instance, centro: Vector3, tamano: Vector3)
	local zona = Util.pieza(padre, "ZonaPolvo", tamano, CFrame.new(centro), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic)
	zona.Transparency = 1
	soloAdorno(zona)
	local polvo = Instance.new("ParticleEmitter")
	polvo.Shape = Enum.ParticleEmitterShape.Box
	polvo.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	polvo.Rate = tamano.X / 6
	polvo.Lifetime = NumberRange.new(6, 10)
	polvo.Speed = NumberRange.new(0.1, 0.4)
	polvo.SpreadAngle = Vector2.new(180, 180)
	polvo.Acceleration = Vector3.new(0, -0.05, 0)
	polvo.Size = NumberSequence.new(0.08, 0.14)
	polvo.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, 0.4),
		NumberSequenceKeypoint.new(0.8, 0.4),
		NumberSequenceKeypoint.new(1, 1),
	})
	polvo.Color = ColorSequence.new(Color3.fromRGB(255, 220, 170))
	polvo.LightInfluence = 1
	polvo.LightEmission = 0.2
	polvo.Parent = zona
end

--[[
	Construye la "caja" de un cuarto: piso, muros, techo, antorchas y detalles.
	opciones:
	  sinPiso = true       (el cuarto pone su propio piso, p. ej. el cenote)
	  muroInicio = true    (pared al principio, solo el primer cuarto)
	  muroFinal = true     (pared al final, solo el último cuarto)
	  sinEscombros = true  (no tirar piedritas en el piso, p. ej. donde hay losas)
]]
function Util.sala(padre: Instance, x0: number, largo: number, opciones: { [string]: boolean }?)
	local op = opciones or {}
	local W, H = Util.ANCHO, Util.ALTO
	local C = Util.COLOR
	local cx = x0 + largo / 2

	if not op.sinPiso then
		Util.pieza(padre, "Piso", Vector3.new(largo, 1, W), CFrame.new(cx, 0.5, 0), C.PIEDRA_OSCURA, Enum.Material.Limestone)
	end
	Util.pieza(padre, "MuroIzq", Vector3.new(largo, H, 2), CFrame.new(cx, H / 2 + 1, -W / 2 - 1), C.PIEDRA, Enum.Material.Sandstone)
	Util.pieza(padre, "MuroDer", Vector3.new(largo, H, 2), CFrame.new(cx, H / 2 + 1, W / 2 + 1), C.PIEDRA, Enum.Material.Sandstone)
	Util.pieza(padre, "Techo", Vector3.new(largo, 2, W + 4), CFrame.new(cx, H + 2, 0), C.PIEDRA_OSCURA, Enum.Material.Sandstone)
	if op.muroInicio then
		Util.pieza(padre, "MuroInicio", Vector3.new(2, H, W + 4), CFrame.new(x0 - 1, H / 2 + 1, 0), C.PIEDRA, Enum.Material.Sandstone)
	end
	if op.muroFinal then
		Util.pieza(padre, "MuroFinal", Vector3.new(2, H, W + 4), CFrame.new(x0 + largo + 1, H / 2 + 1, 0), C.PIEDRA, Enum.Material.Sandstone)
	end

	local rng = Random.new()
	local PIEDRA_CLARA = C.PIEDRA:Lerp(Color3.new(1, 1, 1), 0.08)
	local PIEDRA_PANEL = C.PIEDRA:Lerp(C.PIEDRA_OSCURA, 0.3) -- un poco más oscuro que el muro: se ve hundido

	for x = x0 + 10, x0 + largo - 5, 20 do
		for _, lado in ipairs({ -1, 1 }) do
			Util.antorcha(padre, x, lado)

			-- Panel con un glifo tallado debajo de cada antorcha (así queda iluminado)
			local panel = Util.pieza(padre, "Glifo", Vector3.new(3, 3, 0.2), CFrame.new(x, 4.8, lado * (W / 2 - 0.1)), PIEDRA_PANEL, Enum.Material.Limestone)
			soloAdorno(panel)
			local gui = Instance.new("SurfaceGui")
			gui.Face = if lado < 0 then Enum.NormalId.Back else Enum.NormalId.Front -- la cara que mira al pasillo
			gui.PixelsPerStud = 50
			gui.Parent = panel
			dibujarGlifo(gui, rng)
		end
	end

	-- Vigas de piedra cruzando el techo: marcan la distancia y dan profundidad
	for x = x0 + 5, x0 + largo - 1, 10 do
		local viga = Util.pieza(padre, "Viga", Vector3.new(1.6, 1.2, W), CFrame.new(x, H + 0.4, 0), C.PIEDRA_OSCURA:Lerp(Color3.new(0, 0, 0), 0.15), Enum.Material.Sandstone)
		soloAdorno(viga)
	end

	for _, lado in ipairs({ -1, 1 }) do
		-- Cornisa arriba de los muros
		local cornisa = Util.pieza(padre, "Cornisa", Vector3.new(largo, 0.8, 0.6), CFrame.new(cx, 15.6, lado * (W / 2 - 0.3)), PIEDRA_CLARA, Enum.Material.Sandstone)
		soloAdorno(cornisa)
		-- Zócalo al pie de los muros (no en el cenote, que no tiene piso)
		if not op.sinPiso then
			local zocalo = Util.pieza(padre, "Zocalo", Vector3.new(largo, 1.1, 0.5), CFrame.new(cx, 1.55, lado * (W / 2 - 0.25)), C.PIEDRA_OSCURA, Enum.Material.Sandstone)
			soloAdorno(zocalo)
		end
	end

	-- Piedritas y escombro junto a los muros
	if not op.sinPiso and not op.sinEscombros then
		for _ = 1, math.floor(largo / 5) do
			local lado = if rng:NextNumber() < 0.5 then -1 else 1
			local t = rng:NextNumber(0.3, 1.0)
			local roca = Util.pieza(
				padre,
				"Escombro",
				Vector3.new(t * rng:NextNumber(0.8, 1.4), t * 0.7, t),
				CFrame.new(x0 + rng:NextNumber(1, largo - 1), 1 + t * 0.3, lado * (W / 2 - 0.6 - rng:NextNumber(0, 0.8)))
					* CFrame.Angles(rng:NextNumber(-0.4, 0.4), rng:NextNumber(0, math.pi * 2), rng:NextNumber(-0.4, 0.4)),
				C.PIEDRA:Lerp(C.PIEDRA_OSCURA, rng:NextNumber(0.2, 0.8)),
				Enum.Material.Slate
			)
			soloAdorno(roca)
		end
	end

	Util.polvo(padre, Vector3.new(cx, H / 2 + 1, 0), Vector3.new(largo, H - 2, W - 2))
end

-- Aviso grande arriba de la pantalla (para todos, o para un jugador)
local function textoAviso(jugador: Player): TextLabel?
	local playerGui = jugador:FindFirstChildOfClass("PlayerGui")
	if not playerGui then
		return nil
	end
	local gui = playerGui:FindFirstChild("Avisos")
	if not gui then
		gui = Instance.new("ScreenGui")
		gui.Name = "Avisos"
		gui.ResetOnSpawn = false
		gui.Parent = playerGui
		local t = Instance.new("TextLabel")
		t.Name = "Texto"
		t.AnchorPoint = Vector2.new(0.5, 0)
		t.Position = UDim2.fromScale(0.5, 0.12)
		t.Size = UDim2.fromScale(0.7, 0.06)
		t.BackgroundTransparency = 1
		t.Font = Enum.Font.Fantasy
		t.TextScaled = true
		t.TextColor3 = Util.COLOR.TEXTO
		t.TextStrokeColor3 = Util.COLOR.CONTORNO
		t.TextStrokeTransparency = 0
		t.Text = ""
		t.Parent = gui
	end
	return gui:FindFirstChild("Texto") :: TextLabel
end

function Util.aviso(texto: string, segundos: number?, jugador: Player?)
	local lista = if jugador then { jugador } else Players:GetPlayers()
	for _, j in ipairs(lista) do
		local t = textoAviso(j)
		if t then
			t.Text = texto
			local id = (t:GetAttribute("Id") or 0) + 1
			t:SetAttribute("Id", id)
			task.delay(segundos or 3, function()
				if t:GetAttribute("Id") == id then
					t.Text = ""
				end
			end)
		end
	end
end

-- 222 segundos -> "3:42"
function Util.formatoTiempo(segundos: number): string
	local s = math.floor(segundos)
	return string.format("%d:%02d", s // 60, s % 60)
end

-- Tarjeta de resumen en el centro de la pantalla (fin de ronda)
function Util.resumen(jugador: Player, titulo: string, lineas: { string }, segundos: number)
	local playerGui = jugador:FindFirstChildOfClass("PlayerGui")
	if not playerGui then
		return
	end
	local viejo = playerGui:FindFirstChild("Resumen")
	if viejo then
		viejo:Destroy()
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "Resumen"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5

	local marco = Instance.new("Frame")
	marco.AnchorPoint = Vector2.new(0.5, 0.5)
	marco.Position = UDim2.fromScale(0.5, 0.5)
	marco.Size = UDim2.fromScale(0.5, 0.45)
	marco.BackgroundColor3 = Color3.fromRGB(30, 22, 15)
	marco.BackgroundTransparency = 0.1
	marco.Parent = gui
	local limite = Instance.new("UISizeConstraint")
	limite.MaxSize = Vector2.new(480, 320)
	limite.Parent = marco
	local esquina = Instance.new("UICorner")
	esquina.CornerRadius = UDim.new(0, 12)
	esquina.Parent = marco
	local borde = Instance.new("UIStroke")
	borde.Color = Util.COLOR.GLIFO
	borde.Thickness = 3
	borde.Parent = marco

	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(0.9, 0.22)
	t.Position = UDim2.fromScale(0.05, 0.05)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.Fantasy
	t.TextScaled = true
	t.TextColor3 = Util.COLOR.GLIFO
	t.TextStrokeColor3 = Util.COLOR.CONTORNO
	t.TextStrokeTransparency = 0
	t.Text = titulo
	t.Parent = marco

	local lista = Instance.new("Frame")
	lista.Size = UDim2.fromScale(0.85, 0.65)
	lista.Position = UDim2.fromScale(0.075, 0.3)
	lista.BackgroundTransparency = 1
	lista.Parent = marco
	local orden = Instance.new("UIListLayout")
	orden.Padding = UDim.new(0.03, 0)
	orden.Parent = lista

	local alto = 1 / math.max(#lineas, 4) - 0.03
	for i, texto in ipairs(lineas) do
		local l = Instance.new("TextLabel")
		l.LayoutOrder = i
		l.Size = UDim2.fromScale(1, alto)
		l.BackgroundTransparency = 1
		l.Font = Enum.Font.GothamMedium
		l.TextScaled = true
		l.TextXAlignment = Enum.TextXAlignment.Left
		l.TextColor3 = Util.COLOR.TEXTO
		l.Text = texto
		l.Parent = lista
	end

	gui.Parent = playerGui
	Debris:AddItem(gui, segundos)
end

return Util

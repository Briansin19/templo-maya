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
-- ¿Hay algún jugador con su personaje entre esas X (más un margen)?
-- Sirve para que lo que se mueve en cada cuadro solo se mueva si alguien lo ve:
-- cada movimiento se manda por la red a todos los jugadores.
function Util.hayJugadorCerca(desde: number, hasta: number, margen: number): boolean
	for _, jugador in ipairs(Players:GetPlayers()) do
		local raiz = jugador.Character and jugador.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if raiz and raiz.Position.X > desde - margen and raiz.Position.X < hasta + margen then
			return true
		end
	end
	return false
end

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

function Util.antorcha(padre: Instance, x: number, lado: number, ancho: number?)
	local W = ancho or Util.ANCHO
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

----------------------------------------------------------------------
-- Arquitectura: losas, columnas y friso
----------------------------------------------------------------------

local LOSA = 4 -- tamaño de cada losa del piso
local JUNTA = 0.12 -- separación entre losas (se ve la base oscura)

-- Piso de losas: una base oscura (tope en 0.97) y encima losas delgadas cuyo
-- tope queda en 1, igual que el piso liso de antes. Así las lanzas siguen
-- escondidas y todo lo que se pone "sobre el piso" no cambia. Las juntas son
-- poco hondas para que los pies no se hundan al pisarlas.
local function pisoDeLosas(padre: Instance, x0: number, largo: number, rng: Random, W: number)
	local C = Util.COLOR
	Util.pieza(padre, "Piso", Vector3.new(largo, 0.97, W), CFrame.new(x0 + largo / 2, 0.485, 0), C.PIEDRA_OSCURA:Lerp(Color3.new(0, 0, 0), 0.4), Enum.Material.Limestone)

	local nx = math.max(1, math.round(largo / LOSA))
	local nz = math.max(1, math.round(W / LOSA))
	local lx, lz = largo / nx, W / nz
	for i = 0, nx - 1 do
		for j = 0, nz - 1 do
			local cx = x0 + (i + 0.5) * lx
			local cz = -W / 2 + (j + 0.5) * lz
			local color = C.PIEDRA_OSCURA:Lerp(C.PIEDRA, rng:NextNumber(0, 0.6)):Lerp(Color3.new(0, 0, 0), rng:NextNumber(0, 0.18))
			if rng:NextNumber() < 0.1 then
				color = color:Lerp(Color3.fromRGB(85, 95, 55), 0.35) -- con algo de musgo
			end
			local tam = Vector3.new(lx - JUNTA, 0.1, lz - JUNTA)
			if rng:NextNumber() < 0.15 then
				-- Losa partida en dos: una mitad un poco hundida y chueca
				local enX = rng:NextNumber() < 0.5
				local corte = rng:NextNumber(0.35, 0.65)
				local hueco = 0.2
				for mitad = 0, 1 do
					local frac = if mitad == 0 then corte else 1 - corte
					local despl = if mitad == 0 then (corte - 1) / 2 else corte / 2
					local s, offset
					if enX then
						s = Vector3.new(tam.X * frac - hueco / 2, 0.1, tam.Z)
						offset = Vector3.new(despl * tam.X, 0, 0)
					else
						s = Vector3.new(tam.X, 0.1, tam.Z * frac - hueco / 2)
						offset = Vector3.new(0, 0, despl * tam.Z)
					end
					-- La mitad rota: más oscura y un poco hundida. Sin inclinarla: la base
					-- (tope 0.97) la atravesaría y se vería una cuña de otro color.
					local rota = mitad == 1
					local hundir = if rota then 0.02 else 0
					local tono = if rota then color:Lerp(Color3.new(0, 0, 0), 0.22) else color
					Util.pieza(padre, "Losa", s, CFrame.new(Vector3.new(cx, 0.95 - hundir, cz) + offset), tono, Enum.Material.Limestone)
				end
			else
				Util.pieza(padre, "Losa", tam, CFrame.new(cx, 0.95, cz), color, Enum.Material.Limestone)
			end
		end
	end
end

-- Columna pegada a ambos muros en x (marca la unión entre cuartos).
-- Sin piso (cenote) baja hasta el fondo y no lleva base, para no dar escalón.
local function columnas(padre: Instance, x: number, sinPiso: boolean, W: number)
	local H = Util.ALTO
	local C = Util.COLOR
	local abajo = if sinPiso then -14 else 1 -- -14 = fondo del pozo del cenote
	local arriba = H + 1
	for _, lado in ipairs({ -1, 1 }) do
		local z = lado * (W / 2 - 0.4)
		Util.pieza(padre, "Columna", Vector3.new(1.6, arriba - abajo, 0.8), CFrame.new(x, (arriba + abajo) / 2, z), C.PIEDRA:Lerp(C.PIEDRA_OSCURA, 0.15), Enum.Material.Sandstone)
		if not sinPiso then
			Util.pieza(padre, "BaseColumna", Vector3.new(2.2, 1.2, 1.2), CFrame.new(x, 1.6, lado * (W / 2 - 0.6)), C.PIEDRA_OSCURA, Enum.Material.Sandstone)
		end
		local capitel = Util.pieza(padre, "Capitel", Vector3.new(2.3, 0.8, 1.2), CFrame.new(x, 16.6, lado * (W / 2 - 0.6)), C.PIEDRA_OSCURA, Enum.Material.Sandstone)
		soloAdorno(capitel)
	end
end

-- Friso bajo la cornisa: banda oscura con grecas escalonadas en zigzag
local function friso(padre: Instance, x0: number, largo: number, W: number)
	local C = Util.COLOR
	local Y = 13.9
	local PASO = 3 -- un escalón cada 3 studs (cada 2 eran demasiadas piezas en un templo largo)
	local fondo = C.PIEDRA:Lerp(C.PIEDRA_OSCURA, 0.55)
	local relieve = C.PIEDRA:Lerp(Color3.new(1, 1, 1), 0.05)
	for _, lado in ipairs({ -1, 1 }) do
		local banda = Util.pieza(padre, "Friso", Vector3.new(largo, 1.6, 0.25), CFrame.new(x0 + largo / 2, Y, lado * (W / 2 - 0.125)), fondo, Enum.Material.Sandstone)
		soloAdorno(banda)
		local n = math.floor(largo / PASO)
		local inicio = x0 + (largo - n * PASO) / 2
		for i = 0, n - 1 do
			local x = inicio + (i + 0.5) * PASO
			-- Escalón: un bloque arriba o abajo, alternando, y uno vertical que los une
			local dy = if i % 2 == 0 then 0.4 else -0.4
			local z = lado * (W / 2 - 0.3)
			local h = Util.pieza(padre, "Greca", Vector3.new(PASO - 0.35, 0.4, 0.12), CFrame.new(x, Y + dy, z), relieve, Enum.Material.Sandstone)
			local v = Util.pieza(padre, "Greca", Vector3.new(0.4, 1.2, 0.12), CFrame.new(x + PASO / 2, Y, z), relieve, Enum.Material.Sandstone)
			soloAdorno(h)
			soloAdorno(v)
		end
	end
end

-- Pozo sin fondo visible bajo un tramo del pasillo (de x a x + largo).
-- Las paredes de los extremos quedan 0.05 bajo el piso (si su tope coincide con
-- el de las losas vecinas, parpadean); las de los lados llegan justo al muro
-- (sin rendija de la que colgarse). Oscuridad que sube del fondo, y quien cae
-- por debajo de y = -6 muere.
function Util.pozo(padre: Instance, x: number, largo: number)
	local W = Util.ANCHO
	local FONDO = -14
	local alto = 1 - FONDO - 0.05
	local cx = x + largo / 2
	Util.pieza(padre, "FondoPozo", Vector3.new(largo, 1, W), CFrame.new(cx, FONDO - 0.5, 0), Color3.fromRGB(20, 15, 12), Enum.Material.Slate)
	local altoLado = 1 - FONDO
	for _, lado in ipairs({ -1, 1 }) do
		Util.pieza(padre, "ParedPozo", Vector3.new(largo, altoLado, 2), CFrame.new(cx, FONDO + altoLado / 2, lado * (W / 2 + 1)), Util.COLOR.PIEDRA_OSCURA, Enum.Material.Rock)
	end
	for _, xp in ipairs({ x - 1, x + largo + 1 }) do
		Util.pieza(padre, "ParedPozo", Vector3.new(2, alto, W + 4), CFrame.new(xp, FONDO + alto / 2, 0), Util.COLOR.PIEDRA_OSCURA, Enum.Material.Rock)
	end
	local oscuridad = Util.pieza(padre, "Oscuridad", Vector3.new(largo, 6, W), CFrame.new(cx, FONDO + 3, 0), Color3.new(0, 0, 0), Enum.Material.SmoothPlastic)
	oscuridad.Transparency = 0.15
	oscuridad.CastShadow = false
	soloAdorno(oscuridad)

	local abismo = Util.pieza(padre, "Abismo", Vector3.new(largo, 4, W), CFrame.new(cx, -8, 0), Color3.new(0, 0, 0), Enum.Material.SmoothPlastic)
	abismo.Transparency = 1
	abismo.CanCollide = false
	abismo.CanQuery = false
	abismo.Touched:Connect(function(parte)
		local humanoide = Util.humanoideDe(parte)
		if humanoide and humanoide.Health > 0 then
			humanoide.Health = 0
		end
	end)
end

--[[
	Construye la "caja" de un cuarto: piso, muros, techo, antorchas y detalles.
	opciones:
	  sinPiso = true       (el cuarto pone su propio piso, p. ej. el cenote)
	  muroInicio = true    (pared al principio, solo el primer cuarto)
	  muroFinal = true     (pared al final, solo el último cuarto)
	  sinEscombros = true  (no tirar piedritas en el piso, p. ej. donde hay losas)
  sinAntorchas = true  (cuarto oscuro: sin antorchas en los muros)
  ancho = 36           (sala más ancha que el pasillo, p. ej. el lobby de la carrera)
]]
function Util.sala(padre: Instance, x0: number, largo: number, opciones: { [string]: any }?)
	local op = opciones or {}
	local W, H = op.ancho or Util.ANCHO, Util.ALTO
	local C = Util.COLOR
	local cx = x0 + largo / 2

	local rng = Random.new()
	if not op.sinPiso then
		pisoDeLosas(padre, x0, largo, rng, W)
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

	local PIEDRA_CLARA = C.PIEDRA:Lerp(Color3.new(1, 1, 1), 0.08)
	local PIEDRA_PANEL = C.PIEDRA:Lerp(C.PIEDRA_OSCURA, 0.3) -- un poco más oscuro que el muro: se ve hundido

	for x = x0 + 10, x0 + largo - 5, 20 do
		for _, lado in ipairs({ -1, 1 }) do
			if not op.sinAntorchas then
				Util.antorcha(padre, x, lado, W)
			end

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

	-- Columnas en la unión con el cuarto anterior (y al final del último)
	columnas(padre, x0, op.sinPiso == true, W)
	if op.muroFinal then
		columnas(padre, x0 + largo, false, W)
	end
	friso(padre, x0, largo, W)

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

-- Tragaluz en el techo con luz de luna: aclara el centro de las salas anchas
function Util.tragaluz(padre: Instance, x: number)
	local panel = Util.pieza(padre, "Tragaluz", Vector3.new(7, 0.2, 7), CFrame.new(x, Util.ALTO + 0.95, 0), Color3.fromRGB(190, 210, 240), Enum.Material.Neon)
	soloAdorno(panel)
	panel.CastShadow = false
	local foco = Util.pieza(padre, "FocoTragaluz", Vector3.new(0.2, 0.2, 0.2), CFrame.new(x, 13, 0), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic)
	foco.Transparency = 1
	soloAdorno(foco)
	local luz = Instance.new("PointLight")
	luz.Color = Color3.fromRGB(200, 215, 245)
	luz.Range = 32
	luz.Brightness = 0.5
	luz.Parent = foco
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
	-- Abajo del centro: arriba van el aviso y la cuenta regresiva del derrumbe
	marco.AnchorPoint = Vector2.new(0.5, 0)
	marco.Position = UDim2.fromScale(0.5, 0.42)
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

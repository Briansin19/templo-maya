--[[
	Kukulkan: "El paso de Kukulkán".
	Una serpiente emplumada vive en un canal a un lado del pasillo y te sigue.
	1. Mientras avanzas, cada pocos segundos se pone roja y se coloca en el
	   punto adonde vas a llegar si sigues igual (calcula tu velocidad en ese
	   momento). Luego muerde ahí. Para esquivarla: frena o cambia de ritmo
	   (si estabas quieto, muévete).
	2. En el último tramo sale del canal y te persigue por el piso, entre
	   columnas, hasta la salida.
	Solo mata la cabeza. El cuerpo sigue el camino de la cabeza (como una
	serpiente de verdad) y no estorba.
]]
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local Util = require(script.Parent.Parent.Util)
local Sonidos = require(script.Parent.Parent.Sonidos)

local Kukulkan = {}

Kukulkan.largo = 96
local PERSECUCION = 30 -- metros finales donde te persigue por el piso
local INICIO = 8 -- piso antes de que empiece a atacar

-- Canal donde vive (de un lado del pasillo)
local PARAPETO_Z = 5.2 -- centro del murete que separa el canal del pasillo
local PARAPETO_ALTO = 1.8
local CANAL_Z = 6.7

-- Cuerpo
local SEGMENTOS = 20
local SEPARACION = 1.5
local GROSOR = 2.0 -- grosor del cuerpo junto a la cabeza (se adelgaza hacia la cola)
local ESCALA_CABEZA = 1.4

-- Ataque
local VEL_SIGUE = 22
local VEL_MORDIDA = 75 -- rápida: cruza el pasillo en ~0.2 s, así cae casi igual en cualquier carril
local VEL_REGRESO = 24
-- Zona que mata alrededor de la cabeza al morder: más larga a lo largo del pasillo
-- (para que mate igual en el carril de junto al canal y en el del otro lado)
local MORDIDA_X = 2.4
local MORDIDA_Z = 2.0
local RADIO_PERSIGUE = 2.0

local COLOR_JADE = Color3.fromRGB(110, 125, 120) -- piedra gris verdosa, como la cabeza
local COLOR_JADE_OSCURO = Color3.fromRGB(80, 95, 90)
local COLORES_PLUMA = { Color3.fromRGB(70, 170, 140), Color3.fromRGB(110, 190, 165), Color3.fromRGB(50, 140, 120) } -- como el penacho de la cabeza
local ROJO_OJOS = Color3.fromRGB(255, 40, 30)

local function sinFisica(parte: BasePart)
	parte.Anchored = true
	parte.CanCollide = false
	parte.CanQuery = false
	parte.CanTouch = false
	parte.CastShadow = false
end

-- Cabeza: el modelo CabezaSerpiente (agrandado) o, si no está, una simple con piezas.
-- Devuelve un Model con WorldPivot en su centro y "frente" = -Z.
local function crearCabeza(carpeta: Folder): Model
	local modelos = ServerStorage:FindFirstChild("Modelos")
	local molde = modelos and modelos:FindFirstChild("CabezaSerpiente")
	local cabeza: Model
	if molde and molde:IsA("Model") then
		cabeza = molde:Clone()
		cabeza:ScaleTo(cabeza:GetScale() * ESCALA_CABEZA)
		for _, d in ipairs(cabeza:GetDescendants()) do
			if d:IsA("BasePart") then
				sinFisica(d)
			elseif d:IsA("WeldConstraint") or d:IsA("JointInstance") then
				d:Destroy()
			end
		end
	else
		cabeza = Instance.new("Model")
		local craneo = Util.pieza(cabeza, "Craneo", Vector3.new(2.8, 2.2, 3.6), CFrame.new(), COLOR_JADE, Enum.Material.Slate)
		local quijada = Util.pieza(cabeza, "Quijada", Vector3.new(2.4, 0.7, 3.0), CFrame.new(0, -1.3, -0.3), COLOR_JADE_OSCURO, Enum.Material.Slate)
		for _, s in ipairs({ -1, 1 }) do
			local colmillo = Util.pieza(cabeza, "Colmillo", Vector3.new(0.25, 0.8, 0.25), CFrame.new(s * 0.8, -0.9, -1.6), Color3.fromRGB(235, 225, 200), Enum.Material.SmoothPlastic)
			sinFisica(colmillo)
		end
		sinFisica(craneo)
		sinFisica(quijada)
		cabeza.PrimaryPart = craneo
	end
	cabeza.Name = "CabezaKukulkan"
	local centro = cabeza:GetBoundingBox()
	cabeza.WorldPivot = CFrame.new(centro.Position)
	local _, tamano = cabeza:GetBoundingBox()

	-- Luz roja que se prende antes de morder (el Highlight la pinta de rojo)
	local luz = Instance.new("PointLight")
	luz.Name = "LuzOjos"
	luz.Color = ROJO_OJOS
	luz.Range = 9
	luz.Brightness = 0
	luz.Parent = cabeza.PrimaryPart or cabeza:FindFirstChildWhichIsA("BasePart", true)

	-- El modelo ya trae ojos y penacho; la cabeza simple no: se los pone
	if not (molde and molde:IsA("Model")) then
		for _, s in ipairs({ -1, 1 }) do
			local ojo = Util.pieza(cabeza, "Ojo", Vector3.new(0.45, 0.35, 0.2), CFrame.new(centro.Position + Vector3.new(s * 0.8, 0.5, -tamano.Z * 0.5 + 0.05)), ROJO_OJOS, Enum.Material.Neon)
			sinFisica(ojo)
		end
	end
	for k = 1, if molde and molde:IsA("Model") then 0 else 5 do
		local a = (k - 3) * 0.35
		local pluma = Util.pieza(
			cabeza,
			"Pluma",
			Vector3.new(0.25, 2.2, 0.6),
			CFrame.new(centro.Position + Vector3.new(math.sin(a) * tamano.X * 0.45, tamano.Y * 0.35, tamano.Z * 0.35)) * CFrame.Angles(math.rad(-35), 0, -a),
			COLORES_PLUMA[(k % #COLORES_PLUMA) + 1],
			Enum.Material.Fabric
		)
		sinFisica(pluma)
	end

	local alerta = Instance.new("Highlight")
	alerta.FillColor = ROJO_OJOS
	alerta.OutlineColor = ROJO_OJOS
	alerta.FillTransparency = 0.55
	alerta.Enabled = false
	alerta.Parent = cabeza

	cabeza.Parent = carpeta
	return cabeza
end

function Kukulkan.construir(ctx, carpeta: Folder, x0: number)
	local W = Util.ANCHO
	local C = Util.COLOR
	local rng: Random = ctx.rng
	local dificultad = ctx.dificultad or 0
	local largo = Kukulkan.largo
	local s = if rng:NextNumber() < 0.5 then -1 else 1 -- de qué lado está el canal
	local xPersigue = x0 + largo - PERSECUCION
	local preparacion = 0.9 - 0.3 * dificultad -- segundos con los ojos brillando antes de morder
	local velPersigue = 16.5 + 1.5 * dificultad

	Util.sala(carpeta, x0, largo, { sinAntorchas = true })
	-- Antorchas solo del lado sin canal
	for x = x0 + 10, x0 + largo - 5, 20 do
		Util.antorcha(carpeta, x, -s)
	end

	-- Canal: murete con gemas de jade que alumbran de verde
	local largoCanal = largo - 2
	Util.pieza(carpeta, "Parapeto", Vector3.new(largoCanal, PARAPETO_ALTO, 0.6), CFrame.new(x0 + 1 + largoCanal / 2, 1 + PARAPETO_ALTO / 2, s * PARAPETO_Z), C.PIEDRA:Lerp(C.PIEDRA_OSCURA, 0.4), Enum.Material.Sandstone)
	local fondo = Util.pieza(carpeta, "FondoCanal", Vector3.new(largoCanal, 0.1, W / 2 - PARAPETO_Z - 0.3), CFrame.new(x0 + 1 + largoCanal / 2, 1.06, s * (PARAPETO_Z + 0.3 + (W / 2 - PARAPETO_Z - 0.3) / 2)), Color3.fromRGB(25, 35, 28), Enum.Material.Slate)
	fondo.CanCollide = false
	for x = x0 + 6, x0 + largo - 4, 10 do
		local gema = Util.pieza(carpeta, "GemaJade", Vector3.new(0.6, 0.6, 0.15), CFrame.new(x, 1 + PARAPETO_ALTO * 0.55, s * (PARAPETO_Z - 0.33)) * CFrame.Angles(0, 0, math.rad(45)), Color3.fromRGB(60, 220, 140), Enum.Material.Neon)
		gema.CanCollide = false
		local luz = Instance.new("PointLight")
		luz.Color = Color3.fromRGB(70, 200, 130)
		luz.Range = 11
		luz.Brightness = 0.9
		luz.Parent = gema
	end

	-- Columnas en el tramo final (hay que esquivarlas mientras te persigue)
	local function columna(x: number, z: number, d: number)
		local col = Util.pieza(carpeta, "ColumnaKukulkan", Vector3.new(Util.ALTO, d, d), CFrame.new(x, 1 + Util.ALTO / 2, z) * CFrame.Angles(0, 0, math.rad(90)), C.PIEDRA, Enum.Material.Sandstone)
		col.Shape = Enum.PartType.Cylinder
		-- Base cuadrada
		Util.pieza(carpeta, "BaseColumna", Vector3.new(d + 0.8, 0.8, d + 0.8), CFrame.new(x, 1.4, z), C.PIEDRA_OSCURA, Enum.Material.Sandstone)
	end

	-- Tramo de las mordidas: columnas sueltas, alternando lados. No tapan el
	-- paso pero estorban: hay que esquivarlas mientras cuidas la mordida.
	local ladoSuelta = if rng:NextNumber() < 0.5 then -1 else 1
	for x = x0 + 18, xPersigue - 8, 12 do
		columna(x + rng:NextNumber(-1.5, 1.5), ladoSuelta * 3, 2.4)
		ladoSuelta = -ladoSuelta
	end

	-- Tramo de la persecución: 3 barreras separadas, cada una tapa medio
	-- pasillo (una columna y un muro derrumbado hasta la pared), alternando
	-- lados: hay que hacer zigzag, y la serpiente gira más lento que tú.
	local lado = if rng:NextNumber() < 0.5 then -1 else 1
	for k = 0, 2 do
		local x = xPersigue + 5 + k * 10
		columna(x, lado * 1.6, 3.2)
		-- Muro derrumbado de la columna a la pared (alto: no se brinca)
		local desde, hasta = 3.0, W / 2
		local muro = Util.pieza(carpeta, "MuroDerrumbado", Vector3.new(2.2, 6, hasta - desde), CFrame.new(x, 4, lado * (desde + hasta) / 2), C.PIEDRA:Lerp(C.PIEDRA_OSCURA, 0.35), Enum.Material.Slate)
		muro.CFrame *= CFrame.Angles(rng:NextNumber(-0.05, 0.05), 0, 0)
		-- Piedras caídas encima (se ve roto)
		for _ = 1, 3 do
			local t = rng:NextNumber(0.8, 1.6)
			local roca = Util.pieza(carpeta, "Escombro", Vector3.new(t * 1.4, t, t), CFrame.new(x + rng:NextNumber(-0.6, 0.6), 7 + t / 2, lado * rng:NextNumber(desde + 0.5, hasta - 0.5)) * CFrame.Angles(rng:NextNumber(-0.4, 0.4), rng:NextNumber(0, 6), rng:NextNumber(-0.4, 0.4)), C.PIEDRA_OSCURA, Enum.Material.Slate)
			roca.CanCollide = false
		end
		lado = -lado
	end

	-- La serpiente
	local cabeza = crearCabeza(carpeta)
	local alerta = cabeza:FindFirstChildOfClass("Highlight") :: Highlight
	local luzOjos = cabeza:FindFirstChild("LuzOjos", true) :: PointLight?
	local parteSonido = (cabeza.PrimaryPart or cabeza:FindFirstChildWhichIsA("BasePart", true)) :: BasePart
	local _, tamanoCabeza = cabeza:GetBoundingBox()
	local cuello = tamanoCabeza.Z * 0.45 -- el cuerpo empieza detrás de la cabeza

	local function encenderOjos(si: boolean)
		alerta.Enabled = si
		if luzOjos then
			luzOjos.Brightness = if si then 2 else 0
		end
	end

	-- Cuerpo: esferas que se adelgazan, con aros de plumas cada 4
	type Segmento = { parte: BasePart, plumas: { { parte: BasePart, offset: CFrame } } }
	local segmentos: { Segmento } = {}
	for k = 1, SEGMENTOS do
		local d = GROSOR * (1 - 0.65 * (k - 1) / (SEGMENTOS - 1))
		local parte = Util.pieza(carpeta, "CuerpoKukulkan", Vector3.new(d, d, d), CFrame.new(), if k % 2 == 0 then COLOR_JADE else COLOR_JADE_OSCURO, Enum.Material.Slate)
		parte.Shape = Enum.PartType.Ball
		sinFisica(parte)
		local seg: Segmento = { parte = parte, plumas = {} }
		if k % 4 == 2 then
			for j = 0, 2 do
				local a = (j - 1) * 0.7
				local pluma = Util.pieza(carpeta, "PlumaKukulkan", Vector3.new(0.2, d * 0.9, 0.5), CFrame.new(), COLORES_PLUMA[j + 1], Enum.Material.Fabric)
				sinFisica(pluma)
				table.insert(seg.plumas, {
					parte = pluma,
					offset = CFrame.Angles(0, 0, a) * CFrame.new(0, d * 0.7, 0) * CFrame.Angles(math.rad(-30), 0, 0),
				})
			end
		end
		table.insert(segmentos, seg)
	end

	-- Camino que deja la cabeza (lo más nuevo primero): el cuerpo lo sigue
	local rastro: { Vector3 } = {}
	local function canalEn(x: number, t: number): Vector3
		return Vector3.new(x, 1 + PARAPETO_ALTO + 0.4 + 0.3 * math.sin(t * 3), s * (CANAL_Z + 0.5 * math.sin(x * 0.6 + t * 2)))
	end
	local cabezaPos = canalEn(x0 + 7, 0)
	for k = 0, SEGMENTOS * 2 do
		table.insert(rastro, cabezaPos - Vector3.new(k * SEPARACION * 0.5, 0, 0))
	end
	local mira = Vector3.new(1, 0, 0) -- hacia dónde ve la cabeza

	local function puntoEnRastro(distancia: number): (Vector3, Vector3)
		local recorrido = 0
		for k = 1, #rastro - 1 do
			local a, b = rastro[k], rastro[k + 1]
			local tramo = (a - b).Magnitude
			if recorrido + tramo >= distancia and tramo > 0 then
				local p = a:Lerp(b, (distancia - recorrido) / tramo)
				return p, (a - b).Unit
			end
			recorrido += tramo
		end
		local ultimo = rastro[#rastro]
		return ultimo, Vector3.new(1, 0, 0)
	end

	local partes: { BasePart } = {}
	local cframes: { CFrame } = {}
	local function dibujar(t: number)
		local plano = Vector3.new(mira.X, 0, mira.Z)
		if plano.Magnitude < 0.01 then
			plano = Vector3.new(1, 0, 0)
		end
		local inclinacion = math.clamp(mira.Y, -0.6, 0.6)
		cabeza:PivotTo(CFrame.lookAt(cabezaPos, cabezaPos + plano.Unit + Vector3.new(0, inclinacion, 0)))

		table.clear(partes)
		table.clear(cframes)
		for k, seg in ipairs(segmentos) do
			local p, dir = puntoEnRastro(cuello + (k - 0.5) * SEPARACION)
			-- Ondula un poco aunque esté quieta
			p += Vector3.new(0, 0.15 * math.sin(t * 4 - k * 0.6), 0)
			local cf = CFrame.lookAt(p, p + dir)
			table.insert(partes, seg.parte)
			table.insert(cframes, cf)
			for _, pl in ipairs(seg.plumas) do
				table.insert(partes, pl.parte)
				table.insert(cframes, cf * pl.offset)
			end
		end
		workspace:BulkMoveTo(partes, cframes, Enum.BulkMoveMode.FireCFrameChanged)
	end

	local function moverHacia(destino: Vector3, velocidad: number, dt: number): boolean
		local d = destino - cabezaPos
		local paso = velocidad * dt
		if d.Magnitude <= paso then
			cabezaPos = destino
			return true
		end
		mira = d.Unit
		cabezaPos += d.Unit * paso
		return false
	end

	local function grabarRastro()
		if (cabezaPos - rastro[1]).Magnitude > 0.25 then
			table.insert(rastro, 1, cabezaPos)
			if #rastro > SEGMENTOS * 8 then
				table.remove(rastro)
			end
		end
	end

	-- El jugador vivo que va más adelante dentro del cuarto
	local function objetivo(): (Humanoid?, BasePart?)
		local mejorH, mejorR, mejorX = nil, nil, -math.huge
		for _, jugador in ipairs(Players:GetPlayers()) do
			local personaje = jugador.Character
			local raiz = personaje and personaje:FindFirstChild("HumanoidRootPart") :: BasePart?
			local humanoide = personaje and personaje:FindFirstChildOfClass("Humanoid")
			if raiz and humanoide and humanoide.Health > 0 then
				local p = raiz.Position
				if p.X > x0 + 1 and p.X < x0 + largo - 1 and math.abs(p.Z) < W / 2 and p.Y > -2 and p.X > mejorX then
					mejorH, mejorR, mejorX = humanoide, raiz, p.X
				end
			end
		end
		return mejorH, mejorR
	end

	local function matarCerca(radio: number, soloPlano: boolean)
		for _, jugador in ipairs(Players:GetPlayers()) do
			local personaje = jugador.Character
			local raiz = personaje and personaje:FindFirstChild("HumanoidRootPart") :: BasePart?
			local humanoide = personaje and personaje:FindFirstChildOfClass("Humanoid")
			if raiz and humanoide and humanoide.Health > 0 then
				local d = raiz.Position - cabezaPos
				local cerca = if soloPlano then Vector3.new(d.X, 0, d.Z).Magnitude < radio and math.abs(d.Y) < 3 else d.Magnitude < radio
				if cerca then
					humanoide.Health = 0
				end
			end
		end
	end

	local function matarMordida()
		for _, jugador in ipairs(Players:GetPlayers()) do
			local personaje = jugador.Character
			local raiz = personaje and personaje:FindFirstChild("HumanoidRootPart") :: BasePart?
			local humanoide = personaje and personaje:FindFirstChildOfClass("Humanoid")
			if raiz and humanoide and humanoide.Health > 0 then
				local d = raiz.Position - cabezaPos
				if math.abs(d.X) < MORDIDA_X and math.abs(d.Z) < MORDIDA_Z and math.abs(d.Y) < 3 then
					humanoide.Health = 0
				end
			end
		end
	end

	-- Aviso la primera vez que cada jugador entra (por ronda)
	local avisados: { [Player]: boolean } = {}
	local sensor = Util.pieza(carpeta, "SensorKukulkan", Vector3.new(1, 6, W), CFrame.new(x0 + 3, 4, 0), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic)
	sensor.Transparency = 1
	sensor.CanCollide = false
	sensor.CanQuery = false
	sensor.Touched:Connect(function(parte)
		local jugador = Util.jugadorDe(parte)
		if jugador and not avisados[jugador] then
			avisados[jugador] = true
			Util.aviso("Kukulkán muerde donde vas a estar: cuando se ponga roja, ¡frena o cambia el paso!", 4, jugador)
		end
	end)

	-- Estados: "reposo", "sigue", "prepara", "muerde", "regresa", "sale", "persigue", "vuelve"
	local estado = "reposo"
	local espera = 0 -- para el siguiente ataque
	local reloj = 0
	local apuntado = Vector3.zero
	local objetivoRaiz: BasePart? = nil

	local conexion
	conexion = RunService.Heartbeat:Connect(function(dt)
		if not carpeta.Parent then
			conexion:Disconnect()
			return
		end
		-- En reposo y sin nadie cerca no se mueve (cada movimiento se manda por la red)
		if estado == "reposo" and not Util.hayJugadorCerca(x0, x0 + largo, 40) then
			return
		end
		reloj += dt
		local humanoide, raiz = objetivo()

		if estado == "reposo" or estado == "sigue" then
			if not raiz then
				estado = "reposo"
				moverHacia(canalEn(math.max(x0 + 7, cabezaPos.X - 8 * dt), reloj), 8, dt)
				mira = Vector3.new(1, 0, 0)
			elseif raiz.Position.X >= xPersigue then
				-- Sale del canal y cae detrás del jugador
				estado = "sale"
				objetivoRaiz = raiz
				encenderOjos(true)
				Sonidos.en(parteSonido, "rugido", 120, 4)
				local jugador = Players:GetPlayerFromCharacter(raiz.Parent)
				if jugador then
					Util.aviso("¡Kukulkán despertó! ¡CORRE!", 2, jugador)
				end
			else
				if estado == "reposo" then
					estado = "sigue"
					espera = rng:NextNumber(1.2, 2.0)
				end
				local x = math.clamp(raiz.Position.X + 2, x0 + 3, xPersigue)
				moverHacia(canalEn(x, reloj), VEL_SIGUE, dt)
				mira = Vector3.new(1, 0, 0)
				espera -= dt
				if espera <= 0 and raiz.Position.X > x0 + INICIO and math.abs(cabezaPos.X - raiz.Position.X) < 6 then
					estado = "prepara"
					espera = preparacion
					objetivoRaiz = raiz
					-- Apunta YA adonde vas a estar al final de la preparación si sigues igual.
					-- La cabeza se pone ahí (así se ve dónde va a morder): si frenas o
					-- cambias de ritmo, no llegas a ese punto.
					local v = raiz.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
					local p = raiz.Position + v * (preparacion + 0.22) -- cae justo encima de quien sigue corriendo
					apuntado = Vector3.new(
						math.clamp(p.X, x0 + 2, xPersigue - 2),
						math.clamp(raiz.Position.Y, 2.5, 5),
						math.clamp(p.Z, -W / 2 + 1.2, W / 2 - 1.2)
					)
					encenderOjos(true)
					Sonidos.en(parteSonido, "siseo", 60, 1.5)
				end
			end
		elseif estado == "prepara" then
			-- Se levanta en el canal frente al punto donde va a morder y lo mira
			moverHacia(Vector3.new(apuntado.X, 6.5, s * (W / 2 - 0.8)), 40, dt)
			mira = (apuntado - cabezaPos).Unit
			espera -= dt
			if espera <= 0 then
				-- Cruza el pasillo de lado a lado en ese punto
				apuntado = Vector3.new(apuntado.X, apuntado.Y, -s * (W / 2 - 1.2))
				estado = "baja"
			end
		elseif estado == "baja" then
			-- Baja a la altura del cuerpo del jugador, todavía del lado del canal...
			if moverHacia(Vector3.new(apuntado.X, apuntado.Y, s * (W / 2 - 1.2)), VEL_MORDIDA, dt) then
				estado = "muerde"
			end
			mira = Vector3.new(0, 0, -s) -- viendo al pasillo, no al piso
			matarMordida()
		elseif estado == "muerde" then
			-- ...y barre el pasillo de lado a lado a esa altura (no pasa por arriba de nadie)
			local llego = moverHacia(apuntado, VEL_MORDIDA, dt)
			mira = Vector3.new(0, 0, -s)
			matarMordida()
			if llego then
				estado = "regresa"
				encenderOjos(false)
			end
		elseif estado == "regresa" then
			if moverHacia(canalEn(cabezaPos.X, reloj), VEL_REGRESO, dt) then
				estado = "sigue"
				espera = rng:NextNumber(1.4, 2.2) - 0.5 * dificultad
			end
		elseif estado == "sale" then
			local r = objetivoRaiz
			if not r or not r.Parent or r.Position.X < xPersigue - 8 then
				estado = "vuelve"
				encenderOjos(false)
			else
				local destino = Vector3.new(math.max(r.Position.X - 7, x0 + 2), 2.4, math.clamp(r.Position.Z, -W / 2 + 1.5, W / 2 - 1.5))
				if moverHacia(destino, 45, dt) then
					estado = "persigue"
				end
			end
		elseif estado == "persigue" then
			local r = objetivoRaiz
			local h = r and r.Parent and r.Parent:FindFirstChildOfClass("Humanoid")
			-- Se acaba si llegas a la salida, mueres o te regresas fuera del tramo final
			if not r or not h or h.Health <= 0 or r.Position.X > x0 + largo - 1.5 or r.Position.X < xPersigue - 8 or r.Position.Y < -2 then
				estado = "vuelve"
				encenderOjos(false)
			else
				-- Va hacia el jugador, con giro limitado (si lo esquivas, se pasa)
				local hacia = (r.Position - cabezaPos) * Vector3.new(1, 0, 1)
				if hacia.Magnitude > 0.1 then
					local actual = Vector3.new(mira.X, 0, mira.Z)
					if actual.Magnitude < 0.1 then
						actual = Vector3.new(1, 0, 0)
					end
					actual = actual.Unit
					local deseada = hacia.Unit
					local angulo = math.acos(math.clamp(actual:Dot(deseada), -1, 1))
					local maxGiro = 3.5 * dt
					local nueva = if angulo <= maxGiro then deseada else actual:Lerp(deseada, maxGiro / angulo).Unit
					mira = nueva
					local p = cabezaPos + nueva * velPersigue * dt
					cabezaPos = Vector3.new(
						math.clamp(p.X, x0 + 1, x0 + largo - 1),
						2.4 + 0.3 * math.sin(reloj * 8),
						math.clamp(p.Z, -W / 2 + 1.2, W / 2 - 1.2)
					)
				end
				matarCerca(RADIO_PERSIGUE, true)
			end
		elseif estado == "vuelve" then
			-- Regresa al principio del canal (pasando por arriba)
			if moverHacia(canalEn(x0 + 7, reloj), 30, dt) then
				estado = "reposo"
				encenderOjos(false)
			end
		end

		grabarRastro()
		dibujar(reloj)
	end)
	dibujar(0)
end

return Kukulkan

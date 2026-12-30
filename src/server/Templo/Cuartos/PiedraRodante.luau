--[[
	PiedraRodante: al pasar la marca del piso, una bola de piedra enorme cae del
	techo detrás de ti y rueda por el pasillo. Hay que correr hasta el final;
	en el camino hay columnas caídas que se saltan (la bola las hace pedazos).

	La bola se mueve en el servidor (anclada, sin física): así no se atora ni
	la puede empujar nadie. Mata a quien alcance, sin importar de qué lado del
	pasillo vaya (llena casi todo el ancho).
	Cuando termina, se rompe y el reto se vuelve a armar para el siguiente.
]]
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local Debris = game:GetService("Debris")
local Util = require(script.Parent.Parent.Util)
local Sonidos = require(script.Parent.Parent.Sonidos)

local PiedraRodante = {}
PiedraRodante.largo = 92

local RADIO = 6.5 -- deja libres las antorchas de los muros
local VELOCIDAD = 16 -- igual que el personaje: si no te detienes no te alcanza, si dudas sí
local ACELERACION = 20 -- studs/s²: arranca rápido
local X_MARCA = 24 -- dónde se activa (desde el inicio del cuarto)
-- La bola cae bastante atrás de la marca: el servidor ve al jugador con un poco
-- de retraso (unos pasos atrás de donde está en su pantalla)
local X_CAE = 7
-- Solo mata lo que está justo frente a ella (no todo su radio): perdona el retraso
local ALCANCE = RADIO * 0.6
-- Columnas caídas: bloques de cara recta (a un cilindro el personaje se sube
-- caminando por la curva). 3 de alto: hay que saltar; chocar te detiene.
local ALTO_COLUMNA = 3
local COLUMNAS_CAIDAS = 5
local X_FIN = 12 -- se rompe a esta distancia del final del cuarto (lo de después es seguro)
local ESPERA_REARMAR = 3

local COLOR_BOLA = Color3.fromRGB(125, 105, 80)

-- Sonido en un punto (la bola se borra enseguida y se llevaría el sonido)
local function sonidoEn(carpeta: Instance, pos: Vector3, nombre: string, alcance: number)
	local eco = Util.pieza(carpeta, "Eco", Vector3.new(1, 1, 1), CFrame.new(pos), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic)
	eco.Transparency = 1
	eco.CanCollide = false
	eco.CanQuery = false
	eco.CanTouch = false
	Sonidos.en(eco, nombre, alcance)
	Debris:AddItem(eco, 15)
end

local function adorno(p: BasePart)
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
end

-- Pedazos de piedra que salen volando (solo se ven, no estorban)
local function pedazos(carpeta: Instance, centro: Vector3, cuantos: number, tam: number, rng: Random)
	for _ = 1, cuantos do
		local d = rng:NextNumber(tam * 0.5, tam)
		local p = Util.pieza(carpeta, "Pedazo", Vector3.new(d, d * 0.8, d), CFrame.new(centro + Vector3.new(rng:NextNumber(-2, 2), rng:NextNumber(0, 2), rng:NextNumber(-2, 2))), COLOR_BOLA, Enum.Material.Slate)
		p.Anchored = false
		p.CanCollide = true
		p.CanQuery = false
		p.CanTouch = false
		p.AssemblyLinearVelocity = Vector3.new(rng:NextNumber(-10, 20), rng:NextNumber(10, 25), rng:NextNumber(-12, 12))
		Debris:AddItem(p, 4)
	end
end

function PiedraRodante.construir(ctx, carpeta: Folder, x0: number)
	local W, H = Util.ANCHO, Util.ALTO
	local rng: Random = ctx.rng
	local largo = PiedraRodante.largo
	-- Con dificultad la bola va un poco más rápido que tú: no puedes dudar nada
	local velocidad = VELOCIDAD + 2 * (ctx.dificultad or 0) -- hasta 18: te va comiendo ventaja
	Util.sala(carpeta, x0, largo, { sinEscombros = true })

	-- Marca en el piso: piedras agrietadas que avisan
	local marca = Util.pieza(carpeta, "MarcaTrampa", Vector3.new(1, 0.1, W), CFrame.new(x0 + X_MARCA, 1.05, 0), Color3.fromRGB(90, 30, 25), Enum.Material.Slate)
	marca.CanCollide = false
	-- Sensor invisible a la altura del cuerpo
	local sensor = Util.pieza(carpeta, "SensorBola", Vector3.new(1, 6, W), CFrame.new(x0 + X_MARCA, 4, 0), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic)
	sensor.Transparency = 1
	sensor.CanCollide = false
	sensor.CanQuery = false

	-- Columnas caídas de muro a muro (hay que saltarlas: no se pueden rodear).
	-- Sus lugares se eligen una vez: al rearmar salen en el mismo sitio.
	local lugares = {}
	for i = 1, COLUMNAS_CAIDAS do
		table.insert(lugares, {
			x = x0 + X_MARCA + 8 + (i - 1) * 10 + rng:NextNumber(-1.5, 1.5),
			largo = W,
			z = 0,
		})
	end
	local caidas: { { parte: BasePart, x: number } } = {}
	local function colocarCaidas()
		for _, c in ipairs(caidas) do
			if c.parte.Parent then
				c.parte:Destroy()
			end
		end
		table.clear(caidas)
		for _, l in ipairs(lugares) do
			-- Bloque a lo ancho del pasillo (girado para que su largo vaya en Z)
			local col = Util.pieza(carpeta, "ColumnaCaida", Vector3.new(l.largo, ALTO_COLUMNA, 1.6), CFrame.new(l.x, 1 + ALTO_COLUMNA / 2, l.z) * CFrame.Angles(0, math.rad(90), 0), Util.COLOR.PIEDRA:Lerp(Util.COLOR.PIEDRA_OSCURA, 0.3), Enum.Material.Sandstone)
			table.insert(caidas, { parte = col, x = l.x })
		end
	end
	colocarCaidas()

	local corriendo = false

	local function soltarBola()
		corriendo = true
		Util.aviso("¡CORRE!", 2)

		local bola = Util.pieza(carpeta, "PiedraRodante", Vector3.new(RADIO * 2, RADIO * 2, RADIO * 2), CFrame.new(x0 + X_CAE, H - RADIO, 0), COLOR_BOLA, Enum.Material.Slate)
		bola.Shape = Enum.PartType.Ball
		adorno(bola)
		Sonidos.en(bola, "derrumbe", 120)
		pedazos(carpeta, Vector3.new(x0 + X_CAE, H - 1, 0), 6, 1.4, rng) -- se rompe el techo

		local x = x0 + X_CAE
		local y = H - RADIO
		local vy = 0
		local v = 0
		local giro = 0
		local xFin = x0 + largo - X_FIN

		local conexion
		conexion = RunService.Heartbeat:Connect(function(dt)
			if not carpeta.Parent then
				conexion:Disconnect()
				return
			end
			-- Cae hasta el piso y luego acelera hacia adelante
			if y > 1 + RADIO then
				vy -= 80 * dt
				y = math.max(1 + RADIO, y + vy * dt)
			else
				v = math.min(velocidad, v + ACELERACION * dt)
			end
			x += v * dt
			giro -= v * dt / RADIO
			bola.CFrame = CFrame.new(x, y, 0) * CFrame.Angles(0, 0, giro)

			-- Columnas caídas: la bola las hace pedazos
			for _, c in ipairs(caidas) do
				if c.parte.Parent and x + RADIO > c.x - 0.8 then
					pedazos(carpeta, c.parte.Position, 5, 1, rng)
					sonidoEn(carpeta, c.parte.Position, "piedraHunde", 60)
					c.parte:Destroy()
				end
			end

			-- Mata a quien alcance (solo ya en el piso: mientras cae no mata)
			local enPiso = y <= 1 + RADIO + 0.5
			for _, jugador in ipairs(if enPiso then Players:GetPlayers() else {}) do
				local personaje = jugador.Character
				local raiz = personaje and personaje:FindFirstChild("HumanoidRootPart") :: BasePart?
				local humanoide = personaje and personaje:FindFirstChildOfClass("Humanoid")
				if raiz and humanoide and humanoide.Health > 0 then
					local p = raiz.Position
					if math.abs(p.X - x) < ALCANCE and p.Y < y + RADIO and math.abs(p.Z) < W / 2 then
						humanoide.Health = 0
					end
				end
			end

			-- Llega al final: se rompe y el reto se vuelve a armar
			if x >= xFin then
				conexion:Disconnect()
				sonidoEn(carpeta, bola.Position, "derrumbe", 120)
				pedazos(carpeta, bola.Position, 10, 2.5, rng)
				bola:Destroy()
				task.delay(ESPERA_REARMAR, function()
					if carpeta.Parent then
						colocarCaidas()
						corriendo = false
					end
				end)
			end
		end)
	end

	sensor.Touched:Connect(function(parte)
		if corriendo then
			return
		end
		local jugador = Util.jugadorDe(parte)
		local humanoide = jugador and Util.humanoideDe(parte)
		-- Solo si va hacia adelante (si cruza la marca de regreso, no)
		if jugador and humanoide and humanoide.Health > 0 and humanoide.MoveDirection.X > 0.3 then
			soltarBola()
		end
	end)
end

return PiedraRodante

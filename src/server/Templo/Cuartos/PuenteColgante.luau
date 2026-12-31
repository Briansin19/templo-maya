--[[
	PuenteColgante: un puente de tablas y cuerdas sobre un abismo.
	- El puente cuelga (más bajo en medio) y se mece de lado a lado.
	- Faltan algunas tablas: hay que brincar el hueco.
	- Hay tramos de 2 tablas podridas (verdosas, oscuras, hundidas y chuecas):
	  crujen y se rompen al pisarlas. Si pasas corriendo, alcanzas a cruzar;
	  si te detienes, caes. Vuelven cuando ya no hay nadie encima.
	- Las cuerdas de los lados NO detienen: si te sales del puente, caes.
	- Ráfagas de viento: primero se ven hojas y polvo volando y suena el
	  viento; luego te empujan de lado ~1.4 s. Hay que caminar contra el
	  viento (A/D) o te sacan del puente. El empuje lo hace VientoCliente
	  (el personaje lo mueve tu computadora), leyendo los atributos
	  RafagaDir / RafagaInicio / RafagaFin de la carpeta del cuarto.
]]
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Util = require(script.Parent.Parent.Util)
local Sonidos = require(script.Parent.Parent.Sonidos)

local PuenteColgante = {}

local PLATAFORMA = 8
local CLARO = 56 -- largo del abismo
PuenteColgante.largo = PLATAFORMA + CLARO + PLATAFORMA

local PASO = 1.4 -- distancia entre tablas
local ANCHO_TABLA = 3.6
local GROSOR_TABLA = 0.3
local COMBA = 2.5 -- cuánto baja el puente en medio (studs)
local ALTO_CUERDA = 2.8 -- altura de los pasamanos sobre las tablas
local CADA_COLGANTE = 4 -- un colgante (cuerda vertical) cada tantas tablas
local MECE_PERIODO = 3.5 -- segundos de un vaivén completo
local PIVOTE = 10 -- altura del punto del que "cuelga" el puente al mecerse
local ROMPE = 0.15 -- segundos entre pisar una tabla podrida y que se rompa
local VUELVE = 5
local AVISO_RAFAGA = 0.9 -- segundos de hojas volando antes de que empuje
local DURA_RAFAGA = 2.0

local COLOR_TABLA = Color3.fromRGB(125, 90, 55)
local COLOR_PODRIDA = Color3.fromRGB(120, 140, 90) -- verde pálido: con moho (resalta en la oscuridad)
local COLOR_CUERDA = Color3.fromRGB(150, 120, 75)

function PuenteColgante.construir(ctx, carpeta: Folder, x0: number)
	local W = Util.ANCHO
	local C = Util.COLOR
	local rng: Random = ctx.rng
	local dificultad = ctx.dificultad or 0
	local largo = PuenteColgante.largo
	local amplitud = 0.05 + 0.04 * dificultad -- radianes que se mece
	local probHueco = 0.09 + 0.05 * dificultad
	local probPodrida = 0.12 + 0.08 * dificultad

	Util.sala(carpeta, x0, largo, { sinPiso = true })
	local xP = x0 + PLATAFORMA
	Util.pieza(carpeta, "Piso", Vector3.new(PLATAFORMA, 1, W), CFrame.new(x0 + PLATAFORMA / 2, 0.5, 0), C.PIEDRA_OSCURA, Enum.Material.Limestone)
	Util.pieza(carpeta, "Piso", Vector3.new(PLATAFORMA, 1, W), CFrame.new(x0 + largo - PLATAFORMA / 2, 0.5, 0), C.PIEDRA_OSCURA, Enum.Material.Limestone)
	Util.pozo(carpeta, xP, CLARO)

	-- Postes de madera en las dos orillas (de ahí salen las cuerdas)
	for _, xPoste in ipairs({ xP - 0.4, xP + CLARO + 0.4 }) do
		for _, z in ipairs({ -ANCHO_TABLA / 2 - 0.2, ANCHO_TABLA / 2 + 0.2 }) do
			Util.pieza(carpeta, "PostePuente", Vector3.new(0.6, 4.5, 0.6), CFrame.new(xPoste, 1 + 2.25, z), C.MADERA, Enum.Material.Wood)
		end
	end

	-- Forma del puente: comba (parábola) a lo largo
	local n = math.floor(CLARO / PASO)
	local function alturaEn(u: number): number
		return 1 - GROSOR_TABLA / 2 - COMBA * 4 * u * (1 - u)
	end
	local function pendienteEn(u: number): number
		return -COMBA * 4 * (1 - 2 * u) / CLARO
	end

	-- Qué tablas faltan o están podridas. Nunca dos peligros pegados:
	-- después de cada uno hay al menos 2 tablas buenas.
	local tipo: { string } = {}
	local i = 1
	while i <= n do
		if i <= 2 or i > n - 2 then
			tipo[i] = "buena"
			i += 1
		elseif rng:NextNumber() < probHueco then
			local cuantas = rng:NextInteger(2, 3 + math.round(dificultad)) -- con dificultad, huecos de hasta 4
			for k = i, math.min(n - 2, i + cuantas - 1) do
				tipo[k] = "falta"
			end
			i += cuantas
			for _ = 1, 2 do
				if i <= n then
					tipo[i] = "buena"
					i += 1
				end
			end
		elseif rng:NextNumber() < probPodrida then
			-- Dos podridas juntas: al romperse dejan un hueco por el que sí se cae
			-- (una sola deja un hueco tan angosto que el personaje se atora)
			tipo[i] = "podrida"
			if i + 1 <= n - 2 then
				tipo[i + 1] = "podrida"
				i += 1
			end
			i += 1
			for _ = 1, 2 do
				if i <= n then
					tipo[i] = "buena"
					i += 1
				end
			end
		else
			tipo[i] = "buena"
			i += 1
		end
	end

	-- Todo lo que se mece: parte + su CFrame en reposo + qué tanto se mece (0 en las orillas, 1 en medio)
	type Meciendo = { parte: BasePart, base: CFrame, f: number, quieta: boolean? }
	local meciendo: { Meciendo } = {}
	local function agregar(parte: BasePart, u: number): Meciendo
		local m = { parte = parte, base = parte.CFrame, f = math.sin(math.pi * u) }
		table.insert(meciendo, m)
		return m
	end

	local function hayAlguienEn(p: Vector3): boolean
		for _, jugador in ipairs(Players:GetPlayers()) do
			local raiz = jugador.Character and jugador.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if raiz and math.abs(raiz.Position.X - p.X) < 2 and math.abs(raiz.Position.Z) < ANCHO_TABLA / 2 + 1 and raiz.Position.Y > p.Y - 6 and raiz.Position.Y < p.Y + 5 then
				return true
			end
		end
		return false
	end

	-- Cuerda entre dos puntos
	local function cuerda(nombre: string, a: Vector3, b: Vector3, grosor: number): BasePart
		local parte = Util.pieza(carpeta, nombre, Vector3.new(grosor, grosor, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), COLOR_CUERDA, Enum.Material.Fabric)
		parte.CanCollide = false
		parte.CanQuery = false
		parte.CanTouch = false
		return parte
	end

	local puntosCuerda: { [number]: { Vector3 } } = { [-1] = {}, [1] = {} }
	for k = 1, n do
		local u = (k - 0.5) / n
		local x = xP + (k - 0.5) * PASO
		local y = alturaEn(u)
		local inclinacion = CFrame.Angles(0, 0, math.atan(pendienteEn(u)))

		if tipo[k] ~= "falta" then
			local podrida = tipo[k] == "podrida"
			local cf = CFrame.new(x, y, 0) * inclinacion
			if podrida then
				-- Hundida y chueca: se nota que está mal
				cf *= CFrame.new(0, -0.12, 0) * CFrame.Angles(rng:NextNumber(-0.1, 0.1), 0, rng:NextNumber(-0.06, 0.06))
			end
			local tabla = Util.pieza(
				carpeta,
				if podrida then "TablaPodrida" else "Tabla",
				Vector3.new(PASO - 0.25, GROSOR_TABLA, ANCHO_TABLA * rng:NextNumber(0.94, 1)),
				cf,
				if podrida then COLOR_PODRIDA else COLOR_TABLA:Lerp(C.MADERA, rng:NextNumber(0, 0.5)),
				if podrida then Enum.Material.Wood else Enum.Material.WoodPlanks
			)
			local m = agregar(tabla, u)

			if podrida then
				local ocupada = false
				tabla.Touched:Connect(function(parte)
					if ocupada then
						return
					end
					local humanoide = Util.humanoideDe(parte)
					if not humanoide or humanoide.Health <= 0 then
						return
					end
					ocupada = true
					Sonidos.en(tabla, "tablaRompe", 50)
					task.wait(ROMPE)
					if not carpeta.Parent then
						return
					end
					-- Se rompe y cae (deja de mecerse mientras tanto)
					m.quieta = true
					tabla.CanCollide = false
					local cae = TweenService:Create(tabla, TweenInfo.new(1, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
						CFrame = tabla.CFrame * CFrame.new(0, -12, 0) * CFrame.Angles(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1)),
						Transparency = 1,
					})
					cae:Play()
					task.wait(VUELVE)
					-- No vuelve mientras alguien esté donde va la tabla (se metería en el personaje)
					while carpeta.Parent and hayAlguienEn(m.base.Position) do
						task.wait(0.5)
					end
					if not carpeta.Parent then
						return
					end
					cae:Cancel()
					tabla.Transparency = 0
					tabla.CFrame = m.base
					tabla.CanCollide = true
					m.quieta = false
					ocupada = false
				end)
			end
		end

		-- Puntos de los pasamanos y colgantes
		if (k - 1) % CADA_COLGANTE == 0 or k == n then
			for _, lado in ipairs({ -1, 1 }) do
				local z = lado * (ANCHO_TABLA / 2 + 0.1)
				local arriba = Vector3.new(x, y + ALTO_CUERDA, z)
				table.insert(puntosCuerda[lado], arriba)
				local colgante = cuerda("Colgante", Vector3.new(x, y, z), arriba, 0.15)
				agregar(colgante, u)
			end
		end
	end

	-- Pasamanos: de poste a poste pasando por los colgantes
	for _, lado in ipairs({ -1, 1 }) do
		local z = lado * (ANCHO_TABLA / 2 + 0.1)
		local puntos = puntosCuerda[lado]
		table.insert(puntos, 1, Vector3.new(xP - 0.4, 1 + 4.2, z))
		table.insert(puntos, Vector3.new(xP + CLARO + 0.4, 1 + 4.2, z))
		for k = 1, #puntos - 1 do
			local a, b = puntos[k], puntos[k + 1]
			local u = math.clamp(((a.X + b.X) / 2 - xP) / CLARO, 0, 1)
			agregar(cuerda("Pasamanos", a, b, 0.22), u)
		end
	end

	-- Ráfagas: hojas que cruzan el abismo de un lado al otro
	local emisores = {}
	for _, ladoViento in ipairs({ -1, 1 }) do
		local fuente = Util.pieza(carpeta, "FuenteViento", Vector3.new(CLARO, 6, 0.2), CFrame.new(xP + CLARO / 2, 3, ladoViento * (W / 2 - 0.2)), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic)
		fuente.Transparency = 1
		fuente.CanCollide = false
		fuente.CanQuery = false
		fuente.CanTouch = false
		local hojas = Instance.new("ParticleEmitter")
		hojas.Name = "Hojas"
		hojas.Enabled = false
		hojas.Rate = 60
		hojas.Lifetime = NumberRange.new(1, 1.6)
		hojas.Speed = NumberRange.new(14, 20)
		hojas.SpreadAngle = Vector2.new(10, 10)
		hojas.Size = NumberSequence.new(0.55)
		hojas.Color = ColorSequence.new(Color3.fromRGB(120, 140, 70), Color3.fromRGB(160, 130, 80))
		hojas.Rotation = NumberRange.new(0, 360)
		hojas.RotSpeed = NumberRange.new(-200, 200)
		hojas.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(0.8, 0.3), NumberSequenceKeypoint.new(1, 1) })
		hojas.LightInfluence = 0.6
		-- La cara que mira al pasillo: el viento sopla hacia el otro lado
		hojas.EmissionDirection = if ladoViento < 0 then Enum.NormalId.Back else Enum.NormalId.Front
		hojas.Parent = fuente
		-- Polvo: estelas grandes que se ven aunque esté oscuro
		local polvo = Instance.new("ParticleEmitter")
		polvo.Name = "Polvo"
		polvo.Enabled = false
		polvo.Texture = "rbxasset://textures/particles/smoke_main.dds"
		polvo.Rate = 25
		polvo.Lifetime = NumberRange.new(0.8, 1.2)
		polvo.Speed = NumberRange.new(18, 24)
		polvo.SpreadAngle = Vector2.new(5, 5)
		polvo.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 3) })
		polvo.Color = ColorSequence.new(Color3.fromRGB(200, 180, 140))
		polvo.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 1) })
		polvo.LightInfluence = 0.3
		polvo.EmissionDirection = hojas.EmissionDirection
		polvo.Parent = fuente
		emisores[ladoViento] = { parte = fuente, hojas = hojas, polvo = polvo }
	end

	task.spawn(function()
		-- Ráfagas seguidas mientras haya alguien en el puente: la primera llega
		-- casi en cuanto subes y luego hay solo 0.6–1.6 s de calma entre una y
		-- otra (antes eran 3–5.5 s y corriendo se cruzaba con una o ninguna).
		local habiaAlguien = false
		while carpeta.Parent do
			if not Util.hayJugadorCerca(xP, xP + CLARO, 0) then
				habiaAlguien = false
				task.wait(0.25)
				continue
			end
			if not habiaAlguien then
				habiaAlguien = true
				task.wait(rng:NextNumber(0.2, 0.6))
			end
			if carpeta.Parent then
				-- Sopla DESDE un lado HACIA el otro
				local desde = if rng:NextNumber() < 0.5 then -1 else 1
				local e = emisores[desde]
				local ahora = workspace:GetServerTimeNow()
				carpeta:SetAttribute("RafagaDir", -desde)
				carpeta:SetAttribute("RafagaDesde", xP) -- solo empuja sobre el puente, no en las orillas
				carpeta:SetAttribute("RafagaHasta", xP + CLARO)
				carpeta:SetAttribute("RafagaFuerza", 4.5 + 2 * dificultad)
				carpeta:SetAttribute("RafagaInicio", ahora + AVISO_RAFAGA)
				carpeta:SetAttribute("RafagaFin", ahora + AVISO_RAFAGA + DURA_RAFAGA)
				e.hojas.Enabled = true
				e.polvo.Enabled = true
				Sonidos.en(e.parte, "viento", 90)
				task.wait(AVISO_RAFAGA + DURA_RAFAGA)
				e.hojas.Enabled = false
				e.polvo.Enabled = false
				task.wait(math.max(0.3, rng:NextNumber(0.6, 1.6) - 0.4 * dificultad))
			end
		end
	end)

	-- Vaivén: todo gira un poquito alrededor de una línea alta a lo largo del puente
	local partes: { BasePart } = {}
	local cframes: { CFrame } = {}
	local reloj = rng:NextNumber(0, MECE_PERIODO)
	local viento = 0 -- inclinación extra por la ráfaga (se suaviza)
	local empujePuente = 0.12 + 0.06 * dificultad
	local crujido = 0
	local conexion
	conexion = RunService.Heartbeat:Connect(function(dt)
		if not carpeta.Parent then
			conexion:Disconnect()
			return
		end
		-- Solo se mece si alguien está cerca (si no, nadie lo ve y gasta red)
		if not Util.hayJugadorCerca(x0, x0 + largo, 40) then
			return
		end
		reloj += dt
		-- Con ráfaga, el puente se va de panza hacia donde sopla (y regresa suave)
		local ahora = workspace:GetServerTimeNow()
		local dirViento = carpeta:GetAttribute("RafagaDir")
		local objetivo = 0
		if type(dirViento) == "number" and ahora >= (carpeta:GetAttribute("RafagaInicio") or 0) and ahora <= (carpeta:GetAttribute("RafagaFin") or 0) then
			objetivo = -dirViento * empujePuente -- ángulo positivo = hacia -Z
		end
		viento += (objetivo - viento) * math.min(1, dt * 2.5)
		table.clear(partes)
		table.clear(cframes)
		for _, m in ipairs(meciendo) do
			if not m.quieta then
				local p = m.base.Position
				local pivote = CFrame.new(p.X, PIVOTE, 0)
				table.insert(partes, m.parte)
				-- Onda que recorre el puente: no se mece todo igual, hace una "S"
				local fase = (p.X - xP) / CLARO * math.pi * 1.5
				local angulo = amplitud * math.sin(reloj * 2 * math.pi / MECE_PERIODO - fase) + viento
				table.insert(cframes, pivote * CFrame.Angles(angulo * m.f, 0, 0) * pivote:ToObjectSpace(m.base))
			end
		end
		workspace:BulkMoveTo(partes, cframes, Enum.BulkMoveMode.FireCFrameChanged)

		-- De vez en cuando cruje
		crujido -= dt
		if crujido <= 0 then
			crujido = rng:NextNumber(4, 8)
			local m = meciendo[rng:NextInteger(1, #meciendo)]
			Sonidos.en(m.parte, "madera", 40)
		end
	end)
end

return PuenteColgante

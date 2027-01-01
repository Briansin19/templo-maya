--[[
	Cenote: un pozo de agua profundo. Hay que cruzar saltando por pilares de piedra.
	En cada columna hay dos pilares: uno aguanta y el otro es falso.
	Cuál es cuál cambia cada ronda. Caer al agua = morir.

	Al llegar a la orilla, una estela de luz brinca una sola vez por los
	pilares buenos (CenoteCliente) para que se pueda memorizar el camino.

	El falso NO tiene colisión desde el principio: se ve sólido, pero lo
	atraviesas en cuanto lo pisas. (Antes se hundía 0.15 s después de pisarlo,
	y brincando rápido se podía cruzar pisando falsos sin caer.)
]]
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Util = require(script.Parent.Parent.Util)
local Sonidos = require(script.Parent.Parent.Sonidos)

local COLUMNAS = 12
local SEPARACION = 7.5 -- distancia entre columnas: hay que brincar, no se puede caminar
local RESPAWN_PIEDRA = 4 -- segundos para que la piedra falsa vuelva a salir

local AGUA_TOPE = 1 -- de aquí para abajo te ahogas (a la altura del piso)
local SUPERFICIE = 0.6 -- donde se ve la superficie del agua (un poco abajo del piso)
local FONDO = -14 -- fondo del pozo
local TOPE_PIEDRA = 2 -- donde se para el jugador

local Cenote = {}

-- Zonas donde se puso agua de Terrain, por templo ("Templo" o "TemploCarrera"):
-- el agua no se borra sola con el cuarto
local zonasDeAgua: { [string]: { { cf: CFrame, tam: Vector3 } } } = {}

-- La llama el Generador ANTES de armar un templo nuevo: vacía el agua vieja de
-- ESE templo (la del otro sigue). Si se hiciera al destruirse el cuarto, el
-- evento llega tarde y borra el agua nueva.
function Cenote.limpiar(clave: string)
	for _, z in ipairs(zonasDeAgua[clave] or {}) do
		workspace.Terrain:FillBlock(z.cf, z.tam + Vector3.new(4, 2, 0), Enum.Material.Air)
	end
	zonasDeAgua[clave] = nil
end
local LARGO_AGUA = 5 + (COLUMNAS - 1) * SEPARACION + 3
Cenote.largo = LARGO_AGUA + 3

local COLOR_AGUA = Color3.fromRGB(25, 110, 120)
local COLOR_MUSGO = Color3.fromRGB(60, 95, 45)
local COLOR_RAIZ = Color3.fromRGB(70, 100, 45)

-- Los cilindros de Roblox van acostados en X; este giro los pone de pie
local DE_PIE = CFrame.Angles(0, 0, math.rad(90))

local function sinColision(p: BasePart)
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
end

function Cenote.construir(ctx, carpeta: Folder, x0: number)
	local W, H = Util.ANCHO, Util.ALTO
	local C = Util.COLOR
	local rng: Random = ctx.rng
	Util.sala(carpeta, x0, Cenote.largo, { sinPiso = true })

	local xAgua = x0 + LARGO_AGUA / 2
	local altoPozo = AGUA_TOPE - FONDO

	-- El pozo: fondo y paredes que bajan hasta el fondo. Las de los extremos
	-- quedan 0.05 debajo del piso (si su tope coincide con el de las losas
	-- vecinas, parpadean); las de los lados llegan justo al muro (sin rendija).
	local altoPared = altoPozo - 0.05
	-- Fondo claro (arena y piedras): se ve a través del agua
	Util.pieza(carpeta, "FondoPozo", Vector3.new(LARGO_AGUA, 1, W), CFrame.new(xAgua, FONDO - 0.5, 0), Color3.fromRGB(150, 135, 100), Enum.Material.Sand)
	for _ = 1, 14 do
		local t = rng:NextNumber(1, 2.5)
		local roca = Util.pieza(carpeta, "RocaFondo", Vector3.new(t * 1.3, t * 0.6, t), CFrame.new(x0 + rng:NextNumber(2, LARGO_AGUA - 2), FONDO + t * 0.2, rng:NextNumber(-W / 2 + 1.5, W / 2 - 1.5)) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), C.PIEDRA_OSCURA:Lerp(Color3.fromRGB(60, 90, 70), rng:NextNumber(0, 0.5)), Enum.Material.Slate)
		sinColision(roca)
		roca.CastShadow = false
	end
	for _, lado in ipairs({ -1, 1 }) do
		Util.pieza(carpeta, "ParedPozo", Vector3.new(LARGO_AGUA, altoPozo, 2), CFrame.new(xAgua, FONDO + altoPozo / 2, lado * (W / 2 + 1)), C.PIEDRA_OSCURA, Enum.Material.Rock)
	end
	Util.pieza(carpeta, "ParedPozo", Vector3.new(2, altoPared, W + 4), CFrame.new(x0 - 1, FONDO + altoPared / 2, 0), C.PIEDRA_OSCURA, Enum.Material.Rock)
	Util.pieza(carpeta, "ParedPozo", Vector3.new(2, altoPared, W + 4), CFrame.new(x0 + LARGO_AGUA + 1, FONDO + altoPared / 2, 0), C.PIEDRA_OSCURA, Enum.Material.Rock)

	-- Orilla de llegada
	Util.pieza(carpeta, "Orilla", Vector3.new(3, 1, W), CFrame.new(x0 + LARGO_AGUA + 1.5, 0.5, 0), C.PIEDRA_OSCURA, Enum.Material.Limestone)

	-- Agua de verdad (Terrain): transparente, con olas y reflejos; se ve el fondo.
	-- Se deja 1 stud de margen en X para que no se asome bajo los cuartos vecinos.
	-- En la ronda siguiente la vacía Cenote.limpiar().
	local terreno = workspace.Terrain
	local altoAgua = SUPERFICIE - FONDO
	local cfAgua = CFrame.new(xAgua, FONDO + altoAgua / 2, 0)
	local tamAgua = Vector3.new(LARGO_AGUA - 2, altoAgua, W)
	terreno:FillBlock(cfAgua, tamAgua, Enum.Material.Water)
	local clave = ctx.templo.Name
	zonasDeAgua[clave] = zonasDeAgua[clave] or {}
	table.insert(zonasDeAgua[clave], { cf = cfAgua, tam = tamAgua })

	-- Brillo azulado que sale del agua
	local brillo = Util.pieza(carpeta, "BrilloAgua", Vector3.new(1, 1, 1), CFrame.new(xAgua, 2, 0), COLOR_AGUA, Enum.Material.SmoothPlastic)
	brillo.Transparency = 1
	sinColision(brillo)
	local luzAgua = Instance.new("PointLight")
	luzAgua.Color = Color3.fromRGB(80, 200, 220)
	luzAgua.Range = 16
	luzAgua.Brightness = 1
	luzAgua.Parent = brillo

	-- Haz de luz que cae del techo al centro del cenote
	local haz = Util.pieza(carpeta, "HazDeLuz", Vector3.new(H - 1, 7, 7), CFrame.new(xAgua, AGUA_TOPE + (H - 1) / 2, 0) * DE_PIE, Color3.fromRGB(170, 225, 215), Enum.Material.Neon)
	haz.Shape = Enum.PartType.Cylinder
	haz.Transparency = 0.975 -- apenas visible: con menos se ve como un tubo de vidrio
	haz.CastShadow = false
	sinColision(haz)
	local foco = Util.pieza(carpeta, "Foco", Vector3.new(1, 1, 1), CFrame.new(xAgua, H, 0), COLOR_AGUA, Enum.Material.SmoothPlastic)
	foco.Transparency = 1
	sinColision(foco)
	local luzFoco = Instance.new("SpotLight")
	luzFoco.Face = Enum.NormalId.Bottom
	luzFoco.Angle = 45
	luzFoco.Range = 22
	luzFoco.Brightness = 1.5
	luzFoco.Color = Color3.fromRGB(170, 225, 215)
	luzFoco.Parent = foco

	-- Lianas y raíces colgando del techo
	for _ = 1, 12 do
		local largo = rng:NextNumber(2.5, 8)
		local raiz = Util.pieza(
			carpeta,
			"Liana",
			Vector3.new(0.3, largo, 0.3),
			CFrame.new(x0 + rng:NextNumber(2, Cenote.largo - 2), H + 1 - largo / 2, rng:NextNumber(-W / 2 + 0.5, W / 2 - 0.5))
				* CFrame.Angles(rng:NextNumber(-0.1, 0.1), 0, rng:NextNumber(-0.1, 0.1)),
			COLOR_RAIZ,
			Enum.Material.Grass
		)
		sinColision(raiz)
	end

	-- Hojas flotando
	for _ = 1, 8 do
		local d = rng:NextNumber(0.8, 1.6)
		local hoja = Util.pieza(
			carpeta,
			"Hoja",
			Vector3.new(0.06, d, d),
			CFrame.new(x0 + rng:NextNumber(1, LARGO_AGUA - 1), SUPERFICIE + 0.03, rng:NextNumber(-W / 2 + 1, W / 2 - 1)) * DE_PIE,
			COLOR_MUSGO,
			Enum.Material.Grass
		)
		hoja.Shape = Enum.PartType.Cylinder
		sinColision(hoja)
	end

	-- Caer al agua: cuenta cuando el centro del personaje se hunde, no cuando
	-- la toca cualquier parte (así un accesorio largo no te mata parado en una piedra)
	task.spawn(function()
		while carpeta.Parent do
			for _, jugador in ipairs(Players:GetPlayers()) do
				local personaje = jugador.Character
				local raiz = personaje and personaje:FindFirstChild("HumanoidRootPart") :: BasePart?
				local humanoide = personaje and personaje:FindFirstChildOfClass("Humanoid")
				if raiz and humanoide and humanoide.Health > 0 then
					local p = raiz.Position
					if p.X > x0 and p.X < x0 + LARGO_AGUA and p.Y < AGUA_TOPE + 0.5 then
						Util.aviso("Te tragó el cenote...", 2.5, jugador)
						Sonidos.en(raiz, "chapuzon")
						humanoide.Health = 0
					end
				end
			end
			task.wait(0.1)
		end
	end)

	-- Un pilar: tapa donde se pisa, columna que baja al fondo y una franja de musgo en el agua
	local function crearPilar(x: number, z: number): { BasePart }
		-- Diámetro del pilar: más chico = más difícil (se achica con la dificultad)
		local dificultad = ctx.dificultad or 0
		local d = rng:NextNumber(3.6, 4.0) - 0.5 * dificultad
		local tono = C.PIEDRA:Lerp(C.PIEDRA_OSCURA, rng:NextNumber(0, 0.5))
		local giroY = CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)

		local tapa = Util.pieza(carpeta, "Piedra", Vector3.new(1, d, d), CFrame.new(x, TOPE_PIEDRA - 0.5, z) * giroY * DE_PIE, tono, Enum.Material.Slate)
		tapa.Shape = Enum.PartType.Cylinder

		local altoColumna = TOPE_PIEDRA - 1 - FONDO
		local columna = Util.pieza(
			carpeta,
			"Columna",
			Vector3.new(altoColumna, d * 0.8, d * 0.8),
			CFrame.new(x, FONDO + altoColumna / 2, z) * giroY * DE_PIE,
			tono:Lerp(C.PIEDRA_OSCURA, 0.5),
			Enum.Material.Rock
		)
		columna.Shape = Enum.PartType.Cylinder
		sinColision(columna)

		local musgo = Util.pieza(carpeta, "Musgo", Vector3.new(0.5, d + 0.12, d + 0.12), CFrame.new(x, AGUA_TOPE + 0.15, z) * DE_PIE, COLOR_MUSGO, Enum.Material.Grass)
		musgo.Shape = Enum.PartType.Cylinder
		sinColision(musgo)

		return { tapa, columna, musgo }
	end

	local function hacerFalsa(partes: { BasePart })
		local tapa = partes[1]
		-- Sin colisión desde el principio: lo atraviesas sin importar qué tan
		-- rápido brinques ni tu ping. Touched sigue funcionando (CanTouch).
		tapa.CanCollide = false
		local originales = {}
		for i, p in ipairs(partes) do
			originales[i] = p.CFrame
		end
		local hundiendose = false
		tapa.Touched:Connect(function(parte)
			if hundiendose or not Util.jugadorDe(parte) then
				return
			end
			hundiendose = true
			-- Solo se ve: se hunde para que quede claro qué pasó
			Sonidos.en(tapa, "piedraHunde")
			for i, p in ipairs(partes) do
				TweenService:Create(p, TweenInfo.new(0.3), { CFrame = originales[i] - Vector3.new(0, 4, 0) }):Play()
			end
			task.wait(RESPAWN_PIEDRA)
			if not carpeta.Parent then
				return
			end
			for i, p in ipairs(partes) do
				p.CFrame = originales[i]
			end
			hundiendose = false
		end)
	end

	for i = 0, COLUMNAS - 1 do
		local x = x0 + 5 + i * SEPARACION
		local ladoFalso = if rng:NextNumber() < 0.5 then -1 else 1
		for _, lado in ipairs({ -1, 1 }) do
			-- Un poco de desorden: los pilares no quedan en fila perfecta
			local partes = crearPilar(x + rng:NextNumber(-0.3, 0.3), lado * 4 + rng:NextNumber(-0.3, 0.3))
			if lado == ladoFalso then
				hacerFalsa(partes)
			else
				-- El pilar bueno de esta columna: CenoteCliente pasa la estela por aquí
				partes[1]:SetAttribute("Camino", i + 1)
			end
		end
	end
end

return Cenote

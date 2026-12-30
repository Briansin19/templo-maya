-- Lanzas: filas de lanzas que salen del piso con ritmo desfasado
local TweenService = game:GetService("TweenService")
local Util = require(script.Parent.Parent.Util)
local Sonidos = require(script.Parent.Parent.Sonidos)

local FILAS = 7
local SEPARACION_FILAS = 10

local Lanzas = {}
Lanzas.largo = 10 + (FILAS - 1) * SEPARACION_FILAS + 10

-- Cada lanza tiene su propia altura entre estos dos valores.
-- LARGO_MAX es más alto de lo que brinca un personaje: no se pueden saltar.
local LARGO_MAX = 8
local LARGO_MIN = 5
local SUBIR, BAJAR = 0.15, 0.4
local RETRASO_MAX = 0.08 -- las lanzas no suben todas exactamente al mismo tiempo

local COLOR_HIERRO = Color3.fromRGB(70, 70, 75)
local COLOR_OXIDO = Color3.fromRGB(100, 78, 60)

function Lanzas.construir(ctx, carpeta: Folder, x0: number)
	local W = Util.ANCHO
	local rng: Random = ctx.rng
	Util.sala(carpeta, x0, Lanzas.largo)

	-- Cada ronda el ritmo cambia un poco
	-- Con más dificultad, las lanzas pasan menos tiempo abajo (menos tiempo para cruzar)
	local dificultad = ctx.dificultad or 0
	local tiempoArriba = rng:NextNumber(1.0, 1.4)
	local tiempoAbajo = rng:NextNumber(1.5, 2.0) - 0.35 * dificultad
	local desfase = rng:NextNumber(0.7, 1.2)

	local filtro = OverlapParams.new()
	filtro.FilterType = Enum.RaycastFilterType.Exclude
	filtro.FilterDescendantsInstances = { ctx.templo }

	local function matarDentroDe(cframe: CFrame, tamano: Vector3)
		for _, parte in ipairs(workspace:GetPartBoundsInBox(cframe, tamano, filtro)) do
			local humanoide = Util.humanoideDe(parte)
			if humanoide and humanoide.Health > 0 then
				humanoide.Health = 0
			end
		end
	end

	for fila = 0, FILAS - 1 do
		local x = x0 + 10 + fila * SEPARACION_FILAS
		local lanzas = {}
		for z = -W / 2 + 1.5, W / 2 - 1.5, 2 do
			for _, dx in ipairs({ -0.8, 0.8 }) do
				local largo = rng:NextNumber(LARGO_MIN, LARGO_MAX)
				local grosor = rng:NextNumber(0.4, 0.6)
				-- Un poco chuecas y giradas, para que no se vean de fábrica
				local giro = CFrame.Angles(rng:NextNumber(-0.06, 0.06), rng:NextNumber(0, math.pi * 2), rng:NextNumber(-0.06, 0.06))
				local posicion = Vector3.new(x + dx + rng:NextNumber(-0.15, 0.15), 1 - largo / 2 - 0.2, z + rng:NextNumber(-0.2, 0.2))
				local abajo = CFrame.new(posicion) * giro -- escondida bajo el piso
				local lanza = Util.pieza(
					carpeta,
					"Lanza",
					Vector3.new(grosor, largo, grosor),
					abajo,
					COLOR_HIERRO:Lerp(COLOR_OXIDO, rng:NextNumber(0, 0.6)),
					Enum.Material.Slate
				)
				lanza.CanCollide = false
				lanza.CanTouch = false
				lanza.CanQuery = false
				local retraso = rng:NextNumber(0, RETRASO_MAX)
				table.insert(lanzas, {
					parte = lanza,
					abajo = abajo,
					arriba = abajo + Vector3.new(0, largo - 0.8, 0),
					subir = TweenInfo.new(SUBIR, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, retraso),
					bajar = TweenInfo.new(BAJAR, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, retraso),
				})
			end
		end

		-- Marca en el piso para que se vea dónde está la trampa
		local marca = Util.pieza(carpeta, "MarcaTrampa", Vector3.new(3, 0.1, W), CFrame.new(x, 1.05, 0), Color3.fromRGB(90, 30, 25), Enum.Material.Slate)
		marca.CanCollide = false

		-- La zona mortal llega a la altura máxima aunque esta fila tenga lanzas más bajas
		local zonaMortal = CFrame.new(x, 1 + (LARGO_MAX - 1) / 2, 0)
		local tamanoZona = Vector3.new(3, LARGO_MAX - 1, W - 1)

		task.spawn(function()
			task.wait(fila * desfase)
			-- El ciclo se detiene solo cuando se borra el cuarto (ronda nueva)
			while carpeta.Parent do
				Sonidos.en(marca, "lanzas", 50)
				for _, l in ipairs(lanzas) do
					TweenService:Create(l.parte, l.subir, { CFrame = l.arriba }):Play()
				end
				task.wait(SUBIR)
				local t = 0
				while t < tiempoArriba do
					matarDentroDe(zonaMortal, tamanoZona)
					t += task.wait(0.1)
				end
				for _, l in ipairs(lanzas) do
					TweenService:Create(l.parte, l.bajar, { CFrame = l.abajo }):Play()
				end
				task.wait(tiempoAbajo)
			end
		end)
	end
end

return Lanzas

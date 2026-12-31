-- Entrada: donde aparecen los jugadores al empezar la ronda.
-- Aquí está el puesto del comerciante (la tienda).
local Util = require(script.Parent.Parent.Util)
local Tienda = require(script.Parent.Parent.Tienda)
local Records = require(script.Parent.Parent.Records)

local Entrada = {}
Entrada.largo = 20

function Entrada.construir(ctx, carpeta: Folder, x0: number)
	Util.sala(carpeta, x0, Entrada.largo, { muroInicio = true })

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "EntradaTemplo"
	spawn.Anchored = true
	spawn.Size = Vector3.new(6, 1, 6)
	spawn.CFrame = CFrame.lookAt(Vector3.new(x0 + 6, 1.5, 0), Vector3.new(x0 + 7, 1.5, 0)) -- mira hacia el fondo
	spawn.Color = Util.COLOR.PIEDRA
	spawn.Material = Enum.Material.Slate
	spawn.Duration = 0 -- sin escudo al aparecer
	spawn.Neutral = true
	spawn.Parent = carpeta

	-- Puesto del comerciante, pegado al muro izquierdo
	local xP = x0 + 15
	local C = Util.COLOR
	local mostrador = Util.pieza(carpeta, "Mostrador", Vector3.new(5, 2.4, 2), CFrame.new(xP, 2.2, -5.2), C.MADERA, Enum.Material.WoodPlanks)
	for _, dx in ipairs({ -2.2, 2.2 }) do
		Util.pieza(carpeta, "Poste", Vector3.new(0.4, 6, 0.4), CFrame.new(xP + dx, 4, -6.8), C.MADERA, Enum.Material.Wood)
	end
	local toldo = Util.pieza(
		carpeta,
		"Toldo",
		Vector3.new(5.6, 0.2, 3.2),
		CFrame.new(xP, 7.1, -5.9) * CFrame.Angles(math.rad(10), 0, 0), -- un poco inclinado hacia el pasillo
		Color3.fromRGB(150, 45, 35),
		Enum.Material.Fabric
	)
	toldo.CanCollide = false
	-- Mercancía de adorno sobre el mostrador
	Util.pieza(carpeta, "Mercancia", Vector3.new(0.8, 0.8, 0.8), CFrame.new(xP - 1.4, 3.8, -5.2), C.GLIFO, Enum.Material.Metal)
	Util.pieza(carpeta, "Mercancia", Vector3.new(0.6, 1, 0.6), CFrame.new(xP + 1.3, 3.9, -5.4), Color3.fromRGB(150, 80, 45), Enum.Material.Sand)

	Util.etiqueta(mostrador, "Comerciante")

	-- Tablero con los mejores tiempos de todos los jugadores, en el muro de enfrente
	Records.tablero(carpeta, CFrame.new(x0 + 15.6, 5.8, Util.ANCHO / 2 - 0.2))

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Comerciar"
	prompt.ObjectText = "Comerciante"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt.Parent = mostrador
	prompt.Triggered:Connect(function(jugador)
		Tienda.abrirPara(jugador)
	end)
end

return Entrada

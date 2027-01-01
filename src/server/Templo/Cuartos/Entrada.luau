-- Entrada: donde aparecen los jugadores al empezar la ronda.
-- Salón más ancho que el pasillo. A la izquierda está el comerciante (la tienda);
-- enfrente, a los lados de la puerta, el portal de la carrera y los récords.
local Util = require(script.Parent.Parent.Util)
local Tienda = require(script.Parent.Parent.Tienda)
local Records = require(script.Parent.Parent.Records)
local Ambiente = require(script.Parent.Parent.Ambiente)

local Entrada = {}
Entrada.largo = 44
Entrada.ancho = 36 -- el Generador se lo pasa a Ambiente

function Entrada.construir(ctx, carpeta: Folder, x0: number)
	Util.sala(carpeta, x0, Entrada.largo, { muroInicio = true, ancho = Entrada.ancho })

	local W, H = Entrada.ancho, Util.ALTO
	-- Cuatro lugares para aparecer, a lo ancho y lejos del muro de atrás
	-- (así la cámara cabe y los jugadores no salen encimados)
	for _, z in ipairs({ -7.5, -2.5, 2.5, 7.5 }) do
		local spawn = Instance.new("SpawnLocation")
		spawn.Name = "EntradaTemplo"
		spawn.Anchored = true
		spawn.Size = Vector3.new(4, 0.4, 4)
		spawn.CFrame = CFrame.lookAt(Vector3.new(x0 + 16, 1.2, z), Vector3.new(x0 + 17, 1.2, z)) -- mira hacia el fondo
		spawn.Color = Util.COLOR.PIEDRA
		spawn.Material = Enum.Material.Slate
		spawn.Duration = 0 -- sin escudo al aparecer
		spawn.Neutral = true
		spawn.Parent = carpeta
	end
	Util.tragaluz(carpeta, x0 + 20)

	-- Muro del fondo con la puerta al pasillo (del ancho de los demás cuartos)
	local PUERTA, ALTO_PUERTA = Util.ANCHO, 13
	local xMuro = x0 + Entrada.largo - 2 -- cara que mira al salón
	local anchoMuro = (W - PUERTA) / 2
	local zMuro = PUERTA / 2 + anchoMuro / 2
	for _, lado in ipairs({ -1, 1 }) do
		Util.pieza(carpeta, "MuroPuerta", Vector3.new(2, H, anchoMuro), CFrame.new(xMuro + 1, H / 2 + 1, lado * zMuro), Util.COLOR.PIEDRA, Enum.Material.Sandstone)
		Ambiente.ponerModelo(carpeta, "Brasero", Vector3.new(xMuro - 3, 1, lado * 7), 3, 0, true)
	end
	local altoDintel = H - ALTO_PUERTA
	Util.pieza(carpeta, "DintelPuerta", Vector3.new(2, altoDintel, PUERTA), CFrame.new(xMuro + 1, 1 + ALTO_PUERTA + altoDintel / 2, 0), Util.COLOR.PIEDRA_OSCURA, Enum.Material.Sandstone)

	-- Puesto del comerciante, pegado al muro izquierdo
	local xP = x0 + 25
	local zP = -W / 2
	local C = Util.COLOR
	local mostrador = Util.pieza(carpeta, "Mostrador", Vector3.new(5, 2.4, 2), CFrame.new(xP, 2.2, zP + 2.8), C.MADERA, Enum.Material.WoodPlanks)
	for _, dx in ipairs({ -2.2, 2.2 }) do
		Util.pieza(carpeta, "Poste", Vector3.new(0.4, 6, 0.4), CFrame.new(xP + dx, 4, zP + 1.2), C.MADERA, Enum.Material.Wood)
	end
	local toldo = Util.pieza(
		carpeta,
		"Toldo",
		Vector3.new(5.6, 0.2, 3.2),
		CFrame.new(xP, 7.1, zP + 2.1) * CFrame.Angles(math.rad(10), 0, 0), -- un poco inclinado hacia el pasillo
		Color3.fromRGB(150, 45, 35),
		Enum.Material.Fabric
	)
	toldo.CanCollide = false
	-- Mercancía de adorno sobre el mostrador
	Util.pieza(carpeta, "Mercancia", Vector3.new(0.8, 0.8, 0.8), CFrame.new(xP - 1.4, 3.8, zP + 2.8), C.GLIFO, Enum.Material.Metal)
	Util.pieza(carpeta, "Mercancia", Vector3.new(0.6, 1, 0.6), CFrame.new(xP + 1.3, 3.9, zP + 2.6), Color3.fromRGB(150, 80, 45), Enum.Material.Sand)

	Util.etiqueta(mostrador, "Comerciante")

	-- Tablero con los mejores tiempos de todos los jugadores, a la derecha de la puerta
	local posRecords = Vector3.new(xMuro - 0.2, 5.8, zMuro)
	Records.tablero(carpeta, CFrame.lookAt(posRecords, posRecords - Vector3.xAxis))

	-- Portal al lobby de la carrera, a la izquierda de la puerta: se ve de frente
	-- y queda lejos de la cámara (cerca pintaba toda la pantalla de amarillo)
	if ctx.portalCarrera then
		local pos = Vector3.new(xMuro, 0, -zMuro)
		ctx.portalCarrera(carpeta, CFrame.lookAt(pos, pos - Vector3.xAxis))
	end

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

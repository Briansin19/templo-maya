--[[
	Generador: arma un templo nuevo con cuartos al azar.

	Estructura de una ronda:
	  Entrada → reto → reto → Descanso → reto → reto → Descanso → ... → TesoroFinal
	Los retos se eligen al azar sin repetir el mismo dos veces seguidas.
	Para agregar un reto nuevo: crea su módulo en Cuartos/ y súmalo a RETOS.
]]
local Util = require(script.Parent.Util)
local Cuartos = script.Parent.Cuartos

local Generador = {}

local RETOS = { "Lanzas", "Acertijo", "Cenote" }
local RETOS_POR_RONDA = 4
local RETOS_ENTRE_DESCANSOS = 2

local function elegirSecuencia(rng: Random): { string }
	local secuencia = { "Entrada" }
	local anterior: string? = nil
	for i = 1, RETOS_POR_RONDA do
		local opciones = {}
		for _, reto in ipairs(RETOS) do
			if reto ~= anterior then
				table.insert(opciones, reto)
			end
		end
		local reto = opciones[rng:NextInteger(1, #opciones)]
		table.insert(secuencia, reto)
		anterior = reto
		if i % RETOS_ENTRE_DESCANSOS == 0 and i < RETOS_POR_RONDA then
			table.insert(secuencia, "Descanso")
		end
	end
	table.insert(secuencia, "TesoroFinal")
	return secuencia
end

-- ctxBase trae: rng, jugadores, alTerminar
function Generador.generar(ctxBase): Folder
	local templo = Instance.new("Folder")
	templo.Name = "Templo"
	templo.Parent = workspace

	local checkpoints = 0
	local ctx = {
		templo = templo,
		rng = ctxBase.rng,
		jugadores = ctxBase.jugadores,
		alTerminar = ctxBase.alTerminar,
		siguienteCheckpoint = function(): number
			checkpoints += 1
			return checkpoints
		end,
	}

	local secuencia = elegirSecuencia(ctx.rng)
	local x = 0
	for i, nombre in ipairs(secuencia) do
		local cuarto = require(Cuartos:FindFirstChild(nombre))
		local carpeta = Instance.new("Folder")
		carpeta.Name = string.format("%02d_%s", i, nombre)
		carpeta.Parent = templo
		cuarto.construir(ctx, carpeta, x)
		x += cuarto.largo
	end

	print("Templo generado: " .. table.concat(secuencia, " → "))
	return templo
end

return Generador

--[[
	Generador: arma un templo nuevo con cuartos al azar.

	Estructura de una ronda:
	  Entrada → reto → reto → Descanso → reto → reto → Descanso → reto → reto → TesoroFinal
	Los retos se eligen al azar y no se repiten dentro de la ronda (si hay
	menos tipos que lugares, solo se evita repetir el mismo dos veces seguidas).
	Para agregar un reto nuevo: crea su módulo en Cuartos/ y súmalo a RETOS.
]]
local RunService = game:GetService("RunService")
local Util = require(script.Parent.Util)
local Ambiente = require(script.Parent.Ambiente)
local Sonidos = require(script.Parent.Sonidos)
local Cuartos = script.Parent.Cuartos

local Generador = {}

local RETOS = {
	"Lanzas",
	"Acertijo",
	"Cenote",
	"PiedraRodante",
	"PisoDerrumbe",
	"CuartoOscuro",
	"ParedesCierran",
	"PuenteColgante",
	"Kukulkan",
}
local RETOS_POR_RONDA = 6
local RETOS_ENTRE_DESCANSOS = 2

-- Solo en Studio: workspace con el atributo ProbarRetos = "PiedraRodante,CuartoOscuro"
-- arma la ronda con esos retos en ese orden (para probarlos sin esperar al azar)
local function retosDePrueba(): { string }?
	if not RunService:IsStudio() then
		return nil
	end
	local texto = workspace:GetAttribute("ProbarRetos")
	if type(texto) ~= "string" or texto == "" then
		return nil
	end
	local lista = {}
	for nombre in string.gmatch(texto, "[^,%s]+") do
		if Cuartos:FindFirstChild(nombre) then
			table.insert(lista, nombre)
		else
			warn("[Generador] ProbarRetos: no existe el cuarto " .. nombre)
		end
	end
	return if #lista > 0 then lista else nil
end

local function elegirSecuencia(rng: Random): { string }
	local prueba = retosDePrueba()
	if prueba then
		local secuencia = { "Entrada" }
		for _, nombre in ipairs(prueba) do
			table.insert(secuencia, nombre)
		end
		table.insert(secuencia, "TesoroFinal")
		return secuencia
	end

	local secuencia = { "Entrada" }
	local anterior: string? = nil
	local usados: { [string]: boolean } = {}
	for i = 1, RETOS_POR_RONDA do
		local opciones = {}
		for _, reto in ipairs(RETOS) do
			if reto ~= anterior and not usados[reto] then
				table.insert(opciones, reto)
			end
		end
		if #opciones == 0 then
			-- Ya salieron todos: se vale repetir, pero no el mismo seguido
			table.clear(usados)
			for _, reto in ipairs(RETOS) do
				if reto ~= anterior then
					table.insert(opciones, reto)
				end
			end
		end
		local reto = opciones[rng:NextInteger(1, #opciones)]
		usados[reto] = true
		table.insert(secuencia, reto)
		anterior = reto
		if i % RETOS_ENTRE_DESCANSOS == 0 and i < RETOS_POR_RONDA then
			table.insert(secuencia, "Descanso")
		end
	end
	table.insert(secuencia, "TesoroFinal")
	return secuencia
end

-- ctxBase trae: rng, jugadores, alTerminar, dificultad (0 a 1: sube con las rondas)
function Generador.generar(ctxBase): Folder
	-- Lo que los cuartos dejan fuera de su carpeta (p. ej. el agua de Terrain del
	-- cenote) se limpia antes de armar el templo nuevo
	for _, modulo in ipairs(Cuartos:GetChildren()) do
		if modulo:IsA("ModuleScript") then
			local cuarto = require(modulo)
			if type(cuarto.limpiar) == "function" then
				cuarto.limpiar()
			end
		end
	end

	local templo = Instance.new("Folder")
	templo.Name = "Templo"
	templo.Parent = workspace

	local checkpoints = 0
	local ctx = {
		templo = templo,
		rng = ctxBase.rng,
		jugadores = ctxBase.jugadores,
		alTerminar = ctxBase.alTerminar,
		dificultad = ctxBase.dificultad or 0,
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
		-- Tramo del cuarto en X y su sonido de ambiente (los usan los scripts del cliente)
		carpeta:SetAttribute("Desde", x)
		carpeta:SetAttribute("Hasta", x + cuarto.largo)
		local ambiente = Sonidos.AMBIENTE_CUARTO[nombre]
		if ambiente then
			carpeta:SetAttribute("SonidoAmbiente", ambiente.id)
			carpeta:SetAttribute("VolumenAmbiente", ambiente.volumen)
		end
		carpeta.Parent = templo
		cuarto.construir(ctx, carpeta, x)
		-- Adornos: si algo falla aquí, el cuarto queda sin adornos pero la ronda sigue
		local ok, err = pcall(Ambiente.decorar, carpeta, nombre, x, cuarto.largo, ctx.rng)
		if not ok then
			warn("[Ambiente] " .. nombre .. ": " .. tostring(err))
		end
		x += cuarto.largo
	end

	print("Templo generado: " .. table.concat(secuencia, " → "))
	return templo
end

return Generador

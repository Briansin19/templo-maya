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

Generador.RETOS = {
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
		for _, reto in ipairs(Generador.RETOS) do
			if reto ~= anterior and not usados[reto] then
				table.insert(opciones, reto)
			end
		end
		if #opciones == 0 then
			-- Ya salieron todos: se vale repetir, pero no el mismo seguido
			table.clear(usados)
			for _, reto in ipairs(Generador.RETOS) do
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

-- Quita lo que los cuartos de ese templo dejaron fuera de su carpeta
-- (p. ej. el agua de Terrain del cenote)
function Generador.limpiar(nombreTemplo: string)
	for _, modulo in ipairs(Cuartos:GetChildren()) do
		if modulo:IsA("ModuleScript") then
			local cuarto = require(modulo)
			if type(cuarto.limpiar) == "function" then
				cuarto.limpiar(nombreTemplo)
			end
		end
	end
end

-- ctxBase trae: rng, jugadores, alTerminar, dificultad (0 a 1: sube con las rondas)
-- y opcionalmente:
--   nombre     carpeta en workspace ("Templo" por defecto; la carrera usa "TemploCarrera")
--   xInicio    X donde empieza (0 por defecto; la carrera va lejos para no encimarse)
--   secuencia  lista de cuartos ya elegida (si no, se elige al azar)
--   portalCarrera  función que la Entrada usa para poner el portal de la carrera
--   carpeta    carpeta ya hecha donde poner los cuartos (la carrera arma varias
--              pistas en la misma carpeta; quien la pasa limpia antes)
--   prefijo    antes del nombre de cada cuarto (p. ej. "C2_" para la pista 2)
function Generador.generar(ctxBase): Folder
	local nombreTemplo = ctxBase.nombre or "Templo"
	local templo: Folder = ctxBase.carpeta
	if not templo then
		-- Lo que los cuartos dejan fuera de su carpeta (p. ej. el agua de Terrain
		-- del cenote) se limpia antes de armar el templo nuevo
		Generador.limpiar(nombreTemplo)
		templo = Instance.new("Folder")
		templo.Name = nombreTemplo
		templo.Parent = workspace
	end
	local prefijo = ctxBase.prefijo or ""

	local checkpoints = 0
	local ctx = {
		templo = templo,
		rng = ctxBase.rng,
		jugadores = ctxBase.jugadores,
		alTerminar = ctxBase.alTerminar,
		dificultad = ctxBase.dificultad or 0,
		portalCarrera = ctxBase.portalCarrera,
		siguienteCheckpoint = function(): number
			checkpoints += 1
			return checkpoints
		end,
	}

	local secuencia = ctxBase.secuencia or elegirSecuencia(ctx.rng)
	local x = ctxBase.xInicio or 0
	for i, nombre in ipairs(secuencia) do
		local cuarto = require(Cuartos:FindFirstChild(nombre))
		local carpeta = Instance.new("Folder")
		carpeta.Name = prefijo .. string.format("%02d_%s", i, nombre)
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
		local ok, err = pcall(Ambiente.decorar, carpeta, nombre, x, cuarto.largo, ctx.rng, cuarto.ancho)
		if not ok then
			warn("[Ambiente] " .. nombre .. ": " .. tostring(err))
		end
		x += cuarto.largo
	end

	print(nombreTemplo .. (if prefijo ~= "" then " " .. prefijo else "") .. " generado: " .. table.concat(secuencia, " → "))
	return templo
end

return Generador

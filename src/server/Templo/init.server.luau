--[[
	Templo Maya — v0.2 (cuartos al azar)
	Va en: ServerScriptService como Script llamado "Templo",
	con sus ModuleScripts hijos (Util, Jugadores, Generador y la carpeta Cuartos).

	Cada ronda se arma un templo nuevo con cuartos al azar.
	Cuando alguien abre el tesoro final, en unos segundos el templo
	"se derrumba" y empieza otra ronda con otro acomodo.
]]

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")

local Util = require(script.Util)
local Jugadores = require(script.Jugadores)
local Generador = require(script.Generador)
local Sonidos = require(script.Sonidos)
local Tienda = require(script.Tienda)

local SEGUNDOS_ANTES_DE_REINICIAR = 15

-- Ambiente: de noche, para que se luzcan las antorchas
Lighting.ClockTime = 20
Lighting.Brightness = 1
Lighting.Ambient = Color3.fromRGB(35, 28, 22)
Lighting.OutdoorAmbient = Color3.fromRGB(55, 45, 35)

-- Neblina cálida: el fondo del pasillo se pierde en la oscuridad (da profundidad)
local atmosfera = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
atmosfera.Density = 0.45
atmosfera.Offset = 0
atmosfera.Color = Color3.fromRGB(60, 42, 28)
atmosfera.Decay = Color3.fromRGB(30, 20, 14)
atmosfera.Glare = 0
atmosfera.Haze = 1.5
atmosfera.Parent = Lighting

-- Desenfoque muy leve de lo que está lejos
local enfoque = Lighting:FindFirstChildOfClass("DepthOfFieldEffect") or Instance.new("DepthOfFieldEffect")
enfoque.Enabled = true
enfoque.FarIntensity = 0.15
enfoque.FocusDistance = 25
enfoque.InFocusRadius = 40
enfoque.NearIntensity = 0
enfoque.Parent = Lighting

-- Apaga y esconde el SpawnLocation que trae la plantilla (usamos el de la Entrada)
for _, obj in ipairs(workspace:GetDescendants()) do
	if obj:IsA("SpawnLocation") then -- el templo todavía no existe aquí: solo es el de la plantilla
		obj.Enabled = false
		obj.Transparency = 1
		obj.CanCollide = false
		for _, d in ipairs(obj:GetDescendants()) do
			if d:IsA("Decal") then
				d.Transparency = 1
			end
		end
	end
end

-- La Baseplate de la plantilla quedaría dentro del pozo del cenote: se baja
local baseplate = workspace:FindFirstChild("Baseplate")
if baseplate and baseplate:IsA("BasePart") then
	baseplate.CFrame -= Vector3.new(0, 40, 0)
end

Jugadores.iniciar()
Tienda.iniciar()
Sonidos.ambiente()

local ronda = 0
local templo: Folder? = nil
local terminando = false
local nuevaRonda: () -> ()

local function alTerminar(ganador: Player)
	if terminando then
		return
	end
	terminando = true
	Util.aviso(ganador.Name .. " encontró el tesoro. El templo se derrumba en " .. SEGUNDOS_ANTES_DE_REINICIAR .. " s", 6)
	task.wait(SEGUNDOS_ANTES_DE_REINICIAR)

	-- Resumen para los que no alcanzaron a llegar
	local hayResumen = false
	for _, jugador in ipairs(Players:GetPlayers()) do
		local r = Jugadores.resumenSinLlegar(jugador)
		if r then
			hayResumen = true
			Util.resumen(jugador, "El templo se derrumbó", {
				"No llegaste al tesoro esta vez",
				"Muertes: " .. r.muertes,
				"Oro ganado: +" .. r.oro,
			}, 6)
		end
	end
	if hayResumen then
		task.wait(5)
	end

	nuevaRonda()
	terminando = false
end

nuevaRonda = function()
	ronda += 1
	if templo then
		templo:Destroy()
	end
	templo = Generador.generar({
		rng = Random.new(),
		jugadores = Jugadores,
		alTerminar = alTerminar,
	})
	Jugadores.reiniciarRonda()
	task.delay(1.5, function()
		Util.aviso("Ronda " .. ronda .. ": encuentra el tesoro del templo", 4)
	end)
end

nuevaRonda()

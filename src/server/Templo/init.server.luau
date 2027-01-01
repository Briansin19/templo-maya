--[[
	Templo Maya — v0.6 (templo por rondas + modo carrera)
	Va en: ServerScriptService como Script llamado "Templo",
	con sus ModuleScripts hijos (Util, Jugadores, Generador y la carpeta Cuartos).

	Cada ronda se arma un templo nuevo con cuartos al azar.
	Cuando alguien abre el tesoro final, en unos segundos el templo
	"se derrumba" y empieza otra ronda con otro acomodo.
]]

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")

local Util = require(script.Util)
local Jugadores = require(script.Jugadores)
local Generador = require(script.Generador)
local Sonidos = require(script.Sonidos)
local Tienda = require(script.Tienda)
local Records = require(script.Records)
local Carrera = require(script.Carrera)

local SEGUNDOS_ANTES_DE_REINICIAR = 15
local SEGUNDOS_TEMBLOR = 5 -- al final de la cuenta: tiembla y caen piedras
local SEGUNDOS_TABLA = 7
-- La dificultad sube con cada ronda hasta llegar al máximo en esta ronda
local RONDA_DIFICULTAD_MAXIMA = 6

-- Ambiente: de noche, para que se luzcan las antorchas
Lighting.ClockTime = 20
Lighting.Brightness = 1
Lighting.Ambient = Color3.fromRGB(35, 28, 22)
Lighting.OutdoorAmbient = Color3.fromRGB(55, 45, 35)

-- Agua del cenote (Terrain): verde azulada y clara, con olas suaves
local terreno = workspace.Terrain
terreno.WaterColor = Color3.fromRGB(20, 115, 110)
terreno.WaterTransparency = 0.75
terreno.WaterReflectance = 0.35
terreno.WaterWaveSize = 0.08
terreno.WaterWaveSpeed = 6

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

-- Al cargar su perfil, su mejor tiempo entra al tablero global (si no estaba o era peor)
Jugadores.alCargar(function(jugador)
	local perfil = Jugadores.perfil(jugador)
	if perfil then
		Records.registrar(jugador, perfil.mejorTiempo)
	end
end)
Jugadores.iniciar()
Tienda.iniciar()
Sonidos.ambiente()
Carrera.iniciar(Jugadores)

-- Aviso solo para quien juega el templo normal (no para los de la carrera)
local function avisoTemplo(texto: string, segundos: number)
	for _, jugador in ipairs(Players:GetPlayers()) do
		if not jugador:GetAttribute("EnCarrera") then
			Util.aviso(texto, segundos, jugador)
		end
	end
end

local ronda = 0
local templo: Folder? = nil
local terminando = false
local nuevaRonda: () -> ()

-- Quién llegó al tesoro esta ronda, en orden de llegada
type Llegada = { nombre: string, tiempo: number, muertes: number }
local llegadas: { Llegada } = {}

-- Piedras que caen del techo cerca de cada jugador (solo se ven: no hacen daño)
local function caenPiedras()
	local rng = Random.new()
	for _, jugador in ipairs(Players:GetPlayers()) do
		local raiz = jugador.Character and jugador.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if raiz and templo and not jugador:GetAttribute("EnCarrera") then
			for _ = 1, 3 do
				local d = rng:NextNumber(0.6, 1.4)
				-- Justo bajo el techo, cerca del jugador y dentro del pasillo
				local x = raiz.Position.X + rng:NextNumber(-10, 10)
				local z = math.clamp(raiz.Position.Z + rng:NextNumber(-6, 6), -Util.ANCHO / 2 + 1.5, Util.ANCHO / 2 - 1.5)
				local piedra = Util.pieza(
					templo,
					"PiedraCayendo",
					Vector3.new(d, d * 0.8, d),
					CFrame.new(x, Util.ALTO - 1, z) * CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), 0),
					Util.COLOR.PIEDRA_OSCURA,
					Enum.Material.Slate
				)
				piedra.Anchored = false
				piedra.CanTouch = false
				piedra.CanQuery = false
				piedra.Massless = true
				Debris:AddItem(piedra, 4)
			end
			Sonidos.en(raiz, "derrumbe", 30)
		end
	end
end

-- Tabla con los resultados de la ronda, para todos
local function mostrarTabla()
	local lineas = {}
	for i, l in ipairs(llegadas) do
		if i > 5 then
			break
		end
		table.insert(lineas, string.format("%d. %s — %s · %d muertes", i, l.nombre, Util.formatoTiempo(l.tiempo), l.muertes))
	end
	if #llegadas == 0 then
		table.insert(lineas, "Nadie llegó al tesoro")
	end
	for _, jugador in ipairs(Players:GetPlayers()) do
		if jugador:GetAttribute("EnCarrera") then
			continue
		end
		local propias = table.clone(lineas)
		local r = Jugadores.resumenSinLlegar(jugador)
		if r then
			table.insert(propias, string.format("Tú no llegaste · %d muertes · +%d oro", r.muertes, r.oro))
		end
		Util.resumen(jugador, "Resultados de la ronda " .. ronda, propias, SEGUNDOS_TABLA)
	end
end

-- Alguien abrió el tesoro. El primero arranca la cuenta regresiva; los demás
-- que lleguen antes de que se derrumbe también quedan en la tabla.
local function alTerminar(jugador: Player, r: any?)
	if r then
		table.insert(llegadas, { nombre = jugador.DisplayName, tiempo = r.tiempo, muertes = r.muertes })
		-- Las rondas de prueba de Studio (ProbarRetos: templo más corto) no cuentan para el tablero global
		local rondaDePrueba = RunService:IsStudio() and workspace:GetAttribute("ProbarRetos") ~= nil
		if not rondaDePrueba then
			task.spawn(Records.registrar, jugador, r.mejorTiempo)
		end
	end
	if terminando then
		return
	end
	terminando = true
	avisoTemplo("¡" .. jugador.DisplayName .. " encontró el tesoro!", 5)

	-- El cliente (RondaCliente) muestra la cuenta y hace temblar la cámara
	workspace:SetAttribute("DerrumbeEn", workspace:GetServerTimeNow() + SEGUNDOS_ANTES_DE_REINICIAR)
	task.wait(SEGUNDOS_ANTES_DE_REINICIAR - SEGUNDOS_TEMBLOR)
	for _ = 1, SEGUNDOS_TEMBLOR do
		caenPiedras()
		task.wait(1)
	end
	workspace:SetAttribute("DerrumbeEn", nil)

	mostrarTabla()
	task.wait(SEGUNDOS_TABLA)

	nuevaRonda()
	terminando = false
end

nuevaRonda = function()
	ronda += 1
	if templo then
		templo:Destroy()
	end
	table.clear(llegadas)
	workspace:SetAttribute("DerrumbeEn", nil)
	local dificultad = math.clamp((ronda - 1) / (RONDA_DIFICULTAD_MAXIMA - 1), 0, 1)
	-- Solo en Studio: workspace.ProbarDificultad (0 a 1) para probar sin jugar varias rondas
	local prueba = workspace:GetAttribute("ProbarDificultad")
	if RunService:IsStudio() and type(prueba) == "number" then
		dificultad = math.clamp(prueba, 0, 1)
	end
	templo = Generador.generar({
		rng = Random.new(),
		jugadores = Jugadores,
		alTerminar = alTerminar,
		dificultad = dificultad,
		portalCarrera = Carrera.portalEntrada,
	})
	Jugadores.reiniciarRonda()
	task.delay(1.5, function()
		local extra = if ronda > 1 then " (cada vez más difícil)" else ""
		avisoTemplo("Ronda " .. ronda .. ": encuentra el tesoro del templo" .. extra, 4)
	end)
end

nuevaRonda()

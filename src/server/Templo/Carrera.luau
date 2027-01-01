--[[
	Carrera: modo multijugador de 2 a 4 jugadores (aparte del templo normal).

	- En la Entrada hay un portal que lleva al lobby (workspace.LobbyCarrera).
	- Con 2 jugadores o más en el lobby empieza una cuenta de 15 s (5 s si ya
	  hay 4). Cada corredor recibe SU pista (en workspace.TemploCarrera, lejos
	  en X), todas con los mismos retos y trampas: nadie estorba a nadie y a los
	  rivales los ves como fantasmas (CarreraCliente).
	- Cinemática que recorre los retos, salida 3-2-1 con reja, posiciones en
	  vivo; al llegar el primero, los demás tienen 30 s. Luego podio en el lobby
	  y oro según el lugar.

	Estado para los clientes (lo dibuja CarreraCliente), en atributos de
	workspace.LobbyCarrera: Estado, EnLobby, Minimo, CuentaHasta, IntroFin,
	SegundosPorToma, SalidaEn, Inicio, FinalHasta, Posiciones (JSON).
	En cada jugador: EnCarrera (lobby o pista), Corredor (está en la pista),
	Pista (prefijo de sus cuartos, "C1_") y CarrilX (X donde empieza su pista).

	Solo en Studio: workspace.ProbarCarreraSolo = true deja empezar con 1
	jugador; workspace.ProbarRetos también elige los retos de la pista.
]]
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")

local Util = require(script.Parent.Util)
local Generador = require(script.Parent.Generador)
local Sonidos = require(script.Parent.Sonidos)
local Ambiente = require(script.Parent.Ambiente)
local SalidaCarrera = require(script.Parent.Cuartos.SalidaCarrera)

local Carrera = {}

local X_LOBBY = -240 -- el lobby queda detrás de la Entrada, sin tocarla
local LARGO_LOBBY = 64
local ANCHO_LOBBY = 36 -- más ancho que el pasillo: la cámara no queda pegada a los muros
local X_PISTA = 6000 -- las pistas van lejos del templo normal
local SEPARACION_PISTAS = 1500 -- cada corredor tiene su propia pista (iguales), una tras otra en X
local SEGUNDOS_POR_TOMA = 2.5 -- cinemática: cuánto dura la toma de cada reto
local MIN_JUGADORES = 2
local MAX_JUGADORES = 4
local CUENTA_LOBBY = 15
local CUENTA_LLENO = 5
local SEGUNDOS_SALIDA = 4 -- "¡Prepárate!" y luego 3, 2, 1
local SEGUNDOS_FINAL = 30 -- tiempo para los demás cuando llega el primero
local SEGUNDOS_PODIO = 10
local SEGUNDOS_FESTEJO = 2.5 -- el último en llegar alcanza a ver la meta y el confeti
local LIMITE_CARRERA = 360 -- por si nadie llega
local RETOS_CARRERA = 5
local DIFICULTAD = 0.7
local ORO_LUGAR = { 150, 100, 60, 30 }
local ORO_SIN_LLEGAR = 10

local COLOR_PORTAL = Color3.fromRGB(255, 140, 40)
local COLOR_SALIR = Color3.fromRGB(80, 200, 230)

local Jugadores: any = nil
local lobby: Folder
local spawnLobby: CFrame
local podios: { BasePart } = {}
local confeti: { ParticleEmitter } = {}
local textoTablero: TextLabel

local estado = "esperando"
local corredores: { Player } = {}
local esCorredor: { [Player]: boolean } = {}
local llegadas: { { jugador: Player, tiempo: number } } = {}
local llego: { [Player]: boolean } = {}
local origenDe: { [Player]: number } = {} -- X donde empieza la pista de cada corredor
local inicio = 0
local finalHasta: number? = nil
local pista: Folder? = nil

local function ahora(): number
	return workspace:GetServerTimeNow()
end

local function minimo(): number
	if RunService:IsStudio() and workspace:GetAttribute("ProbarCarreraSolo") then
		return 1
	end
	return MIN_JUGADORES
end

local function raizDe(jugador: Player): BasePart?
	local personaje = jugador.Character
	return personaje and personaje:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function mover(jugador: Player, cframe: CFrame)
	local personaje = jugador.Character
	if personaje then
		personaje:PivotTo(cframe)
	end
end

-- Aparecer en el lobby: repartidos a lo ANCHO, para no quedar en fila con la
-- cámara metida en el jugador de atrás
local function lugarLobby(): CFrame
	return spawnLobby * CFrame.new(math.random(-6, 6), 0, 0)
end

local function aviso(lista: { Player }, texto: string, segundos: number)
	for _, j in ipairs(lista) do
		Util.aviso(texto, segundos, j)
	end
end

-- Jugadores en el lobby (en la carrera pero no corriendo)
local function enLobby(): { Player }
	local lista = {}
	for _, j in ipairs(Players:GetPlayers()) do
		if j:GetAttribute("EnCarrera") and not esCorredor[j] then
			table.insert(lista, j)
		end
	end
	return lista
end

-- Todos los que ven la carrera: corredores y los del lobby
local function todosEnCarrera(): { Player }
	local lista = {}
	for _, j in ipairs(Players:GetPlayers()) do
		if j:GetAttribute("EnCarrera") then
			table.insert(lista, j)
		end
	end
	return lista
end

----------------------------------------------------------------------
-- Portales
----------------------------------------------------------------------

-- Arco con un velo de luz. cframe: al pie del muro, mirando hacia el cuarto.
local function crearPortal(padre: Instance, cframe: CFrame, titulo: string, subtitulo: string, color: Color3, alTocar: (Player) -> ())
	local C = Util.COLOR
	local modelo = Instance.new("Model")
	modelo.Name = "Portal"
	modelo.Parent = padre
	for _, lado in ipairs({ -1, 1 }) do
		Util.pieza(modelo, "PilarPortal", Vector3.new(1.2, 9, 1.2), cframe * CFrame.new(lado * 3.2, 5.5, -0.6), C.PIEDRA, Enum.Material.Sandstone)
	end
	-- Dintel con el título grabado (de frente al cuarto: se lee siempre, sin cortarse)
	local dintel = Util.pieza(modelo, "DintelPortal", Vector3.new(7.6, 2, 1.4), cframe * CFrame.new(0, 11, -0.6), C.PIEDRA_OSCURA, Enum.Material.Sandstone)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.LightInfluence = 0
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 50
	gui.Parent = dintel
	local letrero = Instance.new("TextLabel")
	letrero.Size = UDim2.fromScale(0.94, 0.6)
	letrero.Position = UDim2.fromScale(0.03, 0.04)
	letrero.BackgroundTransparency = 1
	letrero.Font = Enum.Font.GothamBlack
	letrero.TextScaled = true
	letrero.TextColor3 = color:Lerp(Color3.new(1, 1, 1), 0.25)
	letrero.TextStrokeColor3 = Color3.fromRGB(30, 18, 8)
	letrero.TextStrokeTransparency = 0
	letrero.Text = titulo
	letrero.Parent = gui
	local sub = letrero:Clone()
	sub.Size = UDim2.fromScale(0.94, 0.3)
	sub.Position = UDim2.fromScale(0.03, 0.64)
	sub.Font = Enum.Font.GothamBold
	sub.TextColor3 = Color3.fromRGB(240, 230, 210)
	sub.Text = subtitulo
	sub.Parent = gui

	local velo = Util.pieza(modelo, "VeloPortal", Vector3.new(5.2, 9, 0.3), cframe * CFrame.new(0, 5.5, -0.6), color, Enum.Material.Neon)
	velo.Transparency = 0.6 -- no tan fuerte: si queda cerca de la cámara no pinta todo de color
	velo.CanCollide = false
	velo.CanQuery = false
	velo.CastShadow = false
	local luz = Instance.new("PointLight")
	luz.Color = color
	luz.Range = 10
	luz.Brightness = 1
	luz.Parent = velo
	local chispas = Instance.new("ParticleEmitter")
	chispas.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	chispas.Color = ColorSequence.new(color)
	chispas.LightEmission = 1
	chispas.Size = NumberSequence.new(0.3, 0)
	chispas.Rate = 12
	chispas.Lifetime = NumberRange.new(1, 1.6)
	chispas.Speed = NumberRange.new(0.5, 1.5)
	chispas.SpreadAngle = Vector2.new(180, 180)
	chispas.Parent = velo

	local espera: { [Player]: number } = {}
	velo.Touched:Connect(function(parte)
		local jugador = Util.jugadorDe(parte)
		if not jugador or (espera[jugador] or 0) > os.clock() then
			return
		end
		espera[jugador] = os.clock() + 2
		alTocar(jugador)
	end)
	return modelo
end

local function entrarLobby(jugador: Player)
	if jugador:GetAttribute("EnCarrera") then
		return
	end
	jugador:SetAttribute("EnCarrera", true)
	Jugadores.fijarInicio(jugador, spawnLobby)
	mover(jugador, lugarLobby())
	local raiz = raizDe(jugador)
	if raiz then
		Sonidos.en(raiz, "checkpoint", 40)
	end
	Util.aviso("Lobby de la carrera: empieza cuando haya " .. minimo() .. " jugadores o más", 4, jugador)
end

local function salirLobby(jugador: Player)
	if not jugador:GetAttribute("EnCarrera") or esCorredor[jugador] then
		return
	end
	jugador:SetAttribute("EnCarrera", nil)
	Jugadores.fijarInicio(jugador, nil)
	-- De vuelta a la Entrada del templo normal
	local templo = workspace:FindFirstChild("Templo")
	local spawn = templo and templo:FindFirstChild("EntradaTemplo", true) :: BasePart?
	if spawn then
		mover(jugador, spawn.CFrame + Vector3.new(0, 3, 0))
	else
		jugador:LoadCharacter()
	end
end

-- La pone la Entrada de cada templo normal
function Carrera.portalEntrada(padre: Instance, cframe: CFrame)
	crearPortal(padre, cframe, "CARRERA", "2 a 4 jugadores", COLOR_PORTAL, entrarLobby)
end

----------------------------------------------------------------------
-- Lobby
----------------------------------------------------------------------

local function construirLobby()
	local C = Util.COLOR
	local W = ANCHO_LOBBY
	lobby = Instance.new("Folder")
	lobby.Name = "LobbyCarrera"
	lobby.Parent = workspace
	Util.sala(lobby, X_LOBBY, LARGO_LOBBY, { muroInicio = true, muroFinal = true, ancho = W })

	-- Lejos del muro de atrás: la cámara (a ~13 studs) cabe completa
	spawnLobby = CFrame.lookAt(Vector3.new(X_LOBBY + 20, 4, 0), Vector3.new(X_LOBBY + 21, 4, 0))

	-- Tragaluces de luz de luna: aclaran el centro y quitan el tono amarillo de las antorchas
	for _, dx in ipairs({ 16, 46 }) do
		Util.tragaluz(lobby, X_LOBBY + dx)
	end

	-- Dos hileras de pilares y braseros a los lados
	for _, lado in ipairs({ -1, 1 }) do
		for _, dx in ipairs({ 12, 33, 48 }) do
			local base = Vector3.new(X_LOBBY + dx, 0, lado * 12)
			Util.pieza(lobby, "Pilar", Vector3.new(2, Util.ALTO, 2), CFrame.new(base + Vector3.new(0, Util.ALTO / 2 + 1, 0)), C.PIEDRA, Enum.Material.Sandstone)
			Util.pieza(lobby, "BasePilar", Vector3.new(3, 1.2, 3), CFrame.new(base + Vector3.new(0, 1.6, 0)), C.PIEDRA_OSCURA, Enum.Material.Sandstone)
			Util.pieza(lobby, "CapitelPilar", Vector3.new(3, 1, 3), CFrame.new(base + Vector3.new(0, 16.5, 0)), C.PIEDRA_OSCURA, Enum.Material.Sandstone)
		end
		Ambiente.ponerModelo(lobby, "Brasero", Vector3.new(X_LOBBY + 54, 1, lado * 10), 3, 0, true)
		Ambiente.ponerModelo(lobby, "Estatua", Vector3.new(X_LOBBY + 60, 1, lado * 14), 6, math.pi / 2, false)
	end

	-- En el muro izquierdo, adelante de donde apareces: se ve al entrar y no estorba a la cámara
	crearPortal(lobby, CFrame.lookAt(Vector3.new(X_LOBBY + 40, 0, -W / 2), Vector3.new(X_LOBBY + 40, 0, 0)), "SALIR", "volver al templo", COLOR_SALIR, salirLobby)

	-- Tablero con el estado de la carrera, al fondo, arriba del podio
	local pos = Vector3.new(X_LOBBY + LARGO_LOBBY - 0.2, 11, 0)
	local tablero = Util.pieza(lobby, "TableroCarrera", Vector3.new(18, 7, 0.4), CFrame.lookAt(pos, pos - Vector3.xAxis), Color3.fromRGB(40, 30, 22), Enum.Material.Slate)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.LightInfluence = 0
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.Parent = tablero
	local titulo = Instance.new("TextLabel")
	titulo.Size = UDim2.fromScale(0.9, 0.3)
	titulo.Position = UDim2.fromScale(0.05, 0.05)
	titulo.BackgroundTransparency = 1
	titulo.Font = Enum.Font.Fantasy
	titulo.TextScaled = true
	titulo.TextColor3 = C.GLIFO
	titulo.Text = "Carrera del templo"
	titulo.Parent = gui
	textoTablero = Instance.new("TextLabel")
	textoTablero.Size = UDim2.fromScale(0.9, 0.55)
	textoTablero.Position = UDim2.fromScale(0.05, 0.4)
	textoTablero.BackgroundTransparency = 1
	textoTablero.Font = Enum.Font.GothamBold
	textoTablero.TextScaled = true
	textoTablero.TextColor3 = Color3.fromRGB(240, 230, 210)
	textoTablero.TextStrokeTransparency = 0.5
	textoTablero.Text = ""
	textoTablero.Parent = gui

	-- Podio: 1° en medio (más alto), 2° a la izquierda, 3° a la derecha
	local xP = X_LOBBY + 54
	local datos = {
		{ z = 0, alto = 3, color = Color3.fromRGB(230, 185, 60), texto = "1°" },
		{ z = -4.6, alto = 2.2, color = Color3.fromRGB(190, 195, 200), texto = "2°" },
		{ z = 4.6, alto = 1.4, color = Color3.fromRGB(190, 120, 70), texto = "3°" },
	}
	for i, d in ipairs(datos) do
		local bloque = Util.pieza(lobby, "Podio" .. i, Vector3.new(4, d.alto, 4), CFrame.new(xP, 1 + d.alto / 2, d.z), d.color, Enum.Material.Marble)
		Util.etiqueta(bloque, d.texto)
		podios[i] = bloque
		local e = Instance.new("ParticleEmitter")
		e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		e.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 220, 80)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 90, 90)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(90, 200, 255)),
		})
		e.LightEmission = 0.6
		e.Size = NumberSequence.new(0.5, 0.2)
		e.Rate = 30
		e.Lifetime = NumberRange.new(1.5, 2.5)
		e.Speed = NumberRange.new(8, 14)
		e.SpreadAngle = Vector2.new(35, 35)
		e.Acceleration = Vector3.new(0, -12, 0)
		e.EmissionDirection = Enum.NormalId.Top
		e.Enabled = false
		e.Parent = bloque
		table.insert(confeti, e)
	end
end

local function actualizarTablero()
	local n = #enLobby()
	local texto
	if estado == "esperando" then
		texto = string.format("Jugadores: %d/%d\nSe necesitan %d para empezar", n, MAX_JUGADORES, minimo())
	elseif estado == "cuenta" then
		local falta = math.max(0, math.ceil((lobby:GetAttribute("CuentaHasta") or 0) - ahora()))
		texto = string.format("¡Empieza en %d s!\nJugadores: %d/%d", falta, n, MAX_JUGADORES)
	elseif estado == "podio" then
		local primero = llegadas[1]
		texto = if primero then "Ganó " .. primero.jugador.DisplayName .. "\n" .. Util.formatoTiempo(primero.tiempo) else "Nadie llegó a la meta"
	else
		texto = "Carrera en curso\nEspera la siguiente"
	end
	if textoTablero.Text ~= texto then
		textoTablero.Text = texto
	end
	lobby:SetAttribute("EnLobby", n)
	lobby:SetAttribute("Minimo", minimo())
end

----------------------------------------------------------------------
-- La carrera
----------------------------------------------------------------------

local function secuenciaCarrera(rng: Random): { string }
	local secuencia = { "SalidaCarrera" }
	local prueba = RunService:IsStudio() and workspace:GetAttribute("ProbarRetos")
	if type(prueba) == "string" and prueba ~= "" then
		for nombre in string.gmatch(prueba, "[^,%s]+") do
			table.insert(secuencia, nombre)
		end
	else
		local opciones = table.clone(Generador.RETOS)
		for i = 1, RETOS_CARRERA do
			local reto = table.remove(opciones, rng:NextInteger(1, #opciones))
			table.insert(secuencia, reto)
			if i % 2 == 0 and i < RETOS_CARRERA then
				table.insert(secuencia, "Descanso")
			end
		end
	end
	table.insert(secuencia, "MetaCarrera")
	return secuencia
end

-- Progreso de un corredor: los que llegaron van primero (por tiempo), luego
-- los demás según qué tan lejos van en la pista
local function ordenActual(): { Player }
	local orden = {}
	for _, l in ipairs(llegadas) do
		table.insert(orden, l.jugador)
	end
	local resto = {}
	for _, j in ipairs(corredores) do
		if not llego[j] and j.Parent then
			table.insert(resto, j)
		end
	end
	local avance = {}
	for _, j in ipairs(resto) do
		local raiz = raizDe(j)
		avance[j] = if raiz and origenDe[j] then raiz.Position.X - origenDe[j] else -math.huge
	end
	table.sort(resto, function(a, b)
		return avance[a] > avance[b]
	end)
	for _, j in ipairs(resto) do
		table.insert(orden, j)
	end
	return orden
end

local function publicarPosiciones()
	local tiempoDe = {}
	for _, l in ipairs(llegadas) do
		tiempoDe[l.jugador] = l.tiempo
	end
	-- Además de nombre y tiempo va dónde está cada quien DENTRO de su pista
	-- (x, y, z relativos al inicio y hacia dónde mira): con eso CarreraCliente
	-- dibuja a los rivales como fantasmas en tu propia pista
	local function r(v: number): number
		return math.round(v * 10) / 10
	end
	local lista = {}
	for _, j in ipairs(ordenActual()) do
		local e: any = { n = j.DisplayName, u = j.UserId, t = tiempoDe[j] }
		local raiz = raizDe(j)
		if raiz and origenDe[j] and esCorredor[j] then
			local p = raiz.Position
			local mira = raiz.CFrame.LookVector
			e.x, e.y, e.z = r(p.X - origenDe[j]), r(p.Y), r(p.Z)
			e.a = r(math.atan2(-mira.X, -mira.Z))
		end
		table.insert(lista, e)
	end
	local json = HttpService:JSONEncode(lista)
	if lobby:GetAttribute("Posiciones") ~= json then
		lobby:SetAttribute("Posiciones", json)
	end
end

local function alLlegar(jugador: Player)
	if estado ~= "corriendo" or not esCorredor[jugador] or llego[jugador] then
		return
	end
	llego[jugador] = true
	local tiempo = ahora() - inicio
	table.insert(llegadas, { jugador = jugador, tiempo = tiempo })
	local lugar = #llegadas
	local raiz = raizDe(jugador)
	if raiz then
		Sonidos.en(raiz, "cofre", 60)
	end
	aviso(todosEnCarrera(), string.format("¡%s llegó en %d° lugar! (%s)", jugador.DisplayName, lugar, Util.formatoTiempo(tiempo)), 4)
	if lugar == 1 then
		finalHasta = ahora() + SEGUNDOS_FINAL
		lobby:SetAttribute("FinalHasta", finalHasta)
	end
	publicarPosiciones()
end

local function bajarReja(salida: Instance)
	for _, d in ipairs(salida:GetDescendants()) do
		if d:IsA("BasePart") and d.Name == "BarraReja" then
			d.CanCollide = false
			TweenService:Create(d, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = d.CFrame - Vector3.new(0, 11, 0) }):Play()
		end
	end
end

local function terminar()
	estado = "podio"
	lobby:SetAttribute("Estado", estado)
	local orden = ordenActual()
	local tiempoDe = {}
	for _, l in ipairs(llegadas) do
		tiempoDe[l.jugador] = l.tiempo
	end

	local lineas = {}
	for lugar, j in ipairs(orden) do
		local t = tiempoDe[j]
		local oro = if t then ORO_LUGAR[lugar] or ORO_SIN_LLEGAR else ORO_SIN_LLEGAR
		Jugadores.darOro(j, oro)
		table.insert(lineas, string.format("%d° %s — %s · +%d oro", lugar, j.DisplayName, if t then Util.formatoTiempo(t) else "no llegó", oro))
	end
	if #lineas == 0 then
		table.insert(lineas, "Nadie terminó la carrera")
	end

	-- Todos de vuelta al lobby; los 3 primeros que llegaron, al podio
	for lugar, j in ipairs(orden) do
		esCorredor[j] = nil
		j:SetAttribute("Corredor", nil)
		j:SetAttribute("CarrilX", nil)
		j:SetAttribute("Pista", nil)
		Jugadores.fijarInicio(j, spawnLobby)
		local podio = if tiempoDe[j] then podios[lugar] else nil
		if podio then
			mover(j, CFrame.lookAt(podio.Position + Vector3.new(0, podio.Size.Y / 2 + 3, 0), podio.Position + Vector3.new(-10, podio.Size.Y / 2 + 3, 0)))
		else
			mover(j, lugarLobby())
		end
	end
	for _, e in ipairs(confeti) do
		e.Enabled = #llegadas > 0
	end
	for _, j in ipairs(todosEnCarrera()) do
		Util.resumen(j, "Resultados de la carrera", lineas, SEGUNDOS_PODIO)
	end
	publicarPosiciones()
	actualizarTablero()

	task.wait(SEGUNDOS_PODIO)

	for _, e in ipairs(confeti) do
		e.Enabled = false
	end
	if pista then
		pista:Destroy()
		pista = nil
	end
	Generador.limpiar("TemploCarrera")
	table.clear(corredores)
	table.clear(esCorredor)
	table.clear(llegadas)
	table.clear(llego)
	table.clear(origenDe)
	finalHasta = nil
	for _, nombre in ipairs({ "CuentaHasta", "IntroFin", "SalidaEn", "Inicio", "FinalHasta", "Posiciones" }) do
		lobby:SetAttribute(nombre, nil)
	end
	estado = "esperando"
	lobby:SetAttribute("Estado", estado)
end

local function correr(lista: { Player })
	for i = 1, math.min(#lista, MAX_JUGADORES) do
		local j = lista[i]
		table.insert(corredores, j)
		esCorredor[j] = true
		j:SetAttribute("Corredor", true)
	end

	-- Una pista por corredor: misma secuencia y misma semilla = mismos retos con
	-- las mismas trampas. Todas van en la carpeta TemploCarrera (los scripts del
	-- cliente buscan los cuartos ahí), con prefijo C1_, C2_...
	estado = "preparando"
	lobby:SetAttribute("Estado", estado)
	Generador.limpiar("TemploCarrera")
	pista = Instance.new("Folder")
	pista.Name = "TemploCarrera"
	pista.Parent = workspace
	local secuencia = secuenciaCarrera(Random.new())
	local semilla = Random.new():NextInteger(1, 2 ^ 30)
	local salidas: { Folder } = {}
	for i, j in ipairs(corredores) do
		local prefijo = "C" .. i .. "_"
		local x0 = X_PISTA + (i - 1) * SEPARACION_PISTAS
		Generador.generar({
			nombre = "TemploCarrera",
			carpeta = pista,
			prefijo = prefijo,
			xInicio = x0,
			secuencia = secuencia,
			rng = Random.new(semilla),
			jugadores = Jugadores,
			alTerminar = alLlegar,
			dificultad = DIFICULTAD,
		})
		origenDe[j] = x0
		j:SetAttribute("CarrilX", x0)
		j:SetAttribute("Pista", prefijo)
		salidas[i] = (pista :: Folder):FindFirstChild(prefijo .. "01_SalidaCarrera") :: Folder
		task.wait() -- reparte el trabajo de armar varias pistas
	end

	-- Cada quien a su pista, en su carril de color. Antes se le pide a Roblox
	-- que mande esa zona a su computadora (StreamingEnabled): si no, la
	-- cinemática empieza con la pista a medio cargar y a oscuras.
	for i, j in ipairs(corredores) do
		local pos = Vector3.new(origenDe[j] + SalidaCarrera.X_CARRIL, 4, SalidaCarrera.CARRILES[i])
		task.spawn(function()
			pcall(function()
				j:RequestStreamAroundAsync(pos + Vector3.new(150, 0, 0), 5)
			end)
		end)
		local cf = CFrame.lookAt(pos, pos + Vector3.xAxis)
		Jugadores.fijarInicio(j, cf)
		mover(j, cf)
	end
	task.wait(2) -- que termine de llegar la pista y se prendan las luces

	-- Cinemática: la cámara de cada quien recorre su pista reto por reto
	-- (la hace CarreraCliente). Los descansos no tienen toma.
	local tomas = 0
	for _, nombre in ipairs(secuencia) do
		if nombre ~= "Descanso" then
			tomas += 1
		end
	end
	estado = "intro"
	lobby:SetAttribute("Estado", estado)
	lobby:SetAttribute("IntroFin", ahora() + tomas * SEGUNDOS_POR_TOMA + 0.5)
	lobby:SetAttribute("SegundosPorToma", SEGUNDOS_POR_TOMA)
	publicarPosiciones()
	task.wait(tomas * SEGUNDOS_POR_TOMA + 0.5)

	estado = "salida"
	lobby:SetAttribute("Estado", estado)
	lobby:SetAttribute("SalidaEn", ahora() + SEGUNDOS_SALIDA)
	publicarPosiciones()
	for k = SEGUNDOS_SALIDA, 1, -1 do
		task.wait(1)
		if k > 1 then
			for _, salida in ipairs(salidas) do
				Sonidos.en(salida:FindFirstChild("DintelReja") :: BasePart, "losaBien", 60)
			end
		end
	end
	for _, salida in ipairs(salidas) do
		bajarReja(salida)
		Sonidos.en(salida:FindFirstChild("DintelReja") :: BasePart, "puertaPiedra", 60)
	end

	inicio = ahora()
	estado = "corriendo"
	lobby:SetAttribute("Estado", estado)
	lobby:SetAttribute("Inicio", inicio)

	while true do
		task.wait(0.1) -- seguido: de aquí salen las posiciones de los fantasmas
		publicarPosiciones()
		local quedan = 0
		for _, j in ipairs(corredores) do
			if j.Parent and j:GetAttribute("EnCarrera") and not llego[j] then
				quedan += 1
			end
		end
		if quedan == 0 then
			if #llegadas > 0 then
				task.wait(SEGUNDOS_FESTEJO)
			end
			break
		end
		if finalHasta and ahora() >= finalHasta then
			break
		end
		if ahora() - inicio > LIMITE_CARRERA then
			break
		end
	end
	terminar()
end

local function ciclo()
	while true do
		task.wait(0.25)
		if estado == "esperando" or estado == "cuenta" then
			local lista = enLobby()
			if #lista < minimo() then
				if estado == "cuenta" then
					aviso(lista, "Se fue un jugador: esperando más", 3)
				end
				estado = "esperando"
				lobby:SetAttribute("CuentaHasta", nil)
			elseif estado == "esperando" then
				estado = "cuenta"
				lobby:SetAttribute("CuentaHasta", ahora() + CUENTA_LOBBY)
			end
			if estado == "cuenta" and #lista >= MAX_JUGADORES then
				lobby:SetAttribute("CuentaHasta", math.min(lobby:GetAttribute("CuentaHasta"), ahora() + CUENTA_LLENO))
			end
			lobby:SetAttribute("Estado", estado)
			actualizarTablero()
			if estado == "cuenta" and ahora() >= lobby:GetAttribute("CuentaHasta") then
				local ok, err = pcall(correr, lista)
				if not ok then
					warn("[Carrera] " .. tostring(err))
					-- Que nadie se quede atorado en una pista rota
					for _, j in ipairs(corredores) do
						esCorredor[j] = nil
						j:SetAttribute("Corredor", nil)
						j:SetAttribute("CarrilX", nil)
						j:SetAttribute("Pista", nil)
						Jugadores.fijarInicio(j, spawnLobby)
						mover(j, lugarLobby())
					end
					if pista then
						pista:Destroy()
						pista = nil
					end
					table.clear(corredores)
					table.clear(llegadas)
					table.clear(llego)
					table.clear(origenDe)
					finalHasta = nil
					Generador.limpiar("TemploCarrera")
					estado = "esperando"
				end
			end
		else
			actualizarTablero()
		end
	end
end

function Carrera.iniciar(jugadores)
	Jugadores = jugadores
	construirLobby()
	lobby:SetAttribute("Estado", estado)
	Players.PlayerRemoving:Connect(function(j)
		esCorredor[j] = nil
	end)
	task.spawn(ciclo)
end

return Carrera

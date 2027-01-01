--[[
	Jugadores: oro, etapa (checkpoints), reaparecer en el checkpoint,
	estadísticas de la ronda y guardado con DataStore.

	Lo que se guarda por jugador: oro, rondas completadas, mejor tiempo
	y los cosméticos comprados / puestos.
	Si el DataStore no responde (p. ej. en Studio sin "Enable Studio Access
	to API Services"), el juego sigue funcionando pero esa sesión no se guarda,
	para no borrarle el progreso a nadie.
]]

local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")

local Util = require(script.Parent.Util)

local Jugadores = {}

local NOMBRE_ALMACEN = "TemploMaya_v1" -- si cambias el formato de los datos, sube la versión
local AUTOGUARDADO = 120 -- segundos

local almacen: DataStore? = nil
do
	local ok, resultado = pcall(function()
		return DataStoreService:GetDataStore(NOMBRE_ALMACEN)
	end)
	if ok then
		almacen = resultado
	else
		warn("[Jugadores] DataStore no disponible: " .. tostring(resultado))
	end
end

type Perfil = {
	rondas: number,
	mejorTiempo: number?,
	comprados: { [string]: boolean },
	puestos: { [string]: boolean },
}
type Ronda = { inicio: number, muertes: number, oro: number, llego: boolean }

local checkpointDe: { [Player]: CFrame } = {}
local perfilDe: { [Player]: Perfil } = {}
local cargado: { [Player]: boolean } = {} -- solo se guarda si se cargó bien
local rondaDe: { [Player]: Ronda } = {}
local alCargarFunciones: { (Player) -> () } = {}

local function perfilVacio(): Perfil
	return { rondas = 0, mejorTiempo = nil, comprados = {}, puestos = {} }
end

local function clave(jugador: Player): string
	return "j_" .. jugador.UserId
end

local function nuevaRonda(): Ronda
	return { inicio = os.clock(), muertes = 0, oro = 0, llego = false }
end

----------------------------------------------------------------------
-- Guardado
----------------------------------------------------------------------

local function cargar(jugador: Player)
	local stats = jugador:WaitForChild("leaderstats")
	if not almacen then
		return
	end
	for intento = 1, 3 do
		local ok, resultado = pcall(function()
			return almacen:GetAsync(clave(jugador))
		end)
		if ok then
			local d = if type(resultado) == "table" then resultado else {}
			-- Se suma por si ganó algo de oro mientras cargaba
			stats.Oro.Value += d.oro or 0
			perfilDe[jugador] = {
				rondas = d.rondas or 0,
				mejorTiempo = d.mejorTiempo,
				comprados = if type(d.comprados) == "table" then d.comprados else {},
				puestos = if type(d.puestos) == "table" then d.puestos else {},
			}
			cargado[jugador] = true
			for _, f in ipairs(alCargarFunciones) do
				task.spawn(f, jugador)
			end
			return
		end
		warn(string.format("[Jugadores] No se pudo cargar a %s (intento %d): %s", jugador.Name, intento, tostring(resultado)))
		if intento < 3 then
			task.wait(2)
		end
	end
	Util.aviso("No se pudo cargar tu progreso. Esta partida no se guardará.", 6, jugador)
end

local function guardar(jugador: Player)
	if not almacen or not cargado[jugador] then
		return
	end
	local stats = jugador:FindFirstChild("leaderstats")
	local perfil = perfilDe[jugador]
	if not stats or not perfil then
		return
	end
	local datos = {
		oro = stats.Oro.Value,
		rondas = perfil.rondas,
		mejorTiempo = perfil.mejorTiempo,
		comprados = perfil.comprados,
		puestos = perfil.puestos,
	}
	local ok, err = pcall(function()
		almacen:SetAsync(clave(jugador), datos)
	end)
	if not ok then
		warn("[Jugadores] No se pudo guardar a " .. jugador.Name .. ": " .. tostring(err))
	end
end

----------------------------------------------------------------------
-- Entrar / aparecer / salir
----------------------------------------------------------------------

local function alAparecer(jugador: Player, personaje: Model)
	local humanoide = personaje:WaitForChild("Humanoid") :: Humanoid
	humanoide.Died:Connect(function()
		local r = rondaDe[jugador]
		if r then
			r.muertes += 1
		end
	end)

	local destino = checkpointDe[jugador]
	if destino then
		personaje:WaitForChild("HumanoidRootPart")
		task.wait() -- deja que Roblox termine de colocarlo en el spawn
		personaje:PivotTo(destino)
	end
end

local function alEntrar(jugador: Player)
	perfilDe[jugador] = perfilVacio()
	rondaDe[jugador] = nuevaRonda()

	local stats = Instance.new("Folder")
	stats.Name = "leaderstats" -- este nombre exacto hace que salga en la lista de jugadores
	stats.Parent = jugador

	local oro = Instance.new("IntValue")
	oro.Name = "Oro"
	oro.Parent = stats

	local etapa = Instance.new("IntValue")
	etapa.Name = "Etapa"
	etapa.Parent = stats

	jugador.CharacterAdded:Connect(function(personaje)
		alAparecer(jugador, personaje)
	end)
	if jugador.Character then
		task.spawn(alAparecer, jugador, jugador.Character)
	end

	task.spawn(cargar, jugador)
end

local function alSalir(jugador: Player)
	guardar(jugador)
	checkpointDe[jugador] = nil
	perfilDe[jugador] = nil
	cargado[jugador] = nil
	rondaDe[jugador] = nil
end

function Jugadores.iniciar()
	Players.PlayerAdded:Connect(alEntrar)
	for _, jugador in ipairs(Players:GetPlayers()) do
		task.spawn(alEntrar, jugador)
	end
	Players.PlayerRemoving:Connect(alSalir)

	-- Si el servidor se apaga, guarda a todos antes de cerrar
	game:BindToClose(function()
		local pendientes = 0
		for _, jugador in ipairs(Players:GetPlayers()) do
			pendientes += 1
			task.spawn(function()
				guardar(jugador)
				pendientes -= 1
			end)
		end
		local limite = os.clock() + 25
		while pendientes > 0 and os.clock() < limite do
			task.wait(0.1)
		end
	end)

	-- Autoguardado por si el servidor se cae
	task.spawn(function()
		while true do
			task.wait(AUTOGUARDADO)
			for _, jugador in ipairs(Players:GetPlayers()) do
				task.spawn(guardar, jugador)
			end
		end
	end)
end

----------------------------------------------------------------------
-- Oro y checkpoints
----------------------------------------------------------------------

function Jugadores.darOro(jugador: Player, cantidad: number)
	local stats = jugador:FindFirstChild("leaderstats")
	if stats then
		stats.Oro.Value += cantidad
	end
	local r = rondaDe[jugador]
	if r then
		r.oro += cantidad
	end
end

-- Quita oro si alcanza; devuelve true si se pudo
function Jugadores.gastarOro(jugador: Player, cantidad: number): boolean
	local stats = jugador:FindFirstChild("leaderstats")
	if not stats or stats.Oro.Value < cantidad then
		return false
	end
	stats.Oro.Value -= cantidad
	return true
end

function Jugadores.oro(jugador: Player): number
	local stats = jugador:FindFirstChild("leaderstats")
	return if stats then stats.Oro.Value else 0
end

function Jugadores.perfil(jugador: Player): Perfil?
	return perfilDe[jugador]
end

-- ¿Se cargó bien su progreso? (si no, lo que haga no se guardará)
function Jugadores.estaCargado(jugador: Player): boolean
	return cargado[jugador] == true
end

-- Avisa a otros módulos cuando termina de cargar el progreso de un jugador
function Jugadores.alCargar(funcion: (Player) -> ())
	table.insert(alCargarFunciones, funcion)
end

-- Junta los cambios de unos segundos en un solo guardado: si alguien da muchos
-- clics seguidos en la tienda no se llena la cola del DataStore
local ESPERA_GUARDAR = 3
local guardadoPendiente: { [Player]: boolean } = {}

function Jugadores.guardarPronto(jugador: Player)
	if guardadoPendiente[jugador] then
		return
	end
	guardadoPendiente[jugador] = true
	task.delay(ESPERA_GUARDAR, function()
		guardadoPendiente[jugador] = nil
		if jugador.Parent then -- si ya salió, lo guardó la salida
			guardar(jugador)
		end
	end)
end

-- Guarda el checkpoint; devuelve true si era nuevo para ese jugador
function Jugadores.ponerCheckpoint(jugador: Player, cframe: CFrame, numero: number): boolean
	local stats = jugador:FindFirstChild("leaderstats")
	if not stats or stats.Etapa.Value >= numero then
		return false
	end
	stats.Etapa.Value = numero
	checkpointDe[jugador] = cframe
	return true
end

----------------------------------------------------------------------
-- Rondas
----------------------------------------------------------------------

-- El jugador llegó al tesoro: cierra su ronda y devuelve el resumen
function Jugadores.llegoAlTesoro(jugador: Player)
	local r = rondaDe[jugador]
	local perfil = perfilDe[jugador]
	if not r or not perfil or r.llego then
		return nil
	end
	r.llego = true
	local tiempo = os.clock() - r.inicio
	perfil.rondas += 1
	local record = perfil.mejorTiempo == nil or tiempo < perfil.mejorTiempo
	if record then
		perfil.mejorTiempo = tiempo
	end
	task.spawn(guardar, jugador)
	return {
		tiempo = tiempo,
		muertes = r.muertes,
		oro = r.oro,
		record = record,
		mejorTiempo = perfil.mejorTiempo,
		rondas = perfil.rondas,
	}
end

-- Resumen de quien NO llegó (nil si sí llegó)
function Jugadores.resumenSinLlegar(jugador: Player)
	local r = rondaDe[jugador]
	if not r or r.llego then
		return nil
	end
	return { muertes = r.muertes, oro = r.oro }
end

-- Pone dónde reaparece el jugador (nil = en la Entrada) y su etapa en 0.
-- La usa la carrera: al entrar al lobby, al salir a la pista y al volver.
function Jugadores.fijarInicio(jugador: Player, cframe: CFrame?)
	checkpointDe[jugador] = cframe
	local stats = jugador:FindFirstChild("leaderstats")
	if stats then
		stats.Etapa.Value = 0
	end
end

-- Ronda nueva: borra checkpoints y estadísticas y manda a todos a la entrada
-- (menos a los que están en la carrera: esos siguen en lo suyo)
function Jugadores.reiniciarRonda()
	for _, jugador in ipairs(Players:GetPlayers()) do
		if jugador:GetAttribute("EnCarrera") then
			continue
		end
		checkpointDe[jugador] = nil
		rondaDe[jugador] = nuevaRonda()
		local stats = jugador:FindFirstChild("leaderstats")
		if stats then
			stats.Etapa.Value = 0
		end
		task.spawn(function()
			jugador:LoadCharacter()
		end)
	end
end

return Jugadores

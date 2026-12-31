--[[
	Records: los 10 mejores tiempos de TODOS los jugadores (no solo de este
	servidor), en un tablero de piedra en la Entrada.

	Se guardan en un OrderedDataStore con la llave = UserId del jugador y el
	valor = su mejor tiempo en centésimas de segundo (entero: así lo pide
	OrderedDataStore). Menos es mejor, por eso se lee en orden ascendente.
	Todo va en pcall: si los DataStores fallan, el tablero dice "sin datos"
	y el juego sigue.
]]
local DataStoreService = game:GetService("DataStoreService")
local UserService = game:GetService("UserService")
local Util = require(script.Parent.Util)

local Records = {}

local CUANTOS = 10
local REFRESCO = 60 -- segundos entre lecturas del top (para no gastar el límite de peticiones)

local almacen: OrderedDataStore? = nil
do
	local ok, resultado = pcall(function()
		return DataStoreService:GetOrderedDataStore("TemploMaya_MejoresTiempos_v1")
	end)
	if ok then
		almacen = resultado
	else
		warn("[Records] Sin OrderedDataStore: " .. tostring(resultado))
	end
end

type Fila = { nombre: string, tiempo: number }
local top: { Fila } = {}
local leido = false
local ultimaLectura = -math.huge
local nombres: { [number]: string } = {}
local alCambiar = Instance.new("BindableEvent")

-- Guarda el tiempo si es mejor que el que ya tenía ese jugador
function Records.registrar(jugador: Player, tiempo: number?)
	if not almacen or type(tiempo) ~= "number" or tiempo <= 0 then
		return
	end
	local centesimas = math.floor(tiempo * 100 + 0.5)
	local mejoro = false
	local ok, err = pcall(function()
		(almacen :: OrderedDataStore):UpdateAsync(tostring(jugador.UserId), function(anterior)
			if type(anterior) == "number" and anterior <= centesimas then
				return nil -- no mejoró: no se escribe nada
			end
			mejoro = true
			return centesimas
		end)
	end)
	if not ok then
		warn("[Records] No se pudo guardar el tiempo de " .. jugador.Name .. ": " .. tostring(err))
	elseif mejoro then
		nombres[jugador.UserId] = jugador.DisplayName
		ultimaLectura = -math.huge -- que se vuelva a leer el top
		task.spawn(Records.actualizar)
	end
end

local function buscarNombres(ids: { number })
	local faltan = {}
	for _, id in ipairs(ids) do
		if not nombres[id] then
			table.insert(faltan, id)
		end
	end
	if #faltan == 0 then
		return
	end
	local ok, infos = pcall(function()
		return UserService:GetUserInfosByUserIdsAsync(faltan)
	end)
	if ok then
		for _, info in ipairs(infos) do
			nombres[info.Id] = info.DisplayName
		end
	end
end

-- Lee el top del DataStore (si ya pasó el tiempo de refresco)
function Records.actualizar()
	if not almacen or os.clock() - ultimaLectura < REFRESCO then
		return
	end
	ultimaLectura = os.clock()
	local ok, pagina = pcall(function()
		return (almacen :: OrderedDataStore):GetSortedAsync(true, CUANTOS, 1):GetCurrentPage()
	end)
	if not ok then
		warn("[Records] No se pudo leer el top: " .. tostring(pagina))
		return
	end
	local ids = {}
	for _, e in ipairs(pagina) do
		table.insert(ids, tonumber(e.key) or 0)
	end
	buscarNombres(ids)
	local nuevo = {}
	for i, e in ipairs(pagina) do
		table.insert(nuevo, { nombre = nombres[ids[i]] or ("Jugador " .. e.key), tiempo = e.value / 100 })
	end
	top = nuevo
	leido = true
	alCambiar:Fire()
end

-- Tablero de piedra con el top. cframe = centro del tablero, mirando hacia -Z local.
function Records.tablero(padre: Instance, cframe: CFrame)
	local C = Util.COLOR
	local piedra = Util.pieza(padre, "TableroRecords", Vector3.new(8, 6, 0.4), cframe, Color3.fromRGB(40, 30, 22), Enum.Material.Slate)
	local marco = Util.pieza(padre, "MarcoRecords", Vector3.new(8.6, 6.6, 0.3), cframe * CFrame.new(0, 0, 0.15), C.PIEDRA:Lerp(C.GLIFO, 0.25), Enum.Material.Sandstone)
	marco.CanCollide = false

	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.PixelsPerStud = 60
	gui.LightInfluence = 0 -- que se lea igual aunque esté oscuro
	gui.Parent = piedra

	local titulo = Instance.new("TextLabel")
	titulo.Size = UDim2.fromScale(0.9, 0.16)
	titulo.Position = UDim2.fromScale(0.05, 0.03)
	titulo.BackgroundTransparency = 1
	titulo.Font = Enum.Font.Fantasy
	titulo.TextScaled = true
	titulo.TextColor3 = C.GLIFO
	titulo.TextStrokeColor3 = C.CONTORNO
	titulo.TextStrokeTransparency = 0
	titulo.Text = "Mejores tiempos"
	titulo.Parent = gui

	local lista = Instance.new("Frame")
	lista.Size = UDim2.fromScale(0.86, 0.76)
	lista.Position = UDim2.fromScale(0.07, 0.21)
	lista.BackgroundTransparency = 1
	lista.Parent = gui
	local orden = Instance.new("UIListLayout")
	orden.Parent = lista

	local filas: { TextLabel } = {}
	for i = 1, CUANTOS do
		local fila = Instance.new("TextLabel")
		fila.LayoutOrder = i
		fila.Size = UDim2.fromScale(1, 1 / CUANTOS)
		fila.BackgroundTransparency = 1
		fila.Font = Enum.Font.GothamBold
		fila.TextScaled = true
		fila.TextXAlignment = Enum.TextXAlignment.Left
		fila.TextColor3 = if i == 1 then Color3.fromRGB(255, 220, 110) else Color3.fromRGB(245, 235, 215)
		fila.TextStrokeColor3 = Color3.new(0, 0, 0)
		fila.TextStrokeTransparency = 0.4
		fila.Text = ""
		fila.Parent = lista
		filas[i] = fila
	end

	local function pintar()
		if not piedra.Parent then
			return
		end
		-- Con pocos récords las filas son más altas (letra más grande)
		local alto = 1 / math.max(#top, 5)
		for _, fila in ipairs(filas) do
			fila.Size = UDim2.fromScale(1, alto)
		end
		for i, fila in ipairs(filas) do
			local f = top[i]
			if f then
				fila.Text = string.format("%d. %s  —  %s", i, f.nombre, Util.formatoTiempo(f.tiempo))
			elseif i == 1 then
				fila.Text = if leido then "Nadie ha encontrado el tesoro todavía" else "Sin datos por ahora"
			else
				fila.Text = ""
			end
		end
	end
	pintar()
	local conexion = alCambiar.Event:Connect(pintar)
	piedra.Destroying:Connect(function()
		conexion:Disconnect()
	end)
	task.spawn(Records.actualizar)
end

-- Relee el top de vez en cuando (por si alguien en OTRO servidor hizo récord)
task.spawn(function()
	while true do
		task.wait(REFRESCO)
		Records.actualizar()
	end
end)

return Records

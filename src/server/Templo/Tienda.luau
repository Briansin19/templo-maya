--[[
	Tienda: catálogo de cosméticos que se compran con oro.

	Todo lo importante pasa en el SERVIDOR: el cliente solo pide
	"comprar X" o "ponerme X", y aquí se revisa que tenga el oro,
	que el objeto exista, etc. Así nadie puede hacer trampa desde su PC.

	Remotos (en ReplicatedStorage/Remotos):
	  AbrirTienda   (RemoteEvent)    servidor -> cliente: abre el menú con el estado
	  TiendaAccion  (RemoteFunction) cliente -> servidor: "estado" | "comprar" | "poner" | "quitar"
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Util = require(script.Parent.Util)
local Jugadores = require(script.Parent.Jugadores)
local Sonidos = require(script.Parent.Sonidos)

local Tienda = {}

Tienda.CATALOGO = {
	{ id = "antorcha", nombre = "Antorcha en la mano", descripcion = "Alumbra tu camino por el templo", precio = 150 },
	{ id = "estela", nombre = "Estela dorada", descripcion = "Dejas un rastro de oro al correr", precio = 300 },
	{ id = "sombrero", nombre = "Sombrero de explorador", descripcion = "Para arqueólogos de verdad", precio = 500 },
}

local porId = {}
for _, item in ipairs(Tienda.CATALOGO) do
	porId[item.id] = item
end

local PREFIJO = "Cosmetico_"

----------------------------------------------------------------------
-- Cómo se ve cada cosmético
----------------------------------------------------------------------

local function sinFisica(p: BasePart)
	p.Anchored = false
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
end

-- Une dos piezas con un desfase fijo. Se usa Weld y no WeldConstraint porque
-- la WeldConstraint guarda dónde están las piezas cuando se activa, y para
-- entonces la Tool o el Accessory ya movió solo el Handle (lo demás quedaba atrás).
local function soldar(base: BasePart, pieza: BasePart, desfase: CFrame)
	local union = Instance.new("Weld")
	union.Part0 = base
	union.Part1 = pieza
	union.C0 = desfase
	union.Parent = pieza
end

-- Modelos hechos a mano en ServerStorage/Modelos (viven en el lugar, no en git).
-- Si no están o vienen mal armados, cada cosmético usa sus piezas simples.
local function clonarModelo(nombre: string): Model?
	local carpeta = ServerStorage:FindFirstChild("Modelos")
	local modelo = carpeta and carpeta:FindFirstChild(nombre)
	if not modelo or not modelo:IsA("Model") or not modelo.PrimaryPart then
		return nil
	end
	local copia = modelo:Clone()
	for _, d in ipairs(copia:GetDescendants()) do
		if d:IsA("BasePart") then
			sinFisica(d)
		elseif d:IsA("WeldConstraint") and d.Part0 and d.Part1 then
			-- Se cambia por un Weld con el desfase de ahora (ver soldar)
			soldar(d.Part0, d.Part1, d.Part0.CFrame:ToObjectSpace(d.Part1.CFrame))
			d:Destroy()
		end
	end
	return copia
end

-- Pasa las piezas del modelo a otro contenedor (Tool / Accessory).
local function moverPiezas(modelo: Model, destino: Instance)
	for _, hijo in ipairs(modelo:GetChildren()) do
		hijo.Parent = destino
	end
	modelo:Destroy()
end

-- Antorcha: es una Tool, así el jugador la saca y la guarda con la tecla 1
-- (o tocándola en el celular) y el brazo se levanta solo.
-- El Handle siempre tiene la antorcha a lo largo de su eje +Y (punta arriba),
-- un Attachment "Agarre" (donde la toma la mano) y uno "Punta" (la llama).
-- AGARRE_GIRO es cómo queda girada respecto a la mano: si sale chueca, ajústalo.
-- Con el brazo al frente, el +Y del agarre de la mano apunta arriba: sin giro
-- la antorcha queda vertical; el ángulo en X la inclina hacia adelante.
-- (la pose del brazo ya la inclina ~8°, así que 7° aquí dan ~15° en total)
local AGARRE_GIRO = CFrame.Angles(math.rad(7), 0, 0)

local function antorchaSimple(): BasePart
	local mango = Instance.new("Part")
	mango.Size = Vector3.new(0.3, 2.2, 0.3)
	mango.Color = Util.COLOR.MADERA
	mango.Material = Enum.Material.Wood
	sinFisica(mango)

	local cabeza = Instance.new("Part")
	cabeza.Name = "Cabeza"
	cabeza.Size = Vector3.new(0.45, 0.5, 0.45)
	cabeza.Color = Color3.fromRGB(40, 25, 15)
	cabeza.Material = Enum.Material.Slate
	sinFisica(cabeza)
	cabeza.Parent = mango
	soldar(mango, cabeza, CFrame.new(0, 1.2, 0))

	local punta = Instance.new("Attachment")
	punta.Name = "Punta"
	punta.Position = Vector3.new(0, 1.45, 0)
	punta.Parent = mango
	local agarre = Instance.new("Attachment")
	agarre.Name = "Agarre"
	agarre.Position = Vector3.new(0, -0.6, 0)
	agarre.Parent = mango
	return mango
end

local function crearAntorcha(jugador: Player)
	local herramienta = Instance.new("Tool")
	herramienta.Name = "Antorcha" -- este nombre sale en la barra de abajo
	herramienta:SetAttribute("Cosmetico", true)
	herramienta.ToolTip = "Antorcha"
	herramienta.CanBeDropped = false
	herramienta.RequiresHandle = true

	local mango: BasePart
	local modelo = clonarModelo("Antorcha")
	if modelo and modelo.PrimaryPart:FindFirstChild("Punta") and modelo.PrimaryPart:FindFirstChild("Agarre") then
		mango = modelo.PrimaryPart
		moverPiezas(modelo, herramienta)
	else
		if modelo then
			warn("[Tienda] Modelos/Antorcha no tiene Attachments Punta y Agarre; uso la antorcha simple")
			modelo:Destroy()
		end
		mango = antorchaSimple()
	end
	mango.Name = "Handle"
	mango.Parent = herramienta

	local agarre = mango:FindFirstChild("Agarre") :: Attachment
	local punta = mango:FindFirstChild("Punta") :: Attachment
	herramienta.Grip = CFrame.new(agarre.Position) * AGARRE_GIRO

	-- Fire y luz en el Attachment de la punta: la llama sale hacia su +Y (arriba)
	local fuego = Instance.new("Fire")
	fuego.Size = 2
	fuego.Heat = 6
	fuego.Parent = punta
	local luz = Instance.new("PointLight")
	luz.Color = Color3.fromRGB(255, 170, 80)
	luz.Range = 14
	luz.Brightness = 1.6
	luz.Shadows = true
	luz.Parent = punta

	herramienta.Parent = jugador:FindFirstChildOfClass("Backpack")
end

local function crearEstela(personaje: Model)
	local raiz = personaje:FindFirstChild("HumanoidRootPart")
	if not raiz then
		return
	end
	local a0 = Instance.new("Attachment")
	a0.Name = PREFIJO .. "estela_arriba"
	a0.Position = Vector3.new(0, 0.8, 0)
	a0.Parent = raiz
	local a1 = Instance.new("Attachment")
	a1.Name = PREFIJO .. "estela_abajo"
	a1.Position = Vector3.new(0, -0.8, 0)
	a1.Parent = raiz

	local estela = Instance.new("Trail")
	estela.Name = PREFIJO .. "estela"
	estela.Attachment0 = a0
	estela.Attachment1 = a1
	estela.Lifetime = 0.5
	estela.MinLength = 0.1
	estela.LightEmission = 0.6
	estela.Color = ColorSequence.new(Color3.fromRGB(255, 220, 120), Util.COLOR.GLIFO)
	estela.Transparency = NumberSequence.new(0.2, 1)
	estela.Parent = raiz
end

-- Sombrero: un Accessory que se pega solo al HatAttachment de la cabeza
-- (que está en la coronilla). BAJAR_SOMBRERO lo hunde un poco para que el ala
-- quede a la altura de la frente y no flote: si queda alto o bajo, ajústalo.
local BAJAR_SOMBRERO = 0.3

-- Versión simple con cilindros. Los cilindros de Roblox van acostados en X,
-- así que en el ala "arriba" es +X: el HatAttachment gira para que su +Y sea ese +X.
local function sombreroSimple(): BasePart
	local ala = Instance.new("Part")
	ala.Shape = Enum.PartType.Cylinder
	ala.Size = Vector3.new(0.15, 2.6, 2.6)
	ala.Color = Color3.fromRGB(165, 125, 70)
	ala.Material = Enum.Material.Fabric
	sinFisica(ala)

	local function pieza(nombre: string, alto: number, ancho: number, color: Color3, subir: number)
		local p = Instance.new("Part")
		p.Name = nombre
		p.Shape = Enum.PartType.Cylinder
		p.Size = Vector3.new(alto, ancho, ancho)
		p.Color = color
		p.Material = Enum.Material.Fabric
		sinFisica(p)
		p.Parent = ala
		soldar(ala, p, CFrame.new(subir, 0, 0))
	end
	-- copa: de la base del ala hacia arriba (+X); cinta: justo arriba del ala
	pieza("Copa", 0.8, 1.5, Color3.fromRGB(150, 110, 60), 0.4)
	pieza("Cinta", 0.18, 1.55, Color3.fromRGB(60, 35, 20), 0.15)

	local anclaje = Instance.new("Attachment")
	anclaje.Name = "HatAttachment"
	anclaje.CFrame = CFrame.Angles(0, 0, math.rad(-90)) -- su +Y = +X del ala
	anclaje.Parent = ala
	return ala
end

local function crearSombrero(personaje: Model)
	local humanoide = personaje:FindFirstChildOfClass("Humanoid")
	if not humanoide then
		return
	end
	local accesorio = Instance.new("Accessory")
	accesorio.Name = PREFIJO .. "sombrero"
	accesorio.AccessoryType = Enum.AccessoryType.Hat

	local handle: BasePart
	local modelo = clonarModelo("Sombrero")
	if modelo then
		handle = modelo.PrimaryPart
		if not handle:FindFirstChild("HatAttachment") then
			-- Sin attachment: se apoya en la base de la pieza, mirando igual que ella
			local anclaje = Instance.new("Attachment")
			anclaje.Name = "HatAttachment"
			anclaje.Position = Vector3.new(0, -handle.Size.Y / 2, 0)
			anclaje.Parent = handle
		end
		moverPiezas(modelo, accesorio)
	else
		handle = sombreroSimple()
	end
	handle.Name = "Handle"
	handle.Parent = accesorio

	-- Subir el attachment (en el +Y del attachment = arriba) baja el sombrero
	local anclaje = handle:FindFirstChild("HatAttachment") :: Attachment
	anclaje.CFrame = anclaje.CFrame * CFrame.new(0, BAJAR_SOMBRERO, 0)

	humanoide:AddAccessory(accesorio)
end

-- Mientras el sombrero está puesto, los otros sombreros del avatar se esconden
-- para que no se encimen. Se guarda la transparencia original para regresarla.
local ATRIB_TRANSP = "TranspAntesDelSombrero"
local vigilaSombreros: { [Player]: RBXScriptConnection } = {}

local function esSombreroAjeno(a: Instance): boolean
	if not a:IsA("Accessory") or a.Name:sub(1, #PREFIJO) == PREFIJO then
		return false
	end
	if a.AccessoryType == Enum.AccessoryType.Hat then
		return true
	end
	-- Sombreros viejos sin tipo: se reconocen por pegarse al HatAttachment
	local h = a:FindFirstChild("Handle")
	return a.AccessoryType == Enum.AccessoryType.Unknown and h ~= nil and h:FindFirstChild("HatAttachment") ~= nil
end

local function esconderSombrero(a: Instance, esconder: boolean)
	for _, p in ipairs(a:GetDescendants()) do
		if p:IsA("BasePart") then
			local antes = p:GetAttribute(ATRIB_TRANSP)
			if esconder and antes == nil then
				p:SetAttribute(ATRIB_TRANSP, p.Transparency)
				p.Transparency = 1
			elseif not esconder and antes ~= nil then
				p.Transparency = antes
				p:SetAttribute(ATRIB_TRANSP, nil)
			end
		end
	end
end

local function esconderSombreros(jugador: Player, personaje: Model?, esconder: boolean)
	if vigilaSombreros[jugador] then
		vigilaSombreros[jugador]:Disconnect()
		vigilaSombreros[jugador] = nil
	end
	if not personaje then
		return
	end
	for _, a in ipairs(personaje:GetChildren()) do
		if esSombreroAjeno(a) then
			esconderSombrero(a, esconder)
		end
	end
	if esconder then
		-- El avatar puede terminar de cargar sus accesorios después
		vigilaSombreros[jugador] = personaje.ChildAdded:Connect(function(a)
			task.defer(function()
				if esSombreroAjeno(a) then
					esconderSombrero(a, true)
				end
			end)
		end)
	end
end

----------------------------------------------------------------------
-- Poner / quitar en el personaje
----------------------------------------------------------------------

local function lugaresDe(jugador: Player): { Instance }
	return { jugador.Character, jugador:FindFirstChildOfClass("Backpack") } :: any
end

-- La antorcha que ya trae (en la mano o en la mochila), si hay
local function antorchaActual(jugador: Player): Tool?
	for _, lugar in ipairs(lugaresDe(jugador)) do
		for _, t in ipairs(lugar:GetChildren()) do
			if t:IsA("Tool") and t:GetAttribute("Cosmetico") then
				return t
			end
		end
	end
	return nil
end

-- Quita todos los cosméticos menos `conservar` (y lo que tenga dentro)
local function quitarTodo(jugador: Player, conservar: Instance?)
	for _, lugar in ipairs(lugaresDe(jugador)) do
		for _, d in ipairs(lugar:GetDescendants()) do
			local esCosmetico = d:GetAttribute("Cosmetico") or d.Name:sub(1, #PREFIJO) == PREFIJO
			if esCosmetico and not (conservar and (d == conservar or d:IsDescendantOf(conservar))) then
				d:Destroy()
			end
		end
	end
end

local function aplicar(jugador: Player)
	local personaje = jugador.Character
	local perfil = Jugadores.perfil(jugador)
	if not personaje or not perfil then
		return
	end
	-- Si la antorcha sigue puesta y ya la trae, no se toca: así no se le
	-- guarda de la mano cuando cambia otro cosmético
	local antorcha = if perfil.puestos.antorcha then antorchaActual(jugador) else nil
	quitarTodo(jugador, antorcha)
	esconderSombreros(jugador, personaje, perfil.puestos.sombrero == true)
	if perfil.puestos.antorcha and not antorcha then
		crearAntorcha(jugador)
	end
	if perfil.puestos.estela then
		crearEstela(personaje)
	end
	if perfil.puestos.sombrero then
		crearSombrero(personaje)
	end
end

----------------------------------------------------------------------
-- Estado y acciones (lo que pide el cliente)
----------------------------------------------------------------------

local function estadoPara(jugador: Player, ok: boolean, mensaje: string)
	local perfil = Jugadores.perfil(jugador)
	local items = {}
	for _, item in ipairs(Tienda.CATALOGO) do
		table.insert(items, {
			id = item.id,
			nombre = item.nombre,
			descripcion = item.descripcion,
			precio = item.precio,
			comprado = perfil ~= nil and perfil.comprados[item.id] == true,
			puesto = perfil ~= nil and perfil.puestos[item.id] == true,
		})
	end
	return { ok = ok, mensaje = mensaje, oro = Jugadores.oro(jugador), items = items }
end

local function accion(jugador: Player, que: any, id: any)
	-- Nunca confiar en lo que manda el cliente: revisar tipos y que exista
	if type(que) ~= "string" then
		return estadoPara(jugador, false, "")
	end
	if que == "estado" then
		return estadoPara(jugador, true, "")
	end

	local item = if type(id) == "string" then porId[id] else nil
	local perfil = Jugadores.perfil(jugador)
	if not item or not perfil then
		return estadoPara(jugador, false, "Ese objeto no existe")
	end

	if que == "comprar" then
		if perfil.comprados[item.id] then
			return estadoPara(jugador, false, "Ya lo tienes")
		end
		if not Jugadores.gastarOro(jugador, item.precio) then
			return estadoPara(jugador, false, "Te falta oro")
		end
		perfil.comprados[item.id] = true
		perfil.puestos[item.id] = true -- recién comprado, se pone solo
		aplicar(jugador)
		Jugadores.guardarPronto(jugador)
		local personaje = jugador.Character
		local raiz = personaje and personaje:FindFirstChild("HumanoidRootPart")
		if raiz then
			Sonidos.en(raiz :: BasePart, "monedas", 20)
		end
		local aviso = if Jugadores.estaCargado(jugador) then "¡Compraste " .. item.nombre .. "!" else "Comprado (pero tu progreso no se está guardando)"
		return estadoPara(jugador, true, aviso)
	elseif que == "poner" or que == "quitar" then
		if not perfil.comprados[item.id] then
			return estadoPara(jugador, false, "Primero tienes que comprarlo")
		end
		perfil.puestos[item.id] = (que == "poner")
		aplicar(jugador)
		Jugadores.guardarPronto(jugador)
		return estadoPara(jugador, true, "")
	end
	return estadoPara(jugador, false, "")
end

----------------------------------------------------------------------
-- Inicio
----------------------------------------------------------------------

local abrirEvento: RemoteEvent

function Tienda.iniciar()
	local remotos = ReplicatedStorage:FindFirstChild("Remotos") or Instance.new("Folder")
	remotos.Name = "Remotos"
	remotos.Parent = ReplicatedStorage

	abrirEvento = Instance.new("RemoteEvent")
	abrirEvento.Name = "AbrirTienda"
	abrirEvento.Parent = remotos

	local funcion = Instance.new("RemoteFunction")
	funcion.Name = "TiendaAccion"
	funcion.OnServerInvoke = accion
	funcion.Parent = remotos

	-- Ponerle sus cosméticos cada vez que aparece, y cuando termina de cargar
	local function conectar(jugador: Player)
		jugador.CharacterAdded:Connect(function(personaje)
			personaje:WaitForChild("HumanoidRootPart")
			personaje:WaitForChild("Head")
			jugador:WaitForChild("Backpack")
			task.wait() -- deja que Roblox termine de armar el personaje y la mochila
			aplicar(jugador)
		end)
	end
	Players.PlayerAdded:Connect(conectar)
	Players.PlayerRemoving:Connect(function(jugador)
		esconderSombreros(jugador, nil, false) -- solo suelta la conexión
	end)
	for _, jugador in ipairs(Players:GetPlayers()) do
		conectar(jugador)
	end
	Jugadores.alCargar(aplicar)
end

-- La llama el puesto del comerciante (en la Entrada)
function Tienda.abrirPara(jugador: Player)
	if abrirEvento then
		abrirEvento:FireClient(jugador, estadoPara(jugador, true, ""))
	end
end

return Tienda

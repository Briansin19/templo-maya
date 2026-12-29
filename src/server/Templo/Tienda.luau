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

-- Antorcha: es una Tool, así el jugador la saca y la guarda con la tecla 1
-- (o tocándola en el celular) y el brazo se levanta solo.
-- Si sale chueca en la mano, ajusta AGARRE.
local AGARRE = CFrame.new(0, 0, 0.5) * CFrame.Angles(math.rad(90), 0, 0)

local function crearAntorcha(jugador: Player)
	local herramienta = Instance.new("Tool")
	herramienta.Name = "Antorcha" -- este nombre sale en la barra de abajo
	herramienta:SetAttribute("Cosmetico", true)
	herramienta.ToolTip = "Antorcha"
	herramienta.CanBeDropped = false
	herramienta.RequiresHandle = true
	herramienta.Grip = AGARRE

	local mango = Instance.new("Part")
	mango.Name = "Handle"
	mango.Size = Vector3.new(0.3, 2.2, 0.3)
	mango.Color = Util.COLOR.MADERA
	mango.Material = Enum.Material.Wood
	sinFisica(mango)
	mango.Parent = herramienta

	local cabeza = Instance.new("Part")
	cabeza.Name = "Cabeza"
	cabeza.Size = Vector3.new(0.45, 0.5, 0.45)
	cabeza.Color = Color3.fromRGB(40, 25, 15)
	cabeza.Material = Enum.Material.Slate
	cabeza.CFrame = mango.CFrame * CFrame.new(0, 1.2, 0)
	sinFisica(cabeza)
	cabeza.Parent = herramienta
	local union = Instance.new("WeldConstraint")
	union.Part0 = mango
	union.Part1 = cabeza
	union.Parent = cabeza

	local fuego = Instance.new("Fire")
	fuego.Size = 2
	fuego.Heat = 6
	fuego.Parent = cabeza
	local luz = Instance.new("PointLight")
	luz.Color = Color3.fromRGB(255, 170, 80)
	luz.Range = 14
	luz.Brightness = 1.6
	luz.Shadows = true
	luz.Parent = cabeza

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

-- Sombrero: un Accessory que se pega solo al HatAttachment de la cabeza.
-- Los cilindros de Roblox van acostados en X, por eso el giro de 90°.
local function crearSombrero(personaje: Model)
	local humanoide = personaje:FindFirstChildOfClass("Humanoid")
	if not humanoide then
		return
	end
	local accesorio = Instance.new("Accessory")
	accesorio.Name = PREFIJO .. "sombrero"

	local ala = Instance.new("Part")
	ala.Name = "Handle"
	ala.Shape = Enum.PartType.Cylinder
	ala.Size = Vector3.new(0.15, 2.6, 2.6)
	ala.Color = Color3.fromRGB(165, 125, 70)
	ala.Material = Enum.Material.Fabric
	ala.CFrame = CFrame.new()
	sinFisica(ala)
	ala.Parent = accesorio

	-- La copa va "arriba", que para el ala (acostada en X) es +X
	local copa = Instance.new("Part")
	copa.Name = "Copa"
	copa.Shape = Enum.PartType.Cylinder
	copa.Size = Vector3.new(0.8, 1.5, 1.5)
	copa.Color = Color3.fromRGB(150, 110, 60)
	copa.Material = Enum.Material.Fabric
	copa.CFrame = ala.CFrame * CFrame.new(0.45, 0, 0)
	sinFisica(copa)
	copa.Parent = accesorio
	local cinta = Instance.new("Part")
	cinta.Name = "Cinta"
	cinta.Shape = Enum.PartType.Cylinder
	cinta.Size = Vector3.new(0.18, 1.55, 1.55)
	cinta.Color = Color3.fromRGB(60, 35, 20)
	cinta.Material = Enum.Material.Fabric
	cinta.CFrame = ala.CFrame * CFrame.new(0.15, 0, 0)
	sinFisica(cinta)
	cinta.Parent = accesorio
	for _, p in ipairs({ copa, cinta }) do
		local union = Instance.new("WeldConstraint")
		union.Part0 = ala
		union.Part1 = p
		union.Parent = p
	end

	-- El ala queda 0.2 arriba del punto del sombrero y con su eje X hacia arriba
	local anclaje = Instance.new("Attachment")
	anclaje.Name = "HatAttachment"
	anclaje.CFrame = CFrame.new(-0.2, 0, 0) * CFrame.Angles(0, 0, math.rad(-90))
	anclaje.Parent = ala

	humanoide:AddAccessory(accesorio)
end

----------------------------------------------------------------------
-- Poner / quitar en el personaje
----------------------------------------------------------------------

local function quitarTodo(jugador: Player)
	local lugares = { jugador.Character, jugador:FindFirstChildOfClass("Backpack") }
	for _, lugar in ipairs(lugares) do
		if lugar then
			for _, d in ipairs(lugar:GetDescendants()) do
				if d:GetAttribute("Cosmetico") or d.Name:sub(1, #PREFIJO) == PREFIJO then
					d:Destroy()
				end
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
	quitarTodo(jugador)
	if perfil.puestos.antorcha then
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

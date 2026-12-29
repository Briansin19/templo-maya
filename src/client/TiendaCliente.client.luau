--[[
	TiendaCliente — LocalScript (corre en la PC/celular de cada jugador)
	Va en: StarterPlayer > StarterPlayerScripts

	Solo dibuja el menú y le pide cosas al servidor.
	El servidor decide si alcanza el oro, si ya lo tienes, etc.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local jugador = Players.LocalPlayer
local remotos = ReplicatedStorage:WaitForChild("Remotos")
local abrirEvento = remotos:WaitForChild("AbrirTienda") :: RemoteEvent
local accionRemota = remotos:WaitForChild("TiendaAccion") :: RemoteFunction

local ORO = Color3.fromRGB(230, 160, 50)
local TEXTO = Color3.fromRGB(255, 215, 120)
local FONDO = Color3.fromRGB(30, 22, 15)
local FILA = Color3.fromRGB(48, 36, 25)
local GRIS = Color3.fromRGB(90, 80, 70)
local VERDE = Color3.fromRGB(70, 130, 80)

----------------------------------------------------------------------
-- Armar la ventana (una sola vez)
----------------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "Tienda"
gui.ResetOnSpawn = false
gui.Enabled = false
gui.DisplayOrder = 10

local function esquinas(obj: GuiObject, radio: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radio)
	c.Parent = obj
end

local ventana = Instance.new("Frame")
ventana.AnchorPoint = Vector2.new(0.5, 0.5)
ventana.Position = UDim2.fromScale(0.5, 0.5)
ventana.Size = UDim2.fromScale(0.6, 0.7)
ventana.BackgroundColor3 = FONDO
ventana.BackgroundTransparency = 0.05
ventana.Parent = gui
esquinas(ventana, 12)
local limite = Instance.new("UISizeConstraint")
limite.MaxSize = Vector2.new(560, 440)
limite.Parent = ventana
local borde = Instance.new("UIStroke")
borde.Color = ORO
borde.Thickness = 3
borde.Parent = ventana

local titulo = Instance.new("TextLabel")
titulo.Size = UDim2.fromScale(0.7, 0.12)
titulo.Position = UDim2.fromScale(0.05, 0.03)
titulo.BackgroundTransparency = 1
titulo.Font = Enum.Font.Fantasy
titulo.TextScaled = true
titulo.TextXAlignment = Enum.TextXAlignment.Left
titulo.TextColor3 = ORO
titulo.Text = "Comerciante"
titulo.Parent = ventana

local cerrar = Instance.new("TextButton")
cerrar.AnchorPoint = Vector2.new(1, 0)
cerrar.Size = UDim2.fromScale(0.1, 0.1)
cerrar.Position = UDim2.fromScale(0.96, 0.03)
cerrar.BackgroundColor3 = FILA
cerrar.Font = Enum.Font.GothamBold
cerrar.TextScaled = true
cerrar.TextColor3 = TEXTO
cerrar.Text = "X"
cerrar.Parent = ventana
esquinas(cerrar, 8)
local cuadrado = Instance.new("UIAspectRatioConstraint")
cuadrado.Parent = cerrar

local oroTexto = Instance.new("TextLabel")
oroTexto.Size = UDim2.fromScale(0.9, 0.07)
oroTexto.Position = UDim2.fromScale(0.05, 0.16)
oroTexto.BackgroundTransparency = 1
oroTexto.Font = Enum.Font.GothamMedium
oroTexto.TextScaled = true
oroTexto.TextXAlignment = Enum.TextXAlignment.Left
oroTexto.TextColor3 = TEXTO
oroTexto.Parent = ventana

-- Lista con scroll: caben 3 filas a la vista y las demás se ven deslizando
local lista = Instance.new("ScrollingFrame")
lista.Size = UDim2.fromScale(0.9, 0.62)
lista.Position = UDim2.fromScale(0.05, 0.25)
lista.BackgroundTransparency = 1
lista.BorderSizePixel = 0
lista.CanvasSize = UDim2.new()
lista.AutomaticCanvasSize = Enum.AutomaticSize.Y
lista.ScrollingDirection = Enum.ScrollingDirection.Y
lista.ScrollBarThickness = 6
lista.ScrollBarImageColor3 = ORO
lista.Parent = ventana
local orden = Instance.new("UIListLayout")
orden.Padding = UDim.new(0, 6)
orden.SortOrder = Enum.SortOrder.LayoutOrder
orden.Parent = lista

local mensaje = Instance.new("TextLabel")
mensaje.Size = UDim2.fromScale(0.9, 0.07)
mensaje.Position = UDim2.fromScale(0.05, 0.9)
mensaje.BackgroundTransparency = 1
mensaje.Font = Enum.Font.GothamMedium
mensaje.TextScaled = true
mensaje.TextColor3 = TEXTO
mensaje.Text = ""
mensaje.Parent = ventana

gui.Parent = jugador:WaitForChild("PlayerGui")

----------------------------------------------------------------------
-- Dibujar el catálogo según lo que mande el servidor
----------------------------------------------------------------------

local ocupado = false
local dibujar: (any) -> ()

-- Caben unas 3 filas a la vista; el resto se ve con scroll
local function altoFila(): number
	return math.max(56, math.floor(lista.AbsoluteSize.Y * 0.3))
end

local function ajustarFilas()
	for _, fila in ipairs(lista:GetChildren()) do
		if fila:IsA("Frame") then
			fila.Size = UDim2.new(1, -10, 0, altoFila())
		end
	end
end
-- Al abrir por primera vez (o cambiar el tamaño de la pantalla) el alto de la
-- lista se calcula un momento después: entonces se reajustan las filas
lista:GetPropertyChangedSignal("AbsoluteSize"):Connect(ajustarFilas)

local function pedir(que: string, id: string)
	if ocupado then
		return
	end
	ocupado = true
	local ok, estado = pcall(function()
		return accionRemota:InvokeServer(que, id)
	end)
	ocupado = false
	if ok and estado then
		dibujar(estado)
	else
		mensaje.Text = "No se pudo conectar, intenta otra vez"
	end
end

dibujar = function(estado)
	oroTexto.Text = "Tu oro: " .. tostring(estado.oro)
	mensaje.Text = estado.mensaje or ""
	mensaje.TextColor3 = if estado.ok then TEXTO else Color3.fromRGB(255, 120, 100)

	-- Al rearmar la lista el scroll se iría arriba: se guarda y se regresa
	-- (si no, el siguiente clic caería en otro objeto)
	local scroll = lista.CanvasPosition
	for _, hijo in ipairs(lista:GetChildren()) do
		if hijo:IsA("Frame") then
			hijo:Destroy()
		end
	end
	task.defer(function()
		lista.CanvasPosition = scroll
	end)

	for i, item in ipairs(estado.items) do
		local fila = Instance.new("Frame")
		fila.LayoutOrder = i
		-- Ancho = el de la lista (menos la barra de scroll); alto en pixeles (dentro
		-- de un ScrollingFrame la escala no sirve). ajustarFilas lo pone bien.
		fila.Size = UDim2.new(1, -10, 0, altoFila())
		fila.BackgroundColor3 = FILA
		fila.Parent = lista
		esquinas(fila, 8)

		local nombre = Instance.new("TextLabel")
		nombre.Size = UDim2.fromScale(0.6, 0.45)
		nombre.Position = UDim2.fromScale(0.04, 0.08)
		nombre.BackgroundTransparency = 1
		nombre.Font = Enum.Font.GothamBold
		nombre.TextScaled = true
		nombre.TextXAlignment = Enum.TextXAlignment.Left
		nombre.TextColor3 = TEXTO
		nombre.Text = item.nombre
		nombre.Parent = fila

		local desc = Instance.new("TextLabel")
		desc.Size = UDim2.fromScale(0.6, 0.35)
		desc.Position = UDim2.fromScale(0.04, 0.55)
		desc.BackgroundTransparency = 1
		desc.Font = Enum.Font.Gotham
		desc.TextScaled = true
		desc.TextXAlignment = Enum.TextXAlignment.Left
		desc.TextColor3 = Color3.fromRGB(200, 180, 150)
		desc.Text = item.descripcion
		desc.Parent = fila

		local boton = Instance.new("TextButton")
		boton.AnchorPoint = Vector2.new(1, 0.5)
		boton.Size = UDim2.fromScale(0.3, 0.6)
		boton.Position = UDim2.fromScale(0.96, 0.5)
		boton.Font = Enum.Font.GothamBold
		boton.TextScaled = true
		boton.TextColor3 = Color3.new(1, 1, 1)
		boton.Parent = fila
		esquinas(boton, 8)

		local que: string
		if not item.comprado then
			que = "comprar"
			boton.Text = item.precio .. " oro"
			boton.BackgroundColor3 = if estado.oro >= item.precio then ORO else GRIS
		elseif item.puesto then
			que = "quitar"
			boton.Text = "Quitarse"
			boton.BackgroundColor3 = GRIS
		else
			que = "poner"
			boton.Text = "Ponerse"
			boton.BackgroundColor3 = VERDE
		end

		boton.Activated:Connect(function()
			pedir(que, item.id)
		end)
	end
end

----------------------------------------------------------------------
-- Abrir / cerrar
----------------------------------------------------------------------

-- Se cierra sola si el jugador se aleja de donde la abrió (o muere)
local DISTANCIA_CIERRE = 12
local vigilar: RBXScriptConnection?

local function cerrarTienda()
	gui.Enabled = false
	if vigilar then
		vigilar:Disconnect()
		vigilar = nil
	end
end

abrirEvento.OnClientEvent:Connect(function(estado)
	gui.Enabled = true
	lista.CanvasPosition = Vector2.zero
	dibujar(estado)

	local personaje = jugador.Character
	local raiz = personaje and personaje:FindFirstChild("HumanoidRootPart") :: BasePart?
	if vigilar then
		vigilar:Disconnect()
	end
	if not raiz then
		return
	end
	local desde = raiz.Position
	vigilar = RunService.Heartbeat:Connect(function()
		if not raiz.Parent or (raiz.Position - desde).Magnitude > DISTANCIA_CIERRE then
			cerrarTienda()
		end
	end)
end)

cerrar.Activated:Connect(cerrarTienda)

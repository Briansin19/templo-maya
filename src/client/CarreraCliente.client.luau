--[[
	CarreraCliente — LocalScript (StarterPlayer > StarterPlayerScripts)

	Pantalla del modo carrera (solo si estás en el lobby o corriendo):
	- Arriba: estado ("Esperando jugadores", "Empieza en 12 s", tiempo de carrera,
	  "¡Fulano llegó! Quedan 23 s").
	- En medio: 3, 2, 1, ¡YA! al salir.
	- A la derecha: posiciones en vivo (tú resaltado).
	Lee los atributos de workspace.LobbyCarrera que pone Carrera.luau.
]]
local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")

local jugador = Players.LocalPlayer

local DORADO = Color3.fromRGB(255, 205, 90)
local CREMA = Color3.fromRGB(245, 235, 215)

local gui = Instance.new("ScreenGui")
gui.Name = "CarreraUI"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.Enabled = false
gui.Parent = jugador:WaitForChild("PlayerGui")

local function texto(nombre: string, tam: UDim2, pos: UDim2, fuente: Enum.Font, color: Color3): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = nombre
	t.Size = tam
	t.Position = pos
	t.AnchorPoint = Vector2.new(0.5, 0)
	t.BackgroundTransparency = 1
	t.Font = fuente
	t.TextScaled = true
	t.TextColor3 = color
	t.TextStrokeColor3 = Color3.fromRGB(30, 18, 8)
	t.TextStrokeTransparency = 0
	t.Text = ""
	t.Parent = gui
	return t
end

local barra = texto("Estado", UDim2.fromScale(0.6, 0.05), UDim2.fromScale(0.5, 0.035), Enum.Font.GothamBold, CREMA)
local grande = texto("Cuenta", UDim2.fromScale(0.3, 0.2), UDim2.fromScale(0.5, 0.3), Enum.Font.Fantasy, DORADO)

-- Lista de posiciones
local panel = Instance.new("Frame")
panel.Name = "Posiciones"
panel.AnchorPoint = Vector2.new(1, 0)
panel.Position = UDim2.new(1, -12, 0.25, 0)
panel.Size = UDim2.fromScale(0.2, 0.26)
panel.BackgroundColor3 = Color3.fromRGB(30, 22, 15)
panel.BackgroundTransparency = 0.25
panel.Visible = false
panel.Parent = gui
local limite = Instance.new("UISizeConstraint")
limite.MaxSize = Vector2.new(260, 200)
limite.MinSize = Vector2.new(160, 120)
limite.Parent = panel
local esquina = Instance.new("UICorner")
esquina.CornerRadius = UDim.new(0, 10)
esquina.Parent = panel
local borde = Instance.new("UIStroke")
borde.Color = DORADO
borde.Thickness = 2
borde.Parent = panel
local relleno = Instance.new("UIPadding")
relleno.PaddingTop = UDim.new(0, 8)
relleno.PaddingBottom = UDim.new(0, 8)
relleno.PaddingLeft = UDim.new(0, 10)
relleno.PaddingRight = UDim.new(0, 10)
relleno.Parent = panel
local orden = Instance.new("UIListLayout")
orden.Padding = UDim.new(0.03, 0)
orden.SortOrder = Enum.SortOrder.LayoutOrder
orden.Parent = panel

local filas: { TextLabel } = {}
for i = 1, 4 do
	local f = Instance.new("TextLabel")
	f.LayoutOrder = i
	f.Size = UDim2.fromScale(1, 0.22)
	f.BackgroundTransparency = 1
	f.Font = Enum.Font.GothamBold
	f.TextScaled = true
	f.TextXAlignment = Enum.TextXAlignment.Left
	f.TextColor3 = CREMA
	f.TextStrokeTransparency = 0.6
	f.Text = ""
	f.Parent = panel
	filas[i] = f
end

local ultimoJson = ""
local function pintarPosiciones(json: string?)
	if json == nil or json == "" then
		panel.Visible = false
		ultimoJson = ""
		return
	end
	panel.Visible = true
	if json == ultimoJson then
		return
	end
	ultimoJson = json
	local ok, lista = pcall(HttpService.JSONDecode, HttpService, json)
	if not ok then
		return
	end
	for i, f in ipairs(filas) do
		local e = lista[i]
		if e then
			local meta = if e.t then " ✓" else ""
			f.Text = string.format("%d°  %s%s", i, e.n, meta)
			f.TextColor3 = if e.u == jugador.UserId then DORADO else CREMA
			f.TextStrokeTransparency = if e.u == jugador.UserId then 0 else 0.6
			f.Font = if e.u == jugador.UserId then Enum.Font.GothamBlack else Enum.Font.GothamBold
		else
			f.Text = ""
		end
	end
end

----------------------------------------------------------------------
-- Cinemática de inicio: la cámara recorre tu pista reto por reto
----------------------------------------------------------------------

local NOMBRE_RETO = {
	SalidaCarrera = "La salida",
	Lanzas = "Lanzas",
	Acertijo = "El acertijo",
	Cenote = "El cenote",
	PiedraRodante = "La piedra rodante",
	PisoDerrumbe = "El piso que se derrumba",
	CuartoOscuro = "El cuarto oscuro",
	ParedesCierran = "Las paredes que se cierran",
	PuenteColgante = "El puente colgante",
	Kukulkan = "Kukulkán",
	MetaCarrera = "¡La meta!",
}

-- Franjas negras de cine arriba y abajo (en su propia pantalla, que cubre
-- también la barra de arriba de Roblox), y el nombre del reto
local cine = Instance.new("ScreenGui")
cine.Name = "CineCarrera"
cine.ResetOnSpawn = false
cine.IgnoreGuiInset = true
cine.DisplayOrder = -1
cine.Parent = gui.Parent
local franjas = {}
for i, y in ipairs({ 0, 1 }) do
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0, y)
	f.Position = UDim2.fromScale(0, y)
	f.Size = UDim2.fromScale(1, 0.11)
	f.BackgroundColor3 = Color3.new(0, 0, 0)
	f.BorderSizePixel = 0
	f.Visible = false
	f.Parent = cine
	franjas[i] = f
end
local nombreToma = texto("NombreToma", UDim2.fromScale(0.6, 0.07), UDim2.fromScale(0.5, 0.8), Enum.Font.Fantasy, DORADO)
local numeroToma = texto("NumeroToma", UDim2.fromScale(0.4, 0.035), UDim2.fromScale(0.5, 0.765), Enum.Font.GothamBold, CREMA)

type Toma = { desde: number, hasta: number, nombre: string, numero: number? }
local tomas: { Toma }? = nil
local enCinematica = false

local function armarTomas(): { Toma }?
	local pista = workspace:FindFirstChild("TemploCarrera")
	local prefijo = jugador:GetAttribute("Pista")
	if not pista or type(prefijo) ~= "string" then
		return nil
	end
	local lista: { Toma } = {}
	for _, cuarto in ipairs(pista:GetChildren()) do
		local nombre = string.match(cuarto.Name, "^" .. prefijo .. "%d+_(.+)$")
		local desde, hasta = cuarto:GetAttribute("Desde"), cuarto:GetAttribute("Hasta")
		if nombre and nombre ~= "Descanso" and type(desde) == "number" and type(hasta) == "number" then
			table.insert(lista, { desde = desde, hasta = hasta, nombre = nombre })
		end
	end
	table.sort(lista, function(a, b)
		return a.desde < b.desde
	end)
	local n = 0
	for _, t in ipairs(lista) do
		if t.nombre ~= "SalidaCarrera" and t.nombre ~= "MetaCarrera" then
			n += 1
			t.numero = n
		end
	end
	return if #lista > 0 then lista else nil
end

local function suave(t: number): number
	return t * t * (3 - 2 * t)
end

local function terminarCinematica()
	if not enCinematica then
		return
	end
	enCinematica = false
	tomas = nil
	local camara = workspace.CurrentCamera
	camara.CameraType = Enum.CameraType.Custom
	local humanoide = jugador.Character and jugador.Character:FindFirstChildOfClass("Humanoid")
	if humanoide then
		camara.CameraSubject = humanoide
	end
	for _, f in ipairs(franjas) do
		f.Visible = false
	end
	nombreToma.Text = ""
	numeroToma.Text = ""
end

local function cinematica(lobby: Instance, ahora: number)
	if not tomas then
		tomas = armarTomas()
		if not tomas then
			return
		end
	end
	local lista = tomas :: { Toma }
	local porToma = lobby:GetAttribute("SegundosPorToma") or 2.5
	local fin = lobby:GetAttribute("IntroFin") or ahora
	local inicio = fin - 0.5 - #lista * porToma
	local i = math.clamp(math.floor((ahora - inicio) / porToma) + 1, 1, #lista)
	local t = math.clamp((ahora - inicio - (i - 1) * porToma) / porToma, 0, 1)
	local toma = lista[i]
	local largo = toma.hasta - toma.desde
	-- Mitad lineal, mitad suavizado: arranca y frena suave sin acelerar tanto a la mitad
	local u = 0.5 * t + 0.5 * suave(t)

	-- Barrido de lado: de arriba a la entrada del reto hacia adentro, mirando al fondo
	local lado = if i % 2 == 0 then 1 else -1
	local desdePos = Vector3.new(toma.desde + 2, 12, lado * 5.5)
	local hastaPos = Vector3.new(toma.desde + largo * 0.55, 8.5, -lado * 4)
	local desdeMira = Vector3.new(toma.desde + largo * 0.6, 2, 0)
	local hastaMira = Vector3.new(toma.hasta - 2, 2.5, 0)
	if toma.nombre == "SalidaCarrera" then
		-- Los corredores formados, vistos desde la reja (como en las carreras)
		desdePos = Vector3.new(toma.desde + 14, 9.5, 6.5)
		hastaPos = Vector3.new(toma.desde + 14, 8.5, -6.5)
		desdeMira = Vector3.new(toma.desde + 7, 3, 0)
		hastaMira = desdeMira
	elseif toma.nombre == "MetaCarrera" then
		-- Pasa por debajo del arco y termina frente a la copa
		desdePos = Vector3.new(toma.desde + 1, 6, 3)
		hastaPos = Vector3.new(toma.hasta - 19, 7.5, -2)
		desdeMira = Vector3.new(toma.desde + 12, 8.5, 0)
		hastaMira = Vector3.new(toma.hasta - 5, 6.5, 0)
	end
	local camara = workspace.CurrentCamera
	enCinematica = true
	camara.CameraType = Enum.CameraType.Scriptable
	camara.CFrame = CFrame.lookAt(desdePos:Lerp(hastaPos, u), desdeMira:Lerp(hastaMira, u))

	for _, f in ipairs(franjas) do
		f.Visible = true
	end
	nombreToma.Text = NOMBRE_RETO[toma.nombre] or toma.nombre
	numeroToma.Text = if toma.numero then "Reto " .. toma.numero else ""
	-- Entra y sale el texto con cada toma
	local alfa = math.min(t / 0.1, (1 - t) / 0.1, 1)
	nombreToma.TextTransparency = 1 - alfa
	nombreToma.TextStrokeTransparency = 1 - alfa
	numeroToma.TextTransparency = 1 - alfa
	numeroToma.TextStrokeTransparency = 1 - alfa
end

----------------------------------------------------------------------
-- Fantasmas: los rivales dibujados dentro de TU pista
----------------------------------------------------------------------

local COLOR_PISTA = {
	Color3.fromRGB(230, 70, 60),
	Color3.fromRGB(70, 140, 230),
	Color3.fromRGB(90, 200, 90),
	Color3.fromRGB(240, 200, 60),
}

type Fantasma = { modelo: Model, partes: { BasePart }, offsets: { CFrame }, actual: CFrame?, objetivo: CFrame }
local fantasmas: { [number]: Fantasma } = {}

local function crearFantasma(nombre: string, color: Color3): Fantasma
	local modelo = Instance.new("Model")
	modelo.Name = "Fantasma_" .. nombre
	local partes, offsets = {}, {}
	local function parte(tam: Vector3, offset: CFrame, forma: Enum.PartType)
		local p = Instance.new("Part")
		p.Shape = forma
		p.Size = tam
		p.Material = Enum.Material.Neon
		p.Color = color
		p.Transparency = 0.55
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Parent = modelo
		table.insert(partes, p)
		table.insert(offsets, offset)
		return p
	end
	-- Figura sencilla centrada en la cintura (como el HumanoidRootPart)
	local torso = parte(Vector3.new(2, 2, 1), CFrame.new(), Enum.PartType.Block)
	parte(Vector3.new(1.3, 1.3, 1.3), CFrame.new(0, 1.65, 0), Enum.PartType.Ball)
	parte(Vector3.new(0.9, 2, 0.9), CFrame.new(-0.5, -2, 0), Enum.PartType.Block)
	parte(Vector3.new(0.9, 2, 0.9), CFrame.new(0.5, -2, 0), Enum.PartType.Block)
	parte(Vector3.new(0.8, 1.9, 0.8), CFrame.new(-1.45, 0.05, 0), Enum.PartType.Block)
	parte(Vector3.new(0.8, 1.9, 0.8), CFrame.new(1.45, 0.05, 0), Enum.PartType.Block)
	modelo.PrimaryPart = torso

	local etiqueta = Instance.new("BillboardGui")
	etiqueta.Size = UDim2.fromScale(6, 1.2)
	etiqueta.StudsOffset = Vector3.new(0, 3.4, 0)
	etiqueta.LightInfluence = 0
	etiqueta.MaxDistance = 120
	etiqueta.Parent = torso
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.GothamBold
	t.TextScaled = true
	t.TextColor3 = color:Lerp(Color3.new(1, 1, 1), 0.4)
	t.TextStrokeTransparency = 0.3
	t.Text = nombre
	t.Parent = etiqueta

	modelo.Parent = workspace
	return { modelo = modelo, partes = partes, offsets = offsets, actual = nil, objetivo = CFrame.new() }
end

local function quitarFantasmas()
	for u, f in pairs(fantasmas) do
		f.modelo:Destroy()
		fantasmas[u] = nil
	end
end

local function actualizarFantasmas(lobby: Instance, dt: number)
	local origen = jugador:GetAttribute("CarrilX")
	local json = lobby:GetAttribute("Posiciones")
	if type(origen) ~= "number" or type(json) ~= "string" or not jugador:GetAttribute("Corredor") then
		quitarFantasmas()
		return
	end
	local ok, lista = pcall(HttpService.JSONDecode, HttpService, json)
	if not ok then
		return
	end
	local vistos = {}
	for _, e in ipairs(lista) do
		if e.u ~= jugador.UserId and e.x then
			vistos[e.u] = true
			local f = fantasmas[e.u]
			if not f then
				local rival = Players:GetPlayerByUserId(e.u)
				local pista = rival and rival:GetAttribute("Pista")
				local n = tonumber(type(pista) == "string" and string.match(pista, "%d+") or "") or 1
				f = crearFantasma(e.n, COLOR_PISTA[n] or COLOR_PISTA[1])
				fantasmas[e.u] = f
			end
			f.objetivo = CFrame.new(origen + e.x, e.y, e.z) * CFrame.Angles(0, e.a or 0, 0)
		end
	end
	for u, f in pairs(fantasmas) do
		if not vistos[u] then
			f.modelo:Destroy()
			fantasmas[u] = nil
		else
			-- Las posiciones llegan cada 0.1 s: se suaviza para que no brinque
			local alfa = 1 - math.exp(-dt * 14)
			f.actual = if f.actual and (f.actual.Position - f.objetivo.Position).Magnitude < 25 then f.actual:Lerp(f.objetivo, alfa) else f.objetivo
			local cfs = table.create(#f.partes)
			for i, off in ipairs(f.offsets) do
				cfs[i] = (f.actual :: CFrame) * off
			end
			workspace:BulkMoveTo(f.partes, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end
end

local function formato(s: number): string
	s = math.max(0, math.floor(s))
	return string.format("%d:%02d", s // 60, s % 60)
end

RunService.RenderStepped:Connect(function(dt)
	local lobby = workspace:FindFirstChild("LobbyCarrera")
	if not lobby or not jugador:GetAttribute("EnCarrera") then
		gui.Enabled = false
		terminarCinematica()
		quitarFantasmas()
		return
	end
	actualizarFantasmas(lobby, dt)
	gui.Enabled = true
	local ahora = workspace:GetServerTimeNow()
	local estado = lobby:GetAttribute("Estado")
	local corredor = jugador:GetAttribute("Corredor") == true
	grande.Text = ""
	if estado == "intro" and corredor then
		barra.Text = ""
		panel.Visible = false
		cinematica(lobby, ahora)
		return
	end
	terminarCinematica()

	if estado == "esperando" then
		barra.Text = string.format("Carrera · esperando jugadores (%d/4) · se necesitan %d", lobby:GetAttribute("EnLobby") or 0, lobby:GetAttribute("Minimo") or 2)
		pintarPosiciones(nil)
	elseif estado == "cuenta" then
		local falta = math.ceil((lobby:GetAttribute("CuentaHasta") or ahora) - ahora)
		barra.Text = string.format("La carrera empieza en %d s · %d/4 jugadores", math.max(falta, 0), lobby:GetAttribute("EnLobby") or 0)
		pintarPosiciones(nil)
	elseif estado == "preparando" then
		barra.Text = if corredor then "Preparando las pistas..." else "Carrera en curso · espera la siguiente"
		pintarPosiciones(nil)
	elseif estado == "intro" then
		barra.Text = "Carrera en curso · espera la siguiente"
		pintarPosiciones(nil)
	elseif estado == "salida" then
		local falta = (lobby:GetAttribute("SalidaEn") or ahora) - ahora
		if corredor then
			barra.Text = "¡Prepárate!"
			grande.Text = if falta > 3 then "" else tostring(math.max(1, math.ceil(falta)))
		else
			barra.Text = "Carrera en curso · espera la siguiente"
		end
		pintarPosiciones(lobby:GetAttribute("Posiciones"))
	elseif estado == "corriendo" then
		local inicio = lobby:GetAttribute("Inicio") or ahora
		local final = lobby:GetAttribute("FinalHasta")
		if corredor and ahora - inicio < 1 then
			grande.Text = "¡YA!"
		end
		if type(final) == "number" then
			barra.Text = string.format("¡Ya llegó el primero! Quedan %d s", math.max(0, math.ceil(final - ahora)))
			barra.TextColor3 = Color3.fromRGB(255, 90, 70)
		else
			barra.Text = (if corredor then "Tiempo " else "Carrera en curso · ") .. formato(ahora - inicio)
			barra.TextColor3 = CREMA
		end
		pintarPosiciones(lobby:GetAttribute("Posiciones"))
	elseif estado == "podio" then
		barra.Text = "¡Resultados!"
		barra.TextColor3 = DORADO
		pintarPosiciones(lobby:GetAttribute("Posiciones"))
	end
	if estado ~= "corriendo" and estado ~= "podio" then
		barra.TextColor3 = CREMA
	end
end)

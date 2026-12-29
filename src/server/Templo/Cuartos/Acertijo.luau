--[[
	Acertijo: números mayas (un punto vale 1, una barra vale 5).
	Hay que pisar las losas del menor al mayor para que baje la puerta.
	Cada ronda salen 4 números distintos entre 1 y 12, en otro acomodo.
]]
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local Util = require(script.Parent.Parent.Util)
local Sonidos = require(script.Parent.Parent.Sonidos)

local Acertijo = {}
Acertijo.largo = 40

local DANO_PIEDRAS = 20

-- Dibuja un número maya con puntos y barras (puntos arriba, barras abajo)
local function dibujarNumeroMaya(gui: SurfaceGui, valor: number)
	local barras = valor // 5
	local puntos = valor % 5
	local ALTO, HUECO, SEPARACION = 0.16, 0.08, 0.06
	local filas = barras + (if puntos > 0 then 1 else 0)
	local y = (1 - (filas * ALTO + (filas - 1) * HUECO)) / 2

	local function trazo(posicion: UDim2, tamano: UDim2, redondo: boolean)
		local f = Instance.new("Frame")
		f.BackgroundColor3 = Util.COLOR.TRAZO
		f.BorderSizePixel = 0
		f.Position = posicion
		f.Size = tamano
		f.Parent = gui
		if redondo then
			local esquina = Instance.new("UICorner")
			esquina.CornerRadius = UDim.new(0.5, 0)
			esquina.Parent = f
		end
	end

	if puntos > 0 then
		local ancho = puntos * ALTO + (puntos - 1) * SEPARACION
		local x = (1 - ancho) / 2
		for i = 0, puntos - 1 do
			trazo(UDim2.fromScale(x + i * (ALTO + SEPARACION), y), UDim2.fromScale(ALTO, ALTO), true)
		end
		y += ALTO + HUECO
	end
	for _ = 1, barras do
		trazo(UDim2.fromScale(0.15, y), UDim2.fromScale(0.7, ALTO * 0.8), false)
		y += ALTO + HUECO
	end
end

-- Mezcla una lista (Fisher-Yates) con el generador de la ronda
local function mezclar(lista: { number }, rng: Random)
	for i = #lista, 2, -1 do
		local j = rng:NextInteger(1, i)
		lista[i], lista[j] = lista[j], lista[i]
	end
end

function Acertijo.construir(ctx, carpeta: Folder, x0: number)
	local W, H = Util.ANCHO, Util.ALTO
	local C = Util.COLOR
	local rng: Random = ctx.rng
	Util.sala(carpeta, x0, Acertijo.largo, { sinEscombros = true })

	-- 4 números distintos; el orden correcto es de menor a mayor
	local todos = { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12 }
	mezclar(todos, rng)
	local losasValores = { todos[1], todos[2], todos[3], todos[4] }
	local orden = table.clone(losasValores)
	table.sort(orden)

	local xLosas = x0 + 20

	-- Mural con la pista, en el muro izquierdo
	local mural = Util.pieza(carpeta, "Mural", Vector3.new(10, 5, 0.2), CFrame.new(xLosas, 7, -W / 2 + 0.1), C.PIEDRA, Enum.Material.Limestone)
	mural.CanCollide = false
	local guiMural = Instance.new("SurfaceGui")
	guiMural.Face = Enum.NormalId.Back -- la cara que mira hacia el pasillo
	guiMural.LightInfluence = 0.3
	guiMural.Parent = mural
	local textoMural = Instance.new("TextLabel")
	textoMural.Size = UDim2.fromScale(0.9, 0.8)
	textoMural.Position = UDim2.fromScale(0.05, 0.1)
	textoMural.BackgroundTransparency = 1
	textoMural.Font = Enum.Font.Fantasy
	textoMural.TextScaled = true
	textoMural.TextColor3 = Color3.fromRGB(70, 40, 15)
	textoMural.Text = "Los antiguos contaban con puntos y barras.\nUn punto vale 1. Una barra vale 5.\nPisa las losas del menor al mayor."
	textoMural.Parent = guiMural

	-- Puerta de piedra al final del cuarto
	local puerta = Util.pieza(
		carpeta,
		"PuertaDePiedra",
		Vector3.new(2, H, W),
		CFrame.new(x0 + Acertijo.largo - 2, H / 2 + 1, 0),
		C.PIEDRA_OSCURA,
		Enum.Material.Sandstone
	)

	local losas: { BasePart } = {}
	local progreso = 0
	local bloqueado = false
	local resuelto = false
	local losaIgnorada: BasePart? = nil -- la que causó el error, para no fallar en bucle

	local function abrirPuerta()
		resuelto = true
		Util.aviso("La puerta de piedra se abre...", 3)
		local bajar = TweenService:Create(
			puerta,
			TweenInfo.new(3, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
			{ CFrame = puerta.CFrame - Vector3.new(0, H + 0.1, 0) } -- + 0.1: que no quede al ras del piso
		)
		Sonidos.en(puerta, "puertaPiedra")
		bajar:Play()
		bajar.Completed:Wait()
		puerta.CanCollide = false
	end

	local function caenPiedras()
		for _ = 1, 6 do
			if not carpeta.Parent then
				return
			end
			local roca = Instance.new("Part")
			roca.Name = "Piedra"
			roca.Shape = Enum.PartType.Ball
			roca.Size = Vector3.one * (rng:NextInteger(8, 14) / 10)
			roca.Color = C.PIEDRA_OSCURA
			roca.Material = Enum.Material.Slate
			roca.Position = Vector3.new(xLosas + rng:NextInteger(-3, 3), H - 1, rng:NextInteger(-6, 6))
			roca.Parent = carpeta

			local golpeados: { [Humanoid]: boolean } = {}
			roca.Touched:Connect(function(parte)
				local humanoide = Util.humanoideDe(parte)
				if humanoide and not golpeados[humanoide] then
					golpeados[humanoide] = true
					humanoide:TakeDamage(DANO_PIEDRAS)
				end
			end)
			Debris:AddItem(roca, 4)
			task.wait(0.1)
		end
	end

	local function fallar(jugador: Player)
		bloqueado = true
		progreso = 0
		Util.aviso("¡Orden equivocado! Cuidado con las piedras", 2.5, jugador)
		for _, losa in ipairs(losas) do
			losa.Color = C.ERROR
			losa.Material = Enum.Material.Neon
		end
		Sonidos.en(mural, "derrumbe")
		task.spawn(caenPiedras)
		task.wait(1.2)
		for _, losa in ipairs(losas) do
			losa.Color = C.PIEDRA
			losa.Material = Enum.Material.Slate
			losa:SetAttribute("Encendida", false)
		end
		bloqueado = false
	end

	local function alPisar(losa: BasePart, valor: number, parte: BasePart)
		if resuelto or bloqueado or losa:GetAttribute("Encendida") or losa == losaIgnorada then
			return
		end
		local jugador = Util.jugadorDe(parte)
		if not jugador then
			return
		end
		losaIgnorada = nil

		if valor == orden[progreso + 1] then
			progreso += 1
			Sonidos.en(losa, "losaBien")
			losa:SetAttribute("Encendida", true)
			losa.Color = C.GLIFO
			losa.Material = Enum.Material.Neon
			if progreso == #orden then
				abrirPuerta()
			end
		else
			losaIgnorada = losa
			Sonidos.en(losa, "losaMal")
			fallar(jugador)
		end
	end

	for i, valor in ipairs(losasValores) do
		local z = -W / 2 + 2 + (i - 1) * 4
		local losa = Util.pieza(carpeta, "Losa" .. valor, Vector3.new(3, 0.3, 3), CFrame.new(xLosas, 1.15, z), C.PIEDRA, Enum.Material.Slate)
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Top
		gui.Parent = losa
		dibujarNumeroMaya(gui, valor)

		losa.Touched:Connect(function(parte)
			alPisar(losa, valor, parte)
		end)
		table.insert(losas, losa)
	end
end

return Acertijo

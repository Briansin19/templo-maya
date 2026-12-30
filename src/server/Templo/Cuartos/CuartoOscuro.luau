--[[
	CuartoOscuro: un cuarto sin antorchas con hoyos en el piso. Junto a los
	muros hay braseros apagados que se encienden solos cuando alguien se acerca,
	y así se va viendo el camino. Siempre hay un camino sin hoyos de punta a punta.

	La antorcha de la tienda alumbra un poco más, pero NO hace falta para pasar.
]]
local Players = game:GetService("Players")
local Util = require(script.Parent.Parent.Util)
local Sonidos = require(script.Parent.Parent.Sonidos)

local CuartoOscuro = {}

local LOSA = 4
local COLUMNAS = 14
local PLATAFORMA = 6
CuartoOscuro.largo = PLATAFORMA + COLUMNAS * LOSA + PLATAFORMA

local PROB_HOYO = 0.5 -- fuera del camino seguro (con dificultad máxima: 0.65)
local DISTANCIA_ENCENDER = 14 -- alcanza aunque pases pegado al muro de enfrente (~12.5)
local ENCENDIDO = 20 -- segundos que sigue prendido después de que se va el último jugador
local SEPARACION_BRASEROS = 8

local function adorno(p: BasePart)
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
end

-- Camino seguro: una fila por columna que se mueve de a una; cuando cambia de
-- fila, las dos losas quedan firmes (para no tener que saltar en diagonal).
local function camino(rng: Random, filas: number): { { [number]: boolean } }
	local firmes = {}
	local fila = rng:NextInteger(0, filas - 1)
	for i = 0, COLUMNAS - 1 do
		firmes[i] = { [fila] = true }
		if i < COLUMNAS - 1 and rng:NextNumber() < 0.55 then
			local nueva = math.clamp(fila + (if rng:NextNumber() < 0.5 then -1 else 1), 0, filas - 1)
			firmes[i][nueva] = true
			fila = nueva
		end
	end
	return firmes
end

-- Brasero de piedra apagado, colgado del muro (el piso de abajo puede ser un
-- hoyo). Devuelve la pieza donde va el fuego.
local function brasero(carpeta: Instance, x: number, lado: number): BasePart
	local W = Util.ANCHO
	local C = Util.COLOR
	local Y = 5
	local soporte = Util.pieza(carpeta, "BraseroSoporte", Vector3.new(0.6, 0.5, 1), CFrame.new(x, Y - 0.4, lado * (W / 2 - 0.5)), C.PIEDRA_OSCURA, Enum.Material.Slate)
	adorno(soporte)
	local zc = lado * (W / 2 - 1.2)
	-- Cuenco: cilindro acostado en X, girado para que quede de pie
	local cuenco = Util.pieza(carpeta, "BraseroCuenco", Vector3.new(0.8, 1.9, 1.9), CFrame.new(x, Y, zc) * CFrame.Angles(0, 0, math.rad(90)), C.PIEDRA_OSCURA, Enum.Material.Slate)
	cuenco.Shape = Enum.PartType.Cylinder
	adorno(cuenco)
	local brasas = Util.pieza(carpeta, "Brasas", Vector3.new(0.1, 1.5, 1.5), CFrame.new(x, Y + 0.4, zc) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(40, 20, 10), Enum.Material.Slate)
	brasas.Shape = Enum.PartType.Cylinder
	adorno(brasas)
	-- El fuego sale hacia el +Y de su padre; las brasas están giradas (cilindro),
	-- así que el fuego va en un Attachment que apunta hacia arriba de verdad
	local llama = Instance.new("Attachment")
	llama.Name = "Llama"
	llama.CFrame = CFrame.new(0.1, 0, 0) * CFrame.Angles(0, 0, math.rad(-90))
	llama.Parent = brasas
	return brasas
end

function CuartoOscuro.construir(ctx, carpeta: Folder, x0: number)
	local W = Util.ANCHO
	local C = Util.COLOR
	local rng: Random = ctx.rng
	local largo = CuartoOscuro.largo
	Util.sala(carpeta, x0, largo, { sinPiso = true, sinAntorchas = true })
	-- El cliente (OscuridadCliente) baja la luz ambiente mientras estás aquí dentro
	carpeta:SetAttribute("Oscuro", true)
	carpeta:SetAttribute("Desde", x0)
	carpeta:SetAttribute("Hasta", x0 + largo)

	local xPozo = x0 + PLATAFORMA
	local largoPozo = COLUMNAS * LOSA
	Util.pieza(carpeta, "Piso", Vector3.new(PLATAFORMA, 1, W), CFrame.new(x0 + PLATAFORMA / 2, 0.5, 0), C.PIEDRA_OSCURA, Enum.Material.Limestone)
	Util.pieza(carpeta, "Piso", Vector3.new(PLATAFORMA, 1, W), CFrame.new(x0 + largo - PLATAFORMA / 2, 0.5, 0), C.PIEDRA_OSCURA, Enum.Material.Limestone)
	Util.pozo(carpeta, xPozo, largoPozo)

	-- Losas: el camino seguro siempre; las demás, a veces
	local filas = math.round(W / LOSA)
	local firmes = camino(rng, filas)
	for i = 0, COLUMNAS - 1 do
		for j = 0, filas - 1 do
			if firmes[i][j] or rng:NextNumber() >= PROB_HOYO + 0.15 * (ctx.dificultad or 0) then
				local color = C.PIEDRA_OSCURA:Lerp(C.PIEDRA, rng:NextNumber(0, 0.4))
				Util.pieza(
					carpeta,
					"LosaOscura",
					Vector3.new(LOSA - 0.12, 1, LOSA - 0.12),
					CFrame.new(xPozo + (i + 0.5) * LOSA, 0.5, -W / 2 + (j + 0.5) * LOSA),
					color,
					Enum.Material.Limestone
				)
			end
		end
	end

	-- Braseros alternando de muro
	local braseros = {}
	local lado = if rng:NextNumber() < 0.5 then -1 else 1
	for x = x0 + 4, x0 + largo - 3, SEPARACION_BRASEROS do
		table.insert(braseros, { parte = brasero(carpeta, x, lado), x = x, ultimaVez = -math.huge, prendido = false })
		lado = -lado
	end

	local function prender(b, prendido: boolean)
		b.prendido = prendido
		if prendido then
			local llama = b.parte:FindFirstChild("Llama")
			local fuego = Instance.new("Fire")
			fuego.Size = 4
			fuego.Heat = 8
			fuego.Parent = llama
			local luz = Instance.new("PointLight")
			luz.Color = Color3.fromRGB(255, 160, 70)
			luz.Range = 10 -- corto: alumbra su tramo, no todo el cuarto
			luz.Brightness = 1.4
			luz.Shadows = true
			luz.Parent = llama
			b.parte.Color = Color3.fromRGB(255, 120, 40)
			b.parte.Material = Enum.Material.Neon
			Sonidos.en(b.parte, "antorcha", 25)
		else
			for _, d in ipairs(b.parte:GetDescendants()) do
				if d:IsA("Fire") or d:IsA("PointLight") then
					d:Destroy()
				end
			end
			b.parte.Color = Color3.fromRGB(40, 20, 10)
			b.parte.Material = Enum.Material.Slate
		end
	end

	-- Revisa quién está cerca de cada brasero (4 veces por segundo)
	task.spawn(function()
		while carpeta.Parent do
			local ahora = os.clock()
			for _, b in ipairs(braseros) do
				local pos = b.parte.Position
				for _, jugador in ipairs(Players:GetPlayers()) do
					local raiz = jugador.Character and jugador.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
					if raiz and Vector2.new(raiz.Position.X - pos.X, raiz.Position.Z - pos.Z).Magnitude < DISTANCIA_ENCENDER and raiz.Position.Y > -2 then
						b.ultimaVez = ahora
						break
					end
				end
				local debe = ahora - b.ultimaVez < ENCENDIDO
				if debe ~= b.prendido then
					prender(b, debe)
				end
			end
			task.wait(0.25)
		end
	end)
end

return CuartoOscuro

--[[
	MetaCarrera: el final de la pista del modo carrera.
	Un arco con una franja de cuadros en el piso; cruzar la meta llama a
	ctx.alTerminar(jugador) (lo maneja Carrera.luau) y suelta confeti.
	Detrás del arco: estandartes, estatuas y una pirámide con la copa de oro
	y un sol tallado en el muro (es lo que enseña la cinemática).
]]
local Util = require(script.Parent.Parent.Util)
local Ambiente = require(script.Parent.Parent.Ambiente)

local MetaCarrera = {}
MetaCarrera.largo = 36

local COLORES_CARRIL = {
	Color3.fromRGB(230, 70, 60),
	Color3.fromRGB(70, 140, 230),
	Color3.fromRGB(90, 200, 90),
	Color3.fromRGB(240, 200, 60),
}

local function adorno(p: BasePart)
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
end

-- Cilindro parado (los de Roblox van acostados en X)
local function cilindro(padre: Instance, nombre: string, alto: number, diametro: number, pos: Vector3, color: Color3): Part
	local p = Util.pieza(padre, nombre, Vector3.new(alto, diametro, diametro), CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90)), color, Enum.Material.Metal)
	p.Shape = Enum.PartType.Cylinder
	return p
end

-- Copa de oro; base = centro de la tapa de la pirámide
local function copa(carpeta: Instance, base: Vector3)
	local ORO = Color3.fromRGB(255, 195, 60)
	local modelo = Instance.new("Model")
	modelo.Name = "Copa"
	modelo.Parent = carpeta
	cilindro(modelo, "Pie", 0.4, 2, base + Vector3.new(0, 0.2, 0), ORO)
	cilindro(modelo, "Tallo", 1.2, 0.6, base + Vector3.new(0, 1, 0), ORO)
	local fondo = Util.pieza(modelo, "Fondo", Vector3.new(2.4, 2.4, 2.4), CFrame.new(base + Vector3.new(0, 2.6, 0)), ORO, Enum.Material.Metal)
	fondo.Shape = Enum.PartType.Ball
	local cuerpo = cilindro(modelo, "Cuerpo", 1.5, 2.4, base + Vector3.new(0, 3.35, 0), ORO)
	cilindro(modelo, "Borde", 0.25, 2.8, base + Vector3.new(0, 4.1, 0), ORO)
	for _, lado in ipairs({ -1, 1 }) do -- asas
		Util.pieza(modelo, "Asa", Vector3.new(0.3, 1.4, 0.3), CFrame.new(base + Vector3.new(0, 3.1, lado * 1.9)), ORO, Enum.Material.Metal)
		for _, y in ipairs({ 2.5, 3.7 }) do
			Util.pieza(modelo, "Asa", Vector3.new(0.3, 0.3, 1), CFrame.new(base + Vector3.new(0, y, lado * 1.5)), ORO, Enum.Material.Metal)
		end
	end
	local brillo = Instance.new("Sparkles")
	brillo.SparkleColor = ORO
	brillo.Parent = cuerpo
	local luz = Instance.new("PointLight")
	luz.Color = Color3.fromRGB(255, 240, 215)
	luz.Range = 11
	luz.Brightness = 0.6
	luz.Parent = cuerpo
end

-- Pirámide escalonada con la copa, y un sol de jade en el muro del fondo (oscuro: así resalta el oro)
local function altar(carpeta: Instance, xFin: number)
	local C = Util.COLOR
	local xP = xFin - 6
	for i, lado in ipairs({ 9, 6.6, 4.2 }) do
		local color = if i % 2 == 0 then C.PIEDRA_OSCURA else C.PIEDRA
		Util.pieza(carpeta, "Piramide", Vector3.new(lado, 1.2, lado), CFrame.new(xP, 1 + (i - 0.5) * 1.2, 0), color, Enum.Material.Sandstone)
	end
	copa(carpeta, Vector3.new(xP, 4.6, 0))

	local ySol = 9.5
	local JADE = Color3.fromRGB(25, 85, 70)
	local disco = Util.pieza(carpeta, "Sol", Vector3.new(0.4, 5, 5), CFrame.new(xFin - 0.2, ySol, 0), JADE, Enum.Material.Marble)
	disco.Shape = Enum.PartType.Cylinder
	adorno(disco)
	local centro = Util.pieza(carpeta, "Sol", Vector3.new(0.5, 2.6, 2.6), CFrame.new(xFin - 0.3, ySol, 0), JADE:Lerp(Color3.new(0, 0, 0), 0.4), Enum.Material.Marble)
	centro.Shape = Enum.PartType.Cylinder
	adorno(centro)
	for i = 0, 11 do
		local largo = if i % 2 == 0 then 1.6 else 1
		local rayo = Util.pieza(carpeta, "RayoSol", Vector3.new(0.3, largo, 0.6), CFrame.new(xFin - 0.15, ySol, 0) * CFrame.Angles(math.rad(i * 30), 0, 0) * CFrame.new(0, 2.7 + largo / 2, 0), JADE, Enum.Material.Marble)
		adorno(rayo)
	end
end

-- Cañones de confeti a los lados del arco (apagados hasta que alguien llega)
local function crearConfeti(carpeta: Instance, x: number): { ParticleEmitter }
	local lista = {}
	for _, lado in ipairs({ -1, 1 }) do
		local boca = Util.pieza(carpeta, "Confeti", Vector3.new(0.5, 0.5, 0.5), CFrame.new(x, 2, lado * 6) * CFrame.Angles(-lado * math.rad(20), 0, 0), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic)
		boca.Transparency = 1
		adorno(boca)
		for _, color in ipairs(COLORES_CARRIL) do
			local e = Instance.new("ParticleEmitter")
			e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			e.Color = ColorSequence.new(color)
			e.LightEmission = 0.6
			e.Size = NumberSequence.new(0.5, 0.2)
			e.Rate = 25
			e.Lifetime = NumberRange.new(1.5, 2.5)
			e.Speed = NumberRange.new(12, 20)
			e.SpreadAngle = Vector2.new(25, 25)
			e.Acceleration = Vector3.new(0, -14, 0)
			e.EmissionDirection = Enum.NormalId.Top
			e.Enabled = false
			e.Parent = boca
			table.insert(lista, e)
		end
	end
	return lista
end

function MetaCarrera.construir(ctx, carpeta: Folder, x0: number)
	local C = Util.COLOR
	local W = Util.ANCHO
	Util.sala(carpeta, x0, MetaCarrera.largo, { muroFinal = true })

	local xM = x0 + 9
	-- Franja de cuadros (2 filas)
	local lado = 1
	local n = math.floor(W / lado)
	for fila = 0, 1 do
		for i = 0, n - 1 do
			local blanco = (i + fila) % 2 == 0
			local cuadro = Util.pieza(
				carpeta,
				"Cuadro",
				Vector3.new(lado, 0.1, lado),
				CFrame.new(xM - 0.5 + fila, 1.05, -W / 2 + lado / 2 + i * lado),
				if blanco then Color3.fromRGB(240, 240, 235) else Color3.fromRGB(25, 25, 25),
				Enum.Material.SmoothPlastic
			)
			cuadro.CanCollide = false
			cuadro.CanQuery = false
			cuadro.CastShadow = false
		end
	end

	-- Arco de la meta
	for _, z in ipairs({ -W / 2 + 0.8, W / 2 - 0.8 }) do
		Util.pieza(carpeta, "PilarMeta", Vector3.new(1.6, 11, 1.6), CFrame.new(xM, 6.5, z), C.PIEDRA, Enum.Material.Sandstone)
	end
	local dintel = Util.pieza(carpeta, "DintelMeta", Vector3.new(1.6, 2, W), CFrame.new(xM, 13, 0), C.GLIFO, Enum.Material.Metal)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Left -- mira hacia los que vienen (−X)
	gui.LightInfluence = 0
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.Parent = dintel
	local texto = Instance.new("TextLabel")
	texto.Size = UDim2.fromScale(1, 1)
	texto.BackgroundTransparency = 1
	texto.Font = Enum.Font.Fantasy
	texto.TextScaled = true
	texto.TextColor3 = Color3.fromRGB(40, 25, 10)
	texto.Text = "META"
	texto.Parent = gui
	local luz = Instance.new("PointLight")
	luz.Color = Color3.fromRGB(255, 225, 180)
	luz.Range = 12
	luz.Brightness = 0.6
	luz.Parent = dintel

	-- Detrás del arco: estandartes con los colores de los carriles, estatuas y braseros
	for i, color in ipairs(COLORES_CARRIL) do
		local lado = if i % 2 == 0 then 1 else -1
		local x = xM + (if i <= 2 then 5 else 13)
		local tela = Util.pieza(carpeta, "Estandarte", Vector3.new(2.6, 6.5, 0.15), CFrame.new(x, 9.2, lado * (W / 2 - 0.55)), color:Lerp(Color3.new(0, 0, 0), 0.25), Enum.Material.Fabric)
		adorno(tela)
		local vara = Util.pieza(carpeta, "VaraEstandarte", Vector3.new(3.2, 0.25, 0.25), CFrame.new(x, 12.5, lado * (W / 2 - 0.55)), C.GLIFO, Enum.Material.Metal)
		adorno(vara)
	end
	local xFin = x0 + MetaCarrera.largo
	for _, lado in ipairs({ -1, 1 }) do
		local giro = if lado < 0 then math.pi else 0 -- miran al pasillo
		Ambiente.ponerModelo(carpeta, "Estatua", Vector3.new(xM + 9, 1, lado * (W / 2 - 2)), 5, giro, false)
		Ambiente.ponerModelo(carpeta, "Brasero", Vector3.new(xFin - 12.5, 1, lado * 5.5), 3, 0, true)
	end
	altar(carpeta, xFin)
	local confeti = crearConfeti(carpeta, xM + 2)
	local festejado = false

	-- Sensor invisible: todo el ancho del arco
	local sensor = Util.pieza(carpeta, "SensorMeta", Vector3.new(1, 12, W), CFrame.new(xM + 0.5, 7, 0), C.GLIFO, Enum.Material.SmoothPlastic)
	sensor.Transparency = 1
	sensor.CanCollide = false
	sensor.CanQuery = false
	sensor.Touched:Connect(function(parte)
		local jugador = Util.jugadorDe(parte)
		if jugador then
			ctx.alTerminar(jugador)
			if not festejado then -- una vez: cada corredor tiene su propia pista
				festejado = true
				for _, e in ipairs(confeti) do
					e.Enabled = true
				end
				task.delay(3, function()
					for _, e in ipairs(confeti) do
						e.Enabled = false
					end
				end)
			end
		end
	end)
end

return MetaCarrera

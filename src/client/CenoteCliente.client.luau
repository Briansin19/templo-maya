--[[
	CenoteCliente — LocalScript (StarterPlayer > StarterPlayerScripts)

	Cuando llegas a la orilla de un cenote, una chispa con estela brinca por
	los pilares buenos, de uno en uno, y cada pilar brilla un momento.
	Se muestra UNA sola vez por cenote y por jugador: si te caes y regresas,
	ya no se repite (hay que memorizarlo).

	Los pilares buenos traen el atributo "Camino" = número de columna (lo pone Cenote.luau).
	Todo lo que se ve aquí es local: los demás jugadores no ven tu estela.
]]
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local jugador = Players.LocalPlayer

-- Cuartos de los dos templos: el normal (Templo) y el de la carrera (TemploCarrera)
local function todosLosCuartos(): { Instance }
	local lista = {}
	for _, nombre in ipairs({ "Templo", "TemploCarrera" }) do
		local templo = workspace:FindFirstChild(nombre)
		if templo then
			for _, cuarto in ipairs(templo:GetChildren()) do
				table.insert(lista, cuarto)
			end
		end
	end
	return lista
end

local POR_SALTO = 0.42 -- segundos que tarda la chispa en brincar de un pilar al siguiente
local ALTO_SALTO = 2.5
local COLOR = Color3.fromRGB(255, 215, 110)
local COLOR_FIN = Color3.fromRGB(90, 230, 210)

-- Cenotes que ya te enseñaron el camino. Tabla normal (no débil): con llaves
-- débiles Roblox puede soltar la entrada aunque el cuarto siga ahí, y la estela
-- se repetía al alejarte y volver. Se limpia cuando el cuarto se destruye.
local vistos: { [Instance]: boolean } = {}

local function avisar(texto: string, segundos: number)
	local gui = jugador:FindFirstChildOfClass("PlayerGui")
	local t = gui and gui:FindFirstChild("Avisos") and gui.Avisos:FindFirstChild("Texto") :: TextLabel?
	if not t then
		return
	end
	t.Text = texto
	local id = (t:GetAttribute("IdLocal") or 0) + 1
	t:SetAttribute("IdLocal", id)
	task.delay(segundos, function()
		if t:GetAttribute("IdLocal") == id and t.Text == texto then
			t.Text = ""
		end
	end)
end

local function brillo(tapa: BasePart)
	local d = math.min(tapa.Size.Y, tapa.Size.Z)
	local disco = Instance.new("Part")
	disco.Name = "BrilloCamino"
	disco.Shape = Enum.PartType.Cylinder
	disco.Size = Vector3.new(0.1, d + 0.2, d + 0.2)
	disco.CFrame = CFrame.new(tapa.Position + Vector3.new(0, tapa.Size.X / 2 + 0.06, 0)) * CFrame.Angles(0, 0, math.rad(90))
	disco.Material = Enum.Material.Neon
	disco.Color = COLOR
	disco.Transparency = 0.2
	disco.Anchored = true
	disco.CanCollide = false
	disco.CanQuery = false
	disco.CanTouch = false
	disco.CastShadow = false
	disco.Parent = workspace
	TweenService:Create(disco, TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Transparency = 1 }):Play()
	task.delay(1.7, function()
		disco:Destroy()
	end)
end

local function mostrar(cuarto: Instance, desde: number)
	local tapas: { BasePart } = {}
	for _, p in ipairs(cuarto:GetChildren()) do
		if p:IsA("BasePart") and p:GetAttribute("Camino") then
			table.insert(tapas, p)
		end
	end
	if #tapas == 0 then
		return
	end
	table.sort(tapas, function(a, b)
		return a:GetAttribute("Camino") < b:GetAttribute("Camino")
	end)

	avisar("¡Fíjate en la luz: te enseña el camino una sola vez!", 4)

	local chispa = Instance.new("Part")
	chispa.Name = "EstelaCamino"
	chispa.Shape = Enum.PartType.Ball
	chispa.Size = Vector3.new(0.6, 0.6, 0.6)
	chispa.Material = Enum.Material.Neon
	chispa.Color = COLOR
	chispa.Anchored = true
	chispa.CanCollide = false
	chispa.CanQuery = false
	chispa.CanTouch = false
	chispa.CastShadow = false
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, 0.25, 0)
	a0.Parent = chispa
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -0.25, 0)
	a1.Parent = chispa
	local estela = Instance.new("Trail")
	estela.Attachment0 = a0
	estela.Attachment1 = a1
	estela.Lifetime = 0.7
	estela.LightEmission = 1
	estela.FaceCamera = true
	estela.Color = ColorSequence.new(COLOR, COLOR_FIN)
	estela.Transparency = NumberSequence.new(0, 1)
	estela.WidthScale = NumberSequence.new(1, 0.2)
	estela.Parent = chispa
	local luz = Instance.new("PointLight")
	luz.Color = COLOR
	luz.Range = 8
	luz.Brightness = 2
	luz.Shadows = false
	luz.Parent = chispa

	-- Puntos por donde pasa: orilla de salida, cada pilar bueno y orilla de llegada
	local puntos = { Vector3.new(desde + 1.5, 2.6, 0) }
	for _, t in ipairs(tapas) do
		table.insert(puntos, t.Position + Vector3.new(0, 1, 0))
	end
	local ultimo = puntos[#puntos]
	table.insert(puntos, Vector3.new(ultimo.X + 6, 2.6, 0))

	chispa.CFrame = CFrame.new(puntos[1])
	chispa.Parent = workspace
	task.wait(0.6)

	for i = 2, #puntos do
		local a, b = puntos[i - 1], puntos[i]
		local t0 = os.clock()
		while true do
			local f = math.min((os.clock() - t0) / POR_SALTO, 1)
			local pos = a:Lerp(b, f) + Vector3.new(0, ALTO_SALTO * 4 * f * (1 - f), 0)
			chispa.CFrame = CFrame.new(pos)
			if f >= 1 then
				break
			end
			RunService.RenderStepped:Wait()
		end
		local tapa = tapas[i - 1]
		if tapa and tapa.Parent then
			brillo(tapa)
		end
	end

	TweenService:Create(chispa, TweenInfo.new(0.6), { Transparency = 1 }):Play()
	TweenService:Create(luz, TweenInfo.new(0.6), { Brightness = 0 }):Play()
	task.wait(0.8)
	chispa:Destroy()
end

while true do
	task.wait(0.25)
	local raiz = jugador.Character and jugador.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if raiz then
		local x = raiz.Position.X
		for _, cuarto in ipairs(todosLosCuartos()) do
			local desde = cuarto:GetAttribute("Desde")
			if not vistos[cuarto] and type(desde) == "number" and string.find(cuarto.Name, "Cenote", 1, true) and x > desde - 8 and x < desde + 4 then
				vistos[cuarto] = true
				cuarto.Destroying:Once(function()
					vistos[cuarto] = nil
				end)
				task.spawn(mostrar, cuarto, desde)
			end
		end
	end
end

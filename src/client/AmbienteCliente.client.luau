--[[
	AmbienteCliente — LocalScript (StarterPlayer > StarterPlayerScripts)

	Sonido de ambiente de cada cuarto, solo en tu pantalla y en 2D:
	agua en el cenote, viento en el cuarto oscuro, madera en el puente, etc.
	Cada carpeta de cuarto del templo trae los atributos SonidoAmbiente,
	VolumenAmbiente, Desde y Hasta (los pone el Generador). Al cambiar de
	cuarto, el sonido anterior se apaga poco a poco y entra el nuevo.

	Usa la Audio API: un AudioPlayer por sonido, conectado con un Wire a
	un AudioDeviceOutput (sale directo a las bocinas, sin posición).
]]
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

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

local FUNDIDO = TweenInfo.new(1.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)

local salida = Instance.new("AudioDeviceOutput")
salida.Name = "SalidaAmbiente"
salida.Parent = script

-- Un reproductor por ID (se reusan: varios cuartos pueden tener el mismo sonido)
local reproductores: { [string]: AudioPlayer } = {}

local function reproductor(id: string): AudioPlayer
	local r = reproductores[id]
	if r then
		return r
	end
	r = Instance.new("AudioPlayer")
	r.Name = "Ambiente"
	r.Asset = id
	r.Looping = true
	r.Volume = 0
	r.Parent = script
	local cable = Instance.new("Wire")
	cable.SourceInstance = r
	cable.TargetInstance = salida
	cable.Parent = r
	reproductores[id] = r
	return r
end

local function cuartoEn(x: number): Instance?
	for _, cuarto in ipairs(todosLosCuartos()) do
		local desde, hasta = cuarto:GetAttribute("Desde"), cuarto:GetAttribute("Hasta")
		if type(desde) == "number" and type(hasta) == "number" and x >= desde and x < hasta then
			return cuarto
		end
	end
	return nil
end

local actual: string? = nil -- ID que suena ahora

local function cambiar(id: string?, volumen: number)
	if id == actual then
		return
	end
	-- Apaga el anterior
	if actual then
		local viejo = reproductores[actual]
		local t = TweenService:Create(viejo, FUNDIDO, { Volume = 0 })
		t:Play()
		t.Completed:Connect(function()
			if viejo.Volume == 0 then
				viejo:Stop()
			end
		end)
	end
	actual = id
	if id then
		local r = reproductor(id)
		if not r.IsPlaying then
			r:Play()
		end
		TweenService:Create(r, FUNDIDO, { Volume = volumen }):Play()
	end
end

while true do
	local personaje = jugador.Character
	local raiz = personaje and personaje:FindFirstChild("HumanoidRootPart") :: BasePart?
	local cuarto = raiz and cuartoEn(raiz.Position.X)
	local id = cuarto and cuarto:GetAttribute("SonidoAmbiente")
	if type(id) == "string" and id ~= "" then
		local volumen = cuarto:GetAttribute("VolumenAmbiente")
		cambiar(id, if type(volumen) == "number" then volumen else 0.4)
	else
		cambiar(nil, 0)
	end
	task.wait(0.3)
end

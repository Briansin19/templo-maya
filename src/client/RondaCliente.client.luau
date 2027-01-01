--[[
	RondaCliente — LocalScript (StarterPlayer > StarterPlayerScripts)

	Cuando alguien abre el tesoro, el servidor pone en workspace el atributo
	DerrumbeEn (la hora del servidor en que se derrumba el templo). Aquí se
	muestra la cuenta regresiva grande y, en los últimos segundos, tiembla
	la cámara. Cuando el atributo se borra, todo se quita.
]]
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local jugador = Players.LocalPlayer

local SEGUNDOS_TEMBLOR = 5 -- igual que en el servidor
local TEMBLOR_MAX = 0.35 -- studs que se mueve la cámara al final

local DORADO = Color3.fromRGB(255, 215, 120)
local ROJO = Color3.fromRGB(255, 60, 40)
local CONTORNO = Color3.fromRGB(40, 20, 5)

local gui = Instance.new("ScreenGui")
gui.Name = "CuentaRegresiva"
gui.ResetOnSpawn = false
gui.Enabled = false
gui.DisplayOrder = 4

local titulo = Instance.new("TextLabel")
titulo.AnchorPoint = Vector2.new(0.5, 0)
titulo.Position = UDim2.fromScale(0.5, 0.19)
titulo.Size = UDim2.fromScale(0.6, 0.04)
titulo.BackgroundTransparency = 1
titulo.Font = Enum.Font.Fantasy
titulo.TextScaled = true
titulo.TextColor3 = DORADO
titulo.TextStrokeColor3 = CONTORNO
titulo.TextStrokeTransparency = 0
titulo.Text = "El templo se derrumba en"
titulo.Parent = gui

local numero = Instance.new("TextLabel")
numero.AnchorPoint = Vector2.new(0.5, 0)
numero.Position = UDim2.fromScale(0.5, 0.235) -- termina antes de 0.42, donde empieza el resumen
numero.Size = UDim2.fromScale(0.2, 0.11)
numero.BackgroundTransparency = 1
numero.Font = Enum.Font.Fantasy
numero.TextScaled = true
numero.TextColor3 = DORADO
numero.TextStrokeColor3 = CONTORNO
numero.TextStrokeTransparency = 0
numero.Parent = gui

gui.Parent = jugador:WaitForChild("PlayerGui")

local rng = Random.new()
local temblando: Humanoid? = nil

local function dejarDeTemblar()
	if temblando and temblando.Parent then
		temblando.CameraOffset = Vector3.zero
	end
	temblando = nil
end

RunService.RenderStepped:Connect(function()
	local fin = workspace:GetAttribute("DerrumbeEn")
	-- Quien está en la carrera (lobby o corriendo) no ve el derrumbe del templo normal
	if type(fin) ~= "number" or jugador:GetAttribute("EnCarrera") then
		if gui.Enabled then
			gui.Enabled = false
			dejarDeTemblar()
		end
		return
	end

	local quedan = math.max(0, fin - workspace:GetServerTimeNow())
	gui.Enabled = true
	numero.Text = tostring(math.ceil(quedan))
	-- Rojo y latiendo en los últimos segundos
	local final = quedan <= SEGUNDOS_TEMBLOR
	numero.TextColor3 = if final then ROJO else DORADO
	local pulso = if final then 1 + 0.25 * math.abs(math.sin(quedan * math.pi)) else 1
	numero.Size = UDim2.fromScale(0.2 * pulso, 0.12 * pulso)

	-- Temblor: cada vez más fuerte mientras se acaba el tiempo
	local humanoide = jugador.Character and jugador.Character:FindFirstChildOfClass("Humanoid")
	if final and humanoide then
		local fuerza = TEMBLOR_MAX * (1 - quedan / SEGUNDOS_TEMBLOR)
		humanoide.CameraOffset = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), rng:NextNumber(-1, 1)) * fuerza
		temblando = humanoide
	else
		dejarDeTemblar()
	end
end)

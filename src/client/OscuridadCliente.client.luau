--[[
	OscuridadCliente — LocalScript (StarterPlayer > StarterPlayerScripts)

	Mientras el jugador está dentro de un cuarto marcado como oscuro
	(Folder del templo con el atributo Oscuro = true y su tramo Desde/Hasta en X),
	baja la luz ambiente SOLO en su pantalla. Al salir, la regresa como estaba.
	Así la luz que se cuela de los cuartos vecinos casi no se nota.
]]
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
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

local OSCURO = {
	Ambient = Color3.fromRGB(6, 5, 4),
	OutdoorAmbient = Color3.fromRGB(8, 6, 5),
	ExposureCompensation = -0.4,
}
local TRANSICION = TweenInfo.new(1.2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)

local original: { [string]: any }? = nil -- cómo estaba la luz antes de entrar
local tween: Tween? = nil

local function cambiarA(valores: { [string]: any })
	if tween then
		tween:Cancel()
	end
	tween = TweenService:Create(Lighting, TRANSICION, valores)
	tween:Play()
end

local function dentroDeCuartoOscuro(x: number): boolean
	for _, cuarto in ipairs(todosLosCuartos()) do
		if cuarto:GetAttribute("Oscuro") then
			local desde, hasta = cuarto:GetAttribute("Desde"), cuarto:GetAttribute("Hasta")
			if type(desde) == "number" and type(hasta) == "number" and x > desde + 1 and x < hasta - 1 then
				return true
			end
		end
	end
	return false
end

while true do
	local personaje = jugador.Character
	local raiz = personaje and personaje:FindFirstChild("HumanoidRootPart") :: BasePart?
	local dentro = raiz ~= nil and dentroDeCuartoOscuro(raiz.Position.X)

	if dentro and not original then
		original = {
			Ambient = Lighting.Ambient,
			OutdoorAmbient = Lighting.OutdoorAmbient,
			ExposureCompensation = Lighting.ExposureCompensation,
		}
		cambiarA(OSCURO)
	elseif not dentro and original then
		cambiarA(original)
		original = nil
	end
	task.wait(0.2)
end

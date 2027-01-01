--[[
	LucesCliente — LocalScript (StarterPlayer > StarterPlayerScripts)

	Ahorra trabajo a la tarjeta de video, solo en tu pantalla:
	- Las luces del templo que están lejos de la cámara se apagan (con la
	  neblina no se verían de todos modos).
	- Solo las luces cercanas proyectan sombra (las sombras son lo más caro).
	El servidor nunca toca Enabled ni Shadows después de crear la luz, así que
	aquí se pueden cambiar sin pelearse con él.
]]
local Players = game:GetService("Players")

local DISTANCIA_PRENDIDA = 110 -- más lejos que esto: apagada
local DISTANCIA_SOMBRA = 45 -- más lejos que esto: sin sombra
local CADA = 0.25 -- segundos entre revisiones (rápido: la cinemática de la carrera mueve la cámara lejos)

local _ = Players.LocalPlayer

-- Si la luz tenía sombra al crearse (para devolvérsela al acercarte)
local conSombra: { [Light]: boolean } = setmetatable({}, { __mode = "k" }) :: any

local function posicionDe(luz: Light): Vector3?
	local padre = luz.Parent
	if padre and padre:IsA("BasePart") then
		return padre.Position
	elseif padre and padre:IsA("Attachment") then
		return padre.WorldPosition
	end
	return nil
end

-- Luces de cada templo (el normal y el de la carrera); la lista de cada uno se
-- rehace cuando sale un templo nuevo con ese nombre
local NOMBRES = { "Templo", "TemploCarrera", "LobbyCarrera" }
type Vigilado = { templo: Instance, luces: { Light }, conexion: RBXScriptConnection }
local vigilados: { [string]: Vigilado } = {}

local function vigilar(nombre: string, templo: Instance)
	local viejo = vigilados[nombre]
	if viejo then
		viejo.conexion:Disconnect()
	end
	local luces: { Light } = {}
	local function agregar(d: Instance)
		if d:IsA("Light") then
			table.insert(luces, d)
			conSombra[d] = d.Shadows
		end
	end
	for _, d in ipairs(templo:GetDescendants()) do
		agregar(d)
	end
	vigilados[nombre] = { templo = templo, luces = luces, conexion = templo.DescendantAdded:Connect(agregar) }
end

while true do
	for _, nombre in ipairs(NOMBRES) do
		local templo = workspace:FindFirstChild(nombre)
		local v = vigilados[nombre]
		if templo and (not v or v.templo ~= templo) then
			vigilar(nombre, templo)
		elseif not templo and v then
			v.conexion:Disconnect()
			vigilados[nombre] = nil
		end
	end
	local camara = workspace.CurrentCamera
	if camara then
		local ojo = camara.CFrame.Position
		for _, v in pairs(vigilados) do
			for _, d in ipairs(v.luces) do
				if d.Parent then
					local p = posicionDe(d)
					if p then
						local distancia = (p - ojo).Magnitude
						local prender = distancia < DISTANCIA_PRENDIDA
						if d.Enabled ~= prender then
							d.Enabled = prender
						end
						local sombra = conSombra[d] and distancia < DISTANCIA_SOMBRA
						if d.Shadows ~= sombra then
							d.Shadows = sombra
						end
					end
				end
			end
		end
	end
	task.wait(CADA)
end

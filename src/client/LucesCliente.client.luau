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
local CADA = 0.4 -- segundos entre revisiones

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

-- Lista de luces del templo actual (se rehace cuando sale un templo nuevo)
local luces: { Light } = {}
local temploActual: Instance? = nil
local conexion: RBXScriptConnection? = nil

local function agregar(d: Instance)
	if d:IsA("Light") then
		table.insert(luces, d)
		conSombra[d] = d.Shadows
	end
end

local function vigilar(templo: Instance)
	if conexion then
		conexion:Disconnect()
	end
	table.clear(luces)
	temploActual = templo
	for _, d in ipairs(templo:GetDescendants()) do
		agregar(d)
	end
	conexion = templo.DescendantAdded:Connect(agregar)
end

while true do
	local templo = workspace:FindFirstChild("Templo")
	if templo and templo ~= temploActual then
		vigilar(templo)
	end
	local camara = workspace.CurrentCamera
	if templo and camara then
		local ojo = camara.CFrame.Position
		for _, d in ipairs(luces) do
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
	task.wait(CADA)
end

--[[
	VientoCliente — LocalScript (StarterPlayer > StarterPlayerScripts)

	Ráfagas del PuenteColgante. El servidor pone en la carpeta del cuarto:
	  RafagaDir (+1 / -1 en Z), RafagaFuerza (studs/s),
	  RafagaInicio y RafagaFin (hora del servidor).
	Mientras dure la ráfaga y estés sobre el puente, aquí se empuja a tu
	personaje de lado. Se hace en el cliente porque tu computadora es la que
	mueve a tu personaje (desde el servidor no se le puede empujar).
	Caminar contra el viento (A/D) lo compensa de sobra; si no haces nada,
	te saca del puente.
]]
local Players = game:GetService("Players")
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

local SUBE = 0.25 -- segundos en que el empuje llega a su fuerza completa

local function rafagaEn(x: number): (number, number, number, number)
	for _, cuarto in ipairs(todosLosCuartos()) do
		local dir = cuarto:GetAttribute("RafagaDir")
		local desde, hasta = cuarto:GetAttribute("Desde"), cuarto:GetAttribute("Hasta")
		-- Solo sobre el puente (RafagaDesde/RafagaHasta), no en las orillas de piedra
		desde = cuarto:GetAttribute("RafagaDesde") or desde
		hasta = cuarto:GetAttribute("RafagaHasta") or hasta
		if type(dir) == "number" and type(desde) == "number" and type(hasta) == "number" and x > desde and x < hasta then
			return dir, cuarto:GetAttribute("RafagaFuerza") or 0, cuarto:GetAttribute("RafagaInicio") or 0, cuarto:GetAttribute("RafagaFin") or 0
		end
	end
	return 0, 0, 0, 0
end

RunService.Heartbeat:Connect(function(dt)
	local personaje = jugador.Character
	local raiz = personaje and personaje:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoide = personaje and personaje:FindFirstChildOfClass("Humanoid")
	if not raiz or not humanoide or humanoide.Health <= 0 then
		return
	end
	local p = raiz.Position
	local dir, fuerza, inicio, fin = rafagaEn(p.X)
	if dir == 0 then
		return
	end
	local ahora = workspace:GetServerTimeNow()
	-- Solo sobre el puente (no en las orillas de piedra ni ya cayendo)
	if ahora < inicio or ahora > fin or p.Y < -3 then
		return
	end
	local subida = math.clamp((ahora - inicio) / SUBE, 0, 1)
	raiz.CFrame += Vector3.new(0, 0, dir * fuerza * subida * dt)
end)

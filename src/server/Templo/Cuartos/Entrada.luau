-- Entrada: donde aparecen los jugadores al empezar la ronda
local Util = require(script.Parent.Parent.Util)

local Entrada = {}
Entrada.largo = 20

function Entrada.construir(ctx, carpeta: Folder, x0: number)
	Util.sala(carpeta, x0, Entrada.largo, { muroInicio = true })

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "EntradaTemplo"
	spawn.Anchored = true
	spawn.Size = Vector3.new(6, 1, 6)
	spawn.CFrame = CFrame.lookAt(Vector3.new(x0 + 6, 1.5, 0), Vector3.new(x0 + 7, 1.5, 0)) -- mira hacia el fondo
	spawn.Color = Util.COLOR.PIEDRA
	spawn.Material = Enum.Material.Slate
	spawn.Duration = 0 -- sin escudo al aparecer
	spawn.Neutral = true
	spawn.Parent = carpeta
end

return Entrada

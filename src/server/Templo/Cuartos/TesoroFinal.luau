-- TesoroFinal: el cofre del fondo. Abrirlo da oro y termina la ronda.
local Util = require(script.Parent.Parent.Util)
local Sonidos = require(script.Parent.Parent.Sonidos)

local TesoroFinal = {}
TesoroFinal.largo = 24

local ORO_TESORO = 100

function TesoroFinal.construir(ctx, carpeta: Folder, x0: number)
	local C = Util.COLOR
	Util.sala(carpeta, x0, TesoroFinal.largo, { muroFinal = true })

	local xT = x0 + 14
	Util.pieza(carpeta, "Altar", Vector3.new(8, 1.5, 8), CFrame.new(xT, 1.75, 0), C.PIEDRA, Enum.Material.Sandstone)
	local cofre = Util.pieza(carpeta, "Cofre", Vector3.new(4, 2.5, 3), CFrame.new(xT, 3.75, 0), Color3.fromRGB(110, 70, 35), Enum.Material.Wood)
	Util.pieza(carpeta, "Tapa", Vector3.new(4.2, 0.6, 3.2), CFrame.new(xT, 5.3, 0), C.GLIFO, Enum.Material.Metal)

	local brillo = Instance.new("Sparkles")
	brillo.SparkleColor = C.GLIFO
	brillo.Parent = cofre

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Abrir"
	prompt.ObjectText = "Tesoro maya"
	prompt.HoldDuration = 0.5
	prompt.MaxActivationDistance = 10
	prompt.Parent = cofre

	local yaAbrieron: { [Player]: boolean } = {}
	prompt.Triggered:Connect(function(jugador)
		if yaAbrieron[jugador] then
			return
		end
		yaAbrieron[jugador] = true
		ctx.jugadores.darOro(jugador, ORO_TESORO)
		Sonidos.en(cofre, "cofre")

		local r = ctx.jugadores.llegoAlTesoro(jugador)
		if r then
			local lineaTiempo = "Tiempo: " .. Util.formatoTiempo(r.tiempo)
			if r.record and r.rondas > 1 then
				lineaTiempo ..= "  ¡Nuevo récord!"
			end
			Util.resumen(jugador, "¡Encontraste el tesoro!", {
				lineaTiempo,
				"Muertes: " .. r.muertes,
				"Oro ganado: +" .. r.oro,
				"Mejor tiempo: " .. Util.formatoTiempo(r.mejorTiempo) .. "  ·  Tesoros: " .. r.rondas,
			}, 8)
		end
		ctx.alTerminar(jugador, r) -- r = tiempo y muertes, para la tabla de la ronda
	end)
end

return TesoroFinal

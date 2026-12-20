-- Descanso: checkpoint + una vasija con un poco de oro
local Util = require(script.Parent.Parent.Util)
local Sonidos = require(script.Parent.Parent.Sonidos)

local Descanso = {}
Descanso.largo = 20

local ORO_VASIJA = 25

function Descanso.construir(ctx, carpeta: Folder, x0: number)
	local C = Util.COLOR
	Util.sala(carpeta, x0, Descanso.largo)

	local numero = ctx.siguienteCheckpoint()
	local xC = x0 + 8

	local placa = Util.pieza(carpeta, "Checkpoint", Vector3.new(6, 0.4, 10), CFrame.new(xC, 1.2, 0), C.GLIFO, Enum.Material.Neon)
	placa.CanCollide = false
	Util.etiqueta(placa, "Checkpoint")

	local reaparecer = CFrame.lookAt(Vector3.new(xC, 4, 0), Vector3.new(xC + 1, 4, 0))
	placa.Touched:Connect(function(parte)
		local jugador = Util.jugadorDe(parte)
		if jugador and ctx.jugadores.ponerCheckpoint(jugador, reaparecer, numero) then
			Util.aviso("Checkpoint " .. numero, 2, jugador)
			Sonidos.en(placa, "checkpoint", 30)
		end
	end)

	-- Vasija con oro (una vez por jugador)
	-- Los cilindros de Roblox van acostados en X; se giran 90° para que quede de pie
	local vasija = Util.pieza(
		carpeta,
		"Vasija",
		Vector3.new(2, 1.6, 1.6),
		CFrame.new(x0 + 15, 2, -5) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(150, 80, 45),
		Enum.Material.Sand
	)
	vasija.Shape = Enum.PartType.Cylinder

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Revisar"
	prompt.ObjectText = "Vasija"
	prompt.HoldDuration = 0.3
	prompt.MaxActivationDistance = 8
	prompt.Parent = vasija

	local yaRevisaron: { [Player]: boolean } = {}
	prompt.Triggered:Connect(function(jugador)
		if yaRevisaron[jugador] then
			Util.aviso("Ya está vacía", 1.5, jugador)
			return
		end
		yaRevisaron[jugador] = true
		ctx.jugadores.darOro(jugador, ORO_VASIJA)
		Sonidos.en(vasija, "monedas", 30)
		Util.aviso("+" .. ORO_VASIJA .. " oro", 2, jugador)
	end)
end

return Descanso

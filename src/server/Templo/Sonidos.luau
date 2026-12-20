--[[
	Sonidos: todos los audios del juego en un solo lugar.

	Cada entrada es un ID de la Creator Store ("rbxassetid://123...").
	Si un ID está vacío, ese sonido simplemente no suena (no da error),
	así se pueden ir llenando poco a poco.
]]
local Debris = game:GetService("Debris")

local Sonidos = {}

Sonidos.IDS = {
	-- Bucles
	ambiente = "rbxassetid://9112795463", -- cueva: viento grave, goteo lejano (suena en todo el mapa)
	antorcha = "rbxassetid://121113514638190", -- fuego crepitando (solo se oye cerca de cada antorcha)

	-- Trampas
	lanzas = "rbxassetid://9116814072", -- metal raspando / golpe seco al salir las lanzas
	piedraHunde = "rbxassetid://9118615307", -- piedra que se rompe o se hunde
	chapuzon = "rbxassetid://9120585252", -- caer al agua

	-- Acertijo
	losaBien = "rbxassetid://9118628895", -- clic de piedra / tono suave al acertar
	losaMal = "rbxassetid://9125484700", -- golpe grave al equivocarse
	derrumbe = "rbxassetid://9118693443", -- piedras cayendo
	puertaPiedra = "rbxassetid://9118582680", -- piedra pesada arrastrándose

	-- Recompensas
	checkpoint = "rbxassetid://9116395089", -- campanita o tono místico
	monedas = "rbxassetid://9113849583", -- monedas
	cofre = "rbxassetid://9120873624", -- cofre abriéndose / fanfarria corta
}

-- Volumen base por sonido (0 a 1). Lo que no esté aquí usa 0.6.
local VOLUMEN = {
	ambiente = 0.35,
	antorcha = 0.25,
	lanzas = 0.5,
}

local function crear(nombre: string, padre: Instance): Sound?
	local id = Sonidos.IDS[nombre]
	if not id or id == "" then
		return nil
	end
	local s = Instance.new("Sound")
	s.Name = "Sonido_" .. nombre
	s.SoundId = id
	s.Volume = VOLUMEN[nombre] or 0.6
	s.Parent = padre
	return s
end

-- Suena una vez en la posición de una parte (se oye más fuerte de cerca)
function Sonidos.en(parte: BasePart, nombre: string, alcance: number?)
	local s = crear(nombre, parte)
	if not s then
		return
	end
	s.RollOffMaxDistance = alcance or 80
	s:Play()
	Debris:AddItem(s, 15)
end

-- Bucle pegado a una parte (p. ej. el fuego de una antorcha)
function Sonidos.bucle(parte: BasePart, nombre: string, alcance: number?)
	local s = crear(nombre, parte)
	if not s then
		return
	end
	s.Looped = true
	s.RollOffMinDistance = 2
	s.RollOffMaxDistance = alcance or 20
	-- Empieza en un punto al azar para que no todas las antorchas suenen igual
	s.TimePosition = math.random() * 2
	s:Play()
end

-- Sonido ambiente para todo el mapa (se llama una sola vez al iniciar)
function Sonidos.ambiente()
	local s = crear("ambiente", workspace)
	if not s then
		return
	end
	s.Looped = true
	s:Play()
end

return Sonidos

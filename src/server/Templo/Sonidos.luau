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

	-- Retos nuevos
	siseo = "rbxassetid://9119303588", -- serpiente: cascabel y siseo
	rugido = "rbxassetid://9113980319", -- criatura grande rugiendo (Kukulkán despierta)
	tablaRompe = "rbxassetid://9125407239", -- madera que cruje y se rompe
	madera = "rbxassetid://9126263691", -- crujido de madera (al pisar el puente)
	viento = "rbxassetid://105585374282271", -- ráfaga de viento (puente)
}

-- Ambiente de cada cuarto: lo toca AmbienteCliente (en 2D) mientras estás dentro.
-- El Generador lo pone en el atributo SonidoAmbiente de la carpeta del cuarto.
Sonidos.AMBIENTE_CUARTO = {
	Entrada = { id = "rbxassetid://9114894515", volumen = 0.25 }, -- selva de noche: insectos y brisa
	Descanso = { id = "rbxassetid://9114894515", volumen = 0.3 },
	Cenote = { id = "rbxassetid://9120505101", volumen = 0.6 }, -- agua que escurre en una cueva
	CuartoOscuro = { id = "rbxassetid://9118747853", volumen = 0.45 }, -- viento grave
	PuenteColgante = { id = "rbxassetid://9120832471", volumen = 0.5 }, -- madera crujiendo
	Kukulkan = { id = "rbxassetid://9119303588", volumen = 0.2 }, -- cascabel de serpiente
	SalidaCarrera = { id = "rbxassetid://9114894515", volumen = 0.25 },
	MetaCarrera = { id = "rbxassetid://9114894515", volumen = 0.25 },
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

-- Suena una vez en la posición de una parte (se oye más fuerte de cerca).
-- duracion: córtalo antes (para audios largos de los que solo se quiere el principio)
function Sonidos.en(parte: BasePart, nombre: string, alcance: number?, duracion: number?)
	local s = crear(nombre, parte)
	if not s then
		return
	end
	s.RollOffMaxDistance = alcance or 80
	s:Play()
	Debris:AddItem(s, duracion or 15)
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

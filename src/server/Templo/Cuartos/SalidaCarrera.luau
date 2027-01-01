--[[
	SalidaCarrera: la línea de arranque del modo carrera.
	Cuatro carriles marcados en el piso y una reja de barras que cierra el
	paso. Carrera.luau pone a cada corredor en su carril y baja la reja
	(las barras se llaman "BarraReja") cuando termina el 3-2-1.
]]
local Util = require(script.Parent.Parent.Util)

local SalidaCarrera = {}
SalidaCarrera.largo = 24
SalidaCarrera.X_CARRIL = 9 -- desde el inicio del cuarto: donde se para cada corredor
SalidaCarrera.X_REJA = 15
SalidaCarrera.CARRILES = { -5.4, -1.8, 1.8, 5.4 }

local COLORES_CARRIL = {
	Color3.fromRGB(230, 70, 60),
	Color3.fromRGB(70, 140, 230),
	Color3.fromRGB(90, 200, 90),
	Color3.fromRGB(240, 200, 60),
}

function SalidaCarrera.construir(_ctx, carpeta: Folder, x0: number)
	local C = Util.COLOR
	local W, H = Util.ANCHO, Util.ALTO
	Util.sala(carpeta, x0, SalidaCarrera.largo, { muroInicio = true })

	-- Carriles: una placa de color por corredor
	for i, z in ipairs(SalidaCarrera.CARRILES) do
		local placa = Util.pieza(carpeta, "Carril", Vector3.new(4, 0.12, 3), CFrame.new(x0 + SalidaCarrera.X_CARRIL, 1.06, z), COLORES_CARRIL[i], Enum.Material.Neon)
		placa.CanCollide = false
		placa.CanQuery = false
		placa.CastShadow = false
	end
	-- Línea de salida
	local linea = Util.pieza(carpeta, "LineaSalida", Vector3.new(0.5, 0.1, W), CFrame.new(x0 + SalidaCarrera.X_REJA - 1.5, 1.05, 0), Color3.fromRGB(240, 235, 220), Enum.Material.SmoothPlastic)
	linea.CanCollide = false

	-- Reja: barras de piedra y bronce de lado a lado, con dintel encima
	local xR = x0 + SalidaCarrera.X_REJA
	local ALTO_REJA = 10
	local barras = 13
	for i = 0, barras - 1 do
		local z = -W / 2 + 0.6 + i * (W - 1.2) / (barras - 1)
		local barra = Util.pieza(carpeta, "BarraReja", Vector3.new(0.5, ALTO_REJA, 0.5), CFrame.new(xR, 1 + ALTO_REJA / 2, z), C.GLIFO:Lerp(C.PIEDRA_OSCURA, 0.45), Enum.Material.Metal)
		barra.CastShadow = false
	end
	for _, y in ipairs({ 4, 8 }) do
		Util.pieza(carpeta, "BarraReja", Vector3.new(0.4, 0.4, W), CFrame.new(xR, y, 0), C.GLIFO:Lerp(C.PIEDRA_OSCURA, 0.45), Enum.Material.Metal)
	end
	Util.pieza(carpeta, "DintelReja", Vector3.new(2, 2, W), CFrame.new(xR, 1 + ALTO_REJA + 1, 0), C.PIEDRA_OSCURA, Enum.Material.Sandstone)
	-- Relleno entre el dintel y el techo
	local alto = H - ALTO_REJA - 2
	if alto > 0 then
		Util.pieza(carpeta, "MuroReja", Vector3.new(2, alto, W), CFrame.new(xR, 1 + ALTO_REJA + 2 + alto / 2, 0), C.PIEDRA, Enum.Material.Sandstone)
	end
end

return SalidaCarrera

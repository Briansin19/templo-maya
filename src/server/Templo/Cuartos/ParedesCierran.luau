--[[
	ParedesCierran: un tramo del pasillo con muros de piedra llenos de púas.
	Al cruzar la marca del principio, los dos muros empiezan a juntarse
	(primero despacio y luego más rápido). Hay dos huecos en el piso que
	hay que brincar. Si los muros se juntan contigo adentro, mueres.
	Luego se abren otra vez y el reto se rearma.
]]
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Util = require(script.Parent.Parent.Util)
local Sonidos = require(script.Parent.Parent.Sonidos)

local ParedesCierran = {}

local ENTRADA = 10 -- piso firme antes del tramo
local TRAMO = 44 -- largo del tramo con muros que se mueven
local SALIDA = 10
ParedesCierran.largo = ENTRADA + TRAMO + SALIDA

local CARA_REPOSO = 7.6 -- distancia del centro a la cara del muro cuando está abierto
local GROSOR = 1.5
local ALTO_MURO = 14
local PUA = 0.8 -- lo que salen las púas de la cara del muro
local MEDIO_HUECO_MORTAL = 1.8 -- si el espacio a cada lado del centro es menor que esto, aplasta

local CIERRE = 5.2 -- segundos para cerrarse del todo (con dificultad máxima: 4.6)
local CERRADO = 1.2 -- segundos que se queda cerrado
local APERTURA = 2.5
local REARMAR = 1.5

local HUECO = 4 -- ancho de cada hueco del piso
local COLOR_MURO = Color3.fromRGB(105, 85, 65)
local COLOR_PUA = Color3.fromRGB(60, 55, 50)
local COLOR_GRIETA = Color3.fromRGB(255, 120, 40)

function ParedesCierran.construir(ctx, carpeta: Folder, x0: number)
	local C = Util.COLOR
	local rng: Random = ctx.rng
	local largo = ParedesCierran.largo
	local cierre = CIERRE - 0.6 * (ctx.dificultad or 0)
	local xa = x0 + ENTRADA
	local xb = xa + TRAMO

	-- Sin antorchas en los muros (los muros que se mueven las taparían): se ponen afuera del tramo
	Util.sala(carpeta, x0, largo, { sinPiso = true, sinAntorchas = true })
	for _, lado in ipairs({ -1, 1 }) do
		Util.antorcha(carpeta, x0 + 5, lado)
		Util.antorcha(carpeta, x0 + largo - 5, lado)
	end

	-- Piso con dos huecos (sobre pozos)
	local huecos = {
		xa + 15 + rng:NextNumber(-2, 2),
		xa + 31 + rng:NextNumber(-2, 2),
	}
	local inicio = x0
	for _, h in ipairs(huecos) do
		local fin = h - HUECO / 2
		Util.pieza(carpeta, "Piso", Vector3.new(fin - inicio, 1, Util.ANCHO), CFrame.new((inicio + fin) / 2, 0.5, 0), C.PIEDRA_OSCURA, Enum.Material.Limestone)
		Util.pozo(carpeta, fin, HUECO)
		inicio = h + HUECO / 2
	end
	Util.pieza(carpeta, "Piso", Vector3.new(x0 + largo - inicio, 1, Util.ANCHO), CFrame.new((inicio + x0 + largo) / 2, 0.5, 0), C.PIEDRA_OSCURA, Enum.Material.Limestone)

	-- Marca de aviso en el piso
	local marca = Util.pieza(carpeta, "MarcaTrampa", Vector3.new(1, 0.1, Util.ANCHO), CFrame.new(xa, 1.05, 0), Color3.fromRGB(90, 30, 25), Enum.Material.Slate)
	marca.CanCollide = false

	-- Muros que se mueven: cada uno es un bloque con púas y grietas brillantes.
	-- Se guardan las piezas con su posición "abierta" para moverlas juntas.
	type Pieza = { parte: BasePart, base: CFrame, lado: number }
	local piezas: { Pieza } = {}
	local function agregar(parte: BasePart, lado: number)
		parte.CanTouch = false
		table.insert(piezas, { parte = parte, base = parte.CFrame, lado = lado })
	end

	for _, lado in ipairs({ -1, 1 }) do
		local zCara = lado * CARA_REPOSO
		local muro = Util.pieza(carpeta, "MuroMovil", Vector3.new(TRAMO, ALTO_MURO, GROSOR), CFrame.new((xa + xb) / 2, 1 + ALTO_MURO / 2, zCara + lado * GROSOR / 2), COLOR_MURO, Enum.Material.Slate)
		agregar(muro, lado)

		-- Grietas que brillan (dan luz al tramo y avisan que es trampa)
		for i = 0, 3 do
			local gx = xa + TRAMO * (0.125 + i * 0.25)
			local gy = if i % 2 == 0 then 4.8 else 8.5 -- a la altura de la vista, entre las púas
			local grieta = Util.pieza(carpeta, "GrietaBrillante", Vector3.new(6, 0.3, 0.1), CFrame.new(gx, gy, zCara - lado * 0.04) * CFrame.Angles(math.rad(rng:NextNumber(-12, 12)), 0, 0), COLOR_GRIETA, Enum.Material.Neon)
			grieta.CanCollide = false
			grieta.CanQuery = false
			if i % 2 == 0 then -- luz solo en las de abajo (con todas sobraba)
				local luz = Instance.new("PointLight")
				luz.Color = COLOR_GRIETA
				luz.Range = 12
				luz.Brightness = 1
				luz.Parent = grieta
			end
			agregar(grieta, lado)
		end

		-- Púas (rombos de piedra oscura que salen de la cara)
		for x = xa + 2, xb - 2, 4 do
			for _, y in ipairs({ 3, 6.5, 10 }) do
				local pua = Util.pieza(carpeta, "Pua", Vector3.new(0.7, 0.7, PUA * 2), CFrame.new(x + (if y == 6.5 then 2 else 0), y, zCara) * CFrame.Angles(0, 0, math.rad(45)), COLOR_PUA, Enum.Material.Slate)
				pua.CanCollide = false
				pua.CanQuery = false
				agregar(pua, lado)
			end
		end
	end

	local partes: { BasePart } = {}
	local cframes: { CFrame } = {}
	for i, p in ipairs(piezas) do
		partes[i] = p.parte
	end

	-- avance: 0 = abierto, 1 = cerrado (las caras se tocan en el centro)
	local function mover(avance: number)
		local d = CARA_REPOSO * avance
		for i, p in ipairs(piezas) do
			cframes[i] = p.base - Vector3.new(0, 0, p.lado * d)
		end
		workspace:BulkMoveTo(partes, cframes, Enum.BulkMoveMode.FireCFrameChanged)
	end

	local function aplastar(medioHueco: number)
		if medioHueco >= MEDIO_HUECO_MORTAL then
			return
		end
		for _, jugador in ipairs(Players:GetPlayers()) do
			local personaje = jugador.Character
			local raiz = personaje and personaje:FindFirstChild("HumanoidRootPart") :: BasePart?
			local humanoide = personaje and personaje:FindFirstChildOfClass("Humanoid")
			if raiz and humanoide and humanoide.Health > 0 then
				local p = raiz.Position
				if p.X > xa and p.X < xb and p.Y > -2 then
					humanoide.Health = 0
				end
			end
		end
	end

	local activo = false
	local function cerrar()
		activo = true
		Sonidos.en(piezas[1].parte, "puertaPiedra", 90)
		Sonidos.en(piezas[#piezas].parte, "puertaPiedra", 90)
		local t = 0
		local conexion
		conexion = RunService.Heartbeat:Connect(function(dt)
			if not carpeta.Parent then
				conexion:Disconnect()
				return
			end
			t += dt
			local avance
			if t < cierre then
				avance = (t / cierre) ^ 1.5 -- empieza despacio
			elseif t < cierre + CERRADO then
				avance = 1
			elseif t < cierre + CERRADO + APERTURA then
				avance = 1 - (t - cierre - CERRADO) / APERTURA
			else
				mover(0)
				conexion:Disconnect()
				task.delay(REARMAR, function()
					activo = false
				end)
				return
			end
			mover(avance)
			if t < cierre + CERRADO then
				aplastar(CARA_REPOSO * (1 - avance))
			end
		end)
	end

	-- Sensor: se activa al cruzar la marca hacia adelante
	local sensor = Util.pieza(carpeta, "SensorParedes", Vector3.new(1, 6, Util.ANCHO), CFrame.new(xa + 0.5, 4, 0), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic)
	sensor.Transparency = 1
	sensor.CanCollide = false
	sensor.CanQuery = false
	sensor.Touched:Connect(function(parte)
		if activo then
			return
		end
		local jugador = Util.jugadorDe(parte)
		local humanoide = jugador and Util.humanoideDe(parte)
		if jugador and humanoide and humanoide.Health > 0 and humanoide.MoveDirection.X > 0.3 then
			Util.aviso("¡Las paredes se cierran!", 2, jugador)
			cerrar()
		end
	end)
end

return ParedesCierran

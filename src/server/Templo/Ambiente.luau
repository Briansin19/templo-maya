--[[
	Ambiente: adornos que se agregan a cada cuarto DESPUÉS de construirlo.
	  - Objetos (vasijas, braseros, estatuas...) junto a los muros
	  - Vegetación: enredaderas que bajan por los muros, raíces del techo, musgo
	  - Rayos de luz que entran por grietas del techo

	Nada de esto debe estorbar los retos:
	  - Los objetos solo se ponen donde no chocan con ninguna pieza del cuarto
	    (salvo piso, muros y techo) y donde hay piso debajo.
	  - En los cuartos de reto los objetos no tienen colisión, para que nadie
	    los use de escalón para saltarse una trampa.
	  - Si un modelo de ServerStorage/Modelos no existe, simplemente no se pone.
]]
local ServerStorage = game:GetService("ServerStorage")

local Util = require(script.Parent.Util)

local Ambiente = {}

-- Cuartos sin reto: ahí los objetos sí chocan (se sienten sólidos)
local CUARTOS_TRANQUILOS = { Entrada = true, Descanso = true, TesoroFinal = true }
-- Cuartos con pozo en vez de piso normal (sin zócalo): nada de musgo en el
-- zócalo, y los objetos solo donde haya "Piso" firme debajo
local CUARTOS_CON_POZO = { Cenote = true, PisoDerrumbe = true, CuartoOscuro = true, PuenteColgante = true, ParedesCierran = true }
-- Cuartos donde algo se mueve pegado a los muros: sin objetos (y sin
-- vegetación en ParedesCierran, que quedaría atravesada por los muros)
local SIN_OBJETOS = { ParedesCierran = true, Kukulkan = true, SalidaCarrera = true, MetaCarrera = true }
local SIN_VEGETACION = { ParedesCierran = true }
-- Cuartos donde la oscuridad es parte del reto: sin rayos de luz
local CUARTOS_OSCUROS = { CuartoOscuro = true }

-- Objetos posibles. alto = altura final en studs; soloTranquilos = solo donde no hay reto
local OBJETOS = {
	{ modelo = "Vasija", alto = { 1.4, 2.2 }, peso = 3 },
	{ modelo = "Brasero", alto = { 2.4, 3 }, peso = 2, fuego = true },
	{ modelo = "Estatua", alto = { 4.5, 5.5 }, peso = 1, soloTranquilos = true },
	{ modelo = "CabezaSerpiente", alto = { 2, 2.6 }, peso = 1, soloTranquilos = true },
}

-- Piezas "de la caja" del cuarto: no cuentan como obstáculo
local ESTRUCTURA = {
	Piso = true, Losa = true, MuroIzq = true, MuroDer = true, MuroInicio = true, MuroFinal = true,
	Techo = true, Zocalo = true, Cornisa = true, Friso = true, Greca = true, Viga = true,
	ZonaPolvo = true, Glifo = true, Soporte = true, Palo = true, Cabeza = true, Llama = true,
	Capitel = true,
}

local COLOR_HOJA = Color3.fromRGB(62, 92, 40)
local COLOR_HOJA_CLARA = Color3.fromRGB(95, 125, 55)
local COLOR_TALLO = Color3.fromRGB(70, 80, 40)
local COLOR_RAIZ = Color3.fromRGB(85, 62, 40)
local COLOR_MUSGO = Color3.fromRGB(70, 100, 45)
local COLOR_SOL = Color3.fromRGB(255, 225, 170)

-- CFrame de un tramo recto de a a b, con su eje +Y a lo largo del tramo.
-- (CFrame.lookAt falla cuando el tramo es casi vertical, que es lo normal aquí)
local function tramo(a: Vector3, b: Vector3): CFrame
	local dir = (b - a).Unit
	local derecha = dir:Cross(Vector3.zAxis)
	if derecha.Magnitude < 1e-3 then
		derecha = dir:Cross(Vector3.xAxis)
	end
	return CFrame.fromMatrix((a + b) / 2, derecha.Unit, dir)
end

local function adorno(p: BasePart)
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
end

----------------------------------------------------------------------
-- ¿Hay lugar libre?
----------------------------------------------------------------------

type Caja = { centro: Vector3, mitad: Vector3 }

local function cajaDe(p: BasePart): Caja
	-- Caja alineada a los ejes que envuelve a la pieza aunque esté girada
	local cf, s = p.CFrame, p.Size / 2
	local r = cf.RightVector * s.X
	local u = cf.UpVector * s.Y
	local l = cf.LookVector * s.Z
	local mitad = Vector3.new(
		math.abs(r.X) + math.abs(u.X) + math.abs(l.X),
		math.abs(r.Y) + math.abs(u.Y) + math.abs(l.Y),
		math.abs(r.Z) + math.abs(u.Z) + math.abs(l.Z)
	)
	return { centro = cf.Position, mitad = mitad }
end

local function chocan(a: Caja, b: Caja): boolean
	local d = a.centro - b.centro
	local m = a.mitad + b.mitad
	return math.abs(d.X) < m.X and math.abs(d.Y) < m.Y and math.abs(d.Z) < m.Z
end

local function obstaculos(carpeta: Instance): { Caja }
	local lista = {}
	for _, d in ipairs(carpeta:GetDescendants()) do
		if d:IsA("BasePart") and not ESTRUCTURA[d.Name] then
			table.insert(lista, cajaDe(d))
		end
	end
	return lista
end

-- ¿Hay piso (losas, piso u orilla) justo debajo de este punto?
local function hayPiso(carpeta: Instance, x: number, z: number): boolean
	for _, d in ipairs(carpeta:GetChildren()) do
		if d:IsA("BasePart") and (d.Name == "Piso" or d.Name == "Orilla") then
			local c = cajaDe(d)
			if math.abs(x - c.centro.X) < c.mitad.X - 0.5 and math.abs(z - c.centro.Z) < c.mitad.Z - 0.5 and c.centro.Y + c.mitad.Y >= 0.9 then
				return true
			end
		end
	end
	return false
end

----------------------------------------------------------------------
-- Objetos (modelos hechos por el modelador)
----------------------------------------------------------------------

local function plantilla(nombre: string): Model?
	local carpeta = ServerStorage:FindFirstChild("Modelos")
	local m = carpeta and carpeta:FindFirstChild(nombre)
	if m and m:IsA("Model") then
		return m
	end
	return nil
end

local function elegirObjeto(rng: Random, tranquilo: boolean)
	local disponibles, total = {}, 0
	for _, o in ipairs(OBJETOS) do
		if (tranquilo or not o.soloTranquilos) and plantilla(o.modelo) then
			table.insert(disponibles, o)
			total += o.peso
		end
	end
	if total == 0 then
		return nil
	end
	local r = rng:NextNumber(0, total)
	for _, o in ipairs(disponibles) do
		r -= o.peso
		if r <= 0 then
			return o
		end
	end
	return disponibles[#disponibles]
end

local function ponerFuego(modelo: Model)
	-- Fuego en el tope del brasero (en un Attachment "Fuego" si el modelo lo trae)
	local cf, tam = modelo:GetBoundingBox()
	local punta = modelo:FindFirstChild("Fuego", true)
	local llama = Instance.new("Part")
	llama.Name = "Llama"
	llama.Size = Vector3.new(0.2, 0.2, 0.2)
	llama.Transparency = 1
	llama.Anchored = true
	adorno(llama)
	llama.Position = if punta and punta:IsA("Attachment") then punta.WorldPosition else cf.Position + Vector3.new(0, tam.Y / 2 + 0.2, 0)
	llama.Parent = modelo
	local fuego = Instance.new("Fire")
	fuego.Size = 3
	fuego.Heat = 7
	fuego.Parent = llama
	local luz = Instance.new("PointLight")
	luz.Color = Color3.fromRGB(255, 160, 70)
	luz.Range = 10
	luz.Brightness = 1.4
	luz.Shadows = true
	luz.Parent = llama
end

local function objetos(carpeta: Instance, x0: number, largo: number, rng: Random, tranquilo: boolean, W: number)
	local libres = obstaculos(carpeta)
	local cuantos = rng:NextInteger(2, if tranquilo then 4 else 3)
	local puestos = 0
	for _ = 1, cuantos * 6 do -- varios intentos por objeto
		if puestos >= cuantos then
			break
		end
		local tipo = elegirObjeto(rng, tranquilo)
		if not tipo then
			return -- no hay ningún modelo: no se pone nada
		end
		local base = plantilla(tipo.modelo) :: Model
		local modelo = base:Clone()
		local alto = rng:NextNumber(tipo.alto[1], tipo.alto[2])
		local _, tam = modelo:GetBoundingBox()
		if tam.Y > 0 then
			modelo:ScaleTo(modelo:GetScale() * alto / tam.Y)
		end
		local _, tamFinal = modelo:GetBoundingBox()

		local lado = if rng:NextNumber() < 0.5 then -1 else 1
		local radio = math.max(tamFinal.X, tamFinal.Z) / 2
		local x = rng:NextNumber(x0 + 2 + radio, x0 + largo - 2 - radio)
		local z = lado * (W / 2 - 0.6 - radio) -- pegado al zócalo
		-- Los modelos miran hacia -Z (convención de Roblox). Junto al muro de -Z
		-- se giran 180° para que miren al pasillo; un poco de giro extra para que
		-- no se vean de fábrica.
		local giro = CFrame.Angles(0, (if lado < 0 then math.pi else 0) + rng:NextNumber(-0.4, 0.4), 0)
		local pie = CFrame.new(x, 1 + tamFinal.Y / 2, z) * giro
		local caja = { centro = pie.Position, mitad = Vector3.new(radio + 0.3, tamFinal.Y / 2, radio + 0.3) }

		local libre = hayPiso(carpeta, x - radio, z) and hayPiso(carpeta, x + radio, z)
		if libre then
			for _, o in ipairs(libres) do
				if chocan(caja, o) then
					libre = false
					break
				end
			end
		end

		if libre then
			-- Que el CENTRO de la caja del modelo quede en `pie` (el pivote puede estar en otro lado)
			local centro: CFrame = (modelo:GetBoundingBox())
			modelo:PivotTo(pie * centro:ToObjectSpace(modelo:GetPivot()))
			for _, d in ipairs(modelo:GetDescendants()) do
				if d:IsA("BasePart") then
					d.Anchored = true
					d.CanCollide = tranquilo
					d.CanTouch = false
					d.CanQuery = tranquilo
				end
			end
			if tipo.fuego then
				ponerFuego(modelo)
			end
			modelo.Name = "Adorno_" .. tipo.modelo
			modelo.Parent = carpeta
			table.insert(libres, caja)
			puestos += 1
		else
			modelo:Destroy()
		end
	end
end

-- Pone un modelo de ServerStorage/Modelos parado en el piso, en un lugar fijo.
-- giro 0 = mira hacia -Z. Si el modelo no existe, no pone nada.
function Ambiente.ponerModelo(padre: Instance, nombre: string, pie: Vector3, alto: number, giro: number, fuego: boolean?)
	local base = plantilla(nombre)
	if not base then
		return
	end
	local modelo = base:Clone()
	local _, tam = modelo:GetBoundingBox()
	if tam.Y > 0 then
		modelo:ScaleTo(modelo:GetScale() * alto / tam.Y)
	end
	local centro, tamFinal = modelo:GetBoundingBox()
	local destino = CFrame.new(pie + Vector3.new(0, tamFinal.Y / 2, 0)) * CFrame.Angles(0, giro, 0)
	modelo:PivotTo(destino * centro:ToObjectSpace(modelo:GetPivot()))
	for _, d in ipairs(modelo:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanTouch = false
		end
	end
	if fuego then
		ponerFuego(modelo)
	end
	modelo.Name = "Adorno_" .. nombre
	modelo.Parent = padre
end

----------------------------------------------------------------------
-- Vegetación
----------------------------------------------------------------------

-- Enredadera que baja por el muro: un tallo en zigzag con hojas
local function enredadera(carpeta: Instance, x: number, lado: number, rng: Random, W: number)
	local z = lado * (W / 2 - 0.12)
	local y = 15.2 -- sale de debajo de la cornisa
	local fin = rng:NextNumber(4, 10)
	local px = x
	while y > fin do
		local paso = rng:NextNumber(0.8, 1.4)
		local dx = rng:NextNumber(-0.4, 0.4)
		local a = Vector3.new(px, y, z)
		local b = Vector3.new(px + dx, y - paso, z)
		local tallo = Util.pieza(carpeta, "Enredadera", Vector3.new(0.12, (b - a).Magnitude + 0.05, 0.12), tramo(a, b), COLOR_TALLO, Enum.Material.Grass)
		adorno(tallo)
		-- Una hoja por paso (a veces dos), pegadas al muro
		for _ = 1, if rng:NextNumber() < 0.3 then 2 else 1 do
			local t = rng:NextNumber(0.2, 0.9)
			local d = rng:NextNumber(0.4, 0.7)
			local pos = a:Lerp(b, t) + Vector3.new(rng:NextNumber(-0.35, 0.35), 0, -lado * 0.05)
			local hoja = Util.pieza(
				carpeta,
				"Hoja",
				Vector3.new(d, d * 0.6, 0.05),
				CFrame.new(pos) * CFrame.Angles(0, 0, rng:NextNumber(-0.8, 0.8)),
				if rng:NextNumber() < 0.3 then COLOR_HOJA_CLARA else COLOR_HOJA,
				Enum.Material.LeafyGrass
			)
			adorno(hoja)
		end
		px += dx
		y -= paso
	end
end

-- Raíz que cuelga del techo: segmentos que se adelgazan
local function raiz(carpeta: Instance, x: number, z: number, rng: Random)
	local y = Util.ALTO + 1
	local grosor = rng:NextNumber(0.25, 0.4)
	local p = Vector3.new(x, y, z)
	for _ = 1, rng:NextInteger(2, 4) do
		local paso = rng:NextNumber(0.8, 1.6)
		local siguiente = p + Vector3.new(rng:NextNumber(-0.3, 0.3), -paso, rng:NextNumber(-0.3, 0.3))
		local seg = Util.pieza(carpeta, "Raiz", Vector3.new(grosor, (siguiente - p).Magnitude + grosor * 0.5, grosor), tramo(p, siguiente), COLOR_RAIZ, Enum.Material.Wood)
		adorno(seg)
		p = siguiente
		grosor *= 0.7
	end
end

-- Musgo: manchas planas sobre el zócalo y en el piso junto al muro
local function musgo(carpeta: Instance, x: number, lado: number, rng: Random, conPiso: boolean, W: number)
	if not conPiso then
		return -- el cenote no tiene zócalo ni piso
	end
	local largo = rng:NextNumber(1.5, 3.5)
	local sobreZocalo = Util.pieza(carpeta, "Musgo", Vector3.new(largo, 0.06, 0.5), CFrame.new(x, 2.14, lado * (W / 2 - 0.25)), COLOR_MUSGO, Enum.Material.Grass)
	adorno(sobreZocalo)
	-- En el piso: 2-3 manchas redondas que se enciman (no tiras rectas).
	-- Cilindros acostados en X, girados para quedar planos.
	for _ = 1, rng:NextInteger(2, 3) do
		local d = rng:NextNumber(0.6, 1.3)
		local mancha = Util.pieza(
			carpeta,
			"Musgo",
			Vector3.new(0.05, d, d * rng:NextNumber(0.6, 1)),
			CFrame.new(x + rng:NextNumber(-largo / 2, largo / 2), 1.02 + rng:NextNumber(0, 0.01), lado * (W / 2 - 0.6 - rng:NextNumber(0, 0.5))) * CFrame.Angles(0, rng:NextNumber(0, math.pi), math.rad(90)),
			COLOR_MUSGO:Lerp(Color3.new(0, 0, 0), rng:NextNumber(0, 0.2)),
			Enum.Material.Grass
		)
		mancha.Shape = Enum.PartType.Cylinder
		adorno(mancha)
	end
end

local function vegetacion(carpeta: Instance, x0: number, largo: number, rng: Random, conPiso: boolean, W: number)
	-- Enredaderas: una cada ~8 studs, de un lado al azar, lejos de las columnas
	for x = x0 + 3, x0 + largo - 3, 8 do
		if rng:NextNumber() < 0.5 then
			local lado = if rng:NextNumber() < 0.5 then -1 else 1
			enredadera(carpeta, x + rng:NextNumber(-1.5, 1.5), lado, rng, W)
		end
	end
	-- Raíces del techo, entre las vigas
	for _ = 1, math.floor(largo / 16) do
		raiz(carpeta, x0 + rng:NextNumber(2, largo - 2), rng:NextNumber(-W / 2 + 1.5, W / 2 - 1.5), rng)
	end
	-- Musgo
	for _ = 1, math.floor(largo / 7) do
		musgo(carpeta, x0 + rng:NextNumber(2.5, largo - 2.5), if rng:NextNumber() < 0.5 then -1 else 1, rng, conPiso, W)
	end
end

----------------------------------------------------------------------
-- Rayo de luz por una grieta del techo
----------------------------------------------------------------------

local function rayoDeLuz(carpeta: Instance, x0: number, largo: number, rng: Random, W: number)
	local H = Util.ALTO
	local x = x0 + rng:NextNumber(4, largo - 4)
	local z = rng:NextNumber(-W / 4, W / 4)
	local arriba = Vector3.new(x, H + 0.95, z)
	-- Cae un poco inclinado
	local abajo = Vector3.new(x + rng:NextNumber(-2.5, 2.5), 1, z + rng:NextNumber(-1.5, 1.5))

	local grieta = Util.pieza(carpeta, "GrietaTecho", Vector3.new(rng:NextNumber(1.2, 2), 0.1, rng:NextNumber(0.4, 0.7)), CFrame.new(arriba) * CFrame.Angles(0, rng:NextNumber(0, math.pi), 0), COLOR_SOL, Enum.Material.Neon)
	adorno(grieta)

	local largoRayo = (arriba - abajo).Magnitude
	local rayo = Util.pieza(carpeta, "RayoDeLuz", Vector3.new(1.6, largoRayo, 1.6), tramo(arriba, abajo), COLOR_SOL, Enum.Material.Neon)
	rayo.Transparency = 0.96
	adorno(rayo)

	local luz = Instance.new("SpotLight")
	luz.Face = Enum.NormalId.Bottom
	luz.Angle = 30
	luz.Range = H + 2
	luz.Brightness = 2
	luz.Color = COLOR_SOL
	luz.Shadows = true
	luz.Parent = grieta

	-- Charco de luz en el piso
	-- (cilindro: va acostado en X, por eso el giro para que quede plano)
	local charco = Util.pieza(carpeta, "CharcoDeLuz", Vector3.new(0.02, 3.2, 3.2), CFrame.new(abajo + Vector3.new(0, 0.02, 0)) * CFrame.Angles(0, 0, math.rad(90)), COLOR_SOL, Enum.Material.Neon)
	charco.Shape = Enum.PartType.Cylinder
	charco.Transparency = 0.94 -- muy tenue: si no, parece una calcomanía
	adorno(charco)
end

----------------------------------------------------------------------

-- Se llama después de construir cada cuarto (ancho: solo si no es el del pasillo)
function Ambiente.decorar(carpeta: Instance, nombre: string, x0: number, largo: number, rng: Random, ancho: number?)
	local W = ancho or Util.ANCHO
	local tranquilo = CUARTOS_TRANQUILOS[nombre] == true
	local conPiso = not CUARTOS_CON_POZO[nombre]

	-- Los objetos primero: así no los tapan las enredaderas ni el musgo
	-- (que no cuentan como obstáculo porque no tienen colisión ni son del reto).
	-- hayPiso() ya evita los pozos, así que se intenta en todos los cuartos.
	if not SIN_OBJETOS[nombre] then
		objetos(carpeta, x0, largo, rng, tranquilo, W)
	end
	if not SIN_VEGETACION[nombre] then
		vegetacion(carpeta, x0, largo, rng, conPiso, W)
	end
	if conPiso and not CUARTOS_OSCUROS[nombre] and rng:NextNumber() < 0.4 then
		rayoDeLuz(carpeta, x0, largo, rng, W)
	end
end

return Ambiente

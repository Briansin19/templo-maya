--[[
	PisoDerrumbe: un tramo de losas sueltas sobre un pozo. Cada losa tiembla
	un momento después de que la pisas y luego cae. Si te detienes, caes.
	Las losas vuelven a su lugar unos segundos después (para el siguiente
	jugador o para cuando reapareces).
]]
local TweenService = game:GetService("TweenService")
local Util = require(script.Parent.Parent.Util)
local Sonidos = require(script.Parent.Parent.Sonidos)

local PisoDerrumbe = {}

local LOSA = 4
local COLUMNAS = 13 -- losas a lo largo
local PLATAFORMA = 6 -- piso firme al inicio y al final
PisoDerrumbe.largo = PLATAFORMA + COLUMNAS * LOSA + PLATAFORMA

local TIEMBLA = 0.55 -- segundos entre pisarla y que caiga (con dificultad máxima: 0.4)
local VUELVE = 5 -- segundos que tarda en volver a su lugar

function PisoDerrumbe.construir(ctx, carpeta: Folder, x0: number)
	local W = Util.ANCHO
	local C = Util.COLOR
	local rng: Random = ctx.rng
	local largo = PisoDerrumbe.largo
	local tiembla = TIEMBLA - 0.15 * (ctx.dificultad or 0)
	Util.sala(carpeta, x0, largo, { sinPiso = true })

	local xPozo = x0 + PLATAFORMA
	local largoPozo = COLUMNAS * LOSA

	-- Plataformas firmes (se llaman "Piso" para que los adornos sepan que hay piso)
	Util.pieza(carpeta, "Piso", Vector3.new(PLATAFORMA, 1, W), CFrame.new(x0 + PLATAFORMA / 2, 0.5, 0), C.PIEDRA_OSCURA, Enum.Material.Limestone)
	Util.pieza(carpeta, "Piso", Vector3.new(PLATAFORMA, 1, W), CFrame.new(x0 + largo - PLATAFORMA / 2, 0.5, 0), C.PIEDRA_OSCURA, Enum.Material.Limestone)

	Util.pozo(carpeta, xPozo, largoPozo)

	-- Losas sueltas
	local filas = math.round(W / LOSA)
	for i = 0, COLUMNAS - 1 do
		for j = 0, filas - 1 do
			local cx = xPozo + (i + 0.5) * LOSA
			local cz = -W / 2 + (j + 0.5) * LOSA
			-- Más oscuras y rojizas que el piso normal, y un poco chuecas: se ve que están sueltas
			local color = C.PIEDRA_OSCURA:Lerp(Color3.fromRGB(95, 55, 40), rng:NextNumber(0.3, 0.6))
			local origen = CFrame.new(cx, 0.5, cz) * CFrame.Angles(rng:NextNumber(-0.035, 0.035), 0, rng:NextNumber(-0.035, 0.035))
			-- Piedra agrietada (Slate) y separadas por juntas anchas: se ve que están sueltas
			local losa = Util.pieza(carpeta, "LosaSuelta", Vector3.new(LOSA - 0.25, 1, LOSA - 0.25), origen, color, Enum.Material.Slate)

			local ocupada = false
			losa.Touched:Connect(function(parte)
				if ocupada then
					return
				end
				local humanoide = Util.humanoideDe(parte)
				if not humanoide or humanoide.Health <= 0 then
					return
				end
				ocupada = true
				task.spawn(function()
					-- Tiembla
					local t = 0
					while t < tiembla do
						losa.CFrame = origen * CFrame.new(rng:NextNumber(-0.06, 0.06), rng:NextNumber(-0.04, 0), rng:NextNumber(-0.06, 0.06))
						t += task.wait(0.05)
					end
					if not carpeta.Parent then
						return
					end
					Sonidos.en(losa, "piedraHunde", 40)
					-- Cae y se desvanece
					losa.CanCollide = false
					local cae = TweenService:Create(losa, TweenInfo.new(1, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
						CFrame = origen * CFrame.new(0, -14, 0) * CFrame.Angles(rng:NextNumber(-0.6, 0.6), 0, rng:NextNumber(-0.6, 0.6)),
						Transparency = 1,
					})
					cae:Play()
					task.wait(VUELVE)
					if not carpeta.Parent then
						return
					end
					-- Vuelve a su lugar
					cae:Cancel()
					losa.CFrame = origen * CFrame.new(0, -2, 0)
					losa.Transparency = 1
					TweenService:Create(losa, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
						CFrame = origen,
						Transparency = 0,
					}):Play()
					task.wait(0.6)
					losa.CanCollide = true
					ocupada = false
				end)
			end)
		end
	end
end

return PisoDerrumbe

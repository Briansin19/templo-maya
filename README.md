# Templo Maya (prototipo)

Juego de Roblox: explorar un templo maya con trampas, acertijos y tesoros.

## Estado: v0.4 — rondas más largas, dificultad que sube y cuenta regresiva
Cada ronda se arma un templo nuevo:
`Entrada → reto → reto → Descanso → reto → reto → Descanso → reto → reto → TesoroFinal`

Retos (6 por ronda, al azar y sin repetir dentro de la ronda). La **dificultad** va de 0 a 1 y sube con cada ronda (máximo en la ronda 6): lanzas con menos tiempo abajo, pilares del cenote más chicos, losas que caen antes, más hoyos en el cuarto oscuro y bola más rápida.
- **Lanzas**: 7 filas que salen del piso; cada lanza tiene su propia altura (5 a 8 studs) y el ritmo cambia cada ronda. No se pueden brincar.
- **Acertijo**: 4 losas con números mayas (puntos = 1, barras = 5); pisarlas de menor a mayor abre la puerta. Si fallas caen piedras.
- **Cenote**: pozo de agua con 12 columnas de pilares de piedra; en cada columna uno aguanta y el otro es falso (sin colisión: lo atraviesas y se hunde). Mueres si el centro del personaje se hunde en el agua (los accesorios largos no cuentan).
- **PiedraRodante**: al cruzar la marca roja cae una bola de piedra del techo y rueda detrás de ti; hay que correr y saltar 5 columnas caídas (la bola las rompe). Al final se rompe y el reto se rearma.
- **PisoDerrumbe**: losas sueltas sobre un pozo; tiemblan medio segundo después de pisarlas y caen. Vuelven a su lugar a los 5 s.
- **CuartoOscuro**: sin antorchas y con hoyos en el piso; los braseros del muro se prenden al acercarte. Siempre hay un camino sin hoyos. La antorcha de la tienda ayuda pero no hace falta.

Todos los cuartos tienen piso de losas (algunas partidas o con musgo), columnas en la unión entre cuartos, friso con grecas, vigas en el techo, zócalo y cornisa, glifos tallados bajo las antorchas, escombros y polvo flotando. La neblina (Atmosphere) y un desenfoque leve dan profundidad al pasillo.
**Ambiente** (`Ambiente.luau`, se agrega después de construir cada cuarto): objetos junto a los muros (vasijas, braseros con fuego; estatuas y cabezas de serpiente solo en cuartos sin reto), enredaderas, raíces del techo, musgo y a veces un rayo de luz por una grieta del techo. Los objetos solo van donde no chocan con nada del cuarto, y en cuartos de reto no tienen colisión (no sirven de escalón para saltarse trampas). Si falta un modelo, no se pone.

**Descanso**: checkpoint + vasija con 25 de oro. **TesoroFinal**: cofre con 100 de oro; al abrirlo sale para todos la cuenta regresiva "El templo se derrumba en 15…" (los últimos 5 s tiembla la cámara y caen piedras, sin daño; lo muestra `RondaCliente`), luego la tabla con los resultados de la ronda y empieza otra.

**Progreso guardado** (DataStore `TemploMaya_v1`): oro, tesoros encontrados, mejor tiempo y cosméticos. Al abrir el tesoro sale un resumen (tiempo, muertes, oro, récord); a quien no llegó le sale al derrumbarse el templo.
**Tienda**: puesto del comerciante en la Entrada. Cosméticos que se compran con oro y se guardan: antorcha en la mano (150), aura de luciérnagas (250), estela dorada (300), máscara de jade (400), sombrero de explorador (500), capa de plumas de quetzal (600). El menú se cierra solo si te alejas del puesto.
Modelos en `ServerStorage/Modelos` (viven en el lugar, no en git; si faltan, se usan piezas simples o no se ponen): `Antorcha`, `Sombrero`, `Mascara`, `Capa` (cosméticos) y `Vasija`, `Brasero`, `Estatua`, `CabezaSerpiente` (adornos). Todos con "arriba" = +Y y "frente" = -Z. Antorcha: PrimaryPart con la antorcha en +Y y los Attachments `Punta` y `Agarre`. Sombrero: PrimaryPart con la copa en +Y y un `HatAttachment`. Mientras traes el sombrero, los demás sombreros de tu avatar se esconden.
Para probar el guardado en Studio: publica el lugar y activa *Game Settings → Security → Enable Studio Access to API Services*.

## Estructura
```
src/server/Templo/
  init.server.luau      -> Script "Templo" (ServerScriptService)
  Util.luau             -> ModuleScript: piezas, colores, antorchas, avisos
  Jugadores.luau        -> ModuleScript: oro, etapa, checkpoints
  Generador.luau        -> ModuleScript: arma la secuencia de cuartos
  Sonidos.luau          -> ModuleScript: IDs de audio y funciones para reproducirlos
  Tienda.luau           -> ModuleScript: catálogo, compras (validadas en el servidor) y cosméticos
  Ambiente.luau         -> ModuleScript: adornos, vegetación y rayos de luz de cada cuarto
  Cuartos/              -> Folder con un ModuleScript por cuarto
src/client/
  TiendaCliente.client.luau    -> LocalScript en StarterPlayer > StarterPlayerScripts: menú de la tienda
  OscuridadCliente.client.luau -> oscurece la luz dentro del CuartoOscuro
  RondaCliente.client.luau     -> cuenta regresiva del derrumbe y temblor de cámara
```
Para agregar un reto: crea `Cuartos/MiReto.luau` (con `largo` y `construir(ctx, carpeta, x0)`) y agrégalo a `RETOS` en `Generador.luau`.
Para probar retos en Studio sin esperar al azar: `workspace:SetAttribute("ProbarRetos", "PiedraRodante,CuartoOscuro")` antes del playtest (solo funciona en Studio; bórralo después). Para probar la dificultad: `workspace:SetAttribute("ProbarDificultad", 1)`.

## Sincronizar con Studio (Rojo)
1. Una vez: instalar Rokit, luego en esta carpeta `rokit init`, `rokit add rojo-rbx/rojo` y `rojo plugin install`.
2. Cada sesión: `rojo serve` en esta carpeta y en Studio **Plugins → Rojo → Connect**.
3. Edita los archivos de `src/`; los cambios aparecen solos en Studio. No edites los scripts dentro de Studio.

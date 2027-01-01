# Templo Maya (prototipo)

Juego de Roblox: explorar un templo maya con trampas, acertijos y tesoros.

## Estado: v0.6 — modo carrera multijugador
Cada ronda se arma un templo nuevo:
`Entrada → reto → reto → Descanso → reto → reto → Descanso → reto → reto → TesoroFinal`

Retos (9 en total; cada ronda usa 6 al azar sin repetir). La **dificultad** va de 0 a 1 y sube con cada ronda (máximo en la ronda 6): lanzas con menos tiempo abajo, pilares del cenote más chicos, losas que caen antes, más hoyos en el cuarto oscuro y bola más rápida.
- **Lanzas**: 7 filas que salen del piso; cada lanza tiene su propia altura (5 a 8 studs) y el ritmo cambia cada ronda. No se pueden brincar.
- **Acertijo**: 4 losas con números mayas (puntos = 1, barras = 5); pisarlas de menor a mayor abre la puerta. Si fallas caen piedras.
- **Cenote**: pozo de agua con 12 columnas de pilares de piedra; en cada columna uno aguanta y el otro es falso (sin colisión: lo atraviesas y se hunde). El agua es agua de Terrain (transparente, con olas); `Cenote.limpiar()` la vacía antes de cada templo nuevo. Al llegar a la orilla, una estela de luz brinca **una sola vez** por los pilares buenos (`CenoteCliente`). Mueres si el centro del personaje se hunde en el agua (los accesorios largos no cuentan).
- **PiedraRodante**: al cruzar la marca roja cae una bola de piedra del techo y rueda detrás de ti; hay que correr y saltar 5 columnas caídas (la bola las rompe). Al final se rompe y el reto se rearma.
- **PisoDerrumbe**: losas sueltas sobre un pozo; tiemblan medio segundo después de pisarlas y caen. Vuelven a su lugar a los 5 s.
- **ParedesCierran**: al cruzar la marca, dos muros con púas se juntan en ~5 s; hay dos huecos en el piso que brincar. Si te quedas adentro, te aplastan.
- **PuenteColgante**: puente de tablas con comba que se mece sobre un abismo; faltan tablas (brincar) y hay pares de tablas podridas (verde pálido) que se rompen si te detienes. Las cuerdas no detienen. Mientras alguien está en el puente hay ráfagas de viento seguidas (hojas y polvo avisan 0.9 s antes): te empujan de lado (`VientoCliente`) y el puente se va de panza hacia donde sopla; además se mece en forma de "S".
- **Kukulkan**: una serpiente emplumada te sigue por un canal. Cuando se pone roja, fija el punto adonde vas a llegar si sigues igual y muerde ahí (barre el pasillo): hay que frenar o cambiar el paso. En los últimos 30 studs sale y te persigue entre 3 barreras (columna + muro derrumbado, alternando lado); en el tramo de mordidas también hay columnas sueltas. La cabeza es el modelo `CabezaSerpiente`.
- **CuartoOscuro**: sin antorchas y con hoyos en el piso; los braseros del muro se prenden al acercarte. Siempre hay un camino sin hoyos. La antorcha de la tienda ayuda pero no hace falta.

Todos los cuartos tienen piso de losas (algunas partidas o con musgo), columnas en la unión entre cuartos, friso con grecas, vigas en el techo, zócalo y cornisa, glifos tallados bajo las antorchas, escombros y polvo flotando. La neblina (Atmosphere) y un desenfoque leve dan profundidad al pasillo.
**Ambiente** (`Ambiente.luau`, se agrega después de construir cada cuarto): objetos junto a los muros (vasijas, braseros con fuego; estatuas y cabezas de serpiente solo en cuartos sin reto), enredaderas, raíces del techo, musgo y a veces un rayo de luz por una grieta del techo. Los objetos solo van donde no chocan con nada del cuarto, y en cuartos de reto no tienen colisión (no sirven de escalón para saltarse trampas). Si falta un modelo, no se pone.

**Descanso**: checkpoint + vasija con 25 de oro. **TesoroFinal**: cofre con 100 de oro; al abrirlo sale para todos la cuenta regresiva "El templo se derrumba en 15…" (los últimos 5 s tiembla la cámara y caen piedras, sin daño; lo muestra `RondaCliente`), luego la tabla con los resultados de la ronda y empieza otra.

**Progreso guardado** (DataStore `TemploMaya_v1`): oro, tesoros encontrados, mejor tiempo y cosméticos. Al abrir el tesoro sale un resumen (tiempo, muertes, oro, récord); a quien no llegó le sale al derrumbarse el templo.
**Sonidos de ambiente** por cuarto (`Sonidos.AMBIENTE_CUARTO`, los toca `AmbienteCliente` con la Audio API): selva en Entrada y Descanso, agua en el Cenote, viento en el CuartoOscuro, madera en el Puente, cascabel en Kukulkán.
**Modo carrera** (`Carrera.luau`, 2 a 4 jugadores): portal naranja "CARRERA" a la izquierda de la puerta de la Entrada (salón de 36 de ancho) → lobby (`workspace.LobbyCarrera`, en X −240; sala de 36 de ancho con `Util.sala{ancho=...}`). Con 2 o más empieza una cuenta de 15 s (5 s si hay 4). **Cada corredor tiene su propia pista** (en `workspace.TemploCarrera`, desde X 6000, una cada 1500 studs, cuartos con prefijo `C1_`, `C2_`…): misma secuencia y misma semilla, así todas tienen los mismos retos y trampas y nadie estorba a nadie. Cada pista: `SalidaCarrera` (carriles y reja), 5 retos al azar con 2 descansos (dificultad 0.7) y `MetaCarrera` (arco, estandartes, pirámide con la copa de oro y confeti al llegar). Antes de salir, una **cinemática** recorre los retos de tu pista (2.5 s por toma, con franjas de cine y el nombre de cada reto); luego 3-2-1. Durante la carrera ves a los rivales como **fantasmas** de color dentro de tu pista (el servidor publica dónde va cada quien relativo a su pista cada 0.1 s). Posiciones en vivo, 30 s para los demás cuando llega el primero, podio con confeti en el lobby y oro por lugar (150/100/60/30; 10 si no llegas). Los del lobby y la pista (atributo `EnCarrera`) no ven el derrumbe ni las rondas del templo normal. La pantalla, la cinemática y los fantasmas los hace `CarreraCliente`. En Studio, `workspace.ProbarCarreraSolo = true` deja empezar con 1 jugador.
**Récords globales** (`Records.luau`, OrderedDataStore `TemploMaya_MejoresTiempos_v1`, llave = UserId): tablero de piedra en la Entrada con los 10 mejores tiempos de todos los servidores. Las rondas de prueba de Studio (`ProbarRetos`) no guardan récord.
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
  Records.luau          -> ModuleScript: mejores tiempos globales y el tablero de la Entrada
  Carrera.luau          -> ModuleScript: modo carrera (portales, lobby, pista, posiciones, podio)
  Cuartos/              -> Folder con un ModuleScript por cuarto
src/client/
  TiendaCliente.client.luau    -> LocalScript en StarterPlayer > StarterPlayerScripts: menú de la tienda
  OscuridadCliente.client.luau -> oscurece la luz dentro del CuartoOscuro
  RondaCliente.client.luau     -> cuenta regresiva del derrumbe y temblor de cámara
  AmbienteCliente.client.luau  -> sonido de ambiente del cuarto donde estás
  LucesCliente.client.luau     -> apaga luces lejanas (>110) y deja sombras solo cerca (<45), para rendimiento
  VientoCliente.client.luau    -> empuja a tu personaje durante las ráfagas del puente
  CenoteCliente.client.luau    -> estela que enseña el camino del cenote una vez
  CarreraCliente.client.luau   -> carrera: estado, cinemática, 3-2-1, posiciones y fantasmas
```
Para agregar un reto: crea `Cuartos/MiReto.luau` (con `largo` y `construir(ctx, carpeta, x0)`) y agrégalo a `RETOS` en `Generador.luau`.
Para probar retos en Studio sin esperar al azar: `workspace:SetAttribute("ProbarRetos", "PiedraRodante,CuartoOscuro")` antes del playtest (solo funciona en Studio; bórralo después). Para probar la dificultad: `workspace:SetAttribute("ProbarDificultad", 1)`.

## Sincronizar con Studio (Rojo)
1. Una vez: instalar Rokit, luego en esta carpeta `rokit init`, `rokit add rojo-rbx/rojo` y `rojo plugin install`.
2. Cada sesión: `rojo serve` en esta carpeta y en Studio **Plugins → Rojo → Connect**.
3. Edita los archivos de `src/`; los cambios aparecen solos en Studio. No edites los scripts dentro de Studio.

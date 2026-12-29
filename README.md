# Templo Maya (prototipo)

Juego de Roblox: explorar un templo maya con trampas, acertijos y tesoros.

## Estado: v0.2 — cuartos al azar
Cada ronda se arma un templo nuevo:
`Entrada → reto → reto → Descanso → reto → reto → TesoroFinal`

Retos (se eligen al azar, sin repetir el mismo dos veces seguidas):
- **Lanzas**: 5 filas que salen del piso; cada lanza tiene su propia altura (5 a 8 studs) y el ritmo cambia cada ronda. No se pueden brincar.
- **Acertijo**: 4 losas con números mayas (puntos = 1, barras = 5); pisarlas de menor a mayor abre la puerta. Si fallas caen piedras.
- **Cenote**: pozo de agua con 9 columnas de pilares de piedra; en cada columna uno aguanta y el otro se hunde. Mueres si el centro del personaje se hunde en el agua (los accesorios largos no cuentan).

Todos los cuartos tienen piso de losas (algunas partidas o con musgo), columnas en la unión entre cuartos, friso con grecas, vigas en el techo, zócalo y cornisa, glifos tallados bajo las antorchas, escombros y polvo flotando. La neblina (Atmosphere) y un desenfoque leve dan profundidad al pasillo.

**Descanso**: checkpoint + vasija con 25 de oro. **TesoroFinal**: cofre con 100 de oro; al abrirlo, en 15 s empieza otra ronda.

**Progreso guardado** (DataStore `TemploMaya_v1`): oro, tesoros encontrados, mejor tiempo y cosméticos. Al abrir el tesoro sale un resumen (tiempo, muertes, oro, récord); a quien no llegó le sale al derrumbarse el templo.
**Tienda**: puesto del comerciante en la Entrada. Cosméticos que se compran con oro y se guardan: antorcha en la mano (150), estela dorada (300), sombrero de explorador (500).
La antorcha y el sombrero usan los modelos `ServerStorage/Modelos/Antorcha` y `ServerStorage/Modelos/Sombrero` (viven en el lugar, no en git). Si faltan, se usan piezas simples. Antorcha: PrimaryPart con la antorcha en +Y y los Attachments `Punta` y `Agarre`. Sombrero: PrimaryPart con la copa en +Y y un `HatAttachment`. Mientras traes el sombrero, los demás sombreros de tu avatar se esconden.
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
  Cuartos/              -> Folder con un ModuleScript por cuarto
src/client/
  TiendaCliente.client.luau -> LocalScript en StarterPlayer > StarterPlayerScripts: menú de la tienda
```
Para agregar un reto: crea `Cuartos/MiReto.luau` (con `largo` y `construir(ctx, carpeta, x0)`) y agrégalo a `RETOS` en `Generador.luau`.

## Sincronizar con Studio (Rojo)
1. Una vez: instalar Rokit, luego en esta carpeta `rokit init`, `rokit add rojo-rbx/rojo` y `rojo plugin install`.
2. Cada sesión: `rojo serve` en esta carpeta y en Studio **Plugins → Rojo → Connect**.
3. Edita los archivos de `src/`; los cambios aparecen solos en Studio. No edites los scripts dentro de Studio.

# Templo Maya (prototipo)

Juego de Roblox: explorar un templo maya con trampas, acertijos y tesoros.

## Estado: v0.1
- Pasillo con antorchas
- Checkpoint de jade (reapareces ahí al morir)
- Trampa de lanzas (3 filas con ritmo desfasado)
- Cofre con +100 de oro (una vez por jugador)
- Acertijo de números mayas: pisar las losas del menor al mayor abre la puerta de piedra; si fallas caen piedras

## Estructura
```
src/server/Templo.server.luau   -> ServerScriptService/Templo
```
Todo el nivel se construye desde código al darle Play.

## Cómo probar
1. Abre Roblox Studio > plantilla **Baseplate**.
2. En ServerScriptService crea un **Script**, llámalo `Templo` y pega el contenido de `src/server/Templo.server.luau`.
3. Play (F5).

## Sincronizar con archivos (para Git)
- Opción simple: **Script Sync** de Studio (clic derecho al script > Script Sync).
- Opción avanzada: Rojo (`default.project.json` ya está listo) — `rojo serve` y conectar el plugin.

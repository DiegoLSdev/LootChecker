# LootChecker

Addon para **WoW Forever** (1.60.1, Interface 16001) que muestra en un pequeño recuadro qué ha pedido cada jugador del grupo en las tiradas de botín — **Necesidad**, **Codicia**, **Desencantar** o **Pasar** — con el color de su clase, su rol, el número del dado y quién gana.

> *English:* LootChecker shows, in a small window, what every group member rolled on each item (Need / Greed / Disenchant / Pass), with class colors, role icons, roll numbers and the winner. It also flags suspicious Need rolls (e.g. a warrior needing on cloth). The interface is in Spanish; loot messages are read in any client language.

## Qué hace

- Para cada objeto en tirada, lista a todos los jugadores del grupo con lo que han elegido, ordenados: Necesidad → Codicia → Desencantar → Pasar → *esperando...*
- Nombre en el **color de su clase** e **icono de rol** (tanque / sanador / DPS) si tiene uno asignado.
- **Número del dado** de cada uno y una corona en el **ganador**. En la cabecera, `elegidos/total`, *Gana X* o *Todos pasan*.
- **Necesidad sospechosa**: la fila sale en rojo con un icono de aviso cuando alguien pide Necesidad en una pieza de armadura que no es la de su clase (un guerrero en tela, un cazador en cuero…). Tiene en cuenta que guerreros y paladines llevan malla, y cazadores y chamanes cuero, hasta nivel 40. Opcionalmente te lo escribe también en el chat (solo lo ves tú; no se envía a nadie).
- Pasa el ratón por el objeto para ver su tooltip; **Mayús + clic** para enlazarlo en el chat.
- El recuadro aparece solo al salir una tirada y se oculta al terminar (tiempo configurable). Se puede arrastrar.

## Descarga e instalación

1. Descarga `LootChecker-vX.Y.Z.zip` desde la página de [Releases](../../releases/latest).
2. Cierra WoW Forever.
3. Descomprime el zip en `_forever_\Interface\AddOns\`. Debe quedar así:

   ```
   _forever_\Interface\AddOns\LootChecker\LootChecker.toc
   _forever_\Interface\AddOns\LootChecker\Core.lua
   ...
   ```

   > ⚠️ No uses el botón verde **Code → Download ZIP**: ese zip crea una carpeta `LootChecker-main` que el juego no reconoce. Usa siempre el zip de *Releases*.

4. Arranca el juego. En la pantalla de personajes abre **AddOns** y comprueba que LootChecker está activado.
5. Escribe `/lc test` para ver una simulación (funciona sin grupo).

Si el juego marca el addon como *desactualizado*, activa **Cargar AddOns desactualizados** en la lista de AddOns.

## Comandos

| Comando | Descripción |
|---|---|
| `/lc` | Abre las opciones |
| `/lc test` | Simulación con dos objetos y un grupo de prueba (no hace falta estar en grupo) |
| `/lc show` \| `hide` | Muestra u oculta el recuadro |
| `/lc clear` | Borra las tiradas mostradas |
| `/lc reset` | Devuelve el recuadro a su posición inicial |
| `/lootchecker` | Igual que `/lc` |

## Opciones

En **Esc → Opciones → AddOns → LootChecker** (o con `/lc`):

- *Mostrar el recuadro al salir una tirada*
- *Bloquear posición*
- *Iconos de rol*, *Mostrar el número del dado*, *Mostrar jugadores que aún no han elegido*
- *Marcar Necesidad sospechosa* y *Avisarme también en el chat*
- *Escala* (0.6–1.6), *Ocultar tras terminar* (0 = nunca, hasta 120 s), *Objetos a la vez* (1–8)
- Botones *Probar (simulación)*, *Restablecer posición* y *Limpiar*

Las opciones se guardan entre sesiones (`LootCheckerDB`).

## Notas

- Hecho para WoW Forever 1.60.1 (Interface 16001).
- Los mensajes de botín se reconocen usando los textos del propio cliente, así que funciona con el juego en español, inglés u otro idioma. La interfaz del addon está en español.
- Si cambia el `.toc`, cierra el juego del todo y vuelve a abrirlo; `/reload` no lee un `.toc` nuevo. Para cambios solo en los `.lua`, `/reload` suele bastar.
- ¿Algo no se muestra bien? Abre un [issue](../../issues) con una captura del recuadro y del chat de botín.

## Historial de cambios

Ver [CHANGELOG.md](CHANGELOG.md).

## Publicar una versión (mantenimiento)

1. Actualiza `## Version:` en `LootChecker.toc` y añade la sección de la versión en `CHANGELOG.md`.
2. Crea y sube un tag con el mismo número: `git tag v1.2.3 && git push origin v1.2.3`.
3. La GitHub Action pasa los tests (`tests/run.lua`), comprueba que el tag coincide con el `.toc`, crea `LootChecker-v1.2.3.zip` (con la carpeta `LootChecker/` dentro) y lo publica como Release con las notas del `CHANGELOG.md`.

## Licencia

[MIT](LICENSE) © DLS

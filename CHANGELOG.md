# Changelog

Todas las versiones de LootChecker. El texto de cada versión se usa como notas de la Release en GitHub.

## [Unreleased]

## [1.0.0] - 2026-11-21

Primera versión pública.

- Recuadro que muestra, para cada objeto en tirada, qué ha pedido cada jugador del grupo: **Necesidad**, **Codicia**, **Desencantar** o **Pasar**, con el nombre en el color de su clase.
- Iconos de rol (tanque / sanador / DPS) cuando el jugador tiene un rol asignado.
- Número del dado de cada jugador y marca del ganador.
- Lista de jugadores que aún no han elegido (*esperando...*) y contador `elegidos/total`.
- **Necesidad sospechosa**: marca en rojo a quien pide Necesidad en una pieza de armadura que no es la de su clase (p. ej. un guerrero en tela). Tiene en cuenta que guerreros/paladines llevan malla y cazadores/chamanes cuero hasta nivel 40. Aviso opcional en tu chat (solo lo ves tú).
- Lee los textos de botín del propio cliente, así que entiende los mensajes en cualquier idioma del juego.
- Pasa el ratón por un objeto para ver su tooltip; Mayús + clic para enlazarlo en el chat.
- Opciones en **Esc → Opciones → AddOns → LootChecker**: escala, ocultar tras terminar, objetos a la vez, bloquear posición y más.
- Simulación con `/lc test` que funciona sin estar en grupo.

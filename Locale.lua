-- LootChecker - Localization
-- English is the default. Spanish clients (esES / esMX) get Spanish texts.
-- Loot roll words (Need / Greed / Pass...) come from the game client itself.
local ADDON, ns = ...

local enUS = {
    WAITING            = "waiting...",
    OFFSPEC            = " (off-spec)",
    EVERYONE_PASSED    = "Everyone passed",
    WINS               = "Won by",
    NO_ROLLS           = "No active rolls. Try /lc test",
    TEST_ITEM          = "Simulation item",
    SUSPICIOUS_NEED    = "Suspicious Need",
    WARN_ARMOR         = "Need on %s: their class wears %s",
    ARMOR_1            = "Cloth",
    ARMOR_2            = "Leather",
    ARMOR_3            = "Mail",
    ARMOR_4            = "Plate",
    POSITION_RESET     = "Position reset.",

    -- Simulation
    TEST_ROBE          = "Robe of the Arcane Flame",
    TEST_HELM          = "Stalker's Helm",

    -- Slash command help
    HELP_CONFIG        = "/lc  - options",
    HELP_TEST          = "/lc test  - simulation (works without a group)",
    HELP_OTHER         = "/lc show | hide | clear | reset",

    -- Options panel
    OPT_SUBTITLE       = "Shows what each group member picks on loot rolls, with their class color and role.",
    OPT_ENABLED        = "Show the window when a roll starts",
    OPT_LOCKED         = "Lock position",
    OPT_LOCKED_TIP     = "Prevents dragging the window.",
    OPT_ROLES          = "Role icons (tank / healer / DPS)",
    OPT_ROLES_TIP      = "Only shown when the player has a role assigned in the group.",
    OPT_ROLLS          = "Show the roll number",
    OPT_WAITING        = "Show players who have not picked yet",
    OPT_WARNINGS       = "Flag suspicious Need rolls",
    OPT_WARNINGS_TIP   = "Highlights in red anyone who rolls Need on armor that is not their class's type (e.g. a warrior on cloth).",
    OPT_CHAT           = "Also warn me in chat",
    OPT_CHAT_TIP       = "Prints the suspicious Need warning in your chat window. Only you can see it.",
    OPT_SCALE          = "Scale",
    OPT_AUTOHIDE       = "Hide after the roll ends",
    OPT_NEVER          = "never",
    OPT_SECONDS        = "%d s",
    OPT_MAXITEMS       = "Items at once",
    OPT_TEST           = "Test (simulation)",
    OPT_RESET          = "Reset position",
    OPT_CLEAR          = "Clear",
    OPT_COMMANDS       = "Commands: /lc  ·  /lc test  ·  /lc show  ·  /lc hide  ·  /lc clear  ·  /lc reset",
}

local esES = {
    WAITING            = "esperando...",
    OFFSPEC            = " (2ª)",
    EVERYONE_PASSED    = "Todos pasan",
    WINS               = "Gana",
    NO_ROLLS           = "Sin tiradas activas. Prueba /lc test",
    TEST_ITEM          = "Objeto de simulación",
    SUSPICIOUS_NEED    = "Necesidad sospechosa",
    WARN_ARMOR         = "Necesidad en %s: su clase usa %s",
    ARMOR_1            = "Tela",
    ARMOR_2            = "Cuero",
    ARMOR_3            = "Malla",
    ARMOR_4            = "Placas",
    POSITION_RESET     = "Posición restablecida.",

    TEST_ROBE          = "Túnica de la Llama Arcana",
    TEST_HELM          = "Yelmo del Acechador",

    HELP_CONFIG        = "/lc  - opciones",
    HELP_TEST          = "/lc test  - simulación (funciona sin grupo)",
    HELP_OTHER         = "/lc show | hide | clear | reset",

    OPT_SUBTITLE       = "Muestra qué pide cada jugador en las tiradas de botín del grupo, con el color de su clase y su rol.",
    OPT_ENABLED        = "Mostrar el recuadro al salir una tirada",
    OPT_LOCKED         = "Bloquear posición",
    OPT_LOCKED_TIP     = "Impide arrastrar el recuadro.",
    OPT_ROLES          = "Iconos de rol (tanque / sanador / DPS)",
    OPT_ROLES_TIP      = "Solo aparecen si el jugador tiene un rol asignado en el grupo.",
    OPT_ROLLS          = "Mostrar el número del dado",
    OPT_WAITING        = "Mostrar jugadores que aún no han elegido",
    OPT_WARNINGS       = "Marcar Necesidad sospechosa",
    OPT_WARNINGS_TIP   = "Marca en rojo a quien pide Necesidad en una pieza de armadura que no es la de su clase (p. ej. un guerrero en tela).",
    OPT_CHAT           = "Avisarme también en el chat",
    OPT_CHAT_TIP       = "Escribe el aviso de Necesidad sospechosa en tu ventana de chat. Solo lo ves tú.",
    OPT_SCALE          = "Escala",
    OPT_AUTOHIDE       = "Ocultar tras terminar",
    OPT_NEVER          = "nunca",
    OPT_SECONDS        = "%d s",
    OPT_MAXITEMS       = "Objetos a la vez",
    OPT_TEST           = "Probar (simulación)",
    OPT_RESET          = "Restablecer posición",
    OPT_CLEAR          = "Limpiar",
    OPT_COMMANDS       = "Comandos: /lc  ·  /lc test  ·  /lc show  ·  /lc hide  ·  /lc clear  ·  /lc reset",
}

local translations = { esES = esES, esMX = esES }

-- Returns the text table for a locale; missing keys fall back to English.
function ns.BuildLocale(locale)
    local L = {}
    for k, v in pairs(enUS) do L[k] = v end
    local t = translations[locale]
    if t then
        for k, v in pairs(t) do L[k] = v end
    end
    return L
end

ns.L = ns.BuildLocale(GetLocale and GetLocale() or "enUS")

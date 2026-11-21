-- Automated tests for LootChecker, run outside the game (Lua 5.1).
-- Usage: lua5.1 tests/run.lua   (from the repository root)

----------------------------------------------------------------------
-- Minimal WoW environment
----------------------------------------------------------------------
-- Dummy object: any field is another dummy and calling it returns a dummy,
-- so frames and their methods can be built without the game.
local Dummy
local dummyMeta = {}
dummyMeta.__index = function() return Dummy() end
dummyMeta.__call  = function() return Dummy() end
Dummy = function() return setmetatable({}, dummyMeta) end

local scripts = {}
CreateFrame = function()
    local f = Dummy()
    rawset(f, "SetScript", function(_, name, fn) scripts[name] = fn end)
    return f
end

local clock = 1000
GetTime = function() return clock end

local timers = {}
C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
local function FlushTimers()
    while #timers > 0 do
        local q = timers; timers = {}
        for _, fn in ipairs(q) do fn() end
    end
end

wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
SlashCmdList = {}

local printed = {}
DEFAULT_CHAT_FRAME = { AddMessage = function(_, msg) printed[#printed + 1] = msg end }

-- Group: me + 3 party members
local units = {
    player = { name = "Yo",         class = "MAGE",    role = "DAMAGER", level = 60 },
    party1 = { name = "Rocaescudo", class = "WARRIOR", role = "TANK",    level = 60 },
    party2 = { name = "Lucerna",    class = "PRIEST",  role = "HEALER",  level = 60 },
    party3 = { name = "Saetaveloz", class = "HUNTER",  role = "DAMAGER", level = 30 },
}
local inGroup = true
IsInGroup = function() return inGroup end
IsInRaid = function() return false end
GetNumGroupMembers = function() return 4 end
UnitExists = function(u) return units[u] ~= nil end
UnitName = function(u) return units[u] and units[u].name end
UnitClass = function(u) return units[u] and units[u].class, units[u] and units[u].class end
UnitLevel = function(u) return units[u] and units[u].level end
UnitGroupRolesAssigned = function(u) return units[u] and units[u].role or "NONE" end

-- Items: id -> name, quality, equipLoc, classID, subclassID
local items = {
    [1234] = { "Cloth Robe",     4, "INVTYPE_ROBE", 4, 1 },
    [2345] = { "Leather Helm",   3, "INVTYPE_HEAD", 4, 2 },
    [3456] = { "Sword",          3, "INVTYPE_WEAPON", 2, 7 },
    [4567] = { "Cloth Cloak",    2, "INVTYPE_CLOAK", 4, 1 },
}
GetItemInfo = function(link)
    local id = tonumber(tostring(link):match("item:(%d+)"))
    local i = items[id]
    if not i then return nil end
    return i[1], link, i[2], 60, 55, "", "", 1, i[3], 134400, 100, i[4], i[5]
end
local function Link(id)
    local name = items[id] and items[id][1] or ("Item " .. id)
    return "|cffa335ee|Hitem:" .. id .. "::::::::60:::::|h[" .. name .. "]|h|r"
end

-- Loot message texts of the English client
LOOT_ROLL_NEED            = "%s has selected Need for: %s"
LOOT_ROLL_GREED           = "%s has selected Greed for: %s"
LOOT_ROLL_DISENCHANT      = "%s has selected Disenchant for: %s"
LOOT_ROLL_PASSED          = "%s passed on: %s"
LOOT_ROLL_PASSED_AUTO     = "%s automatically passed on: %s because he cannot loot that item."
LOOT_ROLL_NEED_SELF       = "You have selected Need for: %s"
LOOT_ROLL_GREED_SELF      = "You have selected Greed for: %s"
LOOT_ROLL_PASSED_SELF     = "You passed on: %s"
LOOT_ROLL_ROLLED_NEED     = "Need Roll - %d for %s by %s"
LOOT_ROLL_ROLLED_GREED    = "Greed Roll - %d for %s by %s"
-- Positional placeholders, as some translations use them
LOOT_ROLL_ROLLED_DE       = "%3$s: Disenchant %1$d for %2$s"
LOOT_ROLL_WON             = "%s won: %s"
LOOT_ROLL_YOU_WON         = "You won: %s"

----------------------------------------------------------------------
-- Load the addon files in .toc order
----------------------------------------------------------------------
local ns = {}
for _, file in ipairs({ "Core.lua", "Display.lua", "Config.lua", "Test.lua" }) do
    assert(loadfile(file))("LootChecker", ns)
end
local LC = ns.LC
assert(scripts.OnEvent, "Core.lua did not register an OnEvent handler")
scripts.OnEvent(nil, "ADDON_LOADED", "LootChecker")

----------------------------------------------------------------------
-- Helpers
----------------------------------------------------------------------
local failures, total = 0, 0
local function Check(name, got, expected)
    total = total + 1
    if got ~= expected then
        failures = failures + 1
        print("::error::" .. name .. "\n  expected: " .. tostring(expected) .. "\n  got:      " .. tostring(got))
    else
        print("ok  " .. name)
    end
end

local function Msg(text) LC:OnLootMessage(text) end
local function Last() return LC.entries[#LC.entries] end

----------------------------------------------------------------------
-- Saved variables
----------------------------------------------------------------------
Check("defaults: enabled", LootCheckerDB.enabled, true)
Check("defaults: maxItems", LootCheckerDB.maxItems, 4)
Check("defaults: autoHide", LootCheckerDB.autoHide, 20)

----------------------------------------------------------------------
-- Names
----------------------------------------------------------------------
Check("ShortName: realm", LC.ShortName("Lucerna-Stormrage"), "Lucerna")
Check("ShortName: player link", LC.ShortName("|Hplayer:Foo-Realm:12|h[Foo-Realm]|h"), "Foo")
Check("ShortName: colored", LC.ShortName("|cffc79c6eFoo|r"), "Foo")
Check("ShortName: empty", LC.ShortName(""), nil)
Check("ItemIDFromLink", LC.ItemIDFromLink(Link(1234)), 1234)

----------------------------------------------------------------------
-- A full roll from chat messages
----------------------------------------------------------------------
local ROBE = Link(1234)
Msg(LOOT_ROLL_NEED:format("Rocaescudo", ROBE))
Check("first message creates an entry", #LC.entries, 1)
local robe = LC.entries[1]
Check("entry has the item info", robe.equipLoc, "INVTYPE_ROBE")
Check("roster is copied into the entry", robe.players.Saetaveloz and robe.players.Saetaveloz.class, "HUNTER")
Check("need is recorded", robe.players.Rocaescudo.choice, "need")
Check("warrior needing cloth is suspicious", LC:GetWarning(robe, robe.players.Rocaescudo),
    "Necesidad en Tela: su clase usa Placas")

Msg(LOOT_ROLL_NEED:format("Lucerna", ROBE))
Check("same item goes to the same entry", #LC.entries, 1)
Check("priest needing cloth is fine", LC:GetWarning(robe, robe.players.Lucerna), nil)

Msg(LOOT_ROLL_GREED_SELF:format(ROBE))
Check("own greed is recorded", robe.players.Yo.choice, "greed")
Check("greed is never suspicious", LC:GetWarning(robe, robe.players.Yo), nil)

Msg(LOOT_ROLL_PASSED:format("Saetaveloz", ROBE))
Check("pass is recorded", robe.players.Saetaveloz.choice, "pass")

Msg(LOOT_ROLL_ROLLED_NEED:format(87, ROBE, "Rocaescudo"))
Msg(LOOT_ROLL_ROLLED_NEED:format(54, ROBE, "Lucerna"))
Check("roll number is recorded", robe.players.Rocaescudo.roll, 87)
Check("second roll number is recorded", robe.players.Lucerna.roll, 54)

Msg(LOOT_ROLL_WON:format("Rocaescudo", ROBE))
Check("winner is recorded", robe.winner, "Rocaescudo")
Check("winner flag on player", robe.players.Rocaescudo.winner, true)
Check("entry is finished", robe.finished, true)

-- The same item dropping again starts a new entry
Msg(LOOT_ROLL_NEED:format("Lucerna", ROBE))
Check("same item after finishing = new entry", #LC.entries, 2)

----------------------------------------------------------------------
-- Other messages
----------------------------------------------------------------------
local HELM = Link(2345)
Msg(LOOT_ROLL_NEED:format("Saetaveloz", HELM))
local helm = Last()
Check("hunter level 30 needing leather is fine", LC:GetWarning(helm, helm.players.Saetaveloz), nil)
Check("hunter level 60 needing leather is suspicious",
    LC:GetWarning(helm, { name = "X", class = "HUNTER", level = 60, choice = "need" }),
    "Necesidad en Cuero: su clase usa Malla")
Check("warrior level 30 needing cloth: uses mail",
    LC:GetWarning(robe, { name = "X", class = "WARRIOR", level = 30, choice = "need" }),
    "Necesidad en Tela: su clase usa Malla")

Msg(LOOT_ROLL_PASSED_AUTO:format("Rocaescudo", HELM))
Check("automatic pass is recorded", helm.players.Rocaescudo.choice, "pass")
Msg(LOOT_ROLL_PASSED_SELF:format(HELM))
Check("own pass is recorded", helm.players.Yo.choice, "pass")

local SWORD = Link(3456)
Msg(LOOT_ROLL_DISENCHANT:format("Lucerna-Stormrage", SWORD))
local sword = Last()
Check("realm is removed from the name", sword.players.Lucerna and sword.players.Lucerna.choice, "disenchant")
Msg("Lucerna: Disenchant 33 for " .. SWORD)
Check("positional placeholders are understood", sword.players.Lucerna.roll, 33)
Check("weapons are never suspicious",
    LC:GetWarning(sword, { name = "X", class = "MAGE", level = 60, choice = "need" }), nil)

local cloak = { classID = 4, subclassID = 1, equipLoc = "INVTYPE_CLOAK" }
Check("cloaks are never suspicious",
    LC:GetWarning(cloak, { name = "X", class = "WARRIOR", level = 60, choice = "need" }), nil)

local before = #LC.entries
Msg("Hello world")
Check("unrelated messages are ignored", #LC.entries, before)

inGroup = false
Msg(LOOT_ROLL_NEED:format("Lucerna", Link(9999)))
Check("no new entry when not in a group", #LC.entries, before)
inGroup = true

-- Only maxItems entries are kept
Msg(LOOT_ROLL_NEED:format("Lucerna", Link(4567)))
Check("only maxItems entries are kept", #LC.entries, 4)
Check("the oldest entry is dropped", LC.entries[1] ~= robe, true)

----------------------------------------------------------------------
-- Chat warning (only printed locally when enabled)
----------------------------------------------------------------------
LootCheckerDB.chatWarnings = true
local n = #printed
Msg(LOOT_ROLL_NEED:format("Rocaescudo", Link(4567)))
Check("no chat warning for cloaks", #printed, n)
LC:Clear()
Msg(LOOT_ROLL_NEED:format("Rocaescudo", ROBE))
Check("chat warning printed once", #printed, n + 1)
Msg(LOOT_ROLL_ROLLED_NEED:format(10, ROBE, "Rocaescudo"))
Check("chat warning not repeated", #printed, n + 1)
LootCheckerDB.chatWarnings = false

----------------------------------------------------------------------
-- Simulation (/lc test) and slash commands
----------------------------------------------------------------------
LC:Clear()
SlashCmdList.LOOTCHECKER("test")
FlushTimers()
Check("simulation creates two items", #LC.entries, 2)
local tRobe, tHelm = LC.entries[1], LC.entries[2]
Check("simulation: robe winner", tRobe.winner, "Rocaescudo")
Check("simulation: helm winner", tHelm.winner, "Saetaveloz")
Check("simulation: warrior warning", LC:GetWarning(tRobe, tRobe.players.Rocaescudo) ~= nil, true)
Check("simulation: hunter warning", LC:GetWarning(tHelm, tHelm.players.Saetaveloz) ~= nil, true)

n = #printed
SlashCmdList.LOOTCHECKER("help")
Check("/lc help prints the commands", #printed > n, true)
SlashCmdList.LOOTCHECKER("clear")
Check("/lc clear empties the list", #LC.entries, 0)
SlashCmdList.LOOTCHECKER("")      -- open config: must not error
SlashCmdList.LOOTCHECKER("reset")
Check("/lc reset clears the position", LootCheckerDB.point, nil)

----------------------------------------------------------------------
print(("\n%d/%d tests passed"):format(total - failures, total))
if failures > 0 then os.exit(1) end

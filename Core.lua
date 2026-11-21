-- LootChecker - Core
-- Recoge las tiradas de botín (Necesidad / Codicia / Pasar) de los mensajes
-- de botín del chat y, si existe, del historial de botín del cliente.

local ADDON, ns = ...
local LC = {}
ns.LC = LC
_G.LootChecker = LC

LC.entries = {}   -- lista ordenada de objetos en tirada
LC.roster  = {}   -- nombre corto -> { class, role, level }

local defaults = {
    enabled       = true,   -- mostrar el recuadro cuando sale una tirada
    locked        = false,  -- bloquear la posición
    scale         = 1.0,
    autoHide      = 20,     -- segundos tras terminar la tirada (0 = nunca)
    maxItems      = 4,      -- objetos mostrados a la vez
    showRoleIcons = true,
    showRolls     = true,   -- mostrar el número del dado
    showWaiting   = true,   -- mostrar jugadores que aún no han elegido
    showWarnings  = true,   -- avisar de Necesidad sospechosa
    chatWarnings  = false,  -- escribir el aviso también en tu chat (solo tú lo ves)
    point         = nil,
}

----------------------------------------------------------------------
-- Utilidades
----------------------------------------------------------------------
local function IsSecret(v)
    return issecretvalue and issecretvalue(v) or false
end

local GetItemInfoCompat = (C_Item and C_Item.GetItemInfo) or GetItemInfo

function LC.ItemIDFromLink(link)
    if type(link) ~= "string" or IsSecret(link) then return nil end
    return tonumber(link:match("item:(%d+)"))
end

function LC.ShortName(name)
    if type(name) ~= "string" or IsSecret(name) then return nil end
    name = name:gsub("|H.-|h(.-)|h", "%1")      -- quita hipervínculos de jugador
    name = name:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    name = name:gsub("[%[%]]", "")
    name = name:gsub("%-.*$", "")                 -- quita el reino
    name = strtrim and strtrim(name) or name
    if name == "" then return nil end
    return name
end

function LC.Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99LootChecker|r: " .. tostring(msg))
end

----------------------------------------------------------------------
-- Grupo
----------------------------------------------------------------------
function LC:UpdateRoster()
    wipe(self.roster)
    local function add(unit)
        if not UnitExists(unit) then return end
        local name = UnitName(unit)
        if not name or IsSecret(name) then return end
        local _, class = UnitClass(unit)
        local role = UnitGroupRolesAssigned and UnitGroupRolesAssigned(unit) or "NONE"
        self.roster[name] = { class = class, role = role or "NONE", level = UnitLevel(unit) }
    end
    add("player")
    if IsInRaid() then
        for i = 1, GetNumGroupMembers() do add("raid" .. i) end
    else
        for i = 1, 4 do add("party" .. i) end
    end
end

----------------------------------------------------------------------
-- Objetos en tirada
----------------------------------------------------------------------
function LC:FillItemInfo(e)
    if e.isTest or e.classID or not e.link then return end
    local name, _, quality, _, _, _, _, _, equipLoc, texture, _, classID, subclassID = GetItemInfoCompat(e.link)
    if name then
        e.name       = name
        e.quality    = e.quality or quality
        e.texture    = e.texture or texture
        e.equipLoc   = equipLoc
        e.classID    = classID
        e.subclassID = subclassID
    end
end

function LC:NewEntry(link, texture, quality, rollID)
    local e = {
        link     = link,
        itemID   = LC.ItemIDFromLink(link),
        name     = link and link:match("%[(.-)%]") or "?",
        quality  = quality,
        texture  = texture,
        rollID   = rollID,
        players  = {},
        created  = GetTime(),
        finished = false,
    }
    self:FillItemInfo(e)
    for pname, info in pairs(self.roster) do
        e.players[pname] = { name = pname, class = info.class, role = info.role, level = info.level }
    end
    table.insert(self.entries, e)
    while #self.entries > (LootCheckerDB.maxItems or 4) do
        table.remove(self.entries, 1)
    end
    return e
end

function LC:GetPlayer(e, pname, class)
    local p = e.players[pname]
    if not p then
        local info = self.roster[pname]
        p = { name = pname, class = class or (info and info.class), role = info and info.role or "NONE",
              level = info and info.level }
        e.players[pname] = p
    elseif class and not p.class then
        p.class = class
    end
    return p
end

-- Busca el objeto activo más antiguo con ese ID que cumpla la condición
function LC:FindEntry(itemID, pred)
    if not itemID then return nil end
    for _, e in ipairs(self.entries) do
        if not e.finished and e.itemID == itemID and (not pred or pred(e)) then return e end
    end
    for _, e in ipairs(self.entries) do
        if not e.finished and e.itemID == itemID then return e end
    end
end

function LC:FindByRollID(rollID)
    for _, e in ipairs(self.entries) do
        if e.rollID == rollID then return e end
    end
end

function LC:FindByHistKey(key)
    for _, e in ipairs(self.entries) do
        if e.histKey == key then return e end
    end
end

function LC:Finish(e)
    if e.finished then return end
    e.finished   = true
    e.finishedAt = GetTime()
    local delay = LootCheckerDB.autoHide or 0
    if delay > 0 then
        C_Timer.After(delay + 0.1, function() LC:Cleanup() end)
    end
end

function LC:Cleanup()
    local now, delay = GetTime(), LootCheckerDB.autoHide or 0
    for i = #self.entries, 1, -1 do
        local e = self.entries[i]
        local expired = (e.finished and delay > 0 and now - e.finishedAt >= delay)
                     or (not e.finished and now - e.created > 300)
        if expired then table.remove(self.entries, i) end
    end
    if #self.entries == 0 then self:HideFrame() end
    self:Refresh()
end

function LC:Clear()
    wipe(self.entries)
    self:Refresh()
end

----------------------------------------------------------------------
-- Avisos de Necesidad sospechosa
----------------------------------------------------------------------
-- 1 Tela, 2 Cuero, 3 Malla, 4 Placas
local ARMOR_BY_CLASS = {
    WARRIOR = 4, PALADIN = 4, HUNTER = 3, SHAMAN = 3,
    ROGUE = 2, DRUID = 2, MAGE = 1, PRIEST = 1, WARLOCK = 1,
}
local ARMOR_NAMES = { "Tela", "Cuero", "Malla", "Placas" }
local BODY_SLOTS = {
    INVTYPE_HEAD = true, INVTYPE_SHOULDER = true, INVTYPE_CHEST = true, INVTYPE_ROBE = true,
    INVTYPE_WRIST = true, INVTYPE_HAND = true, INVTYPE_WAIST = true, INVTYPE_LEGS = true,
    INVTYPE_FEET = true,
}

function LC:GetWarning(e, p)
    if p.choice ~= "need" or not p.class then return nil end
    if e.classID == 4 and BODY_SLOTS[e.equipLoc] and e.subclassID and e.subclassID >= 1 and e.subclassID <= 4 then
        local best = ARMOR_BY_CLASS[p.class]
        if not best then return nil end
        -- Guerreros/paladines llevan malla y cazadores/chamanes cuero hasta nivel 40
        if best >= 3 and p.level and p.level > 0 and p.level < 40 then best = best - 1 end
        if e.subclassID < best then
            return ("Necesidad en %s: su clase usa %s"):format(ARMOR_NAMES[e.subclassID], ARMOR_NAMES[best])
        end
    end
    return nil
end

function LC:CheckWarning(e, p)
    if p.warned then return end
    local w = self:GetWarning(e, p)
    if w then
        p.warned = true
        if LootCheckerDB.showWarnings and LootCheckerDB.chatWarnings then
            LC.Print(("|cffff5555%s|r %s — %s"):format(p.name, w, e.link or e.name))
        end
    end
end

----------------------------------------------------------------------
-- Lectura de los mensajes de botín del chat (usa los textos del cliente,
-- así funciona en español o en cualquier idioma)
----------------------------------------------------------------------
local function BuildPattern(fmt)
    local order, n = {}, 0
    local s = fmt:gsub("%%(%d)%$([sd])", function(pos, t)
        n = n + 1; order[n] = tonumber(pos); return "\001" .. t
    end)
    s = s:gsub("%%([sd])", function(t)
        n = n + 1; order[n] = n; return "\001" .. t
    end)
    s = s:gsub("([%%%(%)%.%+%-%*%?%[%]%^%$])", "%%%1")
    s = s:gsub("\001s", "(.+)")
    s = s:gsub("\001d", "(%%d+)")
    return "^" .. s .. "$", order
end

-- Orden importante: los textos más específicos primero
local MESSAGE_DEFS = {
    { "LOOT_ROLL_PASSED_SELF_AUTO",       "choice", "pass",       self = true, item = 1 },
    { "LOOT_ROLL_PASSED_AUTO",            "choice", "pass",       player = 1, item = 2 },
    { "LOOT_ROLL_PASSED_AUTO_FEMALE",     "choice", "pass",       player = 1, item = 2 },
    { "LOOT_ROLL_NEED_SELF",              "choice", "need",       self = true, item = 1 },
    { "LOOT_ROLL_GREED_SELF",             "choice", "greed",      self = true, item = 1 },
    { "LOOT_ROLL_DISENCHANT_SELF",        "choice", "disenchant", self = true, item = 1 },
    { "LOOT_ROLL_TRANSMOG_SELF",          "choice", "transmog",   self = true, item = 1 },
    { "LOOT_ROLL_PASSED_SELF",            "choice", "pass",       self = true, item = 1 },
    { "LOOT_ROLL_NEED",                   "choice", "need",       player = 1, item = 2 },
    { "LOOT_ROLL_GREED",                  "choice", "greed",      player = 1, item = 2 },
    { "LOOT_ROLL_DISENCHANT",             "choice", "disenchant", player = 1, item = 2 },
    { "LOOT_ROLL_TRANSMOG",               "choice", "transmog",   player = 1, item = 2 },
    { "LOOT_ROLL_PASSED",                 "choice", "pass",       player = 1, item = 2 },
    { "LOOT_ROLL_ROLLED_NEED_ROLE_BONUS", "roll",   "need",       roll = 1, item = 2, player = 3 },
    { "LOOT_ROLL_ROLLED_NEED",            "roll",   "need",       roll = 1, item = 2, player = 3 },
    { "LOOT_ROLL_ROLLED_GREED",           "roll",   "greed",      roll = 1, item = 2, player = 3 },
    { "LOOT_ROLL_ROLLED_DE",              "roll",   "disenchant", roll = 1, item = 2, player = 3 },
    { "LOOT_ROLL_ROLLED_TRANSMOG",        "roll",   "transmog",   roll = 1, item = 2, player = 3 },
    { "LOOT_ROLL_YOU_WON",                "won",    nil,          self = true, item = 1 },
    { "LOOT_ROLL_WON",                    "won",    nil,          player = 1, item = 2 },
    { "LOOT_ROLL_ALL_PASSED",             "allpassed", nil,       item = 1 },
}

function LC:BuildPatterns()
    self.patterns = {}
    for _, d in ipairs(MESSAGE_DEFS) do
        local fmt = _G[d[1]]
        if type(fmt) == "string" and fmt ~= "" then
            local pattern, order = BuildPattern(fmt)
            table.insert(self.patterns, {
                pattern = pattern, order = order, kind = d[2], choice = d[3],
                self = d.self, item = d.item, player = d.player, roll = d.roll,
            })
        end
    end
end

function LC:OnLootMessage(msg)
    if type(msg) ~= "string" or IsSecret(msg) then return end
    for _, d in ipairs(self.patterns) do
        local caps = { msg:match(d.pattern) }
        if caps[1] then
            local args = {}
            for i, pos in ipairs(d.order) do args[pos] = caps[i] end
            self:HandleParsed(d, args)
            return
        end
    end
end

function LC:HandleParsed(d, args)
    local link   = args[d.item]
    local itemID = LC.ItemIDFromLink(link)
    if not itemID then return end
    local pname = d.self and UnitName("player") or LC.ShortName(args[d.player])

    if d.kind == "allpassed" then
        local e = self:FindEntry(itemID)
        if e then e.allPassed = true; self:Finish(e) end
        self:Refresh()
        return
    end
    if not pname then return end

    local pred
    if d.kind == "choice" then
        pred = function(e) local p = e.players[pname]; return not p or not p.choice end
    elseif d.kind == "roll" then
        pred = function(e) local p = e.players[pname]; return p and p.choice and not p.roll end
    end

    local e = self:FindEntry(itemID, pred)
    if not e then
        if not IsInGroup() then return end
        self:UpdateRoster()
        e = self:NewEntry(link)
        self:ShowFrame()
    end

    local p = self:GetPlayer(e, pname)
    if d.kind == "choice" then
        p.choice = d.choice
        self:CheckWarning(e, p)
    elseif d.kind == "roll" then
        p.roll = tonumber(args[d.roll])
        p.choice = p.choice or d.choice
    elseif d.kind == "won" then
        p.winner = true
        e.winner = pname
        self:Finish(e)
    end
    self:Refresh()
end

----------------------------------------------------------------------
-- Historial de botín del cliente moderno (si existe en Forever)
----------------------------------------------------------------------
local STATE_MAP = { [0] = "need", [1] = "need", [2] = "transmog", [3] = "greed", [5] = "pass" }

function LC:OnHistoryDrop(encounterID, lootListID)
    if not (C_LootHistory and C_LootHistory.GetSortedInfoForDrop) then return end
    local ok, info = pcall(C_LootHistory.GetSortedInfoForDrop, encounterID, lootListID)
    if not ok or type(info) ~= "table" or type(info.itemHyperlink) ~= "string" then return end

    local key = tostring(encounterID) .. ":" .. tostring(lootListID)
    local e = self:FindByHistKey(key)
    if not e then
        local itemID = LC.ItemIDFromLink(info.itemHyperlink)
        e = self:FindEntry(itemID, function(x) return not x.histKey end)
        if not e then
            if not IsInGroup() then return end
            self:UpdateRoster()
            e = self:NewEntry(info.itemHyperlink)
            self:ShowFrame()
        end
        e.histKey = key
    end

    pcall(function()
        for _, r in ipairs(info.rollInfos or {}) do
            local pname = LC.ShortName(r.playerName)
            if pname then
                local p = self:GetPlayer(e, pname, r.playerClass)
                local c = STATE_MAP[r.state]
                if c then
                    p.choice  = c
                    p.offspec = (r.state == 1) or nil
                    self:CheckWarning(e, p)
                end
                if type(r.roll) == "number" then p.roll = r.roll end
                if r.isWinner then p.winner = true; e.winner = pname; self:Finish(e) end
            end
        end
        if info.allPassed then e.allPassed = true; self:Finish(e) end
    end)
    self:Refresh()
end

----------------------------------------------------------------------
-- Eventos
----------------------------------------------------------------------
local ev = CreateFrame("Frame")
local function SafeRegister(event) pcall(ev.RegisterEvent, ev, event) end

ev:RegisterEvent("ADDON_LOADED")
ev:SetScript("OnEvent", function(_, event, ...)
    if event == "ADDON_LOADED" then
        if ... ~= ADDON then return end
        LootCheckerDB = LootCheckerDB or {}
        for k, v in pairs(defaults) do
            if LootCheckerDB[k] == nil then LootCheckerDB[k] = v end
        end
        LC:BuildPatterns()
        LC:ApplySettings()
        LC:CreateConfig()
        SafeRegister("GROUP_ROSTER_UPDATE")
        SafeRegister("PLAYER_ROLES_ASSIGNED")
        SafeRegister("START_LOOT_ROLL")
        SafeRegister("CHAT_MSG_LOOT")
        SafeRegister("LOOT_HISTORY_UPDATE_DROP")
        SafeRegister("GET_ITEM_INFO_RECEIVED")
        ev:UnregisterEvent("ADDON_LOADED")

    elseif event == "GROUP_ROSTER_UPDATE" or event == "PLAYER_ROLES_ASSIGNED" then
        LC:UpdateRoster()

    elseif event == "START_LOOT_ROLL" then
        local rollID = ...
        local link = GetLootRollItemLink and GetLootRollItemLink(rollID)
        if not link or LC:FindByRollID(rollID) then return end
        local texture, _, _, quality = GetLootRollItemInfo(rollID)
        LC:UpdateRoster()
        LC:NewEntry(link, texture, quality, rollID)
        LC:ShowFrame()
        LC:Refresh()

    elseif event == "CHAT_MSG_LOOT" then
        LC:OnLootMessage(...)

    elseif event == "LOOT_HISTORY_UPDATE_DROP" then
        LC:OnHistoryDrop(...)

    elseif event == "GET_ITEM_INFO_RECEIVED" then
        if #LC.entries > 0 then LC:Refresh() end
    end
end)

----------------------------------------------------------------------
-- Comandos
----------------------------------------------------------------------
SLASH_LOOTCHECKER1 = "/lootchecker"
SLASH_LOOTCHECKER2 = "/lc"
SlashCmdList.LOOTCHECKER = function(msg)
    msg = (msg or ""):lower():match("^%s*(.-)%s*$")
    if msg == "test" then
        LC:RunTest()
    elseif msg == "show" then
        LC:ShowFrame(true); LC:Refresh()
    elseif msg == "hide" then
        LC:HideFrame()
    elseif msg == "clear" then
        LC:Clear()
    elseif msg == "reset" then
        LootCheckerDB.point = nil
        LC:ApplySettings()
        LC.Print("Posición restablecida.")
    elseif msg == "config" or msg == "" then
        LC:OpenConfig()
    else
        LC.Print("/lc  - configuración")
        LC.Print("/lc test  - simulación (funciona sin grupo)")
        LC.Print("/lc show | hide | clear | reset")
    end
end

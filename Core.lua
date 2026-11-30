-- LootChecker - Core
-- Collects group loot roll choices (Need / Greed / Pass...) from the loot
-- chat messages and, when available, from the client's loot history.

local ADDON, ns = ...
local L = ns.L
local LC = {}
ns.LC = LC
_G.LootChecker = LC

LC.entries     = {}  -- ordered list of items being rolled on
LC.roster      = {}  -- short name -> { class, role, level }
LC.rosterFirst = {}  -- first name -> roster key
LC.rosterGUID  = {}  -- GUID -> roster key

local DB_VERSION = 2

local defaults = {
    enabled       = true,   -- show the window when a roll starts
    locked        = false,  -- lock the window position
    scale         = 1.0,
    autoHide      = 45,     -- seconds after a roll ends (0 = never)
    maxItems      = 4,      -- items shown at once
    showRoleIcons = true,
    showRolls     = true,   -- show the roll number
    showWaiting   = true,   -- show players who have not picked yet
    showWarnings  = true,   -- flag suspicious Need rolls
    chatWarnings  = false,  -- also print the warning in your own chat
    point         = nil,
}

----------------------------------------------------------------------
-- Helpers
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
    name = name:gsub("|H.-|h(.-)|h", "%1")      -- strip player hyperlinks
    name = name:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    name = name:gsub("[%[%]]", "")
    name = name:gsub("%-.*$", "")                 -- strip the realm
    name = strtrim and strtrim(name) or name
    if name == "" then return nil end
    return name
end

function LC.Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99LootChecker|r: " .. tostring(msg))
end

-- Fills missing settings and upgrades values saved by older versions.
function LC.MigrateDB(db)
    for k, v in pairs(defaults) do
        if db[k] == nil then db[k] = v end
    end
    if (db.dbVersion or 1) < 2 then
        -- v1 default (20 s) hid the window too quickly
        if db.autoHide == 20 then db.autoHide = 45 end
    end
    db.dbVersion = DB_VERSION
    return db
end

----------------------------------------------------------------------
-- Group roster
----------------------------------------------------------------------
local function FirstWord(name)
    return name and name:match("^(%S+)")
end

function LC:UpdateRoster()
    wipe(self.roster)
    wipe(self.rosterFirst)
    wipe(self.rosterGUID)
    local function add(unit)
        if not UnitExists(unit) then return end
        local name = UnitName(unit)
        if not name or IsSecret(name) then return end
        local _, class = UnitClass(unit)
        local role = UnitGroupRolesAssigned and UnitGroupRolesAssigned(unit) or "NONE"
        self.roster[name] = { class = class, role = role or "NONE", level = UnitLevel(unit) }
        local first = FirstWord(name)
        if first then self.rosterFirst[first] = name end
        local guid = UnitGUID and UnitGUID(unit)
        if guid and not IsSecret(guid) then self.rosterGUID[guid] = name end
    end
    add("player")
    if IsInRaid() then
        for i = 1, GetNumGroupMembers() do add("raid" .. i) end
    else
        for i = 1, 4 do add("party" .. i) end
    end
end

-- WoW Forever characters have a surname: the roster gives "Kirtas" while
-- loot messages give "Kirtas Wefent". Returns the player's roster key and,
-- when there is one, the full name to display.
function LC:ResolveName(raw, guid)
    local name = LC.ShortName(raw)
    if guid and not IsSecret(guid) and self.rosterGUID[guid] then
        local key = self.rosterGUID[guid]
        return key, (name and #name > #key) and name or nil
    end
    if not name then return nil end
    if self.roster[name] then return name end
    local key = self.rosterFirst[FirstWord(name)]
    if key then
        return key, (#name > #key) and name or nil
    end
    return name
end

----------------------------------------------------------------------
-- Items being rolled on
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

function LC:GetPlayer(e, pname, class, display)
    local p = e.players[pname]
    if not p then
        local info = self.roster[pname]
        p = { name = pname, class = class or (info and info.class), role = info and info.role or "NONE",
              level = info and info.level }
        e.players[pname] = p
    elseif class and not p.class then
        p.class = class
    end
    if display then p.display = display end
    return p
end

-- Oldest active entry for this item that matches the condition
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

-- When a roll ends its countdown starts. The window runs the countdown and
-- pauses it while the mouse is over it.
function LC:Finish(e)
    if e.finished then return end
    e.finished   = true
    e.finishedAt = GetTime()
    e.remaining  = LootCheckerDB.autoHide or 0
end

-- Advances the countdowns. Returns true if an entry was removed.
function LC:Tick(elapsed, paused)
    local delay   = LootCheckerDB.autoHide or 0
    local now     = GetTime()
    local removed = false
    for i = #self.entries, 1, -1 do
        local e = self.entries[i]
        if e.finished then
            if delay > 0 then
                if not paused then e.remaining = (e.remaining or delay) - elapsed end
                if e.remaining <= 0 then table.remove(self.entries, i); removed = true end
            end
        elseif now - e.created > 300 then
            table.remove(self.entries, i); removed = true
        end
    end
    return removed
end

-- Drops finished entries (when the window is closed with the X button)
function LC:DropFinished()
    for i = #self.entries, 1, -1 do
        if self.entries[i].finished then table.remove(self.entries, i) end
    end
end

function LC:Clear()
    wipe(self.entries)
    self:Refresh()
end

----------------------------------------------------------------------
-- Suspicious Need warnings
----------------------------------------------------------------------
-- 1 Cloth, 2 Leather, 3 Mail, 4 Plate
local ARMOR_BY_CLASS = {
    WARRIOR = 4, PALADIN = 4, HUNTER = 3, SHAMAN = 3,
    ROGUE = 2, DRUID = 2, MAGE = 1, PRIEST = 1, WARLOCK = 1,
}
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
        -- Warriors/paladins wear mail and hunters/shamans leather until level 40
        if best >= 3 and p.level and p.level > 0 and p.level < 40 then best = best - 1 end
        if e.subclassID < best then
            return L.WARN_ARMOR:format(L["ARMOR_" .. e.subclassID], L["ARMOR_" .. best])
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
            LC.Print(("|cffff5555%s|r %s — %s"):format(p.display or p.name, w, e.link or e.name))
        end
    end
end

----------------------------------------------------------------------
-- Loot chat parsing. Patterns are built from the client's own strings,
-- so it works in any game language.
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

-- Order matters: fixed texts first, then the more specific patterns.
-- "Everyone passed on: %s" must come before "%s passed on: %s", or it
-- would be read as a player called "Everyone" passing.
local MESSAGE_DEFS = {
    { "LOOT_ROLL_ALL_PASSED",             "allpassed", nil,       item = 1 },
    { "LOOT_ROLL_YOU_WON",                "won",    nil,          self = true, item = 1 },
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
    { "LOOT_ROLL_WON",                    "won",    nil,          player = 1, item = 2 },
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

    if d.kind == "allpassed" then
        local e = self:FindEntry(itemID)
        if e then e.allPassed = true; self:Finish(e) end
        self:Refresh()
        return
    end

    local pname, display
    if d.self then
        pname = UnitName("player")
    else
        pname, display = self:ResolveName(args[d.player])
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

    local p = self:GetPlayer(e, pname, nil, display)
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
-- Modern client loot history (used if WoW Forever provides it)
----------------------------------------------------------------------
-- Enum.EncounterLootDropRollState: 0 NeedMainSpec, 1 NeedOffSpec,
-- 2 Transmog, 3 Greed, 4 NoRoll (still picking), 5 Pass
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
            local pname, display = self:ResolveName(r.playerName, r.playerGUID)
            if pname then
                local p = self:GetPlayer(e, pname, r.playerClass, display)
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
-- Events
----------------------------------------------------------------------
local ev = CreateFrame("Frame")
local function SafeRegister(event) pcall(ev.RegisterEvent, ev, event) end

ev:RegisterEvent("ADDON_LOADED")
ev:SetScript("OnEvent", function(_, event, ...)
    if event == "ADDON_LOADED" then
        if ... ~= ADDON then return end
        LootCheckerDB = LC.MigrateDB(LootCheckerDB or {})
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
-- Slash commands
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
        LC.Print(L.POSITION_RESET)
    elseif msg == "config" or msg == "" then
        LC:OpenConfig()
    else
        LC.Print(L.HELP_CONFIG)
        LC.Print(L.HELP_TEST)
        LC.Print(L.HELP_OTHER)
    end
end

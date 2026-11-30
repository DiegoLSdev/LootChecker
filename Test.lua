-- LootChecker - Simulation (/lc test). Works without a group.
local ADDON, ns = ...
local L  = ns.L
local LC = ns.LC

local testRunning = false

local function FakeEntry(name, quality, texture, subclassID, equipLoc, party)
    local e = {
        isTest = true, name = name, quality = quality, texture = texture,
        classID = 4, subclassID = subclassID, equipLoc = equipLoc,
        players = {}, created = GetTime(), finished = false,
    }
    for _, m in ipairs(party) do
        e.players[m.name] = { name = m.name, display = m.display, class = m.class, role = m.role, level = 60 }
    end
    table.insert(LC.entries, e)
    while #LC.entries > (LootCheckerDB.maxItems or 4) do table.remove(LC.entries, 1) end
    return e
end

function LC:RunTest()
    if testRunning then return end
    testRunning = true

    local me = UnitName("player")
    local _, myClass = UnitClass("player")
    local myRole = (UnitGroupRolesAssigned and UnitGroupRolesAssigned("player")) or "NONE"
    if myRole == "NONE" then myRole = "DAMAGER" end

    -- Made-up party; names with a surname, like WoW Forever characters
    local party = {
        { name = "Brakka",  display = "Brakka Ironhide",   class = "WARRIOR", role = "TANK" },
        { name = "Lumina",  display = "Lumina Dawnbright", class = "PRIEST",  role = "HEALER" },
        { name = "Sylvane", display = "Sylvane Thornwood", class = "HUNTER",  role = "DAMAGER" },
        { name = "Mirelle",                                class = "MAGE",    role = "DAMAGER" },
        { name = me,                                       class = myClass,   role = myRole },
    }

    -- Item 1: epic cloth robe (the warrior rolls Need -> warning)
    local robe = FakeEntry(L.TEST_ROBE, 4, "Interface\\Icons\\INV_Chest_Cloth_17", 1, "INVTYPE_ROBE", party)
    -- Item 2: rare leather helm (the level 60 hunter rolls Need -> warning)
    local helm = FakeEntry(L.TEST_HELM, 3, "Interface\\Icons\\INV_Helmet_41", 2, "INVTYPE_HEAD", party)

    LC:ShowFrame(true)
    LC:Refresh()

    local steps = {
        { robe, "Lumina",  "choice", "need" },
        { robe, "Brakka",  "choice", "need" },
        { helm, "Brakka",  "choice", "pass" },
        { robe, "Sylvane", "choice", "greed" },
        { helm, "Sylvane", "choice", "need" },
        { robe, "Mirelle", "choice", "need" },
        { helm, "Lumina",  "choice", "pass" },
        { robe, me,        "choice", "pass" },
        { helm, "Mirelle", "choice", "greed" },
        { helm, me,        "choice", "greed" },
        { robe, "Lumina",  "roll", 54 },
        { robe, "Brakka",  "roll", 87 },
        { robe, "Mirelle", "roll", 23 },
        { robe, "Brakka",  "won" },
        { helm, "Sylvane", "roll", 41 },
        { helm, "Sylvane", "won" },
    }

    for i, s in ipairs(steps) do
        C_Timer.After(i * 0.6, function()
            local e, pname, kind, value = s[1], s[2], s[3], s[4]
            local p = e.players[pname]
            if p then
                if kind == "choice" then
                    p.choice = value
                    LC:CheckWarning(e, p)
                elseif kind == "roll" then
                    p.roll = value
                elseif kind == "won" then
                    p.winner = true
                    e.winner = pname
                    LC:Finish(e)
                end
                LC:Refresh()
            end
            if i == #steps then testRunning = false end
        end)
    end
end

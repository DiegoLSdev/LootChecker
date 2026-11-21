-- LootChecker - Simulación (/lc test). Funciona sin estar en grupo.
local ADDON, ns = ...
local LC = ns.LC

local testRunning = false

local function FakeEntry(name, quality, texture, subclassID, equipLoc, party)
    local e = {
        isTest = true, name = name, quality = quality, texture = texture,
        classID = 4, subclassID = subclassID, equipLoc = equipLoc,
        players = {}, created = GetTime(), finished = false,
    }
    for _, m in ipairs(party) do
        e.players[m.name] = { name = m.name, class = m.class, role = m.role, level = 60 }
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

    local party = {
        { name = "Rocaescudo", class = "WARRIOR", role = "TANK" },
        { name = "Lucerna",    class = "PRIEST",  role = "HEALER" },
        { name = "Saetaveloz", class = "HUNTER",  role = "DAMAGER" },
        { name = "Brumanoche", class = "MAGE",    role = "DAMAGER" },
        { name = me,           class = myClass,   role = myRole },
    }

    -- Objeto 1: pechera de tela épica (el guerrero pide Necesidad -> aviso)
    local robe = FakeEntry("Túnica de la Llama Arcana", 4, "Interface\\Icons\\INV_Chest_Cloth_17",
        1, "INVTYPE_ROBE", party)
    -- Objeto 2: casco de cuero raro (el cazador pide Necesidad -> aviso)
    local helm = FakeEntry("Yelmo del Acechador", 3, "Interface\\Icons\\INV_Helmet_41",
        2, "INVTYPE_HEAD", party)

    LC:ShowFrame(true)
    LC:Refresh()

    local steps = {
        { robe, "Lucerna",    "choice", "need" },
        { robe, "Rocaescudo", "choice", "need" },
        { helm, "Rocaescudo", "choice", "pass" },
        { robe, "Saetaveloz", "choice", "greed" },
        { helm, "Saetaveloz", "choice", "need" },
        { robe, "Brumanoche", "choice", "need" },
        { helm, "Lucerna",    "choice", "pass" },
        { robe, me,           "choice", "pass" },
        { helm, "Brumanoche", "choice", "greed" },
        { helm, me,           "choice", "greed" },
        { robe, "Lucerna",    "roll", 54 },
        { robe, "Rocaescudo", "roll", 87 },
        { robe, "Brumanoche", "roll", 23 },
        { robe, "Rocaescudo", "won" },
        { helm, "Saetaveloz", "roll", 41 },
        { helm, "Saetaveloz", "won" },
    }

    for i, s in ipairs(steps) do
        C_Timer.After(i * 0.6, function()
            local e, pname, kind, value = s[1], s[2], s[3], s[4]
            local p = e.players[pname]
            if not p then return end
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
            if i == #steps then testRunning = false end
        end)
    end
end

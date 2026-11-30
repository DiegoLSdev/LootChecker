-- LootChecker - Roll window
local ADDON, ns = ...
local L  = ns.L
local LC = ns.LC

local WIDTH    = 320
local HEADER_H = 26
local ROW_H    = 16

-- Roll words come from the game client, so they match its language
local CHOICES = {
    need       = { label = NEED or "Need",                color = { 0.25, 1.00, 0.25 }, tex = "Interface\\Buttons\\UI-GroupLoot-Dice-Up", order = 1 },
    greed      = { label = GREED or "Greed",              color = { 1.00, 0.82, 0.00 }, tex = "Interface\\Buttons\\UI-GroupLoot-Coin-Up", order = 2 },
    disenchant = { label = ROLL_DISENCHANT or "Disenchant", color = { 0.70, 0.45, 1.00 }, tex = "Interface\\Buttons\\UI-GroupLoot-DE-Up",   order = 3 },
    transmog   = { label = TRANSMOGRIFY or "Transmog",    color = { 1.00, 0.50, 1.00 }, tex = "Interface\\Buttons\\UI-GroupLoot-Coin-Up", order = 4 },
    pass       = { label = PASS or "Pass",                color = { 0.60, 0.60, 0.60 }, tex = "Interface\\Buttons\\UI-GroupLoot-Pass-Up", order = 5 },
}
local WAITING = { label = L.WAITING, color = { 0.45, 0.45, 0.45 }, order = 6 }

local ROLE_ATLAS = { TANK = "roleicon-tiny-tank", HEALER = "roleicon-tiny-healer", DAMAGER = "roleicon-tiny-dps" }

local function ClassColor(class)
    local c = class and ((C_ClassColor and C_ClassColor.GetClassColor(class)) or (RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]))
    if c then return c.r, c.g, c.b end
    return 0.8, 0.8, 0.8
end

local function QualityColor(q)
    local c = q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
    if c then return c.r, c.g, c.b end
    return 1, 1, 1
end

local function SetRoleIcon(tex, role)
    local atlas = ROLE_ATLAS[role]
    if not atlas then tex:Hide(); return end
    if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas) then
        tex:SetAtlas(atlas)
    elseif GetTexCoordsForRoleSmallCircle then
        tex:SetTexture("Interface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES")
        tex:SetTexCoord(GetTexCoordsForRoleSmallCircle(role))
    else
        tex:Hide(); return
    end
    tex:Show()
end

----------------------------------------------------------------------
-- Main frame
----------------------------------------------------------------------
local frame = CreateFrame("Frame", "LootCheckerFrame", UIParent, "BackdropTemplate")
frame:SetSize(WIDTH, 60)
frame:SetFrameStrata("MEDIUM")
frame:SetBackdrop({
    bgFile   = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 14,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
})
frame:SetBackdropColor(0.04, 0.04, 0.07, 0.92)
frame:SetBackdropBorderColor(0.55, 0.55, 0.6, 1)
frame:SetMovable(true)
frame:EnableMouse(true)
frame:SetClampedToScreen(true)
frame:RegisterForDrag("LeftButton")
frame:SetScript("OnDragStart", function(self)
    if not LootCheckerDB.locked then self:StartMoving() end
end)
frame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local p, _, rp, x, y = self:GetPoint()
    LootCheckerDB.point = { p, rp, x, y }
end)
frame:Hide()
LC.frame = frame

local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
title:SetPoint("TOPLEFT", 10, -8)
title:SetText("|cff33ff99Loot|rChecker")

local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
close:SetSize(22, 22)
close:SetPoint("TOPRIGHT", 0, 0)
close:SetScript("OnClick", function()
    LC:DropFinished()
    LC:HideFrame()
end)

local empty = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
empty:SetPoint("TOPLEFT", 12, -26)
empty:SetText(L.NO_ROLLS)

----------------------------------------------------------------------
-- Headers (one per item) and rows (one per player)
----------------------------------------------------------------------
local headers, rows = {}, {}

local function GetHeader(i)
    local h = headers[i]
    if h then return h end
    h = CreateFrame("Frame", nil, frame)
    h:SetSize(WIDTH - 16, HEADER_H)
    h:EnableMouse(true)

    h.bg = h:CreateTexture(nil, "BACKGROUND")
    h.bg:SetAllPoints()
    h.bg:SetColorTexture(1, 1, 1, 0.05)

    h.icon = h:CreateTexture(nil, "ARTWORK")
    h.icon:SetSize(22, 22)
    h.icon:SetPoint("LEFT", 2, 0)
    h.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

    -- Time left before the item is removed from the window
    h.timer = CreateFrame("StatusBar", nil, h)
    h.timer:SetHeight(3)
    h.timer:SetPoint("BOTTOMLEFT", h, "BOTTOMLEFT", 0, 0)
    h.timer:SetPoint("BOTTOMRIGHT", h, "BOTTOMRIGHT", 0, 0)
    h.timer:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    h.timer:SetMinMaxValues(0, 1)
    h.timer.bg = h.timer:CreateTexture(nil, "BACKGROUND")
    h.timer.bg:SetAllPoints()
    h.timer.bg:SetColorTexture(0, 0, 0, 0.5)
    h.timer:Hide()

    h.status = h:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    h.status:SetPoint("RIGHT", -4, 0)
    h.status:SetJustifyH("RIGHT")

    h.name = h:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    h.name:SetPoint("LEFT", h.icon, "RIGHT", 6, 0)
    h.name:SetPoint("RIGHT", h.status, "LEFT", -6, 0)
    h.name:SetJustifyH("LEFT")
    h.name:SetWordWrap(false)

    h:SetScript("OnEnter", function(self)
        local e = self.entry
        if not e then return end
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        if e.link and not e.isTest then
            GameTooltip:SetHyperlink(e.link)
        else
            GameTooltip:AddLine(e.name, QualityColor(e.quality))
            GameTooltip:AddLine(L.TEST_ITEM, 0.7, 0.7, 0.7)
        end
        GameTooltip:Show()
    end)
    h:SetScript("OnLeave", function() GameTooltip:Hide() end)
    h:SetScript("OnMouseUp", function(self, button)
        if button == "LeftButton" and IsModifiedClick("CHATLINK") and self.entry and self.entry.link then
            ChatEdit_InsertLink(self.entry.link)
        end
    end)

    headers[i] = h
    return h
end

local function GetRow(i)
    local r = rows[i]
    if r then return r end
    r = CreateFrame("Frame", nil, frame)
    r:SetSize(WIDTH - 24, ROW_H)
    r:EnableMouse(true)

    r.bg = r:CreateTexture(nil, "BACKGROUND")
    r.bg:SetAllPoints()
    r.bg:SetColorTexture(1, 0.1, 0.1, 0.22)

    r.role = r:CreateTexture(nil, "ARTWORK")
    r.role:SetSize(14, 14)
    r.role:SetPoint("LEFT", 0, 0)

    r.name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.name:SetPoint("LEFT", 18, 0)
    r.name:SetWidth(130)
    r.name:SetJustifyH("LEFT")
    r.name:SetWordWrap(false)

    r.choiceIcon = r:CreateTexture(nil, "ARTWORK")
    r.choiceIcon:SetSize(14, 14)
    r.choiceIcon:SetPoint("LEFT", 152, 0)

    r.choice = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.choice:SetPoint("LEFT", 170, 0)
    r.choice:SetJustifyH("LEFT")

    r.winner = r:CreateTexture(nil, "OVERLAY")
    r.winner:SetSize(13, 13)
    r.winner:SetPoint("RIGHT", 0, 0)
    r.winner:SetTexture("Interface\\GroupFrame\\UI-Group-LeaderIcon")

    r.roll = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.roll:SetPoint("RIGHT", -16, 0)
    r.roll:SetJustifyH("RIGHT")

    r.warn = r:CreateTexture(nil, "OVERLAY")
    r.warn:SetSize(14, 14)
    r.warn:SetPoint("RIGHT", r.roll, "LEFT", -4, 0)
    r.warn:SetTexture("Interface\\DialogFrame\\UI-Dialog-Icon-AlertNew")

    r:SetScript("OnEnter", function(self)
        if not self.warning then return end
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine(L.SUSPICIOUS_NEED, 1, 0.3, 0.3)
        GameTooltip:AddLine(self.warning, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)

    rows[i] = r
    return r
end

local function SortedPlayers(e)
    local list = {}
    for _, p in pairs(e.players) do table.insert(list, p) end
    table.sort(list, function(a, b)
        local oa = (CHOICES[a.choice] or WAITING).order
        local ob = (CHOICES[b.choice] or WAITING).order
        if oa ~= ob then return oa < ob end
        if (a.roll or -1) ~= (b.roll or -1) then return (a.roll or -1) > (b.roll or -1) end
        return a.name < b.name
    end)
    return list
end

----------------------------------------------------------------------
-- Drawing
----------------------------------------------------------------------
function LC:Refresh()
    local db = LootCheckerDB
    local y = -24
    local hi, ri = 0, 0

    for _, e in ipairs(self.entries) do
        self:FillItemInfo(e)
        local list = SortedPlayers(e)

        hi = hi + 1
        local h = GetHeader(hi)
        h.entry = e
        h:ClearAllPoints()
        h:SetPoint("TOPLEFT", 8, y)
        h.icon:SetTexture(e.texture or 134400)
        h.name:SetText(e.name or "?")
        h.name:SetTextColor(QualityColor(e.quality))

        local chosen, total = 0, 0
        for _, p in ipairs(list) do
            total = total + 1
            if p.choice then chosen = chosen + 1 end
        end
        if e.allPassed then
            h.status:SetText("|cff999999" .. L.EVERYONE_PASSED .. "|r")
        elseif e.winner then
            -- Only the first name, so it fits in the header
            local p = e.players[e.winner]
            local r, g, b = ClassColor(p and p.class)
            h.status:SetText(("%s |cff%02x%02x%02x%s|r"):format(L.WINS, r * 255, g * 255, b * 255, e.winner))
        else
            h.status:SetText(("%d/%d"):format(chosen, total))
        end
        h:Show()
        y = y - HEADER_H - 2

        for _, p in ipairs(list) do
            if db.showWaiting or p.choice then
                ri = ri + 1
                local r = GetRow(ri)
                r:ClearAllPoints()
                r:SetPoint("TOPLEFT", 14, y)

                if db.showRoleIcons then
                    SetRoleIcon(r.role, p.role)
                else
                    r.role:Hide()
                end

                r.name:SetText(p.display or p.name)
                r.name:SetTextColor(ClassColor(p.class))

                local c = CHOICES[p.choice] or WAITING
                local label = c.label
                if p.offspec then label = label .. L.OFFSPEC end
                r.choice:SetText(label)
                r.choice:SetTextColor(unpack(c.color))
                if c.tex then
                    r.choiceIcon:SetTexture(c.tex)
                    r.choiceIcon:Show()
                else
                    r.choiceIcon:Hide()
                end

                r.roll:SetText((db.showRolls and p.roll) and tostring(p.roll) or "")
                r.winner:SetShown(p.winner == true)

                r.warning = db.showWarnings and self:GetWarning(e, p) or nil
                r.warn:SetShown(r.warning ~= nil)
                r.bg:SetShown(r.warning ~= nil)

                r:Show()
                y = y - ROW_H
            end
        end
        y = y - 8
    end

    for i = hi + 1, #headers do headers[i]:Hide(); headers[i].entry = nil end
    for i = ri + 1, #rows do rows[i]:Hide() end

    empty:SetShown(hi == 0)
    if hi == 0 then y = y - 18 end
    frame:SetHeight(-y + 4)

    if hi == 0 and frame:IsShown() and not frame.manual then
        frame:Hide()
    end
end

----------------------------------------------------------------------
-- Countdown: paused while the mouse is over the window
----------------------------------------------------------------------
local function UpdateTimerBars(paused)
    local delay = LootCheckerDB.autoHide or 0
    for _, h in ipairs(headers) do
        local e = h.entry
        if h:IsShown() and e and e.finished and delay > 0 then
            local frac = math.max(0, math.min(1, (e.remaining or delay) / delay))
            h.timer:SetValue(frac)
            if paused then
                h.timer:SetStatusBarColor(0.35, 0.7, 1.0)                    -- blue: paused
            else
                h.timer:SetStatusBarColor(1 - frac, 0.35 + 0.55 * frac, 0.15) -- green -> red
            end
            h.timer:Show()
        else
            h.timer:Hide()
        end
    end
end

frame:SetScript("OnUpdate", function(self, elapsed)
    local paused = self:IsMouseOver()
    if LC:Tick(elapsed, paused) then
        if #LC.entries == 0 then LC:HideFrame() end
        LC:Refresh()
    end
    UpdateTimerBars(paused)
end)

function LC:ShowFrame(manual)
    if not manual and not LootCheckerDB.enabled then return end
    frame.manual = manual or nil
    frame:Show()
end

function LC:HideFrame()
    frame.manual = nil
    frame:Hide()
end

function LC:ApplySettings()
    local db = LootCheckerDB
    frame:SetScale(db.scale or 1)
    frame:ClearAllPoints()
    if db.point then
        frame:SetPoint(db.point[1], UIParent, db.point[2], db.point[3], db.point[4])
    else
        frame:SetPoint("RIGHT", UIParent, "RIGHT", -260, 80)
    end
    if frame:IsShown() then self:Refresh() end
end

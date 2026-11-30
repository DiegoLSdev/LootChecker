-- LootChecker - Options panel (Esc > Options > AddOns > LootChecker)
local ADDON, ns = ...
local L  = ns.L
local LC = ns.LC

local controls = {}

local function MakeCheck(parent, label, tip, key, x, y)
    local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    cb:SetSize(26, 26)
    cb:SetPoint("TOPLEFT", x, y)
    local text = cb.Text or cb.text
    if not text then
        text = cb:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        text:SetPoint("LEFT", cb, "RIGHT", 2, 0)
    end
    text:SetText(label)
    cb:SetScript("OnClick", function(self)
        LootCheckerDB[key] = self:GetChecked() and true or false
        LC:ApplySettings()
    end)
    if tip then
        cb:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(label)
            GameTooltip:AddLine(tip, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        cb:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    cb.Refresh = function() cb:SetChecked(LootCheckerDB[key]) end
    table.insert(controls, cb)
    return cb
end

local function MakeSlider(parent, label, minV, maxV, step, key, fmt, x, y)
    local s = CreateFrame("Slider", nil, parent, "BackdropTemplate")
    s:SetOrientation("HORIZONTAL")
    s:SetSize(220, 16)
    s:SetPoint("TOPLEFT", x, y)
    s:SetBackdrop({
        bgFile = "Interface\\Buttons\\UI-SliderBar-Background",
        edgeFile = "Interface\\Buttons\\UI-SliderBar-Border",
        tile = true, tileSize = 8, edgeSize = 8,
        insets = { left = 3, right = 3, top = 6, bottom = 6 },
    })
    s:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
    s:SetMinMaxValues(minV, maxV)
    s:SetValueStep(step)
    s:SetObeyStepOnDrag(true)

    local text = s:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    text:SetPoint("BOTTOMLEFT", s, "TOPLEFT", 0, 4)
    local lo = s:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    lo:SetPoint("TOPLEFT", s, "BOTTOMLEFT", 0, -1)
    lo:SetText(fmt(minV))
    local hi = s:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    hi:SetPoint("TOPRIGHT", s, "BOTTOMRIGHT", 0, -1)
    hi:SetText(fmt(maxV))

    local function update(v)
        text:SetText(label .. ": |cffffffff" .. fmt(v) .. "|r")
    end
    s:SetScript("OnValueChanged", function(self, v)
        v = math.floor(v / step + 0.5) * step
        if self.refreshing then update(v) return end
        LootCheckerDB[key] = v
        update(v)
        LC:ApplySettings()
    end)
    s.Refresh = function()
        s.refreshing = true
        s:SetValue(LootCheckerDB[key])
        update(LootCheckerDB[key])
        s.refreshing = nil
    end
    table.insert(controls, s)
    return s
end

local function MakeButton(parent, label, width, x, y, onClick)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(width, 24)
    b:SetPoint("TOPLEFT", x, y)
    b:SetText(label)
    b:SetScript("OnClick", onClick)
    return b
end

function LC:CreateConfig()
    local panel = CreateFrame("Frame")
    panel.name = "LootChecker"

    local t = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    t:SetPoint("TOPLEFT", 16, -16)
    t:SetText("|cff33ff99Loot|rChecker")
    local sub = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    sub:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 0, -6)
    sub:SetWidth(560)
    sub:SetJustifyH("LEFT")
    sub:SetText(L.OPT_SUBTITLE)

    local y = -70
    MakeCheck(panel, L.OPT_ENABLED, nil, "enabled", 16, y);                       y = y - 28
    MakeCheck(panel, L.OPT_LOCKED, L.OPT_LOCKED_TIP, "locked", 16, y);            y = y - 28
    MakeCheck(panel, L.OPT_ROLES, L.OPT_ROLES_TIP, "showRoleIcons", 16, y);       y = y - 28
    MakeCheck(panel, L.OPT_ROLLS, nil, "showRolls", 16, y);                       y = y - 28
    MakeCheck(panel, L.OPT_WAITING, nil, "showWaiting", 16, y);                   y = y - 28
    MakeCheck(panel, L.OPT_WARNINGS, L.OPT_WARNINGS_TIP, "showWarnings", 16, y);  y = y - 28
    MakeCheck(panel, L.OPT_CHAT, L.OPT_CHAT_TIP, "chatWarnings", 40, y);          y = y - 44

    MakeSlider(panel, L.OPT_SCALE, 0.6, 1.6, 0.05, "scale",
        function(v) return ("%.2f"):format(v) end, 22, y);                          y = y - 50
    MakeSlider(panel, L.OPT_AUTOHIDE, 0, 180, 5, "autoHide",
        function(v) return v == 0 and L.OPT_NEVER or L.OPT_SECONDS:format(v) end, 22, y);  y = y - 50
    MakeSlider(panel, L.OPT_MAXITEMS, 1, 8, 1, "maxItems",
        function(v) return tostring(v) end, 22, y);                                 y = y - 44

    MakeButton(panel, L.OPT_TEST, 160, 16, y, function() LC:RunTest() end)
    MakeButton(panel, L.OPT_RESET, 160, 184, y, function()
        LootCheckerDB.point = nil
        LC:ApplySettings()
    end)
    MakeButton(panel, L.OPT_CLEAR, 100, 352, y, function() LC:Clear() end)

    local help = panel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    help:SetPoint("TOPLEFT", 16, y - 36)
    help:SetText(L.OPT_COMMANDS)

    panel:SetScript("OnShow", function()
        for _, c in ipairs(controls) do c.Refresh() end
    end)

    if Settings and Settings.RegisterCanvasLayoutCategory then
        local category = Settings.RegisterCanvasLayoutCategory(panel, "LootChecker")
        Settings.RegisterAddOnCategory(category)
        self.settingsCategory = category
    elseif InterfaceOptions_AddCategory then
        InterfaceOptions_AddCategory(panel)
    end
    self.configPanel = panel
end

function LC:OpenConfig()
    if self.settingsCategory and Settings and Settings.OpenToCategory then
        Settings.OpenToCategory(self.settingsCategory:GetID())
    elseif InterfaceOptionsFrame_OpenToCategory then
        InterfaceOptionsFrame_OpenToCategory(self.configPanel)
        InterfaceOptionsFrame_OpenToCategory(self.configPanel)
    end
end

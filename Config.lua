-- LootChecker - Panel de configuración (Esc > Opciones > AddOns > LootChecker)
local ADDON, ns = ...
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
    sub:SetText("Muestra qué pide cada jugador en las tiradas de botín del grupo, con el color de su clase y su rol.")

    local y = -70
    MakeCheck(panel, "Mostrar el recuadro al salir una tirada", nil, "enabled", 16, y);  y = y - 28
    MakeCheck(panel, "Bloquear posición", "Impide arrastrar el recuadro.", "locked", 16, y);  y = y - 28
    MakeCheck(panel, "Iconos de rol (tanque / sanador / DPS)",
        "Solo aparecen si el jugador tiene un rol asignado en el grupo.", "showRoleIcons", 16, y);  y = y - 28
    MakeCheck(panel, "Mostrar el número del dado", nil, "showRolls", 16, y);  y = y - 28
    MakeCheck(panel, "Mostrar jugadores que aún no han elegido", nil, "showWaiting", 16, y);  y = y - 28
    MakeCheck(panel, "Marcar Necesidad sospechosa",
        "Marca en rojo a quien pide Necesidad en una pieza de armadura que no es la de su clase (p. ej. un guerrero en tela).",
        "showWarnings", 16, y);  y = y - 28
    MakeCheck(panel, "Avisarme también en el chat",
        "Escribe el aviso de Necesidad sospechosa en tu ventana de chat. Solo lo ves tú.",
        "chatWarnings", 40, y);  y = y - 44

    MakeSlider(panel, "Escala", 0.6, 1.6, 0.05, "scale", function(v) return ("%.2f"):format(v) end, 22, y);  y = y - 50
    MakeSlider(panel, "Ocultar tras terminar", 0, 120, 5, "autoHide",
        function(v) return v == 0 and "nunca" or (v .. " s") end, 22, y);  y = y - 50
    MakeSlider(panel, "Objetos a la vez", 1, 8, 1, "maxItems", function(v) return tostring(v) end, 22, y);  y = y - 44

    MakeButton(panel, "Probar (simulación)", 160, 16, y, function() LC:RunTest() end)
    MakeButton(panel, "Restablecer posición", 160, 184, y, function()
        LootCheckerDB.point = nil
        LC:ApplySettings()
    end)
    MakeButton(panel, "Limpiar", 100, 352, y, function() LC:Clear() end)

    local help = panel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    help:SetPoint("TOPLEFT", 16, y - 36)
    help:SetText("Comandos: /lc  ·  /lc test  ·  /lc show  ·  /lc hide  ·  /lc clear  ·  /lc reset")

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

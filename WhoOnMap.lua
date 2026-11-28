local buttons = {
    left = "LeftButton", right = "RightButton", middle = "MiddleButton",
    button4 = "Button4", button5 = "Button5",
}
local defaultBinding = "shift right"
local mouseButton = buttons.right
local modifiers = { shift = true }
local refreshButton, shortcutLabel

local function ParseBinding(input)
    local keys, buttonName = {}, nil
    for token in input:gmatch("%S+") do
        if buttons[token] and not buttonName then
            buttonName = token
        elseif (token == "shift" or token == "alt" or token == "ctrl") and not keys[token] then
            keys[token] = true
        else
            return
        end
    end
    if buttonName and next(keys) then return keys, buttons[buttonName] end
end

local function SearchModifierDown()
    return (not not IsShiftKeyDown()) == (modifiers.shift == true)
        and (not not IsAltKeyDown()) == (modifiers.alt == true)
        and (not not IsControlKeyDown()) == (modifiers.ctrl == true)
end

local buttonLabels = {
    LeftButton = "Left click", RightButton = "Right click", MiddleButton = "Middle click",
    Button4 = "Mouse button 4", Button5 = "Mouse button 5",
}

local function RefreshLabel()
    if not shortcutLabel then return end
    local parts = {}
    if modifiers.ctrl then parts[#parts + 1] = "Ctrl" end
    if modifiers.alt then parts[#parts + 1] = "Alt" end
    if modifiers.shift then parts[#parts + 1] = "Shift" end
    parts[#parts + 1] = buttonLabels[mouseButton]
    shortcutLabel:SetText("Current shortcut: " .. table.concat(parts, " + "))
end

local function ApplyBinding(input)
    local keys, button = ParseBinding(input)
    if not keys then return false end
    if InCombatLockdown() then
        UIErrorsFrame:AddMessage("WhoOnMap: Change the shortcut after combat.", 1, 0.8, 0.3)
        return false
    end
    modifiers, mouseButton, WhoOnMapBinding = keys, button, input
    if refreshButton then refreshButton() end
    RefreshLabel()
    return true
end

local function RegisterSettings()
    local panel = CreateFrame("Frame")
    panel:Hide()
    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("WhoOnMap")

    shortcutLabel = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    shortcutLabel:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -20)
    RefreshLabel()

    local hint = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    hint:SetPoint("TOPLEFT", shortcutLabel, "BOTTOMLEFT", 0, -12)
    hint:SetText("Hold Shift, Ctrl, Alt, or a combination, then click Set shortcut with your preferred mouse button.")

    local capture = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    capture:SetPoint("TOPLEFT", hint, "BOTTOMLEFT", 0, -12)
    capture:SetSize(120, 24)
    capture:SetText("Set shortcut")
    capture:RegisterForClicks("AnyUp")
    capture:SetScript("OnClick", function(_, clicked)
        local parts = {}
        if IsControlKeyDown() then parts[#parts + 1] = "ctrl" end
        if IsAltKeyDown() then parts[#parts + 1] = "alt" end
        if IsShiftKeyDown() then parts[#parts + 1] = "shift" end
        if #parts == 0 then
            UIErrorsFrame:AddMessage("Hold Shift, Ctrl, or Alt while clicking Set shortcut.", 1, 0.8, 0.3)
            return
        end
        for token, button in pairs(buttons) do
            if button == clicked then
                parts[#parts + 1] = token
                ApplyBinding(table.concat(parts, " "))
                return
            end
        end
    end)

    local reset = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    reset:SetPoint("LEFT", capture, "RIGHT", 8, 0)
    reset:SetSize(120, 24)
    reset:SetText("Restore default")
    reset:SetScript("OnClick", function() ApplyBinding(defaultBinding) end)
    Settings.RegisterAddOnCategory(Settings.RegisterCanvasLayoutCategory(panel, "WhoOnMap"))
end

EventUtil.ContinueOnAddOnLoaded("WhoOnMap", function()
    local saved = type(WhoOnMapBinding) == "string" and WhoOnMapBinding or defaultBinding
    modifiers, mouseButton = ParseBinding(saved)
    if not modifiers then
        saved = defaultBinding
        modifiers, mouseButton = ParseBinding(saved)
    end
    WhoOnMapBinding = saved
    RegisterSettings()
    if refreshButton and not InCombatLockdown() then refreshButton() end
end)

SLASH_WHOONMAP1 = "/whoonmap"
SlashCmdList.WHOONMAP = function(input)
    input = input:lower():match("^%s*(.-)%s*$")
    if input == "reset" then input = defaultBinding end
    if not ParseBinding(input) then
        print("WhoOnMap shortcut: " .. (WhoOnMapBinding or defaultBinding))
        print("Open Settings > AddOns > WhoOnMap, or use /whoonmap ctrl middle. Use /whoonmap reset for the default.")
        return
    end
    if ApplyBinding(input) then print("WhoOnMap shortcut: " .. input) end
end

local originalStrata
local function RestoreWhoStrata(panel)
    if originalStrata then
        panel:SetFrameStrata(originalStrata)
        originalStrata = nil
    end
end

local function ZoneUnderCursor()
    local api = OpenMapAPI
    if api and api.IsStitched and api.IsStitched() then
        if not api.CursorPosition or not api.MapAt then return end
        local u, v = api.CursorPosition()
        local id = u and api.MapAt(u, v)
        return id and C_Map.GetMapInfo(id)
    end

    local map = WorldMapFrame
    local id = map:GetMapID()
    local art = map:GetCanvas()
    if not id or not art or not art:IsMouseOver() then return end
    local x, y = map:GetNormalizedCursorPosition()
    if not (x and y and x >= 0 and x <= 1 and y >= 0 and y <= 1) then return end

    local info = C_Map.GetMapInfo(id)
    -- A world click may first resolve to a continent. Convert the point into
    -- each child map's coordinates before asking for the zone beneath it.
    for _ = 1, 4 do
        local child = C_Map.GetMapInfoAtPosition(id, x, y)
        if not child or child.mapID == id then break end
        if child.mapType == Enum.UIMapType.Zone then return child end
        if child.mapType ~= Enum.UIMapType.Continent then break end
        local l, r, t, b = C_Map.GetMapRectOnMap(child.mapID, id)
        if not l or not r or not t or not b or r <= l or b <= t then return end
        x, y = (x - l) / (r - l), (y - t) / (b - t)
        if x < 0 or x > 1 or y < 0 or y > 1 then return end
        id, info = child.mapID, child
    end
    return info
end

local function SearchZone(_, button)
    if button ~= mouseButton or not SearchModifierDown() then return end

    local zone = ZoneUnderCursor()
    if not zone or zone.mapType ~= Enum.UIMapType.Zone or not zone.name or zone.name == "" then
        UIErrorsFrame:AddMessage("Click inside a zone or city to find players there.", 1, 0.8, 0.3)
        return
    end
    if Kiosk.IsEnabled() or C_GameRules.IsGameRuleActive(Enum.GameRule.IngameWhoListDisabled) then
        UIErrorsFrame:AddMessage("Who searches are unavailable here.", 1, 0.8, 0.3)
        return
    end

    if not LFGWhoListFrame then GroupFinderVanillaStyle_LoadUI() end
    if not LFGWhoListFrame then return end

    -- The normal panel manager can displace the map. Show the native Who tab
    -- directly and keep its controls above the map until the panel closes.
    local panel = LFGParentFrame
    if not originalStrata then
        originalStrata = panel:GetFrameStrata()
        panel:SetFrameStrata("HIGH")
    end
    if panel:IsShown() then
        if not LFGWhoListFrame:IsShown() then LFGParentFrameTab3_OnClick() end
    else
        PanelTemplates_SetTab(panel, LFG_TAB_WHO)
        panel:Show()
    end
    panel:Raise()

    local query = WHO_TAG_ZONE .. '"' .. zone.name .. '"'
    LFGWhoListFrame.EditBox:SetText(query)
    LFGWhoListFrame.EditBox:ClearFocus()
    C_FriendList.SetWhoToUi(true)
    C_FriendList.SendWho(query, Enum.SocialWhoOrigin.Social, LFGWhoListFilterUtil.GetWhoFilters())
end

EventUtil.ContinueOnAddOnLoaded("Blizzard_GroupFinder_VanillaStyle", function()
    LFGParentFrame:HookScript("OnHide", RestoreWhoStrata)
end)

EventUtil.ContinueOnAddOnLoaded("Blizzard_WorldMap", function()
    local canvas = WorldMapFrame.ScrollContainer
    local button = CreateFrame("Button", nil, canvas)
    button:Hide()
    button:SetAllPoints(canvas)
    button:SetMouseMotionEnabled(false)
    button:SetScript("OnClick", SearchZone)

    local function UpdateShortcut()
        button:SetShown(canvas:IsVisible() and SearchModifierDown())
    end
    local function EnableShortcut()
        refreshButton = function()
            local pass = {}
            for _, name in pairs(buttons) do
                if name ~= mouseButton then pass[#pass + 1] = name end
            end
            button:RegisterForClicks(mouseButton .. "Up")
            button:SetPassThroughButtons(unpack(pass))
            UpdateShortcut()
        end
        refreshButton()
        button:UnregisterEvent("PLAYER_REGEN_ENABLED")
        button:RegisterEvent("MODIFIER_STATE_CHANGED")
        button:SetScript("OnEvent", UpdateShortcut)
        canvas:HookScript("OnShow", UpdateShortcut)
        UpdateShortcut()
    end
    if InCombatLockdown() then
        button:RegisterEvent("PLAYER_REGEN_ENABLED")
        button:SetScript("OnEvent", EnableShortcut)
    else
        EnableShortcut()
    end
end)

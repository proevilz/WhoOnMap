local function SearchModifierDown()
    return IsShiftKeyDown() and not IsAltKeyDown() and not IsControlKeyDown()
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
    if button ~= "RightButton" or not SearchModifierDown() then return end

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
    -- Give SendWho a physical button click. Only the right button belongs to
    -- this shortcut. Let left clicks reach the canvas and pins even with Shift.
    local canvas = WorldMapFrame.ScrollContainer
    local button = CreateFrame("Button", nil, canvas)
    button:Hide()
    button:SetAllPoints(canvas)
    button:RegisterForClicks("RightButtonUp")
    button:SetMouseMotionEnabled(false)
    button:SetScript("OnClick", SearchZone)

    local function UpdateShortcut()
        button:SetShown(canvas:IsVisible() and SearchModifierDown())
    end
    local function EnableShortcut()
        button:SetPassThroughButtons("LeftButton", "MiddleButton", "Button4", "Button5")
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

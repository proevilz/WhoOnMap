-- Offline coverage of the map shortcut, panel lifecycle and native API boundary.
unpack = unpack or table.unpack
SlashCmdList = {}
local callbacks, shortcut = {}, nil
local alt, shift, ctrl, combat = false, false, false, true
function IsShiftKeyDown() return shift end
function IsAltKeyDown() return alt end
function IsControlKeyDown() return ctrl end
function InCombatLockdown() return combat end
EventUtil = { ContinueOnAddOnLoaded = function(name, fn) callbacks[name] = fn end }

local canvas = { IsVisible = function() return true end,
    HookScript = function(self, script, fn) self[script] = fn end }
WorldMapFrame = { ScrollContainer = canvas }
local controls, panel
local function Widget()
    return {
        Hide = function() end, SetPoint = function() end, SetSize = function() end,
        SetText = function(self, text) self.text = text end,
        RegisterForClicks = function(_, event) assert(event == "AnyUp") end,
        SetScript = function(self, event, handler) self[event] = handler end,
    }
end
Settings = {
    RegisterCanvasLayoutCategory = function(frame, name)
        assert(frame == panel and name == "WhoOnMap")
        return frame
    end,
    RegisterAddOnCategory = function(frame) assert(frame == panel) end,
}
function CreateFrame(kind, _, parent)
    if kind == "Frame" then
        panel, controls = Widget(), {}
        function panel:CreateFontString()
            local label = Widget()
            table.insert(controls, label)
            return label
        end
        return panel
    end
    if parent == panel then
        local control = Widget()
        table.insert(controls, control)
        return control
    end
    assert(kind == "Button" and parent == canvas)
    shortcut = {
        Hide = function(self) self.shown = false end,
        SetShown = function(self, value) self.shown = value end,
        SetAllPoints = function(_, frame) assert(frame == canvas) end,
        RegisterForClicks = function(self, click) self.click = click end,
        SetMouseMotionEnabled = function(_, on) assert(not on) end,
        SetScript = function(self, script, fn) self[script] = fn end,
        SetPassThroughButtons = function(self, ...)
            assert(not combat)
            self.passes = {}
            for _, name in ipairs({...}) do self.passes[name] = true end
        end,
        RegisterEvent = function(self, event) self[event] = true end,
        UnregisterEvent = function(self, event) self[event] = nil end,
    }
    return shortcut
end

local zone, u, stitched = 21, 0.4, true
OpenMapAPI = {
    CursorPosition = function() return u, 0.5 end,
    MapAt = function(x, y) assert(x == u and y == 0.5); return zone end,
    IsStitched = function() return stitched end,
}
Enum = { UIMapType = { Zone = 3 }, GameRule = { IngameWhoListDisabled = 67 }, SocialWhoOrigin = { Social = 1 } }
local zones = {
    [21] = { mapType = 3, name = "Silverpine Forest" },
    [87] = { mapType = 3, name = "Orgrimmar" },
    [12] = { mapType = 2, name = "Kalimdor" },
}
C_Map = { GetMapInfo = function(id) return zones[id] end }
local disabled, kiosk
C_GameRules = { IsGameRuleActive = function(rule) assert(rule == 67); return disabled end }
Kiosk = { IsEnabled = function() return kiosk end }
WHO_TAG_ZONE, LFG_TAB_WHO = "z-", 3
local errors, loads, queries = 0, 0, {}
local inClick, routed, filters = false, false, {}
UIErrorsFrame = { AddMessage = function() errors = errors + 1 end }
LFGWhoListFilterUtil = { GetWhoFilters = function() return filters end }
C_FriendList = {
    SetWhoToUi = function(on) routed = on end,
    SendWho = function(query, origin, selectedFilters)
        assert(inClick and routed and LFGParentFrame.shown and LFGWhoListFrame.shown)
        assert(query == LFGWhoListFrame.EditBox.text and origin == 1 and selectedFilters == filters)
        queries[#queries + 1] = query
    end,
}
function GroupFinderVanillaStyle_LoadUI()
    loads = loads + 1
    LFGParentFrame = {
        strata = "MEDIUM",
        HookScript = canvas.HookScript,
        GetFrameStrata = function(self) return self.strata end,
        SetFrameStrata = function(self, s) self.strata = s end,
        IsShown = function(self) return self.shown end,
        Show = function(self)
            self.shown = true
            LFGWhoListFrame.shown = self.selectedTab == LFG_TAB_WHO
        end,
        Raise = function(self) assert(self.shown) end,
    }
    LFGWhoListFrame = {
        IsShown = LFGParentFrame.IsShown,
        EditBox = { SetText = function(self, text) self.text = text end, ClearFocus = function() end },
    }
    callbacks.Blizzard_GroupFinder_VanillaStyle()
end
function PanelTemplates_SetTab(panel, tab) panel.selectedTab = tab end
function LFGParentFrameTab3_OnClick() LFGWhoListFrame.shown = true end

dofile("WhoOnMap.lua")
callbacks.WhoOnMap()
callbacks.Blizzard_WorldMap()
assert(not shortcut.shown and shortcut.PLAYER_REGEN_ENABLED)
combat = false
shortcut:OnEvent("PLAYER_REGEN_ENABLED")
assert(shortcut.MODIFIER_STATE_CHANGED and not shortcut.PLAYER_REGEN_ENABLED)

local function click(button)
    shortcut:OnEvent("MODIFIER_STATE_CHANGED")
    if shortcut.shown and not shortcut.passes[button] then
        assert(shortcut.click == button .. "Up")
        inClick = true
        shortcut:OnClick(button)
        inClick = false
        return true
    end
    return false
end
for mask = 0, 7 do
    shift, ctrl, alt = mask % 2 == 1, math.floor(mask / 2) % 2 == 1, mask >= 4
    assert(not click("LeftButton"))
    if mask ~= 1 then assert(not click("RightButton")) end
end
shift, ctrl, alt = true, false, false
stitched = false
local mapID, hit = 21, nil
local art = { IsMouseOver = function() return true end }
function WorldMapFrame:GetCanvas() return art end
function WorldMapFrame:GetMapID() return mapID end
function WorldMapFrame:GetNormalizedCursorPosition() return 0.4, 0.5 end
function C_Map.GetMapInfoAtPosition() return hit end
assert(click("RightButton") and queries[1] == 'z-"Silverpine Forest"')
local api = OpenMapAPI
OpenMapAPI = nil
mapID, hit = 12, zones[87]
assert(click("RightButton") and queries[2] == 'z-"Orgrimmar"')
mapID = 947
Enum.UIMapType.Continent = 2
zones[12].mapID, zones[87].mapID = 12, 87
function C_Map.GetMapInfoAtPosition(id, x, y)
    if id == 947 then return zones[12] end
    assert(id == 12 and math.abs(x - 0.5) < 0.00001 and y == 0.5)
    return zones[87]
end
function C_Map.GetMapRectOnMap() return 0.2, 0.6, 0, 1 end
assert(click("RightButton") and queries[3] == 'z-"Orgrimmar"')
OpenMapAPI = api
queries = {}
stitched, u = true, nil
assert(click("RightButton") and loads == 1)
u, zone = 0.4, 12
assert(click("RightButton") and errors == 2)
zone, disabled = 21, true
assert(click("RightButton") and errors == 3)
disabled, kiosk = false, true
assert(click("RightButton") and errors == 4 and loads == 1)
kiosk = false
assert(click("RightButton") and queries[1] == 'z-"Silverpine Forest"')
zone = 87
LFGWhoListFrame.shown = false -- Another Group Finder tab is selected.
assert(click("RightButton") and queries[2] == 'z-"Orgrimmar"')
assert(click("RightButton") and queries[3] == queries[2])
assert(loads == 1 and LFGParentFrame.strata == "HIGH")
LFGParentFrame:OnHide()
assert(LFGParentFrame.strata == "MEDIUM")
LFGParentFrame.shown = false
assert(click("RightButton") and #queries == 4 and loads == 1)
print("PASS: pin and navigation clicks pass through; Shift-right-click submits one zone query and opens Who alongside the map.")

SlashCmdList.WHOONMAP("ctrl alt middle")
assert(WhoOnMapBinding == "ctrl alt middle" and not click("RightButton"))
shift, ctrl, alt = false, true, true
assert(click("MiddleButton") and not click("LeftButton") and not click("RightButton"))
alt = false
assert(not click("MiddleButton"))
SlashCmdList.WHOONMAP("ctrl invalid")
assert(WhoOnMapBinding == "ctrl alt middle")
combat = true
SlashCmdList.WHOONMAP("alt left")
assert(WhoOnMapBinding == "ctrl alt middle")
combat = false
WhoOnMapBinding = "ctrl button4"
callbacks.WhoOnMap()
assert(click("Button4") and not click("MiddleButton"))
SlashCmdList.WHOONMAP("reset")
shift, ctrl = true, false
assert(click("RightButton") and not click("Button4"))
print("PASS: custom bindings, exact modifiers, pass-through, saved settings and reset.")

local label, capture, reset = controls[2], controls[4], controls[5]
shift, alt = false, true
capture:OnClick("Button5")
assert(WhoOnMapBinding == "alt button5" and click("Button5"))
assert(label.text == "Current shortcut: Alt + Mouse button 5")
alt = false
capture:OnClick("RightButton")
assert(WhoOnMapBinding == "alt button5")
combat = true
reset:OnClick()
assert(WhoOnMapBinding == "alt button5")
combat = false
reset:OnClick()
assert(WhoOnMapBinding == "shift right")
SlashCmdList.WHOONMAP("ctrl left")
assert(label.text == "Current shortcut: Ctrl + Left click")
print("PASS: AddOns settings capture, live map binding, reset, combat and command sync.")

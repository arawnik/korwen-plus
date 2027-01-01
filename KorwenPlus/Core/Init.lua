-- Core/Init.lua
-- Addon namespace, saved variable defaults, and the shared event dispatcher.
-- Every other file attaches to this table instead of using globals.

local ADDON_NAME, Korwen = ...
_G.KorwenPlus = Korwen -- exposed for /dump and in-game debugging only; code should use the Korwen upvalue

local defaults = {
    portrait3D = false,
    totEnabled = true,
    totHealthText = true,
    totPowerText = false,
    actionRangeIcon = false,
}
Korwen.defaults = defaults

-- Settings saved per Edit Mode layout instead of per character (frame sizes and positions).
local layoutDefaults = {
    totScale = 1.2,
    totWidth = 1.3,
}
Korwen.layoutDefaults = layoutDefaults

-- Recursively fills missing keys in `db` from `defaults` without overwriting existing values.
local function applyDefaults(db, source)
    for key, value in pairs(source) do
        if type(value) == "table" then
            if type(db[key]) ~= "table" then
                db[key] = {}
            end
            applyDefaults(db[key], value)
        elseif db[key] == nil then
            db[key] = value
        end
    end
    return db
end

-- Simple event bus: modules call Korwen:On("EVENT", handler) in their own file.
-- Avoids every module creating its own frame and duplicating RegisterEvent/OnEvent boilerplate.
local eventFrame = CreateFrame("Frame")
local handlers = {}

function Korwen:On(event, handler)
    if not handlers[event] then
        handlers[event] = {}
        eventFrame:RegisterEvent(event)
    end
    table.insert(handlers[event], handler)
end

eventFrame:SetScript("OnEvent", function(_, event, ...)
    local list = handlers[event]
    if not list then return end
    for _, handler in ipairs(list) do
        handler(Korwen, ...)
    end
end)

-- Handlers run once, after Korwen.db is set up. Modules use this instead of ADDON_LOADED.
local loadHandlers = {}

function Korwen:OnLoad(handler)
    table.insert(loadHandlers, handler)
end

-- KorwenPlusDB is account-wide so characters can copy each other's settings, but every
-- character has its own table in KorwenPlusDB.characters, exposed as Korwen.db.
Korwen:On("ADDON_LOADED", function(_, loadedAddon)
    if loadedAddon ~= ADDON_NAME then return end
    if type(KorwenPlusDB) ~= "table" or type(KorwenPlusDB.characters) ~= "table" then
        KorwenPlusDB = { characters = {} } -- also drops settings from before they were per character
    end
    KorwenPlusDB.layouts = KorwenPlusDB.layouts or {}
    Korwen.characterKey = UnitName("player") .. " - " .. GetRealmName()
    local characters = KorwenPlusDB.characters
    characters[Korwen.characterKey] = applyDefaults(characters[Korwen.characterKey] or {}, defaults)
    Korwen.db = characters[Korwen.characterKey]

    for _, handler in ipairs(loadHandlers) do
        handler(Korwen)
    end
end)

-- Settings for the active Edit Mode layout, or nil until Blizzard has loaded the layouts
-- (EDIT_MODE_LAYOUTS_UPDATED). Edit Mode keeps separate layouts for mouse and keyboard and for
-- gamepad, so they're stored as KorwenPlusDB.layouts[style][name], style being "Mkb" or "Gamepad"
-- (a nil interfaceStyle means mouse and keyboard, as in Blizzard's EditModeManager).
-- Character-specific layouts are prefixed with the character, since other characters can have
-- layouts with the same name.
function Korwen:LayoutSettings()
    local info = EditModeManagerFrame:GetActiveLayoutInfo()
    if not (info and info.layoutName) then return end
    local style = info.interfaceStyle == Enum.InputDeviceInterfaceType.Gamepad and "Gamepad" or "Mkb"
    local name = info.layoutName
    if info.layoutType == Enum.EditModeLayoutType.Character then
        name = self.characterKey .. ": " .. name
    end
    local layouts = KorwenPlusDB.layouts
    layouts[style] = layouts[style] or {}
    layouts[style][name] = applyDefaults(layouts[style][name] or {}, layoutDefaults)
    return layouts[style][name]
end

-- Copies another character's settings over this character's. Only keys in defaults are copied;
-- sizes and positions are saved per Edit Mode layout, not per character.
function Korwen:CopySettingsFrom(characterKey)
    local source = KorwenPlusDB.characters[characterKey]
    if not source or characterKey == self.characterKey then return end
    for key in pairs(defaults) do
        if source[key] ~= nil then
            self.db[key] = source[key]
        end
    end
end

SLASH_KORWENPLUS1 = "/korwenplus"
SLASH_KORWENPLUS2 = "/kp"
SlashCmdList.KORWENPLUS = function()
    Korwen:OpenOptions()
end

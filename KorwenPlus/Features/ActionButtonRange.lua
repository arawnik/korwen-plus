-- Features/ActionButtonRange.lua
-- When `actionRangeIcon` is on at login, action bar icons turn red while their action is
-- out of range (too far, or too close for actions with a minimum range) instead of
-- Blizzard's red hotkey. The hotkey stays its normal color, or turns blue when the action is also
-- lacking mana, rage or energy.

local ADDON_NAME, Korwen = ...

local hooked = {}

local function apply(button)
    local action = button.action
    if not action or not C_ActionBar.HasAction(action) then return end
    local isUsable, lackingResources = C_ActionBar.IsUsableAction(action)
    if C_ActionBar.IsActionInRange(action) == false then
        button.icon:SetVertexColor(0.8, 0.1, 0.1)
        -- The red icon already shows the range, so the hotkey only shows missing resources.
        if lackingResources then
            button.HotKey:SetVertexColor(0.5, 0.5, 1.0)
        else
            button.HotKey:SetVertexColor(ACTIONBAR_HOTKEY_FONT_COLOR:GetRGB())
        end
    -- Blizzard's range update never touches the icon, so restore its UpdateUsable colors.
    elseif isUsable then
        button.icon:SetVertexColor(1.0, 1.0, 1.0)
    elseif lackingResources then
        button.icon:SetVertexColor(0.5, 0.5, 1.0)
    else
        button.icon:SetVertexColor(0.4, 0.4, 0.4)
    end
end

Korwen:On("ADDON_LOADED", function(_, loadedAddon)
    if loadedAddon ~= ADDON_NAME or not Korwen.db.actionRangeIcon then return end

    -- Shared with the pet bar, whose buttons don't use ActionBarActionButtonMixin.
    hooksecurefunc("ActionButton_UpdateRangeIndicator", function(button)
        if not hooked[button] then
            if button.UpdateUsable ~= ActionBarActionButtonMixin.UpdateUsable then return end
            hooked[button] = true
            -- UpdateUsable resets the icon color when usability or the action changes.
            hooksecurefunc(button, "UpdateUsable", apply)
        end
        apply(button)
    end)
end)

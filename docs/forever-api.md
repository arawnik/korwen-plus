# WoW Forever API reference for KorwenPlus

These notes are about the WoW Forever addon API as KorwenPlus uses it: where to look things up, what has been verified, and which Blizzard files the addon depends on. The Forever API changes with every build. To check for changes and refresh these notes, follow the `forever-api` skill (`.github/skills/forever-api/SKILL.md`). Its script diffs only the watched files below.

<!-- forever-api:baseline 2b3f09328bec9bc7ccc08aa3a15090d0307d86ac 1.60.1.71619 -->
**Baseline:** everything tagged **[source]** below was checked against `Gethe/wow-ui-source@forever`, commit `2b3f0932` (build **1.60.1.71619**, checked 2027-01-01). The script reads the comment above, so keep its format.

## What Forever is, technically

- **The game:** Forever is a Classic+ game: a level-60 cap and Classic-style content and talents.
- **The client and UI:** both are built on the **modern Mainline sources**. Forever and Midnight are two game types in the Mainline family:
  - `camelot` (alias `forever`) is Forever
  - `standard` is Midnight (Retail)
- **So:**
  - Retail-style APIs, frames, templates, Edit Mode and the Settings panel apply, not Classic-era ones.
  - Old globals such as `GetSpellInfo`, `UnitAura` and `PlayerFrameHealthBar` are gone.
  - Midnight's addon restrictions apply too: secret values, restricted regions, and taint.
- **Don't infer Retail content from Mainline APIs.** Blizzard's UI loads `Mainline/` files plus `Camelot/` overrides. Check the `Camelot/` file first.
- **Identity:**
  - `GetBuildInfo()` returns interface `16001`.
  - `WOW_PROJECT_ID == WOW_PROJECT_CAMELOT` (18) since build 70170 **[wiki]**.
  - Detect Forever with that, or with an interface number in `[16000, 20000)`. Don't use `< 100000`: Classic Era would match too.

## Resources, cheapest first

| Resource | Use it for | How to read it cheaply |
| --- | --- | --- |
| **Gethe/wow-ui-source, `forever` branch** | Blizzard's own Forever UI (Lua/XML/TOC) and the generated API docs. Each commit is one build (message `1.60.1 (<build>)`). This is the source of truth for signatures, frame members and secret annotations. | Raw file: `https://raw.githubusercontent.com/Gethe/wow-ui-source/forever/Interface/AddOns/<path>`. API docs are in `Blizzard_APIDocumentationGenerated/<System>Documentation.lua`; see *Lookup* in the skill. Unit frames are `Blizzard_UnitFrame/{Mainline,Camelot,Shared}/`. |
| **warcraft.wiki.gg [Patch 1.60.1/API changes](https://warcraft.wiki.gg/wiki/Patch_1.60.1/API_changes)** (and `/notes`) | Official addon-facing patch notes ("Blue posts"), TOC game-type examples, and the added/removed API lists. Next patch pages follow the pattern `Patch 1.60.x/API_changes`. | Fetch the page and read **Notable changes** and **Blue posts** only; the consolidated tables are huge. |
| **[wow-ui-source compare 12.1.5...forever](https://github.com/Gethe/wow-ui-source/compare/12.1.5..forever)** and **Ketho/BlizzardInterfaceResources** (`1.60.1` branch) | What differs from Retail, plus lists of every global, frame and event. | Only when something seems to exist on Retail but not on Forever. |
| Community notes: [ForeverPlusPlus `docs/forever-api.md`](https://github.com/xIGBClutchIx/ForeverPlusPlus/blob/main/docs/forever-api.md), [wow-ui-sim Forever deltas](https://github.com/Osso/wow-ui-sim/blob/master/docs/wowforever-1.60.1-ui-api-deltas.md) | In-game findings that source alone can't show: what is secret in practice, taint traps, what actually fires. | Treat as leads (tag **[community]**) until checked. |

## Tags

- **[source]**: read in the `forever` branch at the baseline.
- **[wiki]**: official patch notes or warcraft.wiki.gg.
- **[in-game]**: tested in the live client; add the date.
- **[community]**: another addon's notes, unverified by us.

Line numbers are as of the baseline.

## Verified facts this addon relies on

### TOC and loading

- `## Interface: 16001`. **[wiki]**
  - Patch 1.60.2 (on PTR since 2026-12-15, builds 71347/71567) uses `16002`. Bump the TOC when it goes live (the `forever` branch commits become `1.60.2 (<build>)`). Its blue posts list nothing that affects KorwenPlus; the riskiest are `UnitFullName`/`UnitNameUnmodified` becoming secret like `UnitName`, and the gamepad input stack rewrite (`Blizzard_GamepadInputStack`, old `InputBindingManager` globals removed). **[wiki]**
- `## AllowLoadGameType: forever` together with `## ExcludeLoadGameType: standard, classic` loads the addon only on Forever. Other clients don't know `forever` and would otherwise load it anyway. **[wiki]**
- `_Forever.toc` / `_Camelot.toc` suffixes are also accepted. **[wiki]**
- `## Category` and `## IconTexture` are supported TOC fields. **[source]** (`Blizzard_AccountSaveUI.toc`, `Blizzard_EventTrace.toc`)
- `UnitName("player")` returned `"Unknown"` before `PLAYER_LOGIN`; this was fixed in build 70170. **[wiki]**
  - Its second return value is a **surname**, not a realm. **[community]**
  - So character keys use `GetRealmName()` (a ruleset "realm").

### Secret values and curves

- The generated docs carry the secrecy rules on each function: `SecretReturns`, `SecretArguments = "AllowedWhenUntainted"`, `SecretWhenUnitPowerRestricted`, `SecretWhenCurveSecret`, `RequiresDeclassifiedUnitIdentity`. Check them before doing arithmetic on any return value. **[source]**
- `UnitHealthPercent(unit, usePredicted = true, curve?)` always returns a secret. **[source]** (`UnitDocumentation.lua:1506`)
- `UnitPowerPercent(unit, powerType?, unmodified = false, curve?)` is secret when the unit's power is restricted or the curve is secret. **[source]** (`UnitDocumentation.lua:2838`)
- `C_CurveUtil.CreateCurve()`, `curve:SetType(Enum.LuaCurveType.Linear)` and `curve:AddPoint(x, y)` exist. **[source]**
- `CurveConstants.ScaleTo100` exists (0→0, 1→100) but doesn't round up. **[source]** (`Blizzard_SharedXMLBase/CurveConstants.lua`)
- Blizzard's own percentage text uses `math.ceil(value / valueMax * 100)`. **[source]** (`Blizzard_TextStatusBar/TextStatusBar.lua:181,191,197`)
  - That's why `TargetOfTarget.lua` uses its own curve shifted by 0.499 and `"%.0f"`.
  - Blizzard never calls `UnitHealthPercent` or `UnitPowerPercent` itself, so there's no Blizzard pattern to copy.

### Unit frames

- The Forever unit frames (player, target, pet, target-of-target, totem, focus) were reskinned in build 70425, and some child frames were reorganized. **[wiki]**
- `Blizzard_UnitFrame.toc` loads, in order:
  - `Shared\`
  - `[Family]\` (Mainline)
  - `[Game]\TargetFrame.lua [AllowLoadGameType camelot]`

  `Mainline/TargetFrame.xml` has no Camelot replacement. **[source]**
- `TargetFrameToT`:
  - Created in Lua by `CreateTargetofTarget` from `TargetofTargetFrameTemplate`, mixin `TargetOfTargetMixin`. **[source]** (`Mainline/TargetFrame.lua:732-738`, `Mainline/TargetFrame.xml:397`)
  - Members:
    - `Portrait`, `PortraitMask`, `FrameTexture`, `Name`, `HealthBar` (with `HealthBarMask`) and `ManaBar` (with `ManaBarMask`)
    - `unit`
    - lowercase aliases `portrait`, `healthbar`, `manabar`, set in `UnitFrame_Initialize`
  - `Camelot/TargetFrame.lua:101-118` (`TargetOfTargetMixin:OnLoad`) re-anchors `Name`, `HealthBar` (height 11), `HealthBarMask` and `ManaBar` (78×7). So the bar geometry differs from Retail. `measure()` reads it at runtime for this reason. **[source]**
  - Updated **every frame**: `OnTargetOfTargetCVarChanged` sets `OnUpdate = self.Update`, and `TargetFrame:Update()` also calls `self.totFrame:Update()`. **[source]** (`Mainline/TargetFrame.lua:130-142, 887-930`)
  - Never replace `tot.Update`.
- Portraits **[source]**:
  - `PlayerFrame.PlayerFrameContainer.PlayerPortrait`
  - `TargetFrame.TargetFrameContainer.Portrait` (Camelot `TargetFrameMixin:GetPortrait()` returns it)
  - `PetFrame.Portrait` (global `PetPortrait`; also `PetFrame.portrait`)
  - `FocusFrame` is declared in `Mainline/TargetFrame.xml:572` and isn't excluded for Camelot. Whether it's shown in-game isn't verified.
- Unit-frame portrait masks are the atlas `CircleMask` (player: `UI-HUD-UnitFrame-Player-Portrait-Mask`). `Interface\CharacterFrame\TempPortraitAlphaMask` is still shipped and used. **[source]**
- `PlayerModel:SetUnit(unit, blend?, useNativeForm?)` is flagged `RequiresDeclassifiedUnitIdentity` and returns `success`. It may throw or return `false` for some units (on `false` the model keeps showing the previous unit), so call it in `pcall`, check both results and `ClearModel()` on failure. `SetPortraitZoom(zoom)` exists. **[source]** (`FrameAPICharacterModelBaseDocumentation.lua:219-252`)
- `UnitGUID(unit)` is `SecretWhenUnitIdentityRestricted`, so don't compare or cache it. **[source]** (`UnitDocumentation.lua`)

### Action buttons

All **[source]**, in `Blizzard_ActionBar/Shared/ActionButton.lua` unless noted:
- Range coloring for action bar **and** pet bar buttons goes through the global `ActionButton_UpdateRangeIndicator(button, checksRange, inRange)` (`:1289`). It only colors `button.HotKey`, red when out of range.
  - Action buttons call it from `OnEvent` on `ACTION_RANGE_CHECK_UPDATE` (`:1073`), which `ActionBarButtonRangeCheckFrame` forwards for registered slots.
  - The pet bar calls it from an OnUpdate timer (`PetActionBar.lua:111`).
  - It's looked up by name at call time, so `hooksecurefunc` on the global works.
- `ActionBarActionButtonMixin:UpdateUsable(action?, isUsable?, notEnoughMana?)` (`:721`) is the only place that colors `button.icon`:
  - white when usable
  - `0.5, 0.5, 1` when lacking resources
  - `0.4, 0.4, 0.4` otherwise
  - It runs on `ACTION_USABLE_CHANGED` and from `Update()` when the action changes.
  - Pet buttons don't use this mixin.
- `C_ActionBar.IsUsableAction(slot)` returns `isUsable, isLackingResources`, and `C_ActionBar.IsActionInRange(slot, target?)` returns `true`/`false`, or `nil` when there's no range check. Neither is secret. (`ActionBarFrameDocumentation.lua`)

### Edit Mode

- `EditModeManagerFrame:GetActiveLayoutInfo()` returns a layout with `layoutName`, `layoutType` and `interfaceStyle`. **[source]** (`Blizzard_EditMode/Shared/EditModeManager.lua:1535`)
  - `Enum.EditModeLayoutType`: Preset 0, Account 1, Character 2, Override 3.
- Layouts are saved **separately per UI type**, mouse and keyboard vs gamepad (since build 70291). **[wiki]**
  - A layout whose `interfaceStyle` is `nil` counts as `Enum.InputDeviceInterfaceType.Mkb`; see `IsMKBLayout`. **[source]** (`EditModeManager.lua:894-899`)
  - Preset layouts exist once per style.
  - So `Korwen:LayoutSettings()` stores settings under `KorwenPlusDB.layouts[style][name]`.
- Other Edit Mode APIs **[source]**:
  - `SelectLayout(layoutIndex)` takes an **index**.
  - `EDIT_MODE_LAYOUTS_UPDATED` is an event.
  - `EventRegistry` fires `"EditMode.Enter"` and `"EditMode.Exit"` (`EditModeManager.lua:105,124`).

### Settings panel and popups

All **[source]**, in `Blizzard_Settings_Shared/`:
- `Settings.RegisterVerticalLayoutCategory(name)`
- `RegisterAddOnCategory`
- `RegisterAddOnSetting(category, variable, variableKey, variableTbl, type, name, default)`
- `RegisterProxySetting(category, variable, type, name, default, get, set)`
- `SetOnValueChangedCallback(variable, cb, owner)`
- `CreateCheckbox`, `CreateSlider`, `CreateSliderOptions`, `CreateDropdown`, `CreateControlTextContainer`
- `Settings.VarType.{Boolean,String,Number}`
- `CreateSettingsListSectionHeaderInitializer(name, tooltip)`
- initializer methods `:SetParentInitializer(parent, predicate)` and `:AddModifyPredicate(fn)`
- `MinimalSliderWithSteppersMixin.Label.Right`

Opening the panel:
- `Settings.OpenToCategory(categoryID)` wraps `C_SettingsUtil.OpenSettingsPanel`, which is marked `HasRestrictions`. Pass `category:GetID()`. **[source]**
- With the gamepad UI on, opening Blizzard panels or menus from addon code can taint the gamepad focus manager. **[community]**

`StaticPopupDialogs`, `StaticPopup_Show`, `_Visible` and `_Hide` are unchanged. **[source]** (`Blizzard_StaticPopup/StaticPopup.lua`)

### Events

- `PLAYER_TARGET_CHANGED`, `PLAYER_FOCUS_CHANGED`, `UNIT_PET`, `UNIT_PORTRAIT_UPDATE` and `UNIT_MODEL_CHANGED` exist. **[source]** (`UnitDocumentation.lua`)
- Registering an event the client doesn't have throws an error and aborts the file. Check that an event exists in the generated docs before using it. **[community]**
- `COMBAT_LOG_EVENT_UNFILTERED` never reaches addons. **[community]**

## Watch list

These are the Blizzard files (under `Interface/AddOns/`) that KorwenPlus depends on. `check-forever-api.ps1` diffs exactly these between the baseline and the current `forever` head. **When a feature starts depending on another Blizzard file or API doc, add it here.**

| Blizzard path | Used by | For |
| --- | --- | --- |
| `Blizzard_UnitFrame/Blizzard_UnitFrame.toc` | Features/* | Which Mainline/Camelot unit-frame files load |
| `Blizzard_UnitFrame/Mainline/TargetFrame.lua` | TargetOfTarget, Portraits | ToT creation, `Update`/OnUpdate, focus frame |
| `Blizzard_UnitFrame/Mainline/TargetFrame.xml` | TargetOfTarget, Portraits | ToT template members, masks, target portrait |
| `Blizzard_UnitFrame/Camelot/TargetFrame.lua` | TargetOfTarget, Portraits | Forever ToT geometry, `GetPortrait` |
| `Blizzard_UnitFrame/Mainline/PlayerFrame.xml` | Portraits | `PlayerFrameContainer.PlayerPortrait` |
| `Blizzard_UnitFrame/Camelot/PlayerFrame.lua` | Portraits | Forever player frame changes |
| `Blizzard_UnitFrame/Mainline/PetFrame.xml` | Portraits | `PetFrame.Portrait` |
| `Blizzard_UnitFrame/Camelot/PetFrame.lua` | Portraits | Forever pet frame changes |
| `Blizzard_UnitFrame/Mainline/UnitFrame.lua` | Portraits, TargetOfTarget | `UnitFrame_Initialize`, portrait updates |
| `Blizzard_TextStatusBar/TextStatusBar.lua` | TargetOfTarget | Blizzard's percent rounding |
| `Blizzard_SharedXMLBase/CurveConstants.lua` | TargetOfTarget | Curve constants |
| `Blizzard_EditMode/Shared/EditModeManager.lua` | Init, TargetOfTarget | Active layout, `interfaceStyle`, Enter/Exit callbacks, `SelectLayout` |
| `Blizzard_Settings_Shared/Blizzard_Settings.lua` | Options | Settings registration API |
| `Blizzard_Settings_Shared/Blizzard_SettingControls.lua` | Options | Initializers, section headers |
| `Blizzard_SharedXML/Shared/Slider/MinimalSlider.lua` | Options | Slider label formatter |
| `Blizzard_StaticPopup/StaticPopup.lua` | Options | Reload/copy popups |
| `Blizzard_APIDocumentationGenerated/UnitDocumentation.lua` | All features | Unit APIs, secrecy, unit events |
| `Blizzard_APIDocumentationGenerated/CurveUtilDocumentation.lua` | TargetOfTarget | `C_CurveUtil` |
| `Blizzard_APIDocumentationGenerated/EditModeManagerDocumentation.lua` | Init, TargetOfTarget | Layout info struct, events |
| `Blizzard_APIDocumentationGenerated/EditModeManagerConstantsDocumentation.lua` | Init | `EditModeLayoutType` |
| `Blizzard_APIDocumentationGenerated/InputInterfaceStyleDocumentation.lua` | Init | Mouse/keyboard vs gamepad style |
| `Blizzard_APIDocumentationGenerated/FrameAPICharacterModelBaseDocumentation.lua` | Portraits | `PlayerModel:SetUnit` restrictions |
| `Blizzard_APIDocumentationGenerated/SettingsUtilDocumentation.lua` | Options | `OpenSettingsPanel` restrictions |
| `Blizzard_ActionBar/Shared/ActionButton.lua` | ActionButtonRange | `ActionButton_UpdateRangeIndicator`, `UpdateUsable` icon colors |
| `Blizzard_APIDocumentationGenerated/ActionBarFrameDocumentation.lua` | ActionButtonRange | `IsUsableAction`, `IsActionInRange`, range events |

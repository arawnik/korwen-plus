# KorwenPlus — Copilot Instructions

KorwenPlus is a World of Warcraft addon for **WoW Forever**: a Classic+ game
(level-60 cap) built on the modern Mainline client and UI sources (game type
`camelot`, TOC alias `forever`, `## Interface: 16001`). The TOC's
`AllowLoadGameType`/`ExcludeLoadGameType` lines keep it from loading on other
clients.
It has no build system, package manager, or external libraries — it's plain
Lua/XML loaded directly by the game client per the `.toc` file list.

The addon is intentionally minimal: `main` contains the core initialization
plus a few small features added one at a time. Earlier experiments
(custom unit frames, combat text, auto actions, options panel) live on the
`prototype` branch for reference — it is not merged into `main`.

## Git

- **NEVER create git commits** (or amend, rebase, push, or otherwise rewrite
  history). Leave all changes uncommitted in the working tree — the user
  reviews the code and commits it themselves.

## Running / testing

There is no compiler or test runner. "Testing" means:

1. Symlink or copy the `KorwenPlus/` folder into the WoW Forever
   `Interface/AddOns/` directory.
2. `/reload` or relaunch the client.
3. Use `/console scriptErrors 1` to surface Lua errors instead of silent
   failures, or install BugSack/BugGrabber if available.
4. There's no Lua interpreter dependency — but before committing, a quick
   syntax sanity check (e.g. `luaparse` via a throwaway `npm install
   luaparse`, or any standalone Lua install) catches typos the game would
   otherwise only report at runtime via a red error toast.

## Client API notes

- **Reference:** `docs/forever-api.md` has the verified Forever API facts,
  resources (Blizzard's UI source on `Gethe/wow-ui-source@forever`), the
  checked build and a watch list. Use the `forever-api` skill
  (`.github/skills/forever-api/`) to look up APIs or check for API changes
  after a patch; record new facts there rather than here.
- The client is modern-based (old globals like `PlayerFrameHealthBar` are
  `nil`); check Blizzard frames in the `forever` source (`Camelot/` files
  override `Mainline/`) and in-game before relying on them.
- It enforces "secret values": `UnitHealth`/`UnitPower` etc. return secret
  numbers — NEVER do arithmetic/comparison on them. Only pass them untouched
  into widget setters like `StatusBar:SetValue` or
  `FontString:SetFormattedText`. `UnitName`/`UnitLevel`/`UnitClass` are not
  secret.
- Never modify protected/Blizzard frames in combat; queue changes until
  `PLAYER_REGEN_ENABLED`.

## Architecture

- **`Core/Init.lua`** loads first and sets up the shared addon namespace
  (`local _, Korwen = ...`, every file gets this same `Korwen` table via
  its own `...` vararg — this is the addon-wide "export" mechanism, not a
  global). It also defines:
  - `Korwen.defaults` — filled into the character's settings by a local
    `applyDefaults`, which adds missing keys without clobbering existing
    user settings.
  - Per-character settings: `KorwenPlusDB` (the single account-wide
    `SavedVariables` entry) holds `characters["Name - Realm"]`, and `Korwen.db`
    is the current character's table. `Korwen:CopySettingsFrom(key)` copies
    only keys in `Korwen.defaults`.
  - Per-Edit-Mode-layout settings (frame sizes and positions):
    `Korwen:LayoutSettings()` returns `KorwenPlusDB.layouts[style][name]` for
    the active layout (`style` is `"Mkb"` or `"Gamepad"`, since Edit Mode keeps
    separate layouts per UI type; character layouts prefixed with the
    character key), filled from `Korwen.layoutDefaults`, or nil until Blizzard
    has loaded layouts.
  - `Korwen:On(event, handler)` — a tiny pub/sub event bus. **All modules
    register events through this, not their own `CreateFrame` +
    `RegisterEvent`.**
  - `Korwen:OnLoad(handler)` — runs once when this addon's `ADDON_LOADED`
    fires, after `Korwen.db` is set up. Modules do their setup (checking
    their setting and registering events/hooks) here instead of handling
    `ADDON_LOADED` themselves.
  - The `/korwenplus` and `/kp` slash commands, which call `Korwen:OpenOptions()`.
- **`Features/Portraits.lua`** — if `portrait3D` is on at login, lays a
  `PlayerModel` over the 2D portrait of Blizzard's player/target/focus/pet
  frames (created lazily on first use, after Blizzard has set frame levels).
  The 2D portrait is only made transparent while the unit is visible, so it
  stays as the fallback for out-of-range units, and for units whose
  `SetUnit` fails (it's restricted on secret unit identities: it can throw or
  return `false`, so it's called in `pcall`, both results are checked and the
  model is cleared on failure). The model is only set when the unit changes
  (target/focus/pet events, portrait/model updates), never cached by the
  secret `UnitGUID`. When the setting is off,
  nothing is registered; changing it takes effect after `/reload`.
- **`Features/TargetOfTarget.lua`** — only active if `totEnabled` is on at
  login. Removes the portrait of Blizzard's
  `TargetFrameToT` (reparented into a hidden frame, since Blizzard resets
  alpha/shown state) and replaces the ring art (`FrameTexture`) with its right
  end mirrored onto the left, sized around the bars. Blizzard's geometry is
  measured once (`measure()`) and `applyWidth()` rebuilds box, bars and name
  from it for the layout's `totWidth` (health bar widened to the left), only
  on first show, width change and layout change. Both bars are stretched past
  a shared span centered in the box and clipped to it with rectangular masks
  (replacing Blizzard's portrait-shaped ones), because the bar art doesn't
  fill its frame and differs per power type.
  While Edit Mode is open (`EventRegistry` callbacks
  `EditMode.Enter`/`EditMode.Exit`), it shows a draggable handle in its place.
  The frame's center is saved as the layout's `totPosition` in UIParent
  coordinates (so `totScale` changes resize it in place); on layout change
  (`EDIT_MODE_LAYOUTS_UPDATED`, hooked `SelectLayout`) it's re-applied, or
  Blizzard's anchor (captured at load) restored. Scale/position
  are applied out of combat only — the frame is protected. Never replace
  `tot.Update`: `TargetFrame:Update()` calls it and then continues, so a
  replacement taints the whole target frame (secret-value errors).
  Optional health/power percentages (`totHealthText`/`totPowerText`) come from
  `UnitHealthPercent`/`UnitPowerPercent` with a 0–100 curve and are passed
  straight into `SetFormattedText` (secret). Since Blizzard updates the ToT
  per frame and `targettarget` gets no unit events, they refresh on a
  `C_Timer` ticker that runs only while the frame is shown.
- **`Features/ActionButtonRange.lua`** — only active if `actionRangeIcon` is
  on at login. Hooks (`hooksecurefunc`) the global
  `ActionButton_UpdateRangeIndicator` and, lazily, each action bar button's
  `UpdateUsable` (pet buttons are skipped). While an action is out of range
  it colors the icon red and keeps the hotkey its normal color, or blue if
  the action also lacks resources. Otherwise it restores Blizzard's
  `UpdateUsable` icon colors.
  Range and usability are read from `C_ActionBar` on every update instead of
  being cached, so bar page and target changes can't leave stale colors. It
  only recolors textures and never calls Blizzard button methods.
- **`Core/Options.lua`** — loads last; registers the "KorwenPlus" page under
  Options > AddOns with Blizzard's `Settings` API.
  `addCheckbox(key, label, tooltip, opts)` and
  `addPercentSlider(key, label, tooltip, opts)` bind a control directly to a
  top-level key in `Korwen.db` (default from `Korwen.defaults[key]`) and return
  its initializer. `opts.perLayout` binds to the active Edit Mode layout's
  settings instead (a proxy setting, default from `Korwen.layoutDefaults`).
  `opts.onChange` applies a setting live; prefer
  `opts.requiresReload = true` and applying settings only at load over live
  on/off logic: if any such setting differs from its login value, a
  "Reload UI" popup is shown. The page is split by section headers
  (`addHeader`) into "Character" and "Edit Mode layout" settings; put new
  settings under the header matching where they're stored.
  `enabledBy(child, key)` disables a setting while a checkbox is off.

## Conventions

- **No third-party libraries.** Prefer reusing Blizzard's own frames/functions
  over reimplementing logic.
- **Single `SavedVariables` table**: `KorwenPlusDB`, with the current
  character's settings exposed as `Korwen.db` only from `Korwen:OnLoad`. All
  persisted settings go through `Korwen.defaults`/`Korwen.layoutDefaults` so
  upgrades (adding a new default key) don't require a
  migration step. Per-character settings belong in `Korwen.defaults`; frame
  sizes and positions belong per Edit Mode layout (`Korwen.layoutDefaults`).
- **Module files never call `RegisterEvent` directly** — always go through
  `Korwen:On(event, handler)` so handlers for the same event share one real
  `Frame`/`OnEvent` dispatcher.
- **TOC load order matters**: `Core/Init.lua` must load first and
  `Core/Options.lua` last. When adding a new feature file, put it between them
  in `KorwenPlus.toc`.
- Keep each feature in its own file with its own `Korwen.db` settings
  sub-table, independent of other features.

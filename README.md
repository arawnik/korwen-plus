# KorwenPlus

WoW Forever addon to make WoW work better for my own preferences.

KorwenPlus is a small, dependency-free addon for **WoW Forever**, the Classic+
game (level-60 cap) that runs on the modern WoW client (`## Interface: 16001`).
It only loads on WoW Forever. It is plain Lua loaded directly by the game
client — no libraries, no build step.

> **Status:** early and intentionally minimal. Features are added one at a time.

## Installation

1. Download or clone this repository.
2. Copy (or symlink) the `KorwenPlus` folder into your WoW Forever
   `Interface/AddOns/` directory, so the path is
   `Interface/AddOns/KorwenPlus/KorwenPlus.toc`.
3. Launch the game (or `/reload`) and make sure **KorwenPlus** is enabled in
   the AddOns list on the character select screen.

## Features

- **3D portraits** — replaces the flat portraits on the player, target, focus
  and pet frames with animated 3D models. Off by default; requires a UI reload
  after changing (you'll be prompted).
- **Improved Target of Target** — no portrait, and movable: open Edit Mode and drag the
  blue "Target of Target" box. Stays in Blizzard's default spot until moved.
  Size and width can be adjusted in the settings and are saved per Edit Mode
  layout (mouse-and-keyboard and gamepad layouts are kept separately).
  Optionally shows health and/or power percentages on the bars. On by
  default.
- **Red out-of-range icons** — colors the whole action button red while its
  action is out of range (too far, or too close for ranged attacks and other
  actions with a minimum range), instead of the hotkey. If you're also
  missing mana, rage or energy, the hotkey turns blue. Action bars only (not
  the pet bar). Off by default; requires a UI reload after changing.

## Usage

Settings are under **Options → AddOns → KorwenPlus**.

| Command | Description |
| --- | --- |
| `/korwenplus`, `/kp` | Opens the KorwenPlus settings page. |

Settings are saved per character (in the account-wide `KorwenPlusDB` saved
variable). Use **Copy settings from** on the settings page to copy another
character's settings. Frame sizes and positions are saved per Edit Mode
layout instead, so they follow whichever layout is active and aren't copied.

## Development

- `KorwenPlus/Core/Init.lua` sets up the shared addon namespace, saved-variable
  defaults, a small event bus (`Korwen:On(event, handler)`), a load hook
  (`Korwen:OnLoad(handler)`, runs once settings are ready), and slash commands.
- New features go in their own file under `Features/` and are added to
  `KorwenPlus.toc` between `Core\Init.lua` and `Core\Options.lua`.
- Enable `/console scriptErrors 1` in-game to see Lua errors while testing.
- [`docs/forever-api.md`](docs/forever-api.md) collects the WoW Forever API
  resources and verified facts the addon relies on. After a game patch, run
  `pwsh .github/skills/forever-api/check-forever-api.ps1` to see whether any
  Blizzard file the addon depends on changed (exit code 1 means it did; the
  diff is written to your temp folder).

See [`.github/copilot-instructions.md`](.github/copilot-instructions.md) for
more detailed architecture notes and conventions.

## License

See [`LICENSE`](LICENSE).

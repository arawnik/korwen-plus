---
name: forever-api
description: Look up or verify WoW Forever (Classic+ on the modern Mainline client, game type camelot/forever) addon APIs, Blizzard frames, templates, events and secret-value rules for KorwenPlus, and refresh docs/forever-api.md after a new Forever build or API change. Use when adding or changing a feature that touches Blizzard frames or APIs, when something breaks after a patch, or when asked to check for Forever API changes.
---

# WoW Forever API: lookup and refresh

`docs/forever-api.md` is the reference. It has the resources, the verified facts (each tagged and cited), the baseline build, and the **watch list** of Blizzard files KorwenPlus depends on. Read it before doing anything else in this skill, and change it instead of repeating its content elsewhere.

Keep it cheap:
- Read single files at known paths, and only the lines you need.
- Don't clone wow-ui-source; it's huge.
- Don't start broad research agents.
- Don't fetch whole wiki pages, consolidated API tables, or full generated docs when a targeted look is enough.

## Lookup: while developing

1. Check `docs/forever-api.md` first; the answer may already be there.
2. If it isn't, read Blizzard's source. Raw files (no auth, not rate-limited like the API):
   `https://raw.githubusercontent.com/Gethe/wow-ui-source/forever/Interface/AddOns/<path>`
   - **API signatures and secrecy:** `Blizzard_APIDocumentationGenerated/<System>Documentation.lua`, e.g. `UnitDocumentation.lua`, `SpellDocumentation.lua`, `UnitAurasDocumentation.lua`.
     - `C_Foo` usually lives in `FooDocumentation.lua`.
     - Widget methods are in `FrameAPI<Widget>Documentation.lua` / `SimpleStatusBarAPIDocumentation.lua` etc.
     - Read the `Secret*`, `HasRestrictions` and `RequiresDeclassifiedUnitIdentity` flags.
   - **Frames:** find the addon's TOC (e.g. `Blizzard_UnitFrame/Blizzard_UnitFrame.toc`) to see which `Mainline/`, `Camelot/` and `Shared/` files load for game type `camelot`. A `Camelot/` file overrides Mainline, so read it first.
   - **Unknown path:** filter the tree listing locally instead of loading it into context:
     ```powershell
     $t = Invoke-RestMethod https://api.github.com/repos/Gethe/wow-ui-source/git/trees/forever?recursive=1
     $t.tree.path | Select-String 'TargetFrame'
     ```
     Search for a symbol by downloading one or two likely files and searching them locally with `Select-String`, so they don't get pasted into context.
3. Things the source can't show (what's secret in practice, what fires, taint):
   - Check the community notes linked in the docs and tag the result **[community]**.
   - Otherwise, give the user a `/dump` or `/run` line to test in-game.
4. Record what you learned in `docs/forever-api.md`: a short fact with its tag and source path. **If the feature now depends on a new Blizzard file or API doc, add it to the watch list.**

## Refresh: after a Forever patch, or on request

1. Run `pwsh .github/skills/forever-api/check-forever-api.ps1`. It uses no AI, needs no token, and makes at most one GitHub API call.
   - **Exit 0, "Up to date"** or **"No watched file changed"**: nothing to do, unless it also printed "New patch version". If so, run it with `-SetBaseline` and stop.
   - **Exit 1:** it lists the changed watched files and writes one combined diff (`forever-api.diff` in `%TEMP%\forever-api-check`). Read **only that diff**, not whole files.
2. Also check the wiki's addon notes for the current patch once:
   - `https://warcraft.wiki.gg/wiki/Patch_<version>/API_changes`
   - read only the "Notable changes" and "Blue posts" sections
   - this catches engine-side changes that aren't in the Lua: secrets, TOC, restrictions
3. For each change, find what uses it with `grep` in `KorwenPlus/`. The docs watch list's "Used by" column says where to look.
   - Fix the code if the change affects it.
   - Update the facts and line numbers in `docs/forever-api.md`.
   - Update `.github/copilot-instructions.md` only if an architecture note there is now wrong.
4. Run `pwsh .github/skills/forever-api/check-forever-api.ps1 -SetBaseline` to record the new head as checked.
5. Tell the user which changes need in-game testing. Don't commit.

## Fact tags (see the docs)

- **[source]**: the `forever` branch at the baseline.
- **[wiki]**: official notes or warcraft.wiki.gg.
- **[in-game]**: tested in the client; add the date.
- **[community]**: another addon's notes.

Upgrade a tag when you confirm a fact. Remove a fact once it's no longer true.

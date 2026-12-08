# Details

This is a personal fork, made for one Paladin. If you aren't that Paladin, use the [original SpellActivationOverlay](https://github.com/ennvina/spellactivationoverlay).

## Paladin changes

All changes are in `classes/paladin.lua` (search for `jimmied-sao`). Defaults are in `options/defaults.lua`.

### Unsealed Wrath

Unsealed Wrath stores echoes of your Seal (buffs "Echo of Command", "Echo of Righteousness" and so on), up to 3. The original addon only alerted at 3 echoes. This fork shows:

| Echoes | Alert |
| --- | --- |
| 1 | Top (Denounce texture), steady |
| 2 | Both sides (Art of War texture), steady |
| 3 | Top and both sides, pulsing |

The alert only appears with the Unsealed Wrath talent (1310735). A single option in `/sao` turns all three on or off (option index 0, "any stacks").

The original stored this option at index 3. A settings migration (`3.1.5` in `options/db.lua`) moves an existing `[3]` value to `[0]` and deletes `[3]`, so a choice made in the original addon carries over.

### Righteous Fury missing

Shown while the Shieldsworn talent (1328544) is taken and Righteous Fury (25780) is not on you, in or out of combat. It's a pulsing red arc on the left and right plus a red bar at the top and bottom, drawn above other alerts.

Shieldsworn is the Protection capstone, so "has Shieldsworn" stands in for "is Protection". 1328551 is a different spell: the 6-second spell-block buff Shieldsworn grants.

### Holy Shield missing

Shown while all of these are true:

- the Shieldsworn talent is taken
- you're in combat (`PLAYER_REGEN_DISABLED` / `ENABLED`, falling back to `UnitAffectingCombat`)
- you know a rank of Holy Shield (20925, 20927, 20928) and none of those buffs is on you
- Holy Shield is off cooldown; a cooldown of 1.5 seconds or less counts as the global cooldown and is ignored

While Holy Shield is on cooldown, a timer re-checks when the cooldown ends.

The alert is a pulsing blue arc on both sides, scaled to 1.35 and pushed outward (`outer = 0.55`). That keeps it outside the regular proc alerts so both can show at once.

Spell IDs were checked on Wowhead's WoW Forever database in December 2026.

## Removed from the original

- All class modules except `classes/common.lua` and `classes/paladin.lua`, their option defaults and their settings migrations.
- CurseForge: project ID in the TOC, `_curse/`, release-note drafts, the welcome banner pointing to CurseForge/Discord.
- `.vscode/` and the Windows `zip.exe` / `bzip2.dll` packaging binaries.
- Builds for every flavor except Forever.

Shared components (`components/`, `variables/`, `options/`) are unchanged, so upstream fixes still merge cleanly. Code in them for other classes or flavors is inert here.

## Tests

`bash tests/run.sh` (needs `lua5.1`, `luac5.1`, `python3`, `zip`, `unzip`) runs:

1. `luac5.1 -p` on every Lua file (syntax).
2. `tests/check_files.py`: every file the TOC or an XML `Script`/`Include` names exists, every XML file parses, and every Lua file in `classes/`, `components/`, `options/` and `variables/` is loaded by the TOC.
3. `tests/test_paladin.lua`: loads the real `project.lua`, class files, defaults and `db.lua` against stubbed WoW APIs, then checks that only the Paladin is registered, the Unsealed Wrath overlays per echo count, both warning conditions (including the cooldown timer), the option defaults and the `[3]` to `[0]` migration.
4. A package build, then a syntax check of the minified Lua in the zip.

These are offline checks. They can't prove the alerts look right in game.

## Releases

- `.github/workflows/ci.yml` runs the tests on every pull request.
- `.github/workflows/release.yml` runs on every push to `main` (a merged PR). It runs the tests, then publishes GitHub release `vMAJOR.MINOR.PATCH` with `SpellActivationOverlay-<version>-forever.zip`.
- `MAJOR.MINOR` comes from the `VERSION` file. `PATCH` is one more than the newest existing tag for that `MAJOR.MINOR`, starting at 0.
- `_script/package.sh [version]` builds the same zip locally into `_release/`. It strips development-only code (`SAO:Trace`, `DEV_ONLY` blocks, `assertsafe`), minifies the Lua, sets the TOC version and build, and removes textures the Forever client already ships.

The TOC in the repo says `## Version: dev` and `## X-SAO-Build: dev`. Only packaged builds carry a real version.

## Merging upstream

The original is the `upstream` remote. To pick up its fixes: `git fetch upstream`, merge `upstream/main` into a branch, delete any re-added class files or TOC lines for other classes, run `tests/run.sh` and open a PR.

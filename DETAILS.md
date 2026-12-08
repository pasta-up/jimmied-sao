# Details

This is a personal fork, made for one Paladin. If you aren't that Paladin, use the [original SpellActivationOverlay](https://github.com/ennvina/spellactivationoverlay).

## Paladin changes

All changes are in `classes/paladin.lua` (search for `jimmied-sao`). Defaults are in `options/defaults.lua`.

### Unsealed Wrath

Unsealed Wrath stores echoes of your Seal (buffs "Echo of Command", "Echo of Righteousness" and so on), up to 3. The original addon only alerted at 3 echoes. This fork shows:

| Echoes | Alert |
| --- | --- |
| 1 or 2 | Top bar (Denounce texture). Never pulses, never plays a sound. It shrinks as the echo buff's 15-second timer runs down. |
| 3 | Top bar, plus both sides (Art of War texture) pop up, with one short, quiet sound (`SOUNDKIT.MAP_PING`) if the stage-3 dropdown says "With sound". Nothing pulses. |

- **Colors:** Echo of Command (1311703) is tinted red. Every other echo (Fury 1311701, Righteousness 1311704, Justice 1311705, Light 1328198, Wisdom 1328206) is yellow. The textures are desaturated first, so the tint is clean.
- **Stage options:** red and yellow are separate effects. Each has three options in `/sao`, one per stage (index 1, 2 and 3 echoes), all on by default. Turning a stage off hides everything at that echo count. The stage-3 option has a **With sound / Silent** dropdown (default: with sound). Echo of Fury's options stand for all the non-Command echoes.
- **Talent:** the alerts only appear with the Unsealed Wrath talent (1310735).
- **Shrinking:** this uses the addon's global visual countdown setting (`/sao`, on by default). With it off, the bar stays full size.
- **Sound:** played by the sides overlay when it appears, through the per-overlay sound support described below. It's skipped when the addon's global sound setting is off.
- **Settings migration:** the original stored the Echo of Command option at index 3 as `true`/`false`. Migration `3.1.5` in `options/db.lua` turns `true` into `"sound"`, so an enabled option keeps working; `false` stays off.

### Hammer of Wrath usable

A steady white bar at the top (`generictop_01`, desaturated, white) while Hammer of Wrath (24275) is usable and off cooldown, using the original's "counter" effect. It never pulses. `outer = 0.45` draws it above the Unsealed Wrath top bar so both can show. Its dropdown defaults to Silent.

### Sound options

The original only plays its Spell Alert sound when an alert pulses. This fork adds two optional overlay properties to the shared code (`components/effect.lua`, `components/display.lua`, `SpellActivationOverlay.lua`, `components/sound.lua`):

- `sound`: `true`, `false`, or a function returning one of them, checked each time the overlay appears. When set, it replaces the "only when pulsing" rule.
- `soundKit`: play this sound kit (once per frame) instead of the Spell Alert sound.

The addon's global sound setting still has to be on. The Paladin alerts use string option values (`"sound"` / `"silent"`) from the original's dropdown variants, and a `sound` function that reads the option. Upstream effects don't set `sound`, so they behave as before.

### Righteous Fury missing

Shown while the Shieldsworn talent (1328544) is taken and Righteous Fury (25780) is not on you, in or out of combat. It's a pulsing red arc on the left and right plus a red bar at the top and bottom, drawn above other alerts. Sound dropdown defaults to "With sound".

Shieldsworn is the Protection capstone, so "has Shieldsworn" stands in for "is Protection". 1328551 is a different spell: the 6-second spell-block buff Shieldsworn grants.

### Holy Shield missing

Shown while all of these are true:

- the Shieldsworn talent is taken
- you're in combat (`PLAYER_REGEN_DISABLED` / `ENABLED`, falling back to `UnitAffectingCombat`)
- you know a rank of Holy Shield (20925, 20927, 20928) and none of those buffs is on you
- Holy Shield is off cooldown; a cooldown of 1.5 seconds or less counts as the global cooldown and is ignored

While Holy Shield is on cooldown, a timer re-checks when the cooldown ends.

The alert is a pulsing blue arc on both sides, scaled to 1.35 and pushed outward (`outer = 0.55`). That keeps it outside the regular proc alerts so both can show at once. Sound dropdown defaults to "With sound".

Spell IDs were checked on Wowhead's WoW Forever database in December 2026.

## Addon folder

The addon installs as `Interface\AddOns\jimmysao` (TOC `jimmysao.toc`). Every texture, mask and sound path in the code uses `Interface/AddOns/jimmysao/...`; `tests/check_files.py` fails on any leftover `AddOns/SpellActivationOverlay` path and on paths to files that don't exist. Internal names (`SpellActivationOverlay.lua`, the `SAO` table, `SpellActivationOverlayDB`, frame names) are unchanged so upstream code still merges. That also means it can't run next to the original addon.

## Removed from the original

- All class modules except `classes/common.lua` and `classes/paladin.lua`, their option defaults and their settings migrations.
- Shared components are otherwise unchanged, apart from the optional `sound` / `soundKit` overlay properties above.
- CurseForge: project ID in the TOC, `_curse/`, release-note drafts, the welcome banner pointing to CurseForge/Discord.
- `.vscode/` and the Windows `zip.exe` / `bzip2.dll` packaging binaries.
- Builds for every flavor except Forever.

Shared components (`components/`, `variables/`, `options/`) are kept close to the original, so upstream fixes still merge cleanly. Code in them for other classes or flavors is inert here.

## Tests

`bash tests/run.sh` (needs `lua5.1`, `luac5.1`, `python3`, `zip`, `unzip`) runs:

1. `luac5.1 -p` on every Lua file (syntax).
2. `tests/check_files.py`: every file the TOC or an XML `Script`/`Include` names exists, every XML file parses, and every Lua file in `classes/`, `components/`, `options/` and `variables/` is loaded by the TOC.
3. `tests/test_paladin.lua`: loads the real `project.lua`, class files, defaults and `db.lua` against stubbed WoW APIs, then checks that only the Paladin is registered, the Unsealed Wrath overlays (top bar at 1-3 echoes, sides at 3, one option per stage, nothing pulsing, red vs yellow), the Hammer of Wrath bar, that every sound dropdown switches its overlay's sound, both warning conditions (including the cooldown timer), the option defaults and the `[3]` migration.
4. A package build, then a syntax check of the minified Lua in the zip.

These are offline checks. They can't prove the alerts look right in game.

## Releases

- `.github/workflows/ci.yml` runs the tests on every pull request and attaches the test build (`jimmysao-test-forever`) to the run, so a PR can be tried in game before merging.
- `.github/workflows/release.yml` runs on every push to `main` (a merged PR). Only if the tests pass, it builds `jimmysao-<version>-forever.zip`, checks the zip (TOC version, Paladin file, minified Lua parses), publishes GitHub release `vMAJOR.MINOR.PATCH` marked as latest, then downloads the asset back to confirm it. The run summary has the download link.
- `MAJOR.MINOR` comes from the `VERSION` file. `PATCH` is one more than the newest existing tag for that `MAJOR.MINOR`, starting at 0.
- `_script/package.sh [version]` builds the same zip locally into `_release/`. It strips development-only code (`SAO:Trace`, `DEV_ONLY` blocks, `assertsafe`), minifies the Lua, sets the TOC version and build, and removes textures the Forever client already ships.

The TOC in the repo says `## Version: dev` and `## X-SAO-Build: dev`. Only packaged builds carry a real version.

## Merging upstream

The original is the `upstream` remote. To pick up its fixes: `git fetch upstream`, merge `upstream/main` into a branch, delete any re-added class files or TOC lines for other classes, run `tests/run.sh` and open a PR.

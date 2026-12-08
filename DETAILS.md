# Details

This is a personal fork, made for one Paladin. If you aren't that Paladin, use the [original SpellActivationOverlay](https://github.com/ennvina/spellactivationoverlay).

## HUD rings

Every overlay sits on one of two rings around the screen center (`SpellActivationOverlay.lua`, `SAO.Rings` and `SAO.RingPlacement`):

| Ring | Thickness | Length | Opacity | Used by |
| --- | --- | --- | --- | --- |
| inner (default) | 1.2 × the normal short side | normal | 100% | Unsealed Wrath, every upstream Paladin alert |
| outer | 0.6 × | 1.4 × | 50% | Hammer of Wrath, Righteous Fury, Holy Shield |

An overlay picks its ring with the `ring` property (`"inner"` / `"outer"`), plumbed like `sound` through `components/effect.lua` and `components/display.lua`. The older `outer` and per-overlay `scale` properties are ignored for placement.

Settings (`/sao`, stored in `SpellActivationOverlayDB.alert`; limits in `SAO.HUD`, `options/db.lua`):

- **Distance From Center** (`alert.offset`, the former Offset slider): moves the inner ring. Default -60 (close), range -140 to 600.
- **Gap Between Rings** (`alert.ringGap`, the former Scale slider): pixels between the inner ring's outer edge and the outer ring. Default 48, range 8 to 320. The outer ring's distance is always inner thickness + gap, so it can't overlap the inner ring.

Ring sizes, thickness and opacity are fixed. The global opacity slider still dims everything. The Test button shows an inner pair, an outer pair and a top bar.

## Spec roles

`/sao` has a **Paladin specs** grid: Retribution and Protection, each with Primary and Secondary checkboxes (`SpellActivationOverlayDB.specRoles`, `options/specroles.lua`). Roles aren't exclusive: a spec can be both, or neither. Defaults: primary = Retribution, secondary = Protection.

- The active spec is `GetActiveTalentGroup()` (1 = primary, 2 = secondary).
- Unsealed Wrath is listed in `SAO.SpecRoleBySpell` as Retribution. The talent check in `variables/talent.lua` treats its talent as not taken outside a Retribution spec.
- The custom alerts call `SAO:IsSpecRoleActive(role)` themselves.
- Changing a checkbox, `PLAYER_TALENT_UPDATE` or `ACTIVE_TALENT_GROUP_CHANGED` re-checks everything.

## Paladin alerts

All in `classes/paladin.lua` (search for `jimmied-sao`); defaults in `options/defaults.lua`. Option labels come from the overlay option's `label` (`options/overlayoptions.lua`).

### Unsealed Wrath (Command) and (Other)

Unsealed Wrath stores up to 3 echoes of your Seal. Needs the Unsealed Wrath talent (1310735) and a Retribution spec. Inner ring.

| Stage | Echoes | Alert | Default |
| --- | --- | --- | --- |
| warmup (option 1) | 1-2 | Top bar (Denounce texture), never pulses, shrinks with the echo buff's timer | on, silent |
| max (option 3) | 3 | Top bar stays; both sides (Art of War texture) flash | on, with sound |

- Command (1311703) is red. Other (Fury 1311701, which stands for Righteousness 1311704, Justice 1311705, Light 1328198 and Wisdom 1328206) is pale yellow. Textures are desaturated first.
- 2 echoes use the warmup option through `SAO.OptionIndexAliases` (`components/overlay.lua`), so one checkbox covers both.
- Sounds: a short ping (`SOUNDKIT.MAP_PING`) when the stage starts, if its dropdown says "With sound": the 1-echo bar for warmup, the sides for max. Going from 1 to 2 echoes doesn't ping again.
- Shrinking uses the global Visual Countdown setting.
- Migration `3.1.5` turns an old `[3] = true` into `"sound"`.

### Hammer of Wrath ready

Outer ring, top only, white, never pulses. Shown while all are true: in combat, the target exists, is hostile, alive and at 20% health or less, your highest known rank (24275, 24274, 24239) is usable, and it's off cooldown (1.5 s or less counts as the GCD; a timer re-checks when the cooldown ends). The action button glows at the same time. Default silent.

### Righteous Fury missing

Outer ring, sides only, pulsing blue. In combat, in a Protection spec, without Righteous Fury (25780). Default with sound.

### Holy Shield missing

Outer ring, bottom, pulsing cyan. In combat, in a Protection spec, you know a rank of Holy Shield (20925, 20927, 20928), none of those buffs is on you, and it's off cooldown (same GCD rule and re-check timer). Default with sound. It's on the bottom so it doesn't sit on top of the Righteous Fury sides.

### Sound options

The original only plays its Spell Alert sound when an alert pulses. Two optional overlay properties change that (`components/effect.lua`, `components/display.lua`, `SpellActivationOverlay.lua`, `components/sound.lua`):

- `sound`: `true`, `false`, or a function, checked each time the overlay appears. When set, it replaces the "only when pulsing" rule.
- `soundKit`: play this sound kit (once per frame) instead of the Spell Alert sound.

The global Sound Effect setting still has to be on. The Paladin alerts store `"sound"` / `"silent"` as their option value (the original's string variants, shown as a dropdown).

Spell IDs were checked on Wowhead's WoW Forever database in December 2026.

## Addon folder

The addon installs as `Interface\AddOns\jimmysao` (TOC `jimmysao.toc`). Every texture, mask and sound path in the code uses `Interface/AddOns/jimmysao/...`; `tests/check_files.py` fails on any leftover `AddOns/SpellActivationOverlay` path and on paths to files that don't exist. Internal names (`SpellActivationOverlay.lua`, the `SAO` table, `SpellActivationOverlayDB`, frame names) are unchanged so upstream code still merges. That also means it can't run next to the original addon.

## Removed from the original

- All class modules except `classes/common.lua` and `classes/paladin.lua`, their option defaults and their settings migrations.
- Shared code is otherwise kept close to upstream; the jimmied changes there are the `sound` / `soundKit` / `ring` overlay properties, ring placement, option labels and aliases, the repurposed sliders and the spec-role talent check. All are marked `jimmied-sao`.
- CurseForge: project ID in the TOC, `_curse/`, release-note drafts, the welcome banner pointing to CurseForge/Discord.
- `.vscode/` and the Windows `zip.exe` / `bzip2.dll` packaging binaries.
- Builds for every flavor except Forever.

Shared components (`components/`, `variables/`, `options/`) are kept close to the original, so upstream fixes still merge cleanly. Code in them for other classes or flavors is inert here.

## Tests

`bash tests/run.sh` (needs `lua5.1`, `luac5.1`, `python3`, `zip`, `unzip`) runs:

1. `luac5.1 -p` on every Lua file (syntax).
2. `tests/check_files.py`: every file the TOC or an XML `Script`/`Include` names exists, every XML file parses, and every Lua file in `classes/`, `components/`, `options/` and `variables/` is loaded by the TOC.
3. `tests/test_paladin.lua`: loads the real `project.lua`, defaults, `db.lua`, `specroles.lua`, `SpellActivationOverlay.lua` and class files against stubbed WoW APIs. It checks that only the Paladin is registered, the ring math (outer thinner, more translucent and always outside the inner ring), spec roles, each alert's ring, position, color, stages, labels and sound dropdowns, the Hammer of Wrath / Righteous Fury / Holy Shield conditions (including cooldown re-check timers), the option defaults and the DB defaults and migration.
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

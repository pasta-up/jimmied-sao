# jimmied-sao - Agent Instructions

## Read this first

This is a **personal fork** of SpellActivationOverlay (SAO), kept for one player's Paladin in **WoW Forever**. It is not a general-purpose SAO.

- Paladin only. All other class modules were deleted on purpose. Don't re-add classes, and don't add support for other classes or flavors. Anyone who wants those should use the original: https://github.com/ennvina/spellactivationoverlay
- WoW Forever only. Don't add builds for other game flavors.
- No CurseForge (or other site) publishing. Releases are GitHub release zips made by `release.yml`.
- Changes go through a branch and a PR to `main`; never push to `main`.
- Human docs: `README.md` (short) and `DETAILS.md` (depth). Keep this file for agent notes.

## The owner's Paladin requirements

These are the reason the fork exists. Keep them working, and keep `tests/test_paladin.lua` covering them.

1. **HUD rings:** inner ring (thicker, opaque) and outer ring (thinner, longer, translucent), with a clear gap. Overlays pick one with `ring`. The only geometry settings are the inner ring's distance from the center (default close, can go wide) and the gap slider; the outer ring must always be outside the inner ring.
2. **Spec roles:** `/sao` checkboxes mark primary/secondary spec as Retribution and/or Protection (not exclusive).
3. **Unsealed Wrath (Command) / (Other)** (talent 1310735, Retribution specs only, inner ring): warmup (1-2 echoes) = top bar that never flashes and shrinks with the echo timer; max (3 echoes) = top bar + flashing sides. Command (1311703) red, other echoes (1311701 + aka) pale yellow. Options: warmup [1] (2 echoes aliased to it) and max [3], each with a sound dropdown; defaults warmup silent, max with sound.
4. **Hammer of Wrath ready** (24275): outer ring, top only, white, no pulse, default silent. Only in combat, usable, off cooldown, and target at 20% health or less.
5. **Righteous Fury missing** (25780): outer ring, sides only, blue. In combat, Protection spec, buff missing.
6. **Holy Shield missing** (20925/20927/20928): outer ring, bottom, cyan. In combat, Protection spec, buff missing, off cooldown (1.5 s GCD ignored).
7. **Menu labels:** "Hammer of Wrath ready", "Unsealed Wrath (Command): warmup/max", "Unsealed Wrath (Other): warmup/max", "Righteous Fury missing", "Holy Shield missing". Every option has a "With sound" / "Silent" dropdown (option value `"sound"`/`"silent"`).

Upstream Paladin effects stay as they are unless the owner asks.

## Upstream

The `upstream` remote is ennvina/spellactivationoverlay. When merging it, drop any re-added class files, TOC lines, defaults or migrations for other classes, then run `tests/run.sh`.

## Architecture Overview

### Core System Components
- **Main Entry**: `SpellActivationOverlay.lua` - Main addon initialization and event handling
- **Components**: Modular system in `components/` directory with clear separation of concerns
- **Classes**: `classes/common.lua` (shared effects) and `classes/paladin.lua` only
- **Variables**: Dynamic state tracking system in `variables/` for different trigger types
- **Options**: Comprehensive UI settings system in `options/`

### Key Architectural Patterns

**Component System**: Each component is self-contained with a clear module name:
```lua
local AddonName, SAO = ...
local Module = "component_name"
```

**Bucket-Display-Trigger Architecture**: 
- `Bucket`: Container for spell effects with unique spellID
- `Display`: Visual representation (overlays/buttons) with hash-based states  
- `Trigger`: Conditional activation system using bit flags for different event types

**Multi-Expansion Support**: Project flags system (`SAO.ERA`, `SAO.WRATH`, etc.) for expansion-specific features:
```lua
SAO.IsProject(SAO.WRATH_AND_ONWARD) -- Check expansion compatibility
```

## Development Workflows

### Build and tests
- `bash tests/run.sh`: Lua syntax, TOC/XML file references, Paladin unit tests (`tests/test_paladin.lua`, stubbed WoW API), package build. Run it before every PR.
- `_script/package.sh [version]`: builds `_release/jimmysao-<version>-forever.zip` (addon folder `jimmysao`, TOC `jimmysao.toc`; asset paths must be `Interface/AddOns/jimmysao/...`) (Forever only, Linux `zip`).
- CI (`.github/workflows/ci.yml`) runs the tests on PRs; `release.yml` releases every push to `main` as `vMAJOR.MINOR.PATCH` (MAJOR.MINOR from `VERSION`).

### Adding New Spell Effects
1. **Class Implementation**: Add to `classes/paladin.lua` (the only class), gated with `SAO.FOREVER`
2. **Variable Dependencies**: Check if new `variables/` are needed for trigger conditions
3. **Texture Assets**: Add `.blp` files to `textures/` and update `textures/texname.lua`
4. **Options Integration**: Update `options/classoptions.lua` for UI controls

### Variable System Pattern
Variables in `variables/` follow a strict pattern (see `variables/_template.lua`):
```lua
SAO.Variables.variablename = {
    triggers = { SAO.TRIGGER_AURA }, -- Bit flags for event types
    fetchAndSet = function(self, bucket) end, -- Core logic
    event = { names = {"EVENT_NAME"}, isRequired = true }
}
```

## Project-Specific Conventions

### Hash System
Uses sophisticated hash calculation for spell state tracking:
- `HashData.optionIndex` for settings lookup
- Stack-aware hashing for aura-based effects
- Legacy compatibility for older option formats

### Event Registration
Class files register events dynamically based on available keys:
```lua
-- Any key other than "Intrinsics", "Register", "LoadOptions", "IsDisabled" becomes an event
```

### Localization
Translation system in `components/tr.lua` with gradient text support for UI elements.

### Debugging
Consistent debug module pattern: `SAO:Debug(Module, "message")`
`Module` is the name of the current Lua file without the `.lua` extension and is declared at the beginning of the file.
Use `SAO:Trace()`, `SAO:Warn()`, `SAO:Error()` for different log levels. If a trace can be called too frequently, use `SAO:TraceThrottle()`.

Use `--[[DEV_ONLY]]` for development-only code lines.
Use `--[[BEGIN_DEV_ONLY]]` and `--[[END_DEV_ONLY]]` to wrap development-only code blocks.
Development-only code will be excluded from production builds.
Use these markers to either:
- Test something that isn't meant for production e.g, weird stuff that helps debugging
- Add validation checks useful during development, but isn't expected to fail in production

If a check can fail during production builds, it should *not* be wrapped in development-only markers.

## Integration Points

### WoW API Dependencies
- Heavily uses `CombatLogGetCurrentEventInfo()` for spell tracking
- `UnitAura()` for buff/debuff detection  
- `GetSpellInfo()` for spell data validation
- Project detection via `WOW_PROJECT_ID` constants

### External Libraries
- `LibStub` for library management
- `LibButtonGlow-1.0` for action button highlighting effects

### SavedVariables
Configuration stored in `SpellActivationOverlayDB` with structured options per spell/class.

## Critical Files for Understanding
- `components/project.lua` - Expansion detection and compatibility
- `components/bucket.lua` - Core effect container system
- `components/trigger.lua` - Event-driven activation logic
- `classes/common.lua` - Shared spell effect patterns
- `_script/package.sh` - Build system and asset management

When modifying spell effects, add or update a test in `tests/test_paladin.lua`, and keep `README.md`/`DETAILS.md` in step.
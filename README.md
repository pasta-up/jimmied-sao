# jimmied-sao

A personal, **Paladin-only** fork of [SpellActivationOverlay](https://github.com/ennvina/spellactivationoverlay) (SAO) by Vinny/Ennvina, tuned for one Protection/Retribution Paladin in **WoW Forever**.

> **Use the original SpellActivationOverlay unless you specifically want these Paladin changes.** This fork removes every other class, supports only WoW Forever, and gets no support. For anything else, get the original from [GitHub](https://github.com/ennvina/spellactivationoverlay) or CurseForge.

## What's different from the original

Alerts sit on two HUD rings around your character: a thick, bright **inner ring** and a thin, translucent **outer ring**.

- **Unsealed Wrath (Command / Other)** (inner ring, Retribution specs): *warmup* (1-2 echoes) is a steady top bar that shrinks with the echo timer; *max* (3 echoes) keeps the bar and flashes both sides. Command is red, other echoes pale yellow.
- **Hammer of Wrath ready** (outer ring, top, white): in combat, target at 20% health or less, Hammer of Wrath usable and off cooldown.
- **Righteous Fury missing** (outer ring, sides, blue): in combat in a Protection spec without Righteous Fury.
- **Holy Shield missing** (outer ring, bottom, cyan): in combat in a Protection spec, Holy Shield down and off cooldown.
- Every other class is removed. WoW Forever only; releases are GitHub zips.

In `/sao`:
- **Distance From Center** moves the rings in or out; **Gap Between Rings** sets the space between them. The outer ring always stays outside the inner one.
- **Paladin specs** marks whether your primary and/or secondary spec is Retribution and/or Protection (both are allowed).
- Every alert stage has a **With sound / Silent** dropdown. Defaults: Unsealed Wrath warmup silent, max with sound; Hammer of Wrath silent; the Protection warnings with sound.

## Install

Download `jimmysao-<version>-forever.zip` from [Releases](https://github.com/pasta-up/jimmied-sao/releases) and unzip it into `World of Warcraft\_forever_\Interface\AddOns\`. It installs as the `jimmysao` folder.

Don't run it alongside the original SpellActivationOverlay: both use the same global names. Delete or disable the original (and any older `SpellActivationOverlay` copy of this fork). Settings are saved per addon folder, so moving from the old folder starts from defaults.

Details: [DETAILS.md](DETAILS.md). Agent notes: [.github/agent-instructions.md](.github/agent-instructions.md).

# jimmied-sao

A personal, **Paladin-only** fork of [SpellActivationOverlay](https://github.com/ennvina/spellactivationoverlay) (SAO) by Vinny/Ennvina, tuned for one Protection/Retribution Paladin in **WoW Forever**.

> **Use the original SpellActivationOverlay unless you specifically want these Paladin changes.** This fork removes every other class, supports only WoW Forever, and gets no support. For anything else, get the original from [GitHub](https://github.com/ennvina/spellactivationoverlay) or CurseForge.

## What's different from the original

- **Unsealed Wrath echoes:** with any echoes, a steady top bar shrinks with the echo timer (no sound, no flashing). At 3 echoes both sides pop up too, with a short, quiet sound. Echo of Command is red, every other echo yellow. Needs the Unsealed Wrath talent. Each stage (1, 2 and 3 echoes) has its own option.
- **Hammer of Wrath usable:** steady white bar at the top while Hammer of Wrath can be cast and is off cooldown. Silent by default.
- **Righteous Fury missing:** aggressive red flash on all four screen edges while you have the Shieldsworn talent and Righteous Fury is off.
- **Holy Shield missing:** blue flash in a larger, outer arc while you have Shieldsworn, are in combat, Holy Shield is down and it's off cooldown. It sits outside the normal alerts, so both can show at once.
- Every other class is removed. Paladin effects from the original are unchanged.
- WoW Forever only. No CurseForge publishing; releases are GitHub zips.

In the addon's Paladin options (`/sao`), every alert can be turned off, and each new alert has a **With sound / Silent** dropdown.

## Install

Download `jimmysao-<version>-forever.zip` from [Releases](https://github.com/pasta-up/jimmied-sao/releases) and unzip it into `World of Warcraft\_forever_\Interface\AddOns\`. It installs as the `jimmysao` folder.

Don't run it alongside the original SpellActivationOverlay: both use the same global names. Delete or disable the original (and any older `SpellActivationOverlay` copy of this fork). Settings are saved per addon folder, so moving from the old folder starts from defaults.

Details: [DETAILS.md](DETAILS.md). Agent notes: [.github/agent-instructions.md](.github/agent-instructions.md).

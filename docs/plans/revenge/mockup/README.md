# Revenge UI mock-up

The source of the mock-up canvas, as of 2026-12-31 (id `1798765128-91a6`). The first five boards show the
addon as built: their wording, colours and layout come from its code (#57). Where a board and the
addon disagree, the addon is right. The values behind them are in the
[design system](../DESIGN-SYSTEM.md).

The live canvas is a private claude.ai design artifact:
https://claude.ai/artifact/9M4d6XpfKVF8XftFNd8Ncs (only its owner can open it unless shared). Change both
copies together, so the files here and there stay the same. These files don't render on their own.

| Board | File | Shows |
|---|---|---|
| Tooltip | `Main.dc.html` | The one skull line, "(5) You, Mira, Tavish, +1 more"; the same tooltip with Shift held, listing each kill; a player added by name, "Wanted by Mira"; a player who is both |
| Nameplate mark | `Nameplates.dc.html` | The skull beside the game's own nameplate and beside a nameplate addon's plate, both left unchanged |
| Settings | `Settings.dc.html` | Options › AddOns › Revenge, with every option, the list of recent killers and add-by-name. The controls work |
| Alerts | `Alerts.dc.html` | The silent popup, and the chat lines for "killer nearby", "friend or guildmate killed" and your own death |
| Map pins | `MapPins.dc.html` | Skull pins coloured for you, friends and guildmates; a pin's hover details; the right-click "Dismiss kill" menu |
| Dishonorable (concept) | `Dishonorable.dc.html` | **A concept: none of it is built.** Ideas for marking players who kill someone far below their level (#51), with three options for the nameplate mark. It predates names in class colours, so its tooltips still have the old "(friend)" and "(guild)" tags |

Some things are stand-ins: the boards use web fonts in place of the game's, a drawing of the game's
raid-target skull, and shapes for the game world and map. All names, guilds and kills are made up.

Before the addon was built, the design the user accepted was version 8 (id `1795627657-e22b`,
2026-11-25, DEC-016). It is in this folder's Git history.

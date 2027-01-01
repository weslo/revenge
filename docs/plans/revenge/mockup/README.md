# Revenge UI mock-up

The source of the mock-up canvas, as of 2027-01-01 (id `1798835584-5a68`). The boards show the
addon as built: their wording, colours and layout come from its code (#57, #51, #49, #63). Where a board and
the addon disagree, the addon is right. The values behind them are in the
[design system](../DESIGN-SYSTEM.md).

The live canvas is a private claude.ai design artifact:
https://claude.ai/artifact/9M4d6XpfKVF8XftFNd8Ncs (only its owner can open it unless shared). Change both
copies together, so the files here and there stay the same. These files don't render on their own.

| Board | File | Shows |
|---|---|---|
| Tooltip | `Main.dc.html` | The one skull line, "(5) You, Mira, Tavish, +1 more"; the same tooltip with Shift held, listing each kill; a player added by name, "Wanted by Mira"; a player who is both |
| Nameplate mark | `Nameplates.dc.html` | The skull beside the game's own nameplate and beside a nameplate addon's plate, both left unchanged |
| Settings | `Settings.dc.html` | Options › AddOns › Revenge, with every option, the list of recent killers and add-by-name. The controls work |
| Alerts | `Alerts.dc.html` | The silent popup in its three looks (dark for a killer nearby, red for a kill, gold for revenge), and the chat lines for "killer nearby", "friend or guildmate killed", your own death and "someone got revenge" |
| Map pins | `MapPins.dc.html` | Skull pins coloured for you, friends and guildmates; a pin's hover details; the right-click "Dismiss kill" menu |
| Dishonorable kills | `Dishonorable.dc.html` | Everything that marks someone who kills a player 10 or more levels below them (#51): the red skull and crossbones on a nameplate, in the tooltip and its details, in the alerts, on the map, and in the settings list |
| Got revenge | `GotRevenge.dc.html` | The alert when you, a guildmate or a friend kills a recent killer (#49): the gold popup, the chat lines, the crossed swords, its option and the sharing options, and the rules for when it shows |

Some things are stand-ins: the boards use web fonts in place of the game's, a drawing of the game's
raid-target skull, and shapes for the game world and map. All names, guilds and kills are made up.

Before the addon was built, the design the user accepted was version 8 (id `1795627657-e22b`,
2026-11-25, DEC-016). It is in this folder's Git history.

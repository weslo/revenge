# Revenge design system

How Revenge looks and how it writes things, as built. Every value here comes from the code, and the
file it lives in is named beside it. If the two ever disagree, the code is right and this page needs
updating. The [mock-ups](mockup/README.md) show the same things drawn together.

Revenge keeps the game's own look: its fonts, tooltips, settings controls and menus, with no skin of
its own. What it adds is small: three icons, one popup and a handful of colours.

Sizes are in the game's UI units, which grow and shrink with the player's UI scale.

## Colours

### Revenge's own

| Colour | Value | In the code as | Used for | Set in |
|---|---|---|---|---|
| Coral | `#ff8c6e` | `1, 0.549, 0.431` | You, and Revenge itself: your map pins, the nameplate skull, the popup's skull, a nearby alert's title and a kill's border | `ns.Colors.you`, `Core.lua` |
| | | `\|cffff8c6e` | "Revenge" at the start of a chat line | `L.PREFIX`, `Locales/enUS.lua` |
| | | `1, 0.55, 0.43` | The tooltip's skull lines | `LINE_R, LINE_G, LINE_B`, `Tooltip.lua` |
| | | `1, 0.55, 0.43` | A name in the settings list when the class isn't known | `NAME_R, NAME_G, NAME_B`, `ListPanel.lua` |
| Blue | `#3d7bd9` | `0.239, 0.482, 0.851` | A friend's map pin | `ns.Colors.friend`, `Core.lua` |
| Pale yellow | `#e8d77a` | `0.910, 0.843, 0.478` | A guildmate's map pin | `ns.Colors.guild`, `Core.lua` |
| Light grey | `#c9cfd6` | `0.79, 0.81, 0.84` | The tooltip's detail lines; the other addons' status lines | `Tooltip.lua`, `OthersPanel.lua` |
| Mid grey | `#999999` | `0.6, 0.6, 0.6` | "Right-click to dismiss" on a map pin | `GREY`, `MapPins.lua` |
| Dark grey | `#888888` | `\|cff888888` | "via Revenge Book"; "Revenge debug:" in chat | `Tooltip.lua`, `Core.lua` |
| Bright red | `#ff4545` | `1, 0.271, 0.271` | Dishonorable kills: the skull and crossbones, except on the map, and the words | `ns.Colors.dishonorable`, `Core.lua` |
| Gold | `#ffc84a` | `1, 0.784, 0.290` | The crossed swords | `ICONS`, `Popup.lua` |
| Dark gold | `#d6a23e` | `0.839, 0.635, 0.243` | The border of a revenge popup | `LOOKS`, `Popup.lua` |
| Cream | `#ffe9b8` | `1, 0.914, 0.722` | The title of a revenge popup | `LOOKS`, `Popup.lua` |
| Pale coral | `#ffc4b3` | `1, 0.769, 0.702` | The title of a kill's popup | `LOOKS`, `Popup.lua` |
| Green | `#8ce68c` | `0.55, 0.9, 0.55` | The list's message when adding or removing worked | `OK_R, OK_G, OK_B`, `ListPanel.lua` |
| Red | `#ff7366` | `1, 0.45, 0.4` | The list's message when it didn't | `BAD_R, BAD_G, BAD_B`, `ListPanel.lua` |
| Link yellow | `#ffff00` | `\|cffffff00` | [Show on map] | `MapLink.lua` |

Coral is set in four places. They all come out as the same `#ff8c6e`, so a change to it has to be
made in each.

| Background | Value | Set in |
|---|---|---|
| Popup: killer nearby | `0.05, 0.05, 0.06` (`#0d0d0f`) at 78% | `LOOKS`, `Popup.lua` |
| Popup: friend or guildmate killed | `0.227, 0.063, 0.047` (`#3a100c`) at 90% | `LOOKS`, `Popup.lua` |
| Popup: someone got revenge | `0.149, 0.106, 0.031` (`#261b08`) at 90% | `LOOKS`, `Popup.lua` |
| Behind the settings list | black at 25% | `ListPanel.lua` |
| Line under each row | white at 6%, 1 high | `ListPanel.lua` |

Only a map pin's colour says whether someone is a friend or a guildmate. Nothing is written after
the name (DEC-037).

### The game's

**Class colours** are for players' names, everywhere Revenge prints one. Revenge asks for the colour
each time: an addon's `CUSTOM_CLASS_COLORS` first, then the game's own (`Identity.ClassColorCode`).
"You" and "you" aren't names and stay in the line's colour. So does a name whose class isn't known.

**Level colours** are for whoever was killed, and show how far above or below their killer they were.
Revenge asks the game's `GetRelativeDifficultyColor`, from the highest-level killer's level about
the victim's (`Identity.VictimText`). In a revenge alert that's the enemy's level, from the level of
whoever got revenge (`Identity.SeenText`):

| Victim's level, against the killer's | Colour |
|---|---|
| 5 or more above | Red `#ff1a1a` |
| 3 or 4 above | Orange `#ff8040` |
| From 2 above to 4 below | Yellow `#ffd100` |
| Further below, within your own range for green | Green `#40bf40` |
| Below that | Grey `#808080` |

If either level is unknown, the victim's level is in the line's own colour. So is every killer's, and that
of whoever got revenge.

## The skull

Revenge's skull is `RevengeTracker/Media/Skull.tga`: 64×64, white, with near-black eyes and a thin
dark outline, so it can be tinted any colour. `tools/make_skull.py` draws it from the mock-up's
outline; change the script and run it again rather than editing the image.

| Where | Size | Colour | Set in |
|---|---|---|---|
| Nameplate | 16×16, 2 left of the plate, centred on its height | Coral, whoever was killed | `Nameplates.lua` |
| Popup | 24×24 | Coral | `Popup.lua` |
| World map | 20×20 at 0.8 of its size, the same at any zoom | Whose death it was: coral, blue or pale yellow. No disc or ring behind it | `Templates.xml`, `MapPins.lua` |

### The skull and crossbones

A dishonorable kill, by someone 10 or more levels above their victim (#51, DEC-041), has its own mark:
`Media/Crossbones.tga`, the same skull over two crossed bones, made the same way by the same script. It
takes the skull's place, and is drawn 20/16 as large around the same centre, so the skull in it stays
the same size (`SCALE`, `Dishonor.lua`).

| Where | Size | Colour | When |
|---|---|---|---|
| Nameplate | 20×20 | Bright red | The player has at least one recent dishonorable kill |
| Popup | 30×30 | Bright red | Nearby: as on the nameplate. Killed: that kill was dishonorable |
| World map | 25×25 at 0.8 of its size | Whose death it was, as the skull | That kill was dishonorable |
| In a line of text, before a name or a kill | As high as the text | Bright red | See [Counts](#counts-wanted-and-times) |

With "Mark dishonorable kills" off, none of this shows, and the usual skull is used.

### The crossed swords

Someone got revenge (#49, DEC-042): `Media/Swords.tga`, two crossed swords in the same style, made the same
way by the same script. They show in that alert's popup only, 24×24 and gold, in the skull's place.

### In tooltips

**The tooltip uses the game's skull for its own lines**: the raid-target icon (`UI-RaidTargetingIcon_8`), as
high as the text and in its own colours (`SKULL`, `Tooltip.lua`).

## Text

### Fonts

Revenge sets no font or text size of its own. It names the game's styles, so it follows whatever the
game or a font addon does with them. The sizes are the game's.

| Style | The game's size and colour | Revenge uses it for |
|---|---|---|
| `GameFontHighlightLarge` | 16, white | The list's title |
| `GameFontNormal` | 12, gold | The popup's title (coloured by its [look](#popup)); "Add by name"; a name in the list (made coral or class colour) |
| `GameFontHighlight` | 12, white | What a player did, in the list |
| `GameFontHighlightSmall` | 10, white | The popup's second line; the list's message (made green or red) and times; the status lines (made light grey) |
| `GameFontDisable` | 12, grey | The list when it's empty |
| `GameFontDisableSmall` | 10, grey | Level and class under a name in the list |

Tooltip and menu lines have the game's tooltip and menu fonts, and chat lines have the player's own.

### Names and levels

| What | Written | Where |
|---|---|---|
| A killer, or anyone by full name | `Gorvak Ashmane (41)`, the level in the line's colour | Alerts, map pin |
| A death's victim | `Mira Thornwood (34)`, the level in its level colour | Alerts, the tooltip's details, map pin |
| You, as a victim | `You (40)`, the level in its level colour | The tooltip's details, map pin |
| Whoever got revenge | `Tavish Brightforge (47)`, the level in the line's colour; `You`, with no level | Revenge alert |
| The enemy they killed | `Gorvak Ashmane (41)`, the level in its level colour | Revenge alert |
| A killer whose level the game hid ("??", 10 or more above you) | `Vexx Bladewind (??)` | Alerts, map pin |
| A killer, in a dishonorable kill | The red crossbones, then the name: `☠ Vexx Bladewind (??)` | Alerts, map pin |
| Level not known | The name alone, never a guess | Everywhere |
| In a count or "Wanted by" | First name only, no level: `Mira` | Tooltip, alerts, list |
| In the settings list | `Gorvak Ashmane`, with `Level 41 Rogue` under it; `Level 41` or `Rogue` when only that is known; `Level ?? Rogue` when they were only ever a "??"; `Not seen yet` when nothing is. The red crossbones come before the name of anyone with a dishonorable kill | List |

With a kill, a level is the one they had when it happened (DEC-037).

### Counts, "Wanted" and times

| What | Written | Rule |
|---|---|---|
| Recent kills | `(5) You, Mira, Tavish, +1 more` | The number counts kills, the names are the people killed. You first, then newest first, up to 3 names |
| Who an enemy has killed | `Gorvak has killed you, Mira, Tavish, +1 more` | Revenge alert. First names. The same order and limit, with no number |
| Added by name | `Wanted by you, Mira` | Who added them. The same order and limit |
| Dishonorable kills | `(3) You, Mira, Tavish · 2 dishonorable`, the last part in bright red | Alerts and the list. Left out when there are none |
| | `2 dishonorable kills`, `1 dishonorable kill` | The tooltip's own line, in bright red after the red crossbones |
| One dishonorable kill | `Dishonorable kill`, in bright red | After the place in an alert; its own line on a map pin |
| Both kills and "Wanted" | `(1) Tavish · Wanted by you` | One line in alerts and the list; separate lines in the tooltip |
| Several killers | `Ruskar Redtusk (44), Gorvak Ashmane (41)` | Up to 3, then `, +2 more` |
| A kill in the tooltip's details | `You (40) · Hillsbrad Foothills · 2h ago` | Newest first, up to 5, then `+2 more` on its own line. If any was dishonorable, those start with the red crossbones and the others with a blank as wide |
| Known only from another addon | `…4d ago  via Revenge Book` | Two spaces, then dark grey |
| Times | `5m ago`, `2h ago`, `3d ago` | Rounded down, and never less than `1m ago` |
| Lengths of time | `1 day`, `7 days` | Settings |
| Place not known | `Unknown zone` in the tooltip; left out of alerts | |

Commas separate people, and ` · ` separates different kinds of thing. All the words are in
`Locales/enUS.lua`.

## Parts

### Tooltip

Revenge adds lines to the end of the game's own player tooltip (`Tooltip.lua`):

1. The game's skull and the recent kills, in coral.
2. If any of them were dishonorable, the red crossbones and how many, in bright red.
3. With the details key held (Shift, unless changed), one light grey line per kill.
4. The game's skull and "Wanted by …", in coral.

1 to 3 and 4 can each be there without the other.

### Popup

`Popup.lua`. Silent, and the only window Revenge draws for itself.

| | |
|---|---|
| Size | 380×46, with square corners. The border, where there is one, is 2 thick and inside that |
| Place | Centred, the first one 150 below the top of the screen, 6 between them |
| How many | 3. A fourth takes the place of the oldest |
| Time | 4 seconds, then fades over 0.8. A click fades it over 0.15 |
| Inside | Skull, crossbones or crossed swords centred 22 from the left. Text 44 from the left and 10 from the right edge, 3 between its two lines. Each is one line, cut short if it's too long |

What a popup tells of decides its look (#63, DEC-043):

| Alert | Background | Border | First line | Icon |
|---|---|---|---|---|
| Killer nearby | Near-black | None | Coral | Coral skull, or the red crossbones |
| Friend or guildmate killed | Dark red | Coral | Pale coral | Coral skull, or the red crossbones |
| Someone got revenge | Dark bronze | Dark gold | Cream | Gold crossed swords |

Names and levels keep their own colours on all three. Revenge's first line is cream because a gold one would
blend with a rogue's yellow name.

| Alert | First line | Second line, in white |
|---|---|---|
| Killer nearby | `Gorvak Ashmane (41) is nearby` | The count, how many were dishonorable, "Wanted by …", or what there is of them |
| Friend or guildmate killed | `Mira Thornwood (34) was killed by Velka Duskmantle (40)` | The zone; `Duskwood · Dishonorable kill` if it was |
| Someone got revenge | `Tavish Brightforge (47) got revenge on Gorvak Ashmane (41)!`, or `You got revenge on …` | `Gorvak has killed you, Mira, Tavish, +1 more` |

### Chat

"Revenge" is coral. The rest is in the chat window's own colour, apart from names, victims' levels and
the link (`ns.Print` in `Core.lua`, `Alerts.lua`).

| Alert | Line | Sound |
|---|---|---|
| Killer nearby | `Revenge: Gorvak Ashmane (41) is nearby: (5) You, Mira, Tavish, +1 more.` | The game's map ping (`MAP_PING`) |
| Friend or guildmate killed | `Revenge: Mira Thornwood (34) was killed by Velka Duskmantle (40) in Duskwood. [Show on map]` | None |
| Your own death | `Revenge: You were killed by Gorvak Ashmane (41), Shazra Vex (39) in Hillsbrad Foothills. [Show on map]` | None, and no popup |
| Someone got revenge | `Revenge: Tavish Brightforge (47) got revenge on Gorvak Ashmane (41)! Gorvak has killed you, Mira, Tavish, +1 more.` | None |

A dishonorable kill's line says `Dishonorable kill.` in bright red after the place, before the link:
`Revenge: Mira Thornwood (34) was killed by ☠ Vexx Bladewind (??) in Duskwood. Dishonorable kill. [Show on map]`.

A revenge alert has no place and no link. On the others, the link is there only when the place is
known and the game can put a map pin on it (DEC-035). With
TomTom, a click also adds a waypoint called `Where Mira Thornwood died`. A test kill's alert ends in
` (test)`. Answers to `/revenge` commands start with the same coral "Revenge".

### Map pin

The skull, or the crossbones for a dishonorable kill, in the colour of whose death it was. At most 100
show at once (`MapPins.lua`).

- **Hover:** the game's tooltip, with four or five lines.
  1. The victim and their level. Without a class, the name is in the pin's colour.
  2. `Killed by Velka Duskmantle (40)`, in white.
  3. `Mage · 1d ago`, in white. With several killers, or one whose class isn't known, only the time.
  4. `Dishonorable kill`, in bright red, only if it was.
  5. `Right-click to dismiss`, in mid grey.
- **Right-click:** the game's own menu (`MenuUtil`), with the victim as its title, then
  `Dismiss kill` and `Cancel`.

### Settings page

A page in the game's own Options, under AddOns. The sections, in order: Kills, Sharing, Alerts,
Recent killers, Other addons, Troubleshooting. All but two of its parts are the game's controls,
which Revenge doesn't size or colour (`Settings.lua`):

| Part | The game's control |
|---|---|
| Section titles | `CreateSettingsListSectionHeaderInitializer` |
| On/off options | `Settings.CreateCheckbox` |
| "Show kills for" | `Settings.CreateSlider`, 1 to 30, with the value at its right |
| "Tooltip details while holding" | `Settings.CreateDropdown` |

Every option has a tooltip that says what it does. To begin with, kills show for 7 days,
Shift shows the details, and everything is on except "Keep a diagnostic log".

**The list of recent killers** (`ListPanel.lua`) is Revenge's own layout, 600×328, built from the game's
controls. Its text starts 37 from the left, in line with the labels of the game's options.

| Part | Look |
|---|---|
| Title | `Recent killers (5)`, 7 from the left |
| Add by name | Label; a 220×22 box (`InputBoxInstructionsTemplate`) 16 after it, with `First Last` in it while empty; an 80×22 button (`UIPanelButtonTemplate`) 8 after that |
| Message | 10 under the label: `Ruskar Redtusk is now wanted by you.`, in green or red |
| Rows | 86 from the top, 38 high, 6 in view, then it scrolls (`WowScrollBoxList`, `MinimalScrollBar`). Newest first |
| In a row | Name and level at 6, 172 wide; what they did at 186, up to two lines; the time, 56 wide, to the right; an 80×22 `Remove` button 4 from the right |
| When empty | `No recent killers. Kills older than 7 days drop off by themselves.` |

**The other addons' status lines** (`OthersPanel.lua`) are 600×76: four lines of 16, 37 from the left,
such as `Revenge Book: listening · 3 this session` and `Kill on Sight: not loaded`.

## Not checked in game

- How much of a revenge alert's title fits in the popup, in the game's own font. In the mock-up's, two long
  names cut off the enemy's level. Chat has the whole line.
- The popup's three looks, and whether their 2-thick border is even on every side at every UI scale.
- The game's own sizes and colours here (fonts, level colours) come from its interface source, not
  from a running game.
- Going by that source, the settings page gives an option's label one line and about 200 of width. A
  long label such as "Show alerts as a small popup (silent, fades quickly)" may be cut short. The
  mock-up shows labels in full.

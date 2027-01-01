# Revenge changelog

## Unreleased

- You can now tell alert popups apart at a glance. When someone gets revenge, the popup is gold, with a gold
  border and gold crossed swords. When a friend or guildmate is killed, it's dark red with a coral border. A
  killer nearby looks the same as before. The lines in chat haven't changed.

## v0.8.0

- When you, a friend or a guildmate kills an enemy who recently killed one of you, everyone running
  Revenge hears about it: "Tavish Brightforge (47) got revenge on Gorvak Ashmane (41)! Gorvak has killed
  you, Mira, Tavish, +1 more." It's a chat line and a silent popup with crossed swords. The killing blow
  gets the credit, in the open world only, once per enemy until they kill one of you again. Others see it
  once they have this version too.
- New option: "When someone gets revenge on a recent killer", on by default.
- The sharing options have shorter names, such as "Share with my guild", and their tooltips list what is
  shared. Your revenge goes to the same people as your deaths, so switching one off stops both.
- What you share during a fight is sent as soon as you leave combat. Before, it could take another 30
  seconds.
- Falling to your death, or dying to a monster, long after a fight no longer counts as a kill by
  the enemy players from that fight. Their hits stop counting once you leave combat. For as long as
  you stay in combat, everyone who hit you still counts, so being chased off a cliff does too.
- One death no longer counts as two when you move to another map soon after dying. Before, it could be
  stored a second time where you ended up, so tooltips showed too many kills and your guild and
  friends were sent it twice. Second copies already stored aren't removed.
- When enemy players kill you, chat says so in one line that names them all, with a **[Show on map]**
  link: "You were killed by Gorvak Ashmane (45), Darrok Vane (45) in Riverglades." There's no popup or
  sound for it, and "Show alerts in chat" switches it off with the other chat lines.
- Dying to two players no longer sets off an "is nearby" alert for each of them, which read as two
  separate kills. The players who just killed you don't alert until you're alive again. Then each one
  does when they come into view, or at once if their nameplate is already up, still at most once every
  5 minutes per player.
- Killing a player 10 or more levels below you is a **dishonorable kill**, and now it shows. Whoever did
  it gets a red skull and crossbones in place of the usual skull: beside their nameplate, in alerts and
  in the settings list. Their tooltip counts those kills, and holding Shift marks which ones they were.
  On the map, such a kill is a skull and crossbones too, in the usual colours. Each killer is judged by
  their own level, so someone near the victim's level who helped isn't marked.
- An enemy whose level the game shows as "??" is at least 10 levels above you, so being killed by one
  counts. They now show as "(??)" after their name instead of with no level.
- Guildmates and friends see the same marks for your deaths as you do, once they have this version too.
  Older versions still receive your deaths as before. Deaths recorded before this version aren't marked.
- New option: "Mark dishonorable kills", on by default.

## v0.7.0

- Player names show in their class colours: in alerts, tooltips, on the map and in the settings
  list.
- Levels show after names, as they were at the kill: "Mira Thornwood (32) was killed by Gorvak
  Ashmane (60)". The victim's level is in the game's level colour as their killer saw it, so a grey
  level means the killer was far above them. Your own deaths now record the level you died at, and
  a killer's level is the one they had then. A level Revenge can't know, such as a hidden "??"
  level or a friend's death that only arrives later, shows nothing rather than a guess.
- Names no longer end in "(guild)" or "(friend)". The map skull's colour still tells them apart.

## v0.6.2

- When a friend or guildmate is killed, the chat line ends with a **[Show on map]** link to where
  they died. Clicking it opens your world map there, puts your map pin on the spot and starts the
  arrow to it, the way the game's own map pin links do. That works in combat too, though there the
  arrow waits until the fight ends. With OpenMap's stitched map, the view moves to the spot, and with
  TomTom loaded, the spot becomes a TomTom waypoint too. A death with no known position, which some
  other addons' reports lack, gets no link.

## v0.6.1

- Opening the world map during combat no longer sets off "action blocked" errors from Revenge in
  error catchers such as Bugsy, two for every skull on the map. The skulls show and work as before.
- Dying again soon after, to the same player (resurrected and killed again within 2 minutes), now
  counts as a second death. Before, the two counted as one, so tooltips showed too few kills and the
  second death wasn't shared with your guild and friends.
- A long stay in a dungeon no longer loses your hello to your guild and friends, which asks them
  what you missed, or a death of yours waiting to be shared (say, killed at the entrance, then in
  as a ghost). They're sent once you're out. A death sent over 10 minutes late doesn't pop up a
  "killed" alert for them.

## v0.6.0

- `/revenge demo` shows off everything Revenge does, on your current target, with no guildmate or
  friend needed: their tooltip lists kills on you and on two made-up players, Mira and Tavish, and
  "Wanted by Mira"; their nameplate gets the skull; Mira's death alert pops up; and your map shows a
  skull near you for each death, in all three colours. It stays on your screen only and is never
  shared. `/revenge demo clear` removes it, and so does `/revenge test clear`.
- `/revenge test clear` now takes the skull off nameplates and the map at once, rather than at the
  next change.

## v0.5.1

- Revenge is on CurseForge too, as **Easy Revenge**; in game it's still "Revenge". Nothing
  else changes, and instawow still installs it from GitHub.

## v0.5.0

- A diagnostic log, off by default, for looking into a problem later. `/revenge log on` (or "Keep a
  diagnostic log" under Options › AddOns › Revenge › Troubleshooting) saves a short line for each of
  your deaths, what's shared and received, alerts, nameplate skulls, map pins, other addons' reports and
  any error Revenge catches. Nothing is shown in chat or sent to anyone, and it keeps the newest 2,000
  lines. `/revenge log off` stops it, `/revenge log clear` empties it, and `/revenge log` says how many
  lines it has.

## v0.4.0

- Data from other PvP addons counts too: deaths and wanted players that guildmates and friends
  share through **Revenge Book**, **Grudgekeeper** or **HeadHunter**, and the players on your own
  **Kill on Sight** list. Each death still counts once, however many addons reported it.
- It's optional and switched on by default: Options › AddOns › Revenge › Other addons has a
  switch for all of it, one per addon, and a line saying how each is doing. `/revenge others off`
  switches it off from chat. Switched off, what only other addons reported is hidden at once, and
  their support doesn't load at all after `/reload`.
- Other addons can't slow or break Revenge: their messages wait their turn in a small queue that
  runs a little each frame and never in combat, and an addon whose data stops making sense is
  paused for the session without a word.
- Holding Shift on a tooltip says "via Revenge Book" (or whichever) for a kill only another
  addon reported.
- The release now holds a second folder, `RevengeTracker_OtherAddons`, which instawow installs
  with it.

## v0.3.0

- Sharing with in-game friends and Battle.net friends who run Revenge, each with its own switch
  under Sharing. Battle.net friends count only on WoW: Forever and your own faction.
- A small skull beside the nameplate of a recent killer or a Wanted player. The nameplate itself
  is left alone, whether it's the game's or an addon's.
- Skulls on the world map where recent deaths happened: coral for you, blue for friends, yellow
  for guildmates. Hover for who and when; right-click to dismiss a kill everywhere.
- Alerts, both on by default: when a recent killer or a Wanted player comes into view (at most
  once every 5 minutes per player), and when a friend or guildmate is killed. They show as a
  small silent popup that fades by itself, and in chat with a short sound; each can be
  switched off.

## v0.2.0

- Guild sharing: your deaths and the players you mark Wanted reach guildmates who run Revenge,
  and theirs reach you. Their kills show on the killer's tooltip and in your list, and their
  marks read "Wanted by" their name.
- Catch-up: when you log in, guildmates send what you missed while you were offline.
- Options › AddOns › Revenge has a new "Sharing" section to turn off sending your own.
- `/revenge test share` sends a test kill to your guild, to try it out.

## v0.1.0

The first release, for World of Warcraft: Forever.

- When enemy players kill you in the open world, Revenge remembers them. Battlegrounds,
  arenas, dungeons, raids and duels don't count.
- Hovering one of them adds a line to their tooltip: 💀 and how many times they've killed
  you recently. Hold Shift to see when and where.
- Options › AddOns › Revenge sets how long kills are remembered (7 days by default) and
  which key shows the details. It also lists your recent killers: remove anyone you're done
  with, or add a player by name to mark them "Wanted by you". `/revenge add First Last`
  does the same from chat.
- Not in this release yet: sharing with guildmates and friends, nameplate skulls, alerts
  and map pins.

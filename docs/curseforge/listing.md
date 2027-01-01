# CurseForge listing

Revenge is on CurseForge as **Easy Revenge**, project ID **1836789**
(https://www.curseforge.com/wow/addons/easy-revenge), approved on 2026-11-28.
This is what the listing says, for editing it later in CurseForge's author dashboard.
The logo is [logo.png](logo.png), 400×400 as CurseForge asks, drawn by `tools/make_logo.py`.

## Name

**Easy Revenge**, slug `easy-revenge`. It says what the addon is meant to be: the easiest,
simplest, most automatic social revenge tracker. In game it's still called "Revenge", and its
folder is `RevengeTracker`.

"Revenge" and "Revenge Tracker" were both taken on CurseForge. CurseForge also rejects a name with
a version or the game's name in it. The name and slug can be changed later on the project's
**General** tab.

## Summary

> See who killed you, your friends and your guildmates right on their tooltip, tracked and shared automatically in WoW: Forever.

One sentence, as CurseForge prefers.

## Categories

PvP as the main category, with Map & Minimap and Tooltip as extras (up to four).

## License and distribution

- **License:** MIT License, matching [LICENSE](../../LICENSE).
- **Distribution:** allow distribution to 3rd party, so other addon managers can offer it too.

## Source

On the **Source** tab, the source code is on GitHub at https://github.com/weslo/revenge, and
automatic packaging is off (see [Later releases](#later-releases)). The description sends reports to
https://github.com/weslo/revenge/issues. Comments on CurseForge are off.

## The first file

CurseForge reviews a new project only once it has a file, so the first one, `v0.5.0-forever`, was
uploaded by hand on the project's **Files** tab, from the v0.5.0 release's zip:
- **Game version:** WoW Forever, 1.60.1.
- **Release type:** Release.
- **Changelog:** v0.5.0's section of [CHANGELOG.md](../../CHANGELOG.md).

A moderator approved the project and that file on 2026-11-28. Every file after it comes from CI.

## Later releases

Each pushed version tag uploads to CurseForge from CI, after the GitHub release
(`.github/workflows/build.yml`); `v0.5.1` was the first, on 2026-11-28. The packager reads the
project from `## X-Curse-Project-ID` in `RevengeTracker/RevengeTracker.toc`, and names the file like
the GitHub zip (for example `v0.5.1-forever`), for WoW Forever 1.60.1 (from the TOC's interface,
16001). Each new file is Under Review on the **Files** tab until a moderator approves it; only then
does it show on the project page and in the CurseForge app.

The upload needs a CurseForge API token, created at https://authors.curseforge.com/#/settings/api-tokens
and stored as the repository secret `CF_API_TOKEN`; without it, the upload is skipped. To replace it,
copy the new token and run this in PowerShell, which reads it from the clipboard without showing it:

    gh secret set CF_API_TOKEN --repo weslo/revenge --body (Get-Clipboard)

Pasting into `gh secret set`'s hidden prompt once stored an empty value. If the token stops working,
the CurseForge step fails, but the GitHub release is already out by then.

Don't also turn on CurseForge's automatic packaging (the **Source** tab) or its packaging webhook, or
each release would be uploaded twice.

## Gallery

Screenshots for the project's **Images** tab, one per feature, all staged by one player with
`/revenge demo`, which is newer than v0.5.1. Target a player, ideally an enemy since that
looks most real, and type `/revenge demo`. It stages everything below on them, on your screen only,
and shares nothing. In game, Print Screen saves to `_forever_\Screenshots`; crop each one to the
part that matters. `/revenge demo clear` removes it all afterwards.

1. **Tooltip:** hover the player: "☠ (3) You, Mira, Tavish", their kills on you and on the demo's
   two made-up players, and a red line below it that counts the dishonorable ones. Mira's always is, as
   she's 12 levels below your target. Yours is too if they're 10 or more above you, or "??".
2. **Details:** the same tooltip with **Shift** held: who, where and how long ago, with the red skull
   and crossbones on the dishonorable ones.
3. **Wanted:** the line below it, "Wanted by Mira", a mark by the demo's made-up guildmate.
4. **Killer nearby:** clear your target, then target the player again: the popup and its chat line.
   It shows at most once every 5 minutes per player, and the popup fades after about 4 seconds.
5. **Friend killed:** the popup a second after `/revenge demo`, "Mira Thornwood (29) was killed
   by …" with the zone and "Dishonorable kill" below. Her level is 12 below your target's, in the game's
   grey or green. Type `/revenge demo` again for another go.
6. **Got revenge:** the popup about 6 seconds after `/revenge demo`, once Mira's has faded: crossed swords
   and "Tavish Reed … got revenge on …!", with who your target has killed below.
7. **Nameplate:** the red skull and crossbones beside the player's nameplate. For the usual skull,
   switch off "Mark dishonorable kills".
8. **World map:** open the map of the zone you're in: three skulls near you, coral for yours,
   yellow for a guildmate's (Mira's, with crossbones) and blue for a friend's. Hover one for who and when.
9. **Settings:** Options › AddOns › Revenge, with the player in the list of recent killers.

## Description

Paste the text below in the description's Markdown mode. Each paragraph and list item is one
line, because CurseForge's Markdown shows every line break. Keep every list tight: no blank line
inside a list and no paragraph under an item. A single loose item makes CurseForge wrap every
item of that list in a paragraph, which drops each item's text below its bullet.

---

**Easy Revenge** remembers who killed you in world PvP and shares it with your guild and friends. There's nothing to set up. In game it's called **Revenge**.

### ⚔️ What it does

- 💀 **Tooltips:** hover an enemy to see who they've killed lately. Hold **Shift** for where and when.
- 🤝 **Sharing:** guildmates and friends who run Revenge see your killers, and you see theirs.
- 🎯 **Wanted:** mark a player with `/revenge add First Last`. Your guild and friends see it on their tooltip.
- 🔔 **Alerts:** a quiet popup when a killer or Wanted player shows up, when a friend gets killed, or when one of you gets revenge.
- 🗺️ **Map:** skulls where you and your friends died.
- ☠️ **Nameplates:** a small skull next to recent killers, or a red skull and crossbones if they've killed someone 10 or more levels below them.
- 🧩 **Other addons:** also reads Revenge Book, Grudgekeeper, HeadHunter and Kill on Sight.

Only open-world deaths count, not dungeons, raids or battlegrounds.

### 🔒 What it shares

Only your own deaths, the players you mark Wanted and the killers you take revenge on, and only with your guild and friends. You can turn each kind of sharing off.

### ⚙️ Settings

**Options › AddOns › Revenge**, or type `/revenge`.

### 🧪 Early days

A small group is testing it. To see it work, target a player and type `/revenge test` (`/revenge test clear` removes it). Report bugs on [GitHub](https://github.com/weslo/revenge/issues).

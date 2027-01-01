# Revenge's sharing protocol (prefix `RVNG1`)

Written for S05 (#4), guild sharing and catch-up, and extended for S06 (#5), in-game friends and
Battle.net friends, which use the same messages on other channels.

## Rules

- **Everyone sends only their own data:** their own deaths, the Wanted marks they added, the
  withdrawals of those marks, and the recent killers they killed. A message whose subject isn't
  its sender is dropped, so
  nothing travels second-hand. This is the trust rule of the plan (DEC-008, OTHER-ADDONS.md);
  Revenge Book's sync follows the same rule.
- **Three channels, each with its own switch:**
  - the guild channel: the game delivers it only from current guildmates, and a guild is one
    faction, so a guildmate's killers are hostile to you too;
  - whispers to in-game friends, by the name the friend list gives. A whisper counts only from
    a current friend;
  - Battle.net game data to Battle.net friends playing WoW: Forever on your own faction. Data
    counts only from such an account.
  A guildmate who's also a friend is reached through the guild only.
- **The sender must match the name in the message.** The game names a sender as "Name",
  "Name-Realm", "Name-Surname" or "Name Surname" (seen by Revenge Book on Forever). The first
  name must match; a surname, when the game gives one, must match too.
- **Everything received goes through the merge,** like your own data. Repeats change nothing,
  removed killers and dismissed kills stay removed, and a withdrawal beats any older copy of
  its mark.
- **Limits:** 255 bytes per message; at most 80 records per guildmate per 10 minutes, 400 in
  all; at most 50 Wanted marks stored per adder; kill times no more than 30 days old or 5
  minutes in the future. Anything malformed is dropped without a word (with `/revenge debug`,
  a debug line says why).
- **A channel's switch off:** nothing of yours goes there, and hellos from there aren't
  answered. You still say hello and receive.

## Messages

One addon message each, fields separated by TAB. Every message starts with the sender's type,
full name and GUID (without `Player-`; empty if unknown).

| Type | Fields after type, name, GUID | Meaning |
|---|---|---|
| `H` | since, version | Hello after login: "send me your data newer than `since`" |
| `K` | id, at, map, x, y, flags, then per killer: name, GUID, class, level | You died just now |
| `R` | as `K` | The same death, in an answer to a hello |
| `M` | at, target, target GUID, class, level | You marked target Wanted at `at` |
| `X` | at, target | You withdrew that mark at `at` |
| `V` | at, target, target GUID, class, level, flags | You killed the target, an enemy who recently killed one of you, at `at` (#49) |

- `id` is the sender's own kill id (`k12`). A death with more killers than fit in one message
  goes as several `K` (or `R`) with the same id, and the receiver merges them into one kill.
- `at` and `since` are server time. `map` is the map ID; `x` and `y` are 0 to 1000 (tenths of a
  percent). Receivers name the zone from the map ID in their own language.
- `flags`: letters, in any order.
  - `t`: a test kill (`/revenge test share`), stored as a test kill and removed by
    `/revenge test clear`.
  - `d`: a dishonorable kill for every killer in this message: each was 10 or more levels above the
    sender (#51, DEC-041). `h`: for none of them, as far as the sender can tell. Every `K` and `R` has
    one of the two since the version after v0.7.0. With neither, the sender runs an older Revenge and
    didn't say.
  - The sender judges because only their game saw a killer's level as "??". Receivers take the answer as
    it is. For a live `K` with neither letter they go by the levels, if they know both; for an `R`
    they don't, since a level they know may not be the one at the kill.
  - Killers judged differently go in two messages with the same id, the first killer's group first.
  - v0.2.0 to v0.7.0 accept up to four letters and ignore all but `t`, so they still take these
    messages in and merge the two into one kill.
- `flags` in a `V`: `u` when the sender's game showed the target's level as "??". Unknown letters are
  ignored.
- `class` is the class file name (`ROGUE`); `level` is 1 to 100. Empty fields mean unknown.
- An incompatible change gets a new prefix (`RVNG2`). Within `RVNG1`, new fields only go at the
  end, and unknown types are dropped.

## Revenge

- You send a `V` when you (or your pet) land the killing blow on an enemy player in the open world and
  your own Revenge knows of a recent kill by them on you, a friend or a guildmate. Once per enemy, until
  they kill one of you again. Nobody sends one for someone else's killing blow.
- Whether it's revenge for the receiver too is theirs to judge, from the kills they know: with no recent
  kill by that enemy, nothing shows. It shows once per sender and enemy, until that enemy's next kill.
- The message says nothing of the sender's level. As for a death, receivers ask the game.
- It's news, so it isn't stored, isn't in catch-up answers, and is ignored once it's 15 minutes old.
- v0.7.0 and older drop it as an unknown type, without an error.

## Catch-up

1. Ten to fifteen seconds after login (or after joining a guild), you send `H` with `since`: the
   time you were last online, less 10 minutes, but at least a day back and at most your expiry
   (7 days by default). With no record of your last time online, it's the whole expiry.
2. Each guildmate running Revenge, with sharing on, answers on the guild channel after 2 to 8
   seconds:
   - their own deaths since `since` (`R`, newest first, at most 20);
   - all their Wanted marks (`M`, newest first, at most 20);
   - their withdrawals from the last 30 days (`X`, at most 10).
3. Hellos that arrive while an answer waits are merged into it (the earliest `since` wins), and
   answers are at least 10 seconds apart. A guildmate's hello is answered at most every 5
   minutes.
4. Answers go to the whole guild, so anyone else who missed something gets it too; the merge
   ignores what they already have.

Data only meets when both people are online at once: a guildmate's death reaches you when you
and they are next online together.

## Friends

1. Revenge reads your friend list and Battle.net friends at login and whenever they change.
2. Each friend who's online gets a hello, 20 to 30 seconds after your login, or 25 to 40 seconds
   after they come online, so their addons have loaded. At most 30 hellos go out in 10 minutes;
   one held back tries again a minute later.
3. A friend who answers, or sends anything valid, is a *peer*: they run Revenge, and get your
   deaths, marks and withdrawals as they happen. A friend's hello gets a hello back, so both
   sides answer. A friend going offline stops being a peer until they're back.
4. Answers to a friend's hello go to that friend only.

## Sending

- One queue for everything. It sends up to 8 messages at once, then one a second. A message the
  game throttles waits 2, 4, 8 … seconds; after 5 tries, or 10 minutes in the queue, it's
  dropped.
- Nothing is sent in combat, in an instance, or while the game locks addon chat. The queue
  waits and tries again every 30 seconds, and as soon as you leave combat. For hellos
  and your own deaths, marks and withdrawals,
  that wait doesn't count toward the 10 minutes, so they go once it ends; answers to other
  players' hellos still lapse, and so does your revenge. A death of yours that's over 10 minutes
  old by then goes as an
  `R`, so it's taken in without the alert for a death just now.
- A hello that's dropped all the same counts as not said: the guild's goes again at the next
  guild update, a friend's in reply to theirs.
- Results the game won't fix by waiting (not in a guild, an invalid channel) drop the message.

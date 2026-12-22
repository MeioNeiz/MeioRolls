# Meio Rolls

Lost a drop to someone who needs on everything? Meio Rolls shows who needed, greeded or passed on every drop, and remembers them: a private record of each player's needs that warns you when they invite you, join or list in the group finder.

For WoW Forever. Does one job: who rolled what on your drops, remembered per player. The record stays private. Group luck callouts are optional and start off.

![Before: a Cruel Barb roll window and plain loot lines in chat; with Meio Rolls, who has
already chosen Need, Greed or Pass sits beside the window, and the Smelting Pants drop gets
one line saying Tankguy needed (rolled 87) and won, with everyone's
choice](docs/before-after.png)

## What it does

Reads the loot lines the game already prints, so it works for any group roll, with or
without others running it.

- Beside each roll window: who chose Need, Greed or Pass so far, and their number
- One line in chat when a drop is won: who won, how, and everyone's choice and roll
- Turn on group chat reports for unusually lucky or unlucky runs with
  `/rolls callout on`. Reports cover roll averages and wins in the current run.
- A repeat Need in the same group is tagged "(2nd need)"
- Drops won on Need by a class that can't equip them, while one that can also rolled, are
  marked by themselves ("really for a Warrior"), and
  leaving the dungeon shows a run card of them: "Sharp Axe went to Bob (Mage): really for a
  Warrior". Only you see it
- Live board (starts off): your roll window closes as soon as you choose, so a small board
  keeps the roll up with who chose what and who the group still waits for
- Need verdicts (start off): a Mage needing plate or a Warrior needing pants worse than his
  own gets "can't use plate" or "wears better", grey the first time, red once it is a habit

![The live board: Cael's second Need on mail shoulders, marked "can't use mail" in
red](docs/live-board.png)

- A record of everyone you grouped with: how often they needed with you, what they won,
  who removed you right after your summon, your thumbs up or down and a note
- It comes back when it matters: under their invite, when they join, on their tooltip and
  on their group finder listing

![Tankguy invites you; under the invite: needed 5 of 5 rolls with you, removed you 1 min
after your summon](docs/invite.png)

- `/rolls`: every group you rolled with, one run at a time, with each drop and who rolled
  what; `/notes`: everyone you met, with search and Recent, Noted, In group and Flagged lists
- Raid loot log (starts off): who got each Rare or better item, by roll or master loot, and
  after which boss. Copy the night as plain text. Turn it on with `/rolls raidlog on` or in
  Settings, then open it with `/rolls raid`. It reads your own loot chat: loot too far away
  for you to see is missing, and an item traded on stays with whoever got it first

![The raid loot log for Molten Core: Pants of Prophecy, Felheart Pants and Legplates of Might
by master loot after Magmadar, a tome won on a Need of 64 after Lucifron, and the Copy window
with the night as plain text](docs/raid-log.png)

- Check your Need (starts off): on your own roll window, "You can't use plate - a Warrior
  here can" or "You wear item level 30 there", before you click
- More warnings (start off): their record at the top of the right-click menu, above Invite,
  and a mark on their whispers
- Shift-drag any roll window to move them all; they stay where you put them

Settings: Esc > Options > AddOns > MeioRolls, or `/rolls settings`. Each part turns off on its own. New extras start off.

- `/rolls`: the history window
- `/rolls stats`, `/rolls share`: your roll luck in chat, or this group's to the group
- `/rolls card`: this group's run card, the drops that went to the wrong class
- `/rolls raid`, `/rolls clearraids`: this character's raid loot, and emptying it
- `/rolls beside|live|chat|move|really|selfcheck|callout|raidlog on|off`: each roll part on or off
- `/rolls reset`: roll windows and the live board back where they start
- `/rolls clear`, `/rolls clearstats`: empty the history, start your luck from zero
- `/notes`: players you met and your notes
- `/notes add <name>`, `/notes up <name>`, `/notes down <name>`: a note, thumbs up or down
  (no name: your target)
- `/notes tooltip|join|invite|rolls|kicks|met|events|doors on|off`: each record part on or off
- `/notes reset`: the players window back in the middle

## Install

Use your addon manager (CurseForge, Wago), or unzip a GitHub release into
`World of Warcraft\_forever_\Interface\AddOns` and restart WoW fully.

## Feedback

Bugs, ideas or just a thumbs up: leave a comment on the CurseForge or Wago page you got it from. [GitHub issues](https://github.com/MeioNeiz/MeioRolls/issues) are welcome too.

## More Meio addons

[Meio Trainer Compare](https://www.curseforge.com/wow/addons/trainercompare) | [Meio Pets](https://addons.wago.io/addons/meiopets) | [Meio Next Stop](https://www.curseforge.com/wow/addons/leavebutton) | [Meio Auto Rank](https://www.curseforge.com/wow/addons/meio-autorank) | [Meio Meter Hover](https://www.curseforge.com/wow/addons/meterhover) | [Meio Map](https://addons.wago.io/addons/meiomap) | [Meio Alts](https://addons.wago.io/addons/meioalts) | [Meio DPS](https://addons.wago.io/addons/meiodps) | [Meio Nameplates](https://addons.wago.io/addons/meioplates) | [Meio Hub](https://addons.wago.io/addons/meiohub) | [Meio Stats](https://addons.wago.io/addons/meiostats) | [Meio Bags](https://addons.wago.io/addons/meiobags) | [Meio Fixes](https://addons.wago.io/addons/meiofixes) | [Meio Flight Times](https://addons.wago.io/addons/meioflighttimes) | [Meio Tooltips](https://addons.wago.io/addons/meiotooltipfold) | [Meio Autorun](https://addons.wago.io/addons/meioautorunturn) | [Meio Mail](https://addons.wago.io/addons/meiomail) | [Meio QoL](https://addons.wago.io/addons/meioqol) | [Meio TSM Browse](https://addons.wago.io/addons/tsmbrowse) | [Meio Shards](https://addons.wago.io/addons/meioshards) | [Meionomics](https://www.curseforge.com/wow/addons/meionomics) | [Meio Spike Check](https://addons.wago.io/addons/meiospikecheck) | [Meio BiS Extras](https://addons.wago.io/addons/meiobisextras) | [Meio Buff Thanks](https://addons.wago.io/addons/meiobuffthanks) | [Meio Flare Fixes](https://addons.wago.io/addons/meioflarefixes) | [Meio Flare Questie](https://addons.wago.io/addons/meioflarequestie) | [Meio Deaths](https://addons.wago.io/addons/meiodeaths) | [Meio Ding](https://addons.wago.io/addons/meioding) | [Meio Dungeons](https://addons.wago.io/addons/meiodungeons) | [Meio Errors](https://addons.wago.io/addons/meioerrors) | [Meio Escort](https://addons.wago.io/addons/meioescort) | [Meio Guild Race](https://addons.wago.io/addons/meioguildrace) | [Meio Quests](https://addons.wago.io/addons/meioquests) | [Meio Rares](https://addons.wago.io/addons/meiorares)

## Licence

[MIT](LICENSE)

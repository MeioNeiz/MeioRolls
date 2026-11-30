# Meio Rolls

Someone needed on your drop and the roll window has already closed? Meio Rolls shows who needed, greeded or passed, with their numbers, right beside the roll window and in a history of every group you rolled with.

For WoW Forever. Does one job: who rolled what on your group's drops.

![Before: a Cruel Barb roll window and plain loot lines in chat; with Meio Rolls, who has
already chosen Need, Greed or Pass sits beside the window, and the Smelting Pants drop gets
one line saying Tankguy needed (rolled 87) and won, with everyone's
choice](docs/before-after.png)

## What it does

Reads the loot lines the game already prints, so it works for any group roll, with or
without others running it.

- Beside each roll window: who chose Need, Greed or Pass so far, and their number
- Live board (starts off, `/rolls live on`): your roll window closes as soon as you choose,
  so a small board keeps each roll up with who chose what, their numbers, who the group
  still waits for, and who won
- A repeat Need in the same group is tagged "(2nd need)"; hover a name for how often they
  needed and won in this group and in all your groups

![The live board: a Cruel Barb roll with Tankguy's 2nd need, Brom's and your Greed, and
"Waiting for Cael"](docs/live-board.png)

- One line in chat when a drop is won: who won, how, and everyone's choice and roll
- `/rolls`: every group you rolled with, one run at a time, with each drop and who rolled
  what (hover a drop for the full list)
- Your roll luck: drops won against what fair dice would give, your average roll
- Share luck: one or two lines in party chat with who won more than their share, and the
  best roll

![The history window: a Stormwind group with two drops, who rolled what on each, your luck
underneath and the Share luck button](docs/history.png)

- Shift-drag any roll window to move them all; they stay where you put them

Each character keeps its own history and luck.

Settings: Esc > Options > AddOns > MeioRolls, or `/rolls settings`. New extras start off.

- `/rolls`: the history window
- `/rolls stats`: your roll luck in chat
- `/rolls share`: post this group's roll luck to the group's chat
- `/rolls beside on|off`, `/rolls live on|off`, `/rolls chat on|off`, `/rolls move on|off`:
  each part on or off
- `/rolls reset`: roll windows and the live board back where they start
- `/rolls clear`, `/rolls clearstats`: empty the history, start your luck from zero

## Install

Use your addon manager (CurseForge, Wago), or unzip a GitHub release into
`World of Warcraft\_forever_\Interface\AddOns` and restart WoW fully.

## Feedback

Bugs, ideas or just a thumbs up: leave a comment on the CurseForge or Wago page you got it from. [GitHub issues](https://github.com/MeioNeiz/MeioRolls/issues) are welcome too.

## More Meio addons

[Meio Trainer Compare](https://www.curseforge.com/wow/addons/trainercompare) | [Meio Pets](https://addons.wago.io/addons/meiopets) | [Meio Next Stop](https://www.curseforge.com/wow/addons/leavebutton) | [Meio Auto Rank](https://www.curseforge.com/wow/addons/meio-autorank) | [Meio Meter Hover](https://www.curseforge.com/wow/addons/meterhover) | [Meio Map](https://addons.wago.io/addons/meiomap) | [Meio Alts](https://addons.wago.io/addons/meioalts) | [Meio DPS](https://addons.wago.io/addons/meiodps) | [Meio Nameplates](https://addons.wago.io/addons/meioplates) | [Meio Hub](https://addons.wago.io/addons/meiohub) | [Meio Stats](https://addons.wago.io/addons/meiostats) | [Meio Bags](https://addons.wago.io/addons/meiobags) | [Meio Fixes](https://addons.wago.io/addons/meiofixes) | [Meio Flight Times](https://addons.wago.io/addons/meioflighttimes) | [Meio Tooltips](https://addons.wago.io/addons/meiotooltipfold) | [Meio Autorun](https://addons.wago.io/addons/meioautorunturn) | [Meio Mail](https://addons.wago.io/addons/meiomail) | [Meio QoL](https://addons.wago.io/addons/meioqol) | [Meio TSM Browse](https://addons.wago.io/addons/tsmbrowse) | [Meio Shards](https://addons.wago.io/addons/meioshards) | [Meionomics](https://www.curseforge.com/wow/addons/meionomics) | [Meio Spike Check](https://addons.wago.io/addons/meiospikecheck) | [Meio BiS Extras](https://addons.wago.io/addons/meiobisextras) | [Meio Buff Thanks](https://addons.wago.io/addons/meiobuffthanks) | [Meio Flare Fixes](https://addons.wago.io/addons/meioflarefixes) | [Meio Flare Questie](https://addons.wago.io/addons/meioflarequestie) | [Meio Deaths](https://addons.wago.io/addons/meiodeaths) | [Meio Ding](https://addons.wago.io/addons/meioding) | [Meio Dungeons](https://addons.wago.io/addons/meiodungeons) | [Meio Errors](https://addons.wago.io/addons/meioerrors) | [Meio Escort](https://addons.wago.io/addons/meioescort) | [Meio Guild Race](https://addons.wago.io/addons/meioguildrace) | [Meio Notes](https://addons.wago.io/addons/meionotes) | [Meio Quests](https://addons.wago.io/addons/meioquests) | [Meio Rares](https://addons.wago.io/addons/meiorares)

## Licence

[MIT](LICENSE)

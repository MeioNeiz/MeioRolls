# Meio Rolls

## 2.2.0

- Raid loot log, off at first (`/rolls raidlog on` or Settings): in raids, who got each Rare or
  better item, by roll or master loot, and after which boss. `/rolls raid` or the new button in
  the history shows it one raid at a time, Copy gives it as plain text, and a disconnect
  carries on the same raid. It reads your own loot chat, so an item you get no loot line for is
  missing, and an item traded on stays with whoever got it first
- Long roll lists fit the screen in a full raid: beside the roll window, on the live board and
  on hover, the top rolls, the winner and you are listed and the rest are counted. The list
  beside a roll window moves to the side with room, never over its buttons
- Ready for a change to the group finder in patch 1.60.2, which would have hidden your notes there

## 2.1.1

- Fairer "really for a Warrior" marks: only when the winner rolled Need and their class can't
  equip the item. Greed wins and guesses from an item's stats are no longer marked, and old
  marks in your history are judged again by the same rules
- Rogues can use one-handed axes and Druids can use polearms on Forever: Need verdicts no
  longer say they can't, and old notes that did no longer count against them
- The run card says when a drop has no recorded winner, instead of calling every drop fine

## 2.1.0

- Drops that went to the wrong class are marked by themselves: when the winner's class can't
  use the item (armour, weapon, class-only item) or has no use for its stats, while a class
  that can rolled for it, the chat line and the history say "really for a Warrior". Leaving
  the dungeon prints a run card with those drops ("Sharp Axe went to Bob (Mage): really for
  a Warrior"); `/rolls card` shows it again. Only you see it. Off with `/rolls really off`

## 2.0.0

- Meio Notes is now part of Meio Rolls: one private record of each player you group with
  (needs with you, wins, who removed you after your summon, thumbs and notes), under their
  invite, when they join, on their tooltip and in the group finder. Your notes move over by
  themselves; `/notes` still works, and Meio Notes turns itself off
- Need verdicts (off at first, `/notes events on`): "can't use plate" or "wears better"
  beside the roll window and on the live board, grey the first time, red once it is a habit
- Check your Need (off at first, `/rolls selfcheck on`): on your own roll window, when your
  class can't use the item (and who here can) or you already wear better
- More warnings (off at first, `/notes doors on`): a noted player's record at the top of
  their right-click menu, and a mark on their whispers
- Hovering a name beside the roll window or on the live board shows their whole record

## 1.1.0

- Live board, off at first (`/rolls live on` or Settings): once your roll window closes it
  keeps each roll up with who chose what, their numbers, who the group still waits for, and
  the winner for a few seconds; Shift-drag to move it
- A repeat Need in the same group is tagged "(2nd need)" beside the roll window, on the
  board and in the history; hover a name for their needs and wins
- MeioHub's launcher shows your last group's drops and wins
- Clients whose loot lines put the words in another order (and Korean): rolls are read
  again

## 1.0.0

- First release: who needed, greeded or passed beside each roll window, a chat line when a
  drop is won, a history of your groups' drops (`/rolls`), your roll luck, Share luck to
  party chat, and Shift-drag to move the roll windows

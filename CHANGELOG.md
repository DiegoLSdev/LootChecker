# Changelog

All LootChecker versions. The text of each version is used as the GitHub Release notes.

## [1.1.0] - 2026-11-30

- **English interface**, with a Spanish translation for esES/esMX clients (it used to be Spanish only). Code, comments and documentation are now in English.
- **Countdown bar**: after a roll ends, a thin bar under the item shows the time left before it is removed. It goes from green to red, and it pauses (and turns blue) while the mouse is over the window.
- The window now stays **45 s** after a roll ends by default (it was 20 s, too quick). Settings saved with the old 20 s default are moved to 45 s. *Hide after the roll ends* now goes up to 180 s.
- Closing the window with the X button drops the rolls that have already ended, so they do not come back with the next roll.
- Fixed: **WoW Forever surnames** made players show up twice ("Kirtas" and "Kirtas Wefent"). Both are now matched to the same player, and the full name is shown.
- Fixed: when everyone passed on an item, the chat message was read as if a player called "Everyone" had passed. The item is now marked *Everyone passed* and closed right away, instead of staying open for up to 5 minutes.

## [1.0.0] - 2026-11-21

First public release.

- Window that shows, for every item being rolled on, what each group member picked: **Need**, **Greed**, **Disenchant** or **Pass**, with the name in their class color.
- Role icons (tank / healer / DPS) when the player has a role assigned.
- Each player's roll number and a mark on the winner.
- List of players who have not picked yet (*waiting...*) and a `picked/total` counter.
- **Suspicious Need**: highlights in red anyone who rolls Need on armor that is not their class's type (e.g. a warrior on cloth). Takes into account that warriors/paladins wear mail and hunters/shamans leather until level 40. Optional warning in your own chat (only you see it).
- Reads the client's own loot texts, so it understands loot messages in any game language.
- Hover an item to see its tooltip; Shift + click to link it in chat.
- Options in **Esc → Options → AddOns → LootChecker**: scale, hide after the roll ends, items at once, lock position and more.
- `/lc test` simulation that works without a group.

# LootChecker

![LootChecker: see who rolled Need, Greed or Pass at a glance](media/banner@2x.png)

Addon for **WoW Forever** (1.60.1, Interface 16001) that shows, in a small window, what each group member rolled on every item — **Need**, **Greed**, **Disenchant** or **Pass** — with their class color, role, roll number and the winner.

The interface is in English, with a Spanish translation for esES/esMX clients. Loot messages are read in any client language.

## Features

- For every item being rolled on, lists all group members with what they picked, sorted: Need → Greed → Disenchant → Pass → *waiting...*
- Names in **class color** with a **role icon** (tank / healer / DPS) when the player has a role assigned.
- Each player's **roll number** and a crown on the **winner**. The header shows `picked/total`, *Won by X* or *Everyone passed*.
- Full character names, including the **WoW Forever surname** (the roster and the loot messages are matched to the same player).
- **Suspicious Need**: the row turns red with a warning icon when someone rolls Need on armor that is not their class's type (a warrior on cloth, a hunter on leather…). Warriors and paladins wear mail, and hunters and shamans leather, until level 40. Optionally also printed in your chat (only you see it; nothing is sent to anyone).
- Hover an item to see its tooltip; **Shift + click** to link it in chat.
- The window appears when a roll starts. After each roll ends, a **countdown bar** under the item shows how long until it is removed (45 s by default). The countdown **pauses while the mouse is over the window**. The window can be dragged.

## Download and install

1. Download `LootChecker-vX.Y.Z.zip` from the [Releases](../../releases/latest) page.
2. Close WoW Forever.
3. Unzip it into `_forever_\Interface\AddOns\`. It must look like this:

   ```
   _forever_\Interface\AddOns\LootChecker\LootChecker.toc
   _forever_\Interface\AddOns\LootChecker\Core.lua
   ...
   ```

   > ⚠️ Do not use the green **Code → Download ZIP** button: that zip creates a `LootChecker-main` folder the game does not recognize. Always use the zip from *Releases*.

4. Start the game. On the character screen open **AddOns** and check that LootChecker is enabled.
5. Type `/lc test` to watch a simulation (no group needed).

If the game marks the addon as *out of date*, enable **Load out of date AddOns** in the AddOns list.

## Commands

| Command | Description |
|---|---|
| `/lc` | Opens the options |
| `/lc test` | Simulation with two items and a made-up group (no group needed) |
| `/lc show` \| `hide` | Shows or hides the window |
| `/lc clear` | Clears the rolls shown |
| `/lc reset` | Moves the window back to its default position |
| `/lootchecker` | Same as `/lc` |

## Options

In **Esc → Options → AddOns → LootChecker** (or with `/lc`):

- *Show the window when a roll starts*
- *Lock position*
- *Role icons*, *Show the roll number*, *Show players who have not picked yet*
- *Flag suspicious Need rolls* and *Also warn me in chat*
- *Scale* (0.6–1.6), *Hide after the roll ends* (0 = never, up to 180 s), *Items at once* (1–8)
- *Test (simulation)*, *Reset position* and *Clear* buttons

Options are saved between sessions (`LootCheckerDB`).

## Notes

- Made for WoW Forever 1.60.1 (Interface 16001).
- Loot messages are recognized using the client's own texts, so it works with the game in English, Spanish or any other language.
- If the `.toc` changes, close the game completely and start it again; `/reload` does not read a new `.toc`. For changes to `.lua` files only, `/reload` is usually enough.
- Something not showing right? Open an [issue](../../issues) with a screenshot of the window and of the loot chat.

## Development

Tests run outside the game with Lua 5.1 (the version WoW uses):

```
lua5.1 tests/run.lua
```

GitHub Actions runs them on every push.

## Feedback and contributing

LootChecker is still young, and feedback from players helps a lot:

- 🐞 **Found a bug?** Open a [bug report](../../issues/new?template=bug_report.yml) and include a screenshot of the window and of the loot chat.
- 💡 **Have an idea?** Open a [feature request](../../issues/new?template=feature_request.yml).
- 🌍 **Play in another language?** Help [translate it](../../issues/new?template=translation.yml), no coding needed.
- 🔔 **Want to test new versions?** Click **Watch → Custom → Releases**.

Want to write code? Read [CONTRIBUTING.md](CONTRIBUTING.md). Issues in English or Spanish are welcome.

## Releasing a version (maintenance)

1. Update `## Version:` in `LootChecker.toc` and add the version's section to `CHANGELOG.md`.
2. Create and push a tag with the same number: `git tag v1.2.3 && git push origin v1.2.3`.
3. The GitHub Action runs the tests (`tests/run.lua`), checks that the tag matches the `.toc`, builds `LootChecker-v1.2.3.zip` (with the `LootChecker/` folder inside) and publishes it as a Release with the notes from `CHANGELOG.md`.

## Changelog

See [CHANGELOG.md](CHANGELOG.md).

## License

[MIT](LICENSE) © DLS

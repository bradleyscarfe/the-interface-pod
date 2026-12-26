# The Interface Pod

A clean, minimal replacement for the HUD in **World of Warcraft: Forever**: thin bars on see-through panels, soft fades, and nothing on the screen that you don't need. It only covers the HUD. Bags, quests and other windows stay as they are.

> **Made with AI, for fun.** This addon, including its code, artwork and this page, was made with AI. I made it for myself, for fun, and I'm simply putting it out there in case anyone else is interested.
>
> **Version 0.1.** This is the first version, so expect some rough edges.

## What's included

- **Player, target, target's target, focus and pet**, with health, power, combo points and an optional square or round portrait
- **Party** frames with the debuffs you can remove, dimmed when someone is too far away
- **Cast bars** for you and your target
- **Buffs and debuffs**, with debuffs always in the same row
- **Action bars**, side bars, pet bar and stance bar: the game's own buttons with a new look, so your keys keep working
- **Enemy health bars** with your debuffs and their casts, and simple names over friends
- **Map**, round or square, with the area, the time and optional coordinates
- **Chat** with a background that fades when it has been quiet
- **Experience**, or the reputation you follow at the highest level
- **Menu and bag buttons** that show when the mouse is there

By default your own frame and the action bars show in a fight or with a target, and fade away when nothing is going on.

## Change it

Type `/hud` when you are not in a fight.

- **Drag** a part to move it. It settles on a grid, on the edges of other parts and on the middle of the screen.
- **Click** a part and drag one of its corners to resize it, or right-click it for its options: bar sizes, numbers, portrait, buffs and so on.
- The **Edit HUD** window turns parts on and off. **Whole HUD** has the dark and light theme, how strong the panels are, and the animations.
- **Done** keeps your changes, **Cancel** puts everything back.

There are no options for fonts, borders or colours. That is on purpose.

## Install

1. Download this repository with **Code > Download ZIP** and unzip it.
2. Rename the folder to exactly `TheInterfacePod`.
3. Move it to `World of Warcraft\_forever_\Interface\AddOns\`.
4. Restart the game, and check that The Interface Pod is ticked in the AddOns list.

Turn off other addons that replace the same parts of the HUD, or the two will get in each other's way.

## Good to know

- It is made for **WoW Forever** and does not support other versions of the game.
- The game locks clickable frames in a fight. Changes to them wait until the fight is over.
- Which action bars there are is set in the game: Options > Gameplay > Action Bars.
- Raid frames and vehicle bars are the game's own.
- The addon is in English only.

## Working on it

- `Core/Look.lua` holds every colour, size and font. `Core/Settings.lua` holds every option.
- `lua5.1 tools/test/run.lua` runs the addon in a small stand-in for the game and checks it.
- `python3 tools/test/preview.py fight preview.png` draws the HUD without the game.
- `python3 tools/make_media.py` draws the pictures in `Media`.

## Credits

Made by Brad with the help of AI. Text is set in Roboto, Roboto Mono and Roboto Serif, used under the [SIL Open Font License](Media/Fonts/OFL.txt).

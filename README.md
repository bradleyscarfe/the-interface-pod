# The Interface Pod

A clean, minimal replacement for the HUD in **World of Warcraft: Forever**: slanted bars on dark blue, small round signs, soft fades, and nothing on the screen that you don't need. It only covers the HUD. Bags, quests and other windows stay as they are.

> **Made with AI, for fun.** This addon, including its code, artwork and this page, was made with AI. I made it for myself, for fun, and I'm simply putting it out there in case anyone else is interested.
>
> **Version 0.1.** This is the first version, so expect some rough edges.

## What's included

- **Player and target**, with a round portrait whose ring says who someone is, slanted health and power bars, a cast bar, and a dragon around elites and rares. The numbers show with the mouse. Rogues and druids get a bar for combo points under it
- **Pet and target's target**, the same frames but smaller, under yours and your target's. A hunter's pet has a small face when it isn't happy
- **Focus**, as a small bar
- **Party** frames with the debuffs you can remove, dimmed when someone is too far away
- **Buffs and debuffs**, yours beside the map and your target's above its name
- **Action bars** 1 to 8 and the pet, stance and totem bars: the game's own buttons on dark trays, so your keys keep working. Spells that open from a slot look the same, and keep their bar on the screen. Icons turn red when the target is too far away, blue without enough power and grey when they can't be used
- **Nameplates** for enemies, with your debuffs, crowd control, their casts, quest progress and, in a group, who is close to attacking you; and simple names over friends
- **Map**, round, with the area, the time, your group in class colours, and small signs for mail, a queue or a dungeon
- **Chat** with the time beside each message, a background that is there only for the mouse and while you type and fades 5 seconds after, and a box to type in with a border in the channel's colour
- **Experience**, a bar at the bottom of the screen that shows for 15 seconds when you gain some, and for the mouse. Blue is your rested bonus, gold what the quests in your log that are ready to hand in will give
- **Menu and bag buttons** are hidden, as their keys do the same. You can have them back, for when the mouse is there

By default your own frame and the action bars show in a fight or with a target, and fade away when nothing is going on.

## Change it

Type `/hud` when you are not in a fight.

- **Drag** a part to move it. It settles on a grid, on the edges of other parts and on the middle of the screen.
- **Click** a part and drag one of its corners to resize it, or right-click it for its options: bar sizes, numbers, portrait, buffs and so on.
- The **Edit HUD** window turns parts on and off. **Whole HUD** has whether the chat's background fades.
- **Done** keeps your changes, **Cancel** puts everything back.

The same options, without the dragging, are in the options menu that my addons share: type `/pod`. There, **General** has the dark and light colours and the animations, for all of the addons.

There are no options for fonts, borders or colours. That is on purpose.

## Install

It needs [The Pod](https://github.com/bradleyscarfe/the-pod), the addon with what my addons share. Install that one the same way.

1. Download this repository with **Code > Download ZIP** and unzip it.
2. Rename the folder to exactly `TheInterfacePod`.
3. Move it to `World of Warcraft\_forever_\Interface\AddOns\`.
4. Restart the game, and check that The Pod and The Interface Pod are ticked in the AddOns list.

Turn off other addons that replace the same parts of the HUD, or the two will get in each other's way.

## Good to know

- It is made for **WoW Forever** and does not support other versions of the game.
- The game locks clickable frames in a fight. Changes to them wait until the fight is over.
- Which action bars there are is set in the game: Options > Gameplay > Action Bars. Bars 5 and 6 (right side) and 7 and 8 (left side) are also off here until you turn them on with `/hud`.
- Right-click the clock for the calendar.
- The game's red error messages, such as "Out of range", are hidden. Turn them on with **Red error messages** under Whole HUD in the options. This also hides ones like "Inventory is full".
- The game's scrolling combat text is off, for damage, healing and everything else. Turn it on with **Scrolling combat text** in the same place. Do that before you remove the addon, or the game's own settings for it stay off.
- The tooltip at the bottom right is the game's own in another look. The one for your buffs changes only its font: the game doesn't let addons reach it.
- In a group the map shows your group only outside dungeons: inside, the game keeps to itself where everyone is.
- Raid frames and vehicle bars are the game's own.
- The addon is in English only.

## Working on it

- `Core/Look.lua` holds every colour, size and font; what all of the addons share comes from The Pod. `Core/Settings.lua` holds every option.
- The tests and previews expect The Pod in a folder `the-pod` beside this one, or where the variable `THE_POD` says.
- `lua5.1 tools/test/run.lua` runs the addon in a small stand-in for the game and checks it.
- `python3 tools/test/preview.py preview.png fight` paints the HUD without the game (needs Pillow and numpy). The file says what else it can show.
- `python3 tools/make_media.py` draws the pictures in `Media`.

## Credits

Made by Brad with the help of AI. Text is set in Roboto, Roboto Mono and Roboto Serif, used under the SIL Open Font License; the fonts are in The Pod. The small signs are based on Material Symbols by Google, used under the Apache License 2.0.

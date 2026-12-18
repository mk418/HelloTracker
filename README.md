# HelloTracker

Tracking for WoW Classic Era: pick a tracking spell from the minimap, switch between herbs and ore with one key, and get your tracking back after you die.

> **Heads up**: this is a personal work in progress. I build and evolve it as I play using it, so features land when I need them and design choices reflect my play style.

## Getting started

1. Drop `HelloTracker` into `Interface/AddOns`.
2. **Cycle tracking** is bound to `ALT-T` by default. Change it under *Key Bindings > AddOns > HelloTracker*. If the key does nothing, bind it there yourself.

## Using it

- **Minimap button**: shows what you're tracking. When nothing is on, it shows the spell the cycle key would turn on, in grey. A grey question mark means the character has no tracking spells. It replaces Blizzard's tracking icon, which stays hidden while the button is shown. Click it for the tracking menu, right-click it for options, drag it to move it.
- **Tracking menu**: lists every tracking spell this character knows: Find Herbs, Find Minerals, Find Treasure, Sense Undead, Sense Demons and the hunter tracks. Click one to switch to it. *Stop tracking* turns tracking off. The menu doesn't open in combat. Use the cycle key there.
- **Cycle key**: each press switches to the next spell in your cycle. By default the cycle is your gathering spells, so a herbalist-miner alternates Find Herbs and Find Minerals. You can choose the spells in the options, per character. The key also works in combat. In a macro, use `/click HelloTrackerCycleButton`.
- **Reminder**: when tracking is off, a pulsing button shows the spell you last tracked. Click it to turn that spell on again. Right-click hides it until tracking is on again. Shift-drag moves it. It never shows in combat, while you're dead, or on a flight path.
- **After death**: tracking falls off when you die. Once you're alive again, the reminder offers back what you had on. This works even if you've switched off the general reminder.

Stopping tracking on purpose, from the menu or by right-clicking Blizzard's tracking icon (shown when the minimap button is hidden), doesn't trigger the reminder.

## Commands

```
/htr               open the tracking menu
/htr list          list your tracking spells and the cycle
/htr reminder      put the reminder button back in its default place
/htr config        open the options panel
/htr reset         wipe all HelloTracker data and reload
```

## Caveats

- Only works on Classic Era, no support for other game versions.
- The client doesn't let addons cast spells on their own, so HelloTracker can't switch tracking on a timer or bring it back after death by itself. Every switch takes a click or a key press.

## License

Released under the [MIT License](LICENSE).

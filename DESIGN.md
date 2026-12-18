# HelloTracker — Design Document

A tracking helper for World of Warcraft Classic Era.

---

## Why this exists

Era keeps the vanilla tracking model: one tracking spell on at a time, cast from the spellbook, shown as a small icon on the minimap. Gatherers with two professions switch between Find Herbs and Find Minerals all day, and tracking quietly falls off on every death. Both are small chores that a key press and a reminder fix.

---

## Design philosophy

1. **Every switch is a secure click.** Casting is protected, so the addon never tries to cast on its own. The menu rows, the cycle key and the reminder are all `SecureActionButtonTemplate` buttons. Nothing switches tracking on a timer, and nothing pretends it could.
2. **Works in combat where it can.** Secure attributes are frozen in combat. The cycle button carries a secure snippet (`WrapScript` on `OnClick`) that advances its own index, so the key still steps through the cycle mid-fight. The menu and the reminder are frames with secure children, which can't be shown or hidden in combat, so they close at `PLAYER_REGEN_DISABLED` and come back at `PLAYER_REGEN_ENABLED`.
3. **Remind, don't nag.** The reminder only shows when tracking is off and the player hasn't turned it off on purpose. Stopping from the menu, right-clicking Blizzard's icon (hooked through `CancelTrackingBuff`) or right-clicking the reminder silences it until tracking is on again or the character dies.
4. **Same conventions as the other Hello addons.** Namespace threaded through `...`, one event dispatcher, version-sensitive API resolved once in `Core.lua`.

---

## How the active spell is read

The client exposes only the active tracking's texture (`GetTrackingTexture`). HelloTracker matches it against the icons of the known tracking spells. If the forms ever differ (file ID against path), it falls back to the last tracking spell seen in `UNIT_SPELLCAST_SUCCEEDED`, then to the last one saved for the character.

## The cycle

The cycle is a set of spell IDs per character, kept in menu order, so there is no ordering to manage. With nothing chosen, or nothing chosen that the character knows, it is the gathering spells (herbs, minerals, treasure). Failing those, it is every tracking spell known. Out of combat the cycle button's index is re-pointed at the active spell after every change and every press. That way a press that fails, for example on the global cooldown, doesn't skip a spell.

---

## Current scope

- **Tracking menu**: from the minimap button or `/htr`, with every known tracking spell and *Stop tracking*.
- **Cycle key**: a keybinding and `/click HelloTrackerCycleButton`, configurable per character.
- **Reminder**: a movable button when tracking is off; separately switchable for after death.
- **Minimap button**: shows the active tracking. It takes the spot HelloUI gives Blizzard's tracking icon and hides that icon while it is shown.

## Out of scope

- **Automatic switching.** Not possible without a hardware event, and timer-based workarounds that hijack other keys are a liability.
- **Restyling Blizzard's tracking icon.** HelloUI already does that. HelloTracker only hides it while its own minimap button is shown.
- **Anything outside Classic Era.**

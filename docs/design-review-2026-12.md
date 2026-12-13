# Design review, December 2026

In December 2026 Mullion had a critical design review, then two independent
reviews of the improvement plan that came out of it. Values were checked
against Apple's macOS 27 UI Kit. This page records what the review found,
what was decided, what has shipped and what comes next.

## What the review found

The look is coherent: one Liquid Glass material, one capsule shape, springs
and hairlines shared through `lib/mullion/glass.luau`. The problem is how
much the bar says and how: text too small to read, rings that mean different
things on different tiles, and actions that only a right-click, middle-click
or scroll reaches.

Two bugs were fixed first:

- The meeting countdown hid **Join** behind a right-click. A click now joins
  the call; the event moved to the right-click.
- The memory alert drew a ring with a made-up fill. Memory pressure is a
  state, not a level, so it is now a plain chip.

## Decisions

- **Breaking changes are allowed.** Nobody uses Mullion yet, so widgets,
  options and IDs change or go without fallbacks or migration. The next
  release is one breaking version bump with a list of what went.
- **Every layout still works:** vertical at 40, 44, 48 and 50 pt, the bar on
  either side, and mixed per-display sizes ([bar-size.md](bar-size.md)).
- **Numbers come from the kit.** The smallest text on the bar is 10 pt (the
  kit uses 8.5–9 pt only for chevrons and modifier glyphs). A ring shows how
  much is left or done, and has no text inside, like the kit's circular
  progress indicator.
- **Control Center is one page,** as on macOS: no tabs.
- **Brightness lives in Control Center.** The bar's brightness widget is
  gone.

## Shipped

- `ec36d8a`: the meeting tile joins on click; the memory alert is a chip.
- `fb246a7`: Control Center is one page. Wi-Fi, Bluetooth, Sound, Now
  Playing (with lyrics) and Displays open in place from their module, with
  a Back button. Displays lists every display's brightness, and scrolling
  over the Display slider changes it in 5% steps. The Calendar, Weather and
  System tabs, the initial-tab option and the `brightness` widget are gone:
  the clock opens the calendar, the weather widget its forecast, and System
  Stats the system figures.
- `7c3285b`: a module title that opens a detail answers a hover with its
  chevron, which brightens and steps right, instead of a grey fill hugging
  the text.
- `cc462fb`: a detail's whole header goes back, title included, not just
  the 22 pt Back button.
- Review fixes: Sound and Display always show, with "Unavailable" when
  there is nothing to set, so their details stay reachable; Control Center
  opens on the Overview again after it closed on a detail; scrolling the
  brightness starts from what the slider shows and only over the slider; the
  Now Playing title always shows, over "Nothing is playing" when idle.
- Settings cut: the battery percentage, main keyboard layout and camera
  options are gone, and the CPU, temperature, disk and memory alerts share
  one switch with fixed thresholds. The vertical bar's battery is a ring
  around its symbol with no numeral; the keyboard layout is always a grey
  keycap; the camera always shows while in use. The "always show" options
  stay: they are the only switch people can reach (see Open).

## Removed so far

For the next release's notes: what a user upgrading from 0.2.0 loses.

- The `brightness` widget (brightness is in Control Center's Displays).
- Control Center's Calendar, Weather and System tabs and its initial-tab
  option.
- `controls`: **Main keyboard layout** (`mainLayout`) and **Show battery
  percentage** (`batteryPercent`). A non-main layout no longer turns amber;
  the vertical bar's battery has no numeral.
- `mic`: **Show the camera while it is in use** (`camera`).
- `live`: the CPU, temperature and disk thresholds (`cpuAlert`,
  `temperatureAlert`, `diskAlert`) and `memoryAlert`, replaced by one
  **systemAlerts** switch with fixed thresholds.

Remove these keys from `shell.luau`; OmniWM passes unknown widget keys
through without an error, so stale ones do nothing.

## Next

1. **One plain-click route for everything:** no action only a right- or
   middle-click reaches.
2. **Rings:** only battery, the meeting countdown and track progress keep
   one, without numerals. CPU, temperature and disk alerts become chips;
   weather and the volume tile lose theirs.
3. **Amber means "needs attention"**, not a mode such as Night Shift.
4. **Readable and reachable:** the 10 pt floor, 20 pt overflow arrows and
   clock digits that swap in place.
5. **Finish:** accessibility check, a shorter README, new Dark and Light
   previews, one version bump.

## Open

- **The helper's tile choices can't be set.** OmniWM runs a component
  placed in a bar lane on its manifest's defaults: `shell.luau` and the
  Settings app cannot change them. So the helper's auto/always/never per
  tile is fixed at its defaults, and the README's advice to set a tile to
  Always or Never in the helper's options does not work. The widgets'
  "Always show" options are the working switch. Fix: move the choices to
  widget options, or ask OmniWM to accept options for lane components.
- **Control Center can open on the last detail.** It resets to the
  Overview when its bar icon is pressed after the sheet has been gone for
  1.5 s or more (`controlCenter.reset`, `lib/mullion/control-center.luau`).
  Opening it with a keyboard shortcut, or reopening it within 1.5 s, can
  show the detail it closed on. OmniWM tells a widget nothing when its
  popover opens or closes, so there is no better signal yet.
- **Rings and amber, partly done.** The settings cut already removed the
  numerals from the vertical battery and headphone rings and the amber
  keyboard-layout pill. `gauges.valueRing` is still used by the volume
  scroll HUD and the Live Activity's CPU, temperature and disk alerts; step
  2 of Next removes those.
- **No display brightness on some Macs.** The Display pill now always
  shows and opens Displays, but says "Unavailable" when OmniWM can set no
  display's brightness. Why OmniWM finds none on the owner's Mac is not yet
  known.
- **Dimmerly.** If OmniWM cannot set those displays, a small command-line
  tool for Dimmerly could do it for the Displays card.

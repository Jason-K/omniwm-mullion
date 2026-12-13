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

## Next

1. **Settings cut:** the battery percentage option, the keyboard-layout
   style, the camera toggle, the alert thresholds and the duplicated
   "always show" options.
2. **One plain-click route for everything:** no action only a right- or
   middle-click reaches.
3. **Rings:** only battery, the meeting countdown and track progress keep
   one, without numerals. CPU, temperature and disk alerts become chips;
   weather and the volume tile lose theirs.
4. **Amber means "needs attention"**, not a mode such as Night Shift or a
   second keyboard layout.
5. **Readable and reachable:** the 10 pt floor, 20 pt overflow arrows and
   clock digits that swap in place.
6. **Finish:** accessibility check, a shorter README, new Dark and Light
   previews, one version bump.

## Open

- **No display brightness on some Macs.** The Display pill now always
  shows and opens Displays, but says "Unavailable" when OmniWM can set no
  display's brightness. Why OmniWM finds none on the owner's Mac is not yet
  known.
- **Dimmerly.** If OmniWM cannot set those displays, a small command-line
  tool for Dimmerly could do it for the Displays card.

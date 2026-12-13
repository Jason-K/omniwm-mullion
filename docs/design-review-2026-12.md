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
  keycap; the camera always shows while in use.
- Pins cut: the widgets' "Always show" options are gone. OmniWM 0.9.5
  applies saved options to a bar-lane component (OmniWM #1483), so the
  helper's auto/always/never choice per tile is the one switch.
- Gestures: every action has a plain-click route. The keyboard layout
  keycap opens the Input Source menu on click; middle-click mute, right-click
  Play/Pause, the Dark Mode tile's right-click to Appearance settings and the
  workspace overflow cue's right-click jump are gone. The sound panel ends
  with **Sound Settings…**, and an unavailable Wi-Fi or Bluetooth detail
  still ends with its Settings row. Right-clicks that stay are shortcuts to
  something a plain click also reaches (`tests/gestures.test.zsh`), except
  OmniWM's own: the context menus on workspace and window tiles, the
  notifications list while its option sends the click to Notification
  Center, and menu bar apps' native menus.
- Rings: a ring shows how much is left or done, with no numeral: battery,
  the meeting countdown (a closed ring around its symbol that empties as
  the start nears and stays empty once it starts, the minutes in the
  tooltip) and track progress around Now Playing
  (`tests/rings.test.zsh`). The CPU, temperature and disk alerts are their
  symbol in the alert colour, like memory; weather is its symbol over the
  temperature; scrolling the volume shows the level as a number in the
  tile. The volume tile shows the volume only: Bluetooth headphones keep
  their symbol, and their charge is in Batteries, with a low-battery alert
  of its own. Now Playing has no play/pause badge; paused artwork dims.
- Amber: it means "needs attention", not "a mode is on". Night Shift in
  Control Center lights up in the accent like Dark Mode and Dim Inactive
  Windows (the toggle, its Displays row and switch); the keyboard layout
  keycap is grey. Amber stays for Keep Awake, Secure Input, Wi-Fi off or
  disconnected, OmniWM's paused shortcuts, and the OmniWM icon while
  Secure Input pauses its shortcuts (`tests/amber.test.zsh`). The mic
  in use stays orange: that is macOS's privacy indicator, not a warning.
  Low Power Mode stays amber in Batteries, as macOS shows it.
- Text floor: words and numerals are 10 pt or more at every bar size; 9 pt
  is left to chevrons and modifier glyphs, which are symbols. The keyboard
  layout keycap, the vertical clock's AM/PM and weekday, tile captions,
  long workspace names, shortcut hints and the Input Source menu's keycaps
  went up to 10 pt; the keycap widens to fit a three-letter layout. Window
  and unread counts on app icons are 10 pt in a 14 pt badge; in a narrow
  slot (the 40 pt vertical bar and horizontal bars), where that does not
  fit, the unread badge is the dot and the window count is not shown.
  Scratchpad counts always fit. The workspace preview's fourth cell no
  longer says "+N" (`tests/text-floor.test.zsh`,
  `tests/text-floor.test.luau`).
- **Overflow arrows:** the workspace capsule's overflow arrows are 20 pt
  buttons, the smallest click target in the kit, at every bar size. A
  capsule shorter than 70 pt scrolls without them
  (`tests/workspace-nav.test.luau`).
- **Accessibility (checked in OmniWM 0.9.5's source):** Reduce Motion turns
  off OmniWM's animations, so every Mullion `animate`, pulse and appear
  snaps to its end; Mullion runs no animation of its own outside them.
  Reduce Transparency makes every `material` opaque, and Mullion's glass is
  all `material`. Increase Contrast cannot reach a style yet; asked for in
  `docs/upstream-bugs.md`.
- **Menu bar apps:** OmniWM 0.9.5's Menu Bar Apps widget uses Mullion's
  tile. Its app icon or menu bar snapshot shrinks to the size of a
  workspace app icon, shape kept; a wide snapshot widens a horizontal
  tile and shrinks to fit a vertical one (`tests/status-item.test.luau`).
- **Shorter README:** one table of clicks, scrolls and right-clicks for every
  tile, and under 1,000 words (from about 2,400). Every widget option, the
  helper's tile choices, the calendar's meeting alerts, workspace labels and
  the bar on the right moved to `docs/options.md` (`tests/readme.test.zsh`).
- **Previews:** new Dark and Light shots of the bar, both listed in
  `style.luau`.

## Removed so far

What a user upgrading from 0.2.0 loses; released in 0.3.0 (`CHANGELOG.md`).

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
- **Always show on the bar** (`alwaysShow`) in `notifications`,
  `control-center`, `omniwm`, `tray` and `power`, and **Always show
  Bluetooth** (`alwaysShowBluetooth`) in `controls`. Set the tile to
  **Always** in the helper's options instead.
- Rings: the numerals in the volume scroll HUD, the CPU, temperature, disk
  and meeting rings and the weather ring; the headphones' battery ring and
  percentage on the volume tile; the play/pause badge on Now Playing.
- Gestures: middle-click on the volume tile to mute, right-click on Now
  Playing to play or pause, a click on the keyboard layout keycap to switch
  to the next layout (it opens the Input Source menu now), right-click on
  Control Center's Dark Mode tile for Appearance settings, and right-click
  on a workspace overflow cue to jump to the nearest unread workspace.
- Text floor: in narrow slots (the 40 pt vertical bar and horizontal bars)
  the window count on app icons, and the number on unread badges, which
  show the dot; the "+N" in the workspace preview.

Remove the option keys from `shell.luau`; OmniWM passes unknown widget keys
through without an error, so stale ones do nothing.

## Next

1. **Finish:** list 0.3.0 in Community.

## Open

- **Control Center can open on the last detail.** It resets to the
  Overview when its bar icon is pressed after the sheet has been gone for
  1.5 s or more (`controlCenter.reset`, `lib/mullion/control-center.luau`).
  Opening it with a keyboard shortcut, or reopening it within 1.5 s, can
  show the detail it closed on. OmniWM tells a widget nothing when its
  popover opens or closes, so there is no better signal yet.
- **No display brightness on some Macs.** The Display pill now always
  shows and opens Displays, but says "Unavailable" when OmniWM can set no
  display's brightness. Why OmniWM finds none on the owner's Mac is not yet
  known.
- **Rolling clock digits.** They roll once a minute. With Reduce Motion on,
  OmniWM turns off every `animate`, so the digits change in place there.
  Swapping them in place for everyone can come later.
- **Dimmerly.** If OmniWM cannot set those displays, a small command-line
  tool for Dimmerly could do it for the Displays card.

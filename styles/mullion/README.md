# Mullion

A vertical Liquid Glass workspace bar, like the bar between window panes, in native macOS colours.

## Previews

![Mullion vertical Liquid Glass bar: active workspace capsule at the top, and Bluetooth, controls (keyboard layout, volume, now playing) and clock capsules at the bottom](previews/bar.png)

## What it changes

A vertical bar of Liquid Glass capsules floats over the wallpaper along the left (or right) edge of every display. Its space is reserved, so windows tile beside it. At rest the bar holds three capsules: Workspaces at the top, System & Connectivity (Wi-Fi, Bluetooth, keyboard layout, batteries, volume) lower down, and a Clock pill near the bottom. A Live Activity capsule appears in the middle only while media, a call, a meeting or an alert is active. Colours follow the macOS appearance and your accent colour.

### Look and motion

- Workspaces and scratchpads sit on one tall Liquid Glass capsule with subtle hairlines between unselected workspaces. The active workspace slides inside an accent-tinted glass lens, with Dock-sized app icons and a Dock-style focus dot. Other workspaces with windows shrink to mini-icons: one icon, or a 2×2 cluster like a folder, with unread notification dots kept. Empty workspaces fade back.
- Windows that share a column are outlined together; in a tabbed column the tabs behind the active one are dimmed until you hover them.
- The Live Activity capsule in the middle shows only what is live, so the top and bottom capsules keep their heights. That can be a meeting soon, Now Playing, heavy CPU or a hot CPU. It can be memory pressure (as macOS reports it, not how full memory is) or a nearly full disk. It can also be a window or keyboard mode, Keep Awake, or Secure Input pausing OmniWM's shortcuts. Wi-Fi off or disconnected shows there too, while the System capsule hides its Wi-Fi tile.
- The command palette is plain Liquid Glass with round corners, and the selected row is in your accent colour like Spotlight.
- Buttons dip when pressed, alerts and pills grow in and out with a spring, and panels open cleanly as a single Liquid Glass sheet.
- The clock's digits roll to the next minute like an odometer.
- The Wi-Fi tile turns amber on a weak signal. While the signal sits between two levels, it keeps its bars, so it does not flicker.

## Choose what the bar shows

Most tiles are their own widget. Remove, add or reorder them in **Settings > Styles & Widgets > Bar**, or right-click one on the bar (Option + right-click on a tile that uses right-click itself). Select one there for its options. Your `shell.luau` may set its own `leading` or `trailing` list for this style. That list replaces Mullion's, so new widgets appear only once you add them to it.

On the bar from the start:

- **Clock**: hours over minutes, with the weekday and day under them (option **Show date**). Click it for the month and your events.
- **Notifications**: a bell with the count. Click it for the list, with reply, dismiss and Clear All.
- **Wi-Fi** and **Bluetooth** (in the System capsule) and **Control Center**: click for their panels (networks, devices, sound, displays, Night Shift, Dark Mode). Control Center is one page: click a module's title for its detail (Sound, Now Playing with lyrics, Displays with every display's brightness), and scroll over the Display slider to change the brightness. The Wi-Fi and Bluetooth panels end with a link to their System Settings pane. To hide Wi-Fi or Bluetooth, set its tile to **Never** in the Mullion helper's options. Removing the `wifi` or `bluetooth` widget only removes the anchor its keyboard shortcut opens from.
- **OmniWM** button: the OmniWM menu, with the layout (Niri or Dwindle) under the logo while **Show Layout** is on. It turns into a lock while Secure Input pauses OmniWM's shortcuts; its **Icon color** option sets the logo's colour.
- **Hidden menu bar items** (`tray`): opens OmniWM's Hidden Bar panel. It shows while the Hidden Bar is on (**Settings > Menu Bar**; needs macOS 27 and Full Disk Access). Option: **Show how many items are hidden**.
- **Power**: Lock Screen, Sleep, Log Out, Restart and Shut Down; each can be hidden in its options.
- The `live` options turn the Live Activity's alerts on or off: one switch for CPU (from 70 %), temperature (from 95 °C), disk (from 90 % full) and memory pressure, plus the meeting reminder, Wi-Fi, Keep Awake and Secure Input.

To add in **Add Widget…**, on the same glass tile:

- **Weather** (`weather`): the conditions and temperature once a city is set in its options. Click for the forecast.
- **Column map** (`columns`): the active workspace's columns in miniature, the focused one in the accent colour; click a column to focus it. Options: from how many columns it shows, and columns per row. While it is on the bar, the workspaces show each window of a stacked Niri column, not one icon per app. OmniWM lists column members apart for it.
- **Menu bar apps**: any running app's menu bar item as a tile (OmniWM 0.9.5). Click opens its menu (or the app's own, with **On click: Native**); right-click always opens the app's own.
- OmniWM's own widgets, such as Calendar, World Clock and Active Window.

### Menu bar tiles

The clock, notifications, Wi-Fi, Bluetooth, Control Center, OmniWM, hidden items and power tiles repeat what the macOS menu bar already shows. **Mullion helper** watches the menu bar. It sits on the bar as `helper`, where it draws the AirPods noise control orb, and its options set each tile to:

- **When the menu bar doesn't show it**: the default for every tile but the clock, which defaults to **Always**. The tile shows while the menu bar hides itself (**System Settings > Menu Bar > Automatically hide and show the menu bar**). It also shows while that item is off in the menu bar (Wi-Fi, Bluetooth, OmniWM's icon) or hidden by the Hidden Bar. Changes show within a few seconds.
- **Always** or **Never**.

Set each tile under **Settings > Styles & Widgets**: select **Mullion helper** in its bar lane and change its options there (they wait for **Save**). Or set them in `shell.luau` under `profiles.<profile>.widgets.helper`, with the keys `clock`, `notifications`, `wifi`, `bluetooth`, `controlCenter`, `omniwm`, `tray` and `power`. The Live Activity follows the Wi-Fi choice too, so it doesn't repeat the capsule's Wi-Fi outage as an alert.

System Stats has no menu bar item to follow. Its button stays hidden, and the panel opens from Live Activity alerts or `shell toggle system-stats`. Turn on **Show button on the bar** in its options to keep the button on the bar.

Approve **Mullion helper** under **Settings > Network & Permissions > Programs**. Until then, and whenever the helper is off the bar, every tile shows, so a hidden menu bar never takes them away. The same helper reads the iPhone, iPad, Apple Watch and Logitech batteries and the meetings' call links. It also watches the Hyper key for shortcut hints; see [Optional dependencies](https://github.com/olujicz/omniwm-mullion/blob/main/docs/optional-dependencies.md).

## Controls and commands

- Scroll over the workspace capsule to step through that display's workspaces.
- Click the clock for the calendar. The **+** beside the month's buttons opens the Calendar app to add an event (press ⌘N there). It shows the month, then the next event within 12 hours on a card, then the coming events by day with their start and end. The card has a **Join** button from 30 minutes before a Google Meet, Zoom or Teams call. A meeting without an end time keeps it for 15 minutes after it starts. The Mullion helper reads the call links from macOS Calendar, through OmniWM's Full Disk Access. When it cannot, the panel says so under the events. With [Signpost](https://github.com/olujicz/omniwm-signpost) installed, a large alert with **Join** fills the middle of every display a minute before each call. Without Signpost, a macOS notification comes instead. With [terminal-notifier](https://github.com/julienXX/terminal-notifier) installed, clicking it joins the call. Cancelled and all-day events and meetings you declined get no alert. To silence a whole calendar, such as a shared team calendar, list it under **Calendars without meeting alerts** in the Mullion helper's options. Its meetings keep their **Join** button.
- Under the events, the calendar shows your **Reminders** that are overdue or due today, with an overdue date in red. Click a reminder's round checkbox to complete it: it fills in the list's colour, and the reminder leaves once Reminders has it. The **+** next to the heading opens the Reminders app to add one (press ⌘N there). The clock's option **Reminders shown** sets how many show (2 by default; 0 hides them). The first time, click **Allow Reminders Access**.
- The bottom capsule shows the Mac's battery, or on a Mac without one, the lowest connected device. Any other device at 20 % or below adds an alert. Click it for the **Batteries** panel with the Mac, Bluetooth devices and, with optional tools, iPhones, iPads, Apple Watches and Logitech devices. Under the Mac, cells show the battery's health, charge cycles, temperature and power draw (or the adapter's watts), as far as the Mac reports them. Low Power Mode shows while it is on. Click the Mac's row at the top of the panel for Battery settings, or right-click the Mac's battery. See [Batteries](https://github.com/olujicz/omniwm-mullion/blob/main/docs/batteries.md).
- Click the volume button for the sound panel: the volume with its mute button, the microphone (mute and input level), the outputs, the per-app mixer and **Sound Settings…**. Scroll over the volume button to change the volume; the button shows the new level as a number for a moment. Right-click it for the short Sound menu: the outputs and **Sound Settings…**. When AirPods or other Bluetooth headphones are the sound output, the volume icon becomes their icon; their battery is in **Batteries**, and adds an alert at 20 % or below. In the Live Activity capsule, click a CPU, temperature, disk or memory alert for system stats; each is its symbol in the alert colour. The meeting countdown joins the call when it has a call link, and otherwise opens the event; the event is also in the clock's calendar panel (or right-click the countdown). On a vertical bar the countdown is a ring that empties as the start nears and stays empty once the meeting starts (hover for the minutes left). A ring on the bar always shows how much is left or done: battery, the meeting countdown and track progress around Now Playing. Now Playing opens the media panel, with Play and Pause.
- **AirPods noise control** appears as a small round orb above the controls capsule while AirPods are the sound output. Click it to switch between Noise Cancellation, Adaptive, Transparency and Off. It needs the optional [pods-control](https://github.com/raulgg/pods-control) (see [Optional dependencies](https://github.com/olujicz/omniwm-mullion/blob/main/docs/optional-dependencies.md#airpods-noise-control-pods-control) to install it). It also needs **Mullion helper** approved under **Settings > Network & Permissions > Programs**; its option can turn noise control off. If your own `shell.luau` lists the bar's widgets, keep `helper` in `trailing` (above `controls`) and remove any old `airpods` entry.
- The **Microphone** capsule appears while an app records or uses the camera, so a call shows as one group. The camera is green, and the mic orange, or red when muted. Click the mic to mute or unmute the default input, through OmniWM's own microphone control. Inputs without a mute control show the mic without a click action. Right-click the mic for the Input tab of Sound settings (also reachable from the sound panel's **Sound Settings…**).
- With more than one keyboard layout enabled, the bottom capsule shows the current one in a grey keycap. Click it for the Input Source menu.
- The bar is 48 pt wide; set another width for one display only (slimmer on a Retina display, say); see [Bar size per display](https://github.com/olujicz/omniwm-mullion/blob/main/docs/bar-size.md).

### Commands for shortcuts

Bind these to keys (in `init.luau` or a launcher such as Raycast), or run them from a script:

```sh
omniwmctl shell trigger controls join       # join the meeting running now or starting within 30 minutes
omniwmctl shell trigger controls mic-mute   # mute or unmute the microphone
```

`join` opens the same call link as the calendar's **Join** button, so it needs the Mullion helper. A style installed from GitHub or Community opens links by itself only after you allow it (**Settings > Network & Permissions > Opening Links**), so the first `join` asks first. Each runs once, however many displays show the bar.

### Workspace labels

Workspaces show their name as text. A number or a short name shows in full; a longer name is smaller and cut to fit (hover for all of it). A text colour set in Settings > Bar applies to idle labels. To give them SF Symbols, copy `lib/mullion/workspaces.luau` to `~/.config/omniwm/shell/lib/mullion/workspaces.luau` and fill it in:

```lua
return {
    ["💬"] = { symbol = "bubble.left.and.bubble.right.fill", hint = "1", shortcut = "Hyper+1" },
    Web = { symbol = "globe", hint = "2" },
}
```

Your copy wins over the style's and survives updates.

While you hold Hyper, or OmniWM is in a keyboard mode, each symbol turns into its `hint`. Each scratchpad's symbol turns into the key of its `toggleScratchpad` shortcut from `settings.luau`. Turn this off with the Mullion helper's option **Show shortcut hints on Hyper hold** (`shortcutHints`, on by default). Hints on Hyper hold need the optional [mullion-helper](https://github.com/olujicz/omniwm-mullion/blob/main/docs/optional-dependencies.md#shortcut-hints-mullion-helper); without it, hints show only in keyboard modes.

### Bar on the right

The bar sits on the left. For the right edge, set the position in your profile in `~/.config/omniwm/shell/shell.luau`; panels then open to the left of the bar:

```lua
profiles = { mullion = { workspaceBar = { position = "right" } } },
```

## More

[Optional dependencies](https://github.com/olujicz/omniwm-mullion/blob/main/docs/optional-dependencies.md) · [Batteries](https://github.com/olujicz/omniwm-mullion/blob/main/docs/batteries.md) · [Bar size per display](https://github.com/olujicz/omniwm-mullion/blob/main/docs/bar-size.md) · [Known issues](https://github.com/olujicz/omniwm-mullion/blob/main/docs/known-issues.md) · [Credits](https://github.com/olujicz/omniwm-mullion/blob/main/docs/credits.md)

## Credits and licences

Style code is GPL-2.0-only, as declared in [style.luau](https://github.com/olujicz/omniwm-mullion/blob/main/styles/mullion/style.luau); the licence text is in [LICENSE](https://github.com/olujicz/omniwm-mullion/blob/main/styles/mullion/LICENSE).

Parts come from [OmniWM](https://github.com/OmniNull/OmniWM) (GPL-2.0-only, © OmniNull) and keep its notices:

- `lib/look.luau` builds on OmniWM's Default skin.
- `lib/actions.luau`, `lib/audio.luau`, `lib/calendar.luau`, `lib/notification-style.luau`, `lib/mullion/palette.luau`, `lib/mullion/system-stats.luau` (the system stats panel's sections), `lib/mullion/media-panel.luau` (the track clock and lyrics list), `widgets/omniwm/`, `widgets/clock/`, `widgets/control-center/` and `widgets/system-stats/` (unchanged, with more options) are OmniWM's Default versions with local changes, marked in their comments. `widgets/notifications/` is OmniWM's Default widget, unchanged.

Optional extras use [mullion-helper](https://github.com/olujicz/omniwm-mullion/tree/main/helper), [pods-control](https://github.com/raulgg/pods-control), [libimobiledevice](https://libimobiledevice.org) and [OpenLogi](https://github.com/AprilNEA/OpenLogi), each installed separately; the style includes none of them. Thanks to everyone whose work Mullion builds on: see [Credits](https://github.com/olujicz/omniwm-mullion/blob/main/docs/credits.md).

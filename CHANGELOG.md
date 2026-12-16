# Changelog

## Unreleased

Approve **Mullion helper** again after updating: its provider changed.

### Added

- Control Center can set the brightness of external monitors that macOS
  can't dim, through [Dimmerly](docs/optional-dependencies.md#external-monitor-brightness-dimmerly):
  turn on Local Control in Dimmerly and Control Center's new option
  **Control external displays with Dimmerly**, then choose **Connect
  Dimmerly…** in Displays and allow Mullion in Dimmerly. OmniWM also asks
  to let Control Center connect to `127.0.0.1`. Off by default; without
  Dimmerly nothing changes.
- When a video or call app (Viber, a browser) takes Now Playing, music in
  Spotifast, Spotify or Music stays in reach: the Now Playing panel lists it
  with a pause or play button, and the Live Activity shows its icon beside
  the video's, dimmed while paused, which opens that panel. It needs the new Flex recipe `mullion-players`
  (`make install`, then Review… in Community); macOS asks once to let
  OmniWM control Spotify and Music. A meeting's **Join** pauses it too, from the card
  and the calendar panel alike.
- The workspaces follow OmniWM's new option **Hide icons on inactive
  workspaces** (off by default; needs an OmniWM canary from 2026-12-16 or
  later).
- Now Playing shows a Lyrics section for other apps than Spotifast, Spotify
  and Music only when lyrics were found, so a video no longer gets "No
  lyrics found".
- Until Mullion helper is approved, or when it stops, the Live Activity
  shows an orb that opens OmniWM Settings; **Remind me to approve Mullion
  helper** turns it off.
- A Live Activity option turns off the meeting card a minute before calls;
  the countdown tile has its own option, now titled "Countdown tile".
- Mullion draws its own meeting alert: a minute before a call, the Live
  Activity capsule opens a card like a macOS Calendar notification, with
  **Join** and **Dismiss**. Signpost is no longer needed for it, and
  Mullion no longer sends Signpost alerts.
- **Join** pauses music or a video playing in Now Playing before it opens
  the call.
- Two live activities at once split the Live Activity capsule, like the
  iPhone's Dynamic Island: a meeting countdown or an alert gets one
  capsule and Now Playing its own, instead of sharing one with a divider.
- The System Stats panel shows a bar per CPU core, the user and system
  split with the load average, the memory breakdown (app, wired,
  compressed, swap), disk read and write speeds, fan speeds and the Mac's
  power draw. OmniWM reads them only while the panel is open.
- Meetings with a Webex, `teams.cloud.microsoft` or Outlook Safe Links call
  link get their **Join** button and alert too.
- Options describe the bar with auto-hide: showing it with Hyper, the
  reveal delays, Mouse Warp, and what stays hidden with it.
- Control Center's Overview includes a **System Stats…** row at the bottom
  that opens System Stats in place, with a Back button.
- Middle-click the volume tile to mute or unmute.
- Truncated Wi-Fi, Bluetooth and Sound output rows show their full name in a
  tooltip on hover.

### Changed

- Mullion helper starts fewer processes and redraws the bar less: it
  sends a reading again only when it changed (or now and then to stay
  fresh), queries Calendar only when its database changed, and reads
  AirPods every 5 minutes while none answer instead of every minute.
- Scrolling over the workspaces no longer switches workspace; click or use
  the keyboard. Scroll still browses them when they don't all fit.
- The join shortcut is now `shell trigger live join` and joins the meeting
  the Live Activity shows.
- A click on the meeting tile opens the meeting's card, with **Join** and
  **Open in Calendar**, instead of joining the call.
- The meeting ring on a vertical bar shows the minutes left inside it.
- Clicking the Keep Awake tile turns it off (right-click opens OmniWM's
  menu), and the Wi-Fi alert opens the Wi-Fi panel instead of System
  Settings. Secure Input explains itself and no longer opens a menu.
- Tooltips for the battery, volume, Dark Mode, Night Shift, Shuffle, Repeat
  and lyric lines say the state and what a click or scroll does, and a
  workspace with five apps or more ends its preview with an ellipsis.
- Dark Mode's active workspace lens uses a neutral frosted glass fill with an
  accent symbol (matching Light Mode) so colorful app icons stay crisp, while
  unfocused displays step down to a softer lens.
- The System capsule's Bluetooth icon shows a slashed rune when Bluetooth is
  off instead of dimming alone.
- Paused Now Playing artwork dims further with a softer ring and a quiet
  centered pause glyph; playing stays badge-free.
- Control Center's detail views pin their Back + title header above the
  scrolling list without changing popover height.
- The Calendar panel's header button uses a calendar glyph and "Open Calendar"
  tooltip instead of `+` ("New Event").

### Fixed

- The clock no longer redraws every second, and neither does the AirPods
  orb.
- Control Center's Bluetooth list shows AirPods' battery.
- A switched AirPods noise mode shows at once instead of snapping back.
- The meeting tile, the calendar card and the join shortcut agree on the
  current meeting: shown until 30 minutes after it starts. The join
  shortcut opens only Meet, Zoom, Teams and Webex links.
- Horizontal meeting tiles match the vertical bar's state colors: green for a
  live joinable call, amber for an imminent meeting, and accent for an
  upcoming meeting with a call link.
- Light Mode status tiles on the bar (microphone, camera, Live Activity
  alerts, live/imminent meetings, muted volume, keyboard mode chip) use a
  solid semantic disc with white ink so icons stay crisp over warm or bright
  wallpapers.
- Dim Inactive Windows shows "Unknown" once the helper has died.
- Hyper hints don't stay up after the helper stops or restarts, and
  scratchpad hints that failed to publish are retried.
- The helper's temporary files (calendar text included) no longer pile up
  after it is killed.
- Two helper instances no longer drop each other's AirPods device.
- The AirPods recipe also finds pods-control in `~/.local/bin`.
- A panel's settings row ("Wi-Fi Settings…") highlights into the panel's
  margin again instead of ending at its text, in Control Center's details
  too.
- With Spotify in Now Playing, Spotifast playing the same song is no longer
  listed as a second player. Otherwise, of two players with the same song,
  the one that plays is listed, and a player just paused stays listed, so
  Play starts that one again.
- A repeating reminder that is still overdue after you complete it shows
  its next date unticked, instead of staying ticked.
- Control Center's battery turns red at 10% or less, as it does elsewhere.
- The meeting card opens on the display you are working on, instead of on
  any of them.
- Right-clicking the microphone opens Sound settings at Input again.
- The microphone tile stays hidden on a Mac without a microphone, even when
  an app such as Spotifast has audio input open.

### mullion-helper

- Battery readings skip iPhones and iPads this Mac doesn't trust, instead
  of asking them to "Trust This Computer?" every minute.
- `mullion-helper-idevices` clears `OPENSSL_*` variables before loading
  libimobiledevice.
- Leaner internals: unused options and a one-use type removed, a
  smaller public API, and warnings are errors in the package itself.

### Development

- The helper's `provider.zsh` is split into a file per reading, each used
  only when its SHA-256 matches the one in `provider.zsh`. `make pin`
  updates those after an edit, and `make install APPROVE=1` shows the diff
  of every file that changed.
- `make install` no longer runs the tests (`make test` and CI do), so it
  takes seconds instead of over a minute.
- `make install` says so when reloading the profile leaves OmniWM on the
  default one, instead of ending as if all went well.
- `make install` refuses to overwrite a copy installed from OmniWM's
  gallery.
- `make install` also installs the AirPods recipe where Community would
  (`~/.config/omniwm/flex`), and `make uninstall` removes it. An unchanged
  recipe is left alone; a changed one waits for **Review…** on
  `mullion-airpods` in Community.
- Helper releases no longer become the repository's "Latest" release.
- `workspace-hooks.luau` is split into six modules, with tests.
- Mullion no longer ships a copy of OmniWM's notifications widget; the
  bar uses OmniWM's own. `quietCalendars` must be a list (the old
  comma-separated string is ignored).
- Four small libs merged into larger ones (`marks`, `sound-settings`,
  `devices`, `wifi-summary`): each widget now loads at most 59 of the 64
  Luau files OmniWM allows, down from 63.
- `make install` runs only the style's checks and tests, not the helper's.
- Control Center's Displays builds its sliders and Night Shift toggle
  directly instead of patching them in afterwards.
- The zsh tests share `tests/lib.zsh`; the amber and gestures lints are
  tests now. CI actions are updated and kept current by Dependabot.

## 0.3.1 (2026-12-13)

Approve **Mullion helper** again after updating, under **Settings > Network
& Permissions > Programs**: its provider changed.

### Fixed

- Mullion's bar tiles no longer redraw every second: OmniWM counts reading
  the time as reading the clock, so each widget now declares how often its
  timed content needs redrawing (once a minute; Live Activity every 5 s).
- Join never opens the call of another event with the same title and start.
- A meeting in both a quiet and an audible calendar still alerts.
- Dim Inactive Windows shows "Unknown" without the helper, instead of
  guessing.
- Brightness sliders keep a dragged or released level to their own display,
  the Displays sliders no longer snap back on release, and scrolling changes
  the Overview's brightness only over the slider.
- Muting and unmuting the microphone quickly no longer drops the second
  press.
- Two devices with the same name (two iPhones, say) each get a battery
  entry.
- Hyper hints show when Hyper is already held as the helper starts.
- The helper's protocol error clears once a matching mullion-helper is
  found.
- `make install` fails when healing the profile fails.

### Release

- Helper releases never replace a published archive (the Homebrew tap pins
  its checksum), and the libimobiledevice load check runs in its own job,
  away from the signing and notary secrets.

## 0.3.0 (2026-12-13)

Needs OmniWM 0.9.5 or later. After every update, OmniWM asks you to approve
**Mullion helper** again under **Settings > Network & Permissions >
Programs**. Until you do, every menu bar tile shows, and the helper's
batteries, meetings and noise control stay idle.

### Changed

- Control Center is one page. Wi-Fi, Bluetooth, Sound, Now Playing and
  Displays open in place from their module, with a Back button.
- Rings show how much is left or done, with no numeral. Amber means "needs
  attention" only.
- Every action has a plain click. Text is 10 pt or more at every bar size.
- Menu bar apps (OmniWM 0.9.5) sit in Mullion's round tiles.
- The README is one page with a table of gestures; every option moved to
  `docs/options.md`.
- New Dark and Light previews.

### Removed (breaking)

Remove these keys from your `shell.luau`; OmniWM ignores them, so stale
ones do nothing.

- The `brightness` widget. Brightness is in Control Center's Displays.
- Control Center's Calendar, Weather and System tabs, and its initial-tab
  option.
- `controls`: `mainLayout` and `batteryPercent`. `mic`: `camera`.
- `live`: `cpuAlert`, `temperatureAlert`, `diskAlert` and `memoryAlert`,
  replaced by one `systemAlerts` switch.
- `alwaysShow` in `notifications`, `control-center`, `omniwm`, `tray` and
  `power`, and `alwaysShowBluetooth` in `controls`. Set the tile to
  **Always** in the helper's options instead.
- Numerals in rings and the volume HUD; the CPU, temperature, disk,
  meeting and weather rings; the headphones' ring on the volume tile; the
  play/pause badge on Now Playing.
- Gestures: middle-click to mute, right-click on Now Playing to play or
  pause, a click on the keycap to switch layouts (it opens the Input Source
  menu), right-click on Control Center's Dark Mode tile, and right-click on
  a workspace overflow cue.

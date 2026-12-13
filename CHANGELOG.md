# Changelog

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

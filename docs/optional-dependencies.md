# Optional dependencies

Mullion needs nothing besides OmniWM. Each extra below is for people who have the device, and takes one command in Terminal:

| You want | Run in Terminal |
| --- | --- |
| [AirPods noise control](#airpods-noise-control-pods-control) | `brew trust --formula raulgg/tap/pods-control; brew install raulgg/tap/pods-control` |
| [iPhone, iPad and Apple Watch batteries](#iphone-ipad-and-apple-watch-batteries-mullion-helper) | `brew trust --formula olujicz/tap/mullion-helper; brew install olujicz/tap/mullion-helper` |
| [Shortcut hints while holding Hyper](#shortcut-hints-mullion-helper) | The same `mullion-helper` |
| [Logitech batteries](#logitech-batteries-openlogi) | `brew install --cask openlogi` |
| [Brightness of monitors macOS can't dim](#external-monitor-brightness-dimmerly) | No command: [download Dimmerly](https://github.com/olujicz/Dimmerly/releases/latest) |
| [Pause music behind a video or call](players.md) | No command: install the recipe **Mullion Players** from **Community** |

Homebrew before version 7 doesn't know `brew trust`; it says so and goes on to the install.

## See what is ready

1. Approve **Mullion helper** under **Settings > Network & Permissions > Programs**. Until then an orb on the bar leads there.
2. Open Control Center on the bar, then **Extras…**. It is also in the Batteries panel, or run `omniwmctl shell trigger controls extras`.

**Extras** lists each tool as Ready, Not installed or Needs attention, with the next step. **Copy Command** copies what to paste in Terminal; Mullion never installs anything itself. A tool you install shows within a minute, with no restart.

## AirPods noise control (pods-control)

An orb in the middle of the bar shows while AirPods are the sound output. Click it for the modes, then pick one. The helper's option **Show AirPods noise control** (`noiseControl`) turns it off. To have noise control in the sound panel instead, see [Noise control in the sound panel](noise-control.md).

## iPhone, iPad and Apple Watch batteries (mullion-helper)

1. Connect the iPhone or iPad by USB once, unlock it and tap **Trust**.
2. To read it without the cable, turn on **Show this iPhone when on Wi-Fi** for it in Finder.
3. When macOS asks to let **Mullion helper** find devices on your local network, choose **Allow**. To change it later: **System Settings > Privacy & Security > Local Network**.

The battery is read every minute over USB and every three minutes over Wi-Fi, since each read wakes the device. An Apple Watch shows while its iPhone is reachable, with the level it last reported to the iPhone.

Homebrew installs [libimobiledevice](https://libimobiledevice.org) along with mullion-helper. If **Extras** says it can't be loaded, run `brew install libimobiledevice`.

## Shortcut hints (mullion-helper)

While you hold Hyper, workspace and scratchpad symbols turn into their shortcut keys (see [Workspace labels](options.md#workspace-labels)). Allow **OmniWM** under **System Settings > Privacy & Security > Input Monitoring**. Hints also work without it, but the helper then checks the keyboard every 25 ms. The helper's option **Show shortcut hints on Hyper hold** (`shortcutHints`) turns them off.

## Logitech batteries (OpenLogi)

Open OpenLogi once, grant **Accessibility** and **Input Monitoring** when macOS asks, and keep it running; it can start at login. OpenLogi replaces Logi Options+: quit and remove Logi Options+, since both drive the same devices. Logitech devices that report their battery over Bluetooth already show without OpenLogi; most, such as the MX Master mice, don't.

## External monitor brightness (Dimmerly)

macOS can set only the built-in display and Apple displays. With Dimmerly, other monitors get a slider in Control Center too:

1. Install the direct download of [Dimmerly](https://github.com/olujicz/Dimmerly), newer than 1.5.1. Earlier versions and the App Store edition have no Local Control.
2. In Dimmerly, turn on **Settings > General > Allow approved apps to control display brightness**.
3. Open Control Center, click **Display**, then **Connect Dimmerly…**. It shows only with a monitor macOS can't dim.
4. The first time, OmniWM asks to let Control Center connect to `127.0.0.1`, which is this Mac itself. Allow it and click **Connect Dimmerly…** again.
5. Dimmerly asks about an app called Mullion. The first click on its window only brings it forward; then choose **Allow**, within two minutes.

What Mullion sends, where its key is kept and how to end its access: [How Mullion uses Dimmerly](dimmerly.md).

## What the approval covers

OmniWM approves the exact contents of the helper's script, `provider.zsh`, which names every other file it loads by its SHA-256. So it asks again only when an update changes one of them. The helper reads what the menu bar shows (see [Mullion helper](options.md#mullion-helper-helper)), meetings' call links from macOS Calendar, and the batteries above. It also runs AirPods noise control and watches the Hyper key.

The approval doesn't cover the tools, which run because you installed them. `mullion-helper` watches the Hyper key and counts as part of OmniWM, so Input Monitoring is OmniWM's to allow; it loads no outside library. `mullion-helper-idevices`, installed with it, reads the batteries. It runs without OmniWM's permissions, and loads libimobiledevice only after checking every library that brings in.

---

Meeting notifications need nothing: a minute before a call, the meeting card opens on the bar. When OmniWM can't show it, a macOS notification comes instead, which only tells; with [terminal-notifier](https://github.com/julienXX/terminal-notifier) (`brew install terminal-notifier`), clicking it joins the call. If none show, allow notifications for Script Editor or terminal-notifier in **System Settings > Notifications**.

# Optional dependencies

Mullion needs nothing besides OmniWM. A few extras light up only when you have the matching devices and install the matching tool:

| You have | Install | You get |
| --- | --- | --- |
| AirPods | [pods-control](https://github.com/raulgg/pods-control) | Noise control on the bar while AirPods are the sound output |
| An external monitor macOS can't dim (DDC) | [Dimmerly](https://github.com/olujicz/Dimmerly), direct download newer than 1.5.1, with Local Control on and Mullion allowed | Its brightness slider in Control Center |
| iPhone, iPad or Apple Watch | [mullion-helper](../helper/README.md) and [libimobiledevice](https://libimobiledevice.org) | Their batteries in the Batteries panel |
| Logitech mouse or keyboard | [OpenLogi](https://github.com/AprilNEA/OpenLogi) | Their batteries in the Batteries panel |
| Meetings with a call link | [terminal-notifier](https://github.com/julienXX/terminal-notifier) | Click the meeting notification to join, when OmniWM can't show the meeting card |
| Music in Spotifast, Spotify or Music, and videos or calls | The recipe **Mullion Players**, from Community | Pause or play the music from Now Playing while a video holds it ([details](players.md)) |
| Want shortcut hints while holding Hyper | [mullion-helper](../helper/README.md) | Workspace and scratchpad shortcut keys on Hyper hold |

Mullion has one helper that OmniWM asks you to approve under **Settings > Network & Permissions > Programs**: **Mullion helper**. The approval covers the helper script's exact contents, so OmniWM asks again only when an update changes `provider.zsh`. That script names every other file it loads by its SHA-256, so a change to one of them asks again too. It reads what the menu bar shows (see [Mullion helper](options.md#mullion-helper-helper)), meetings' call links from macOS Calendar, and the iPhone, iPad, Apple Watch and Logitech batteries. It also runs AirPods noise control and watches the Hyper key for shortcut hints. Without a tool, its part stays idle and nothing else changes. Install a tool later and Mullion picks it up by itself, with no restart: within ten minutes for pods-control, a minute for the others.

OmniWM's approval covers the Mullion helper script, not the tools it runs: like pods-control, `mullion-helper` runs because you installed it. The `mullion-helper` formula installs two programs. `mullion-helper` watches the Hyper key, and `mullion-helper-idevices` reads iPhone, iPad and Apple Watch batteries. macOS counts `mullion-helper` as part of OmniWM, which starts it, so Input Monitoring is OmniWM's to allow. `mullion-helper` loads no outside library. `mullion-helper-idevices` loads Homebrew's libimobiledevice only after checking every library it would load, and runs without OmniWM's permissions.

## AirPods noise control (pods-control)

```sh
brew trust --formula raulgg/tap/pods-control   # Homebrew 7 and later
brew install raulgg/tap/pods-control
```

Approve **Mullion helper**. It draws a noise control orb in the middle of the bar, after the Live Activity, while AirPods are the sound output. Click it to show the modes, then click Noise Cancellation, Adaptive, Transparency or Off. Its option **Show AirPods noise control** (`noiseControl`) turns the orb off. With the OmniFlex recipe **Mullion AirPods** on, noise control sits in the sound panel instead, as in the macOS Sound menu; see [Noise control in the sound panel](noise-control.md). Without pods-control, the volume button still shows the AirPods symbol and the volume, and their battery shows in Batteries.

## External monitor brightness (Dimmerly)

Without Dimmerly, Control Center's Display and Displays set only what macOS can: the built-in display and Apple displays. Other monitors say "Unavailable". With Dimmerly they get a slider too, set over DDC/CI the way Dimmerly sets them:

1. Install the direct download of Dimmerly, newer than 1.5.1. Earlier versions and the App Store edition have no Local Control.
2. In Dimmerly, turn on **Settings > General > Allow approved apps to control display brightness**.
3. In OmniWM, turn on Control Center's option **Control external displays with Dimmerly** (`dimmerly`, see [Other widgets](options.md#other-widgets)).
4. Open Control Center, click **Display**, then **Connect Dimmerly…**.
5. The first time, OmniWM asks to let Control Center connect to `127.0.0.1`, which is this Mac itself. Allow it and click **Connect Dimmerly…** again. To change it later, see **Control Center** under **Settings > Network & Permissions** in OmniWM.
6. Dimmerly asks about an app that calls itself Mullion, from OmniWM. The first click on its window only brings it forward; then choose **Allow**. Open Control Center again if it closed. You have two minutes to answer, and five more for Control Center to pick the approval up.

Mullion never asks for approval by itself, only when you click **Connect Dimmerly…**. After a request you refuse or leave unanswered, Dimmerly takes no new ones for a minute, and longer each time in a row; Displays says when to try again.

Mullion talks to Dimmerly at `127.0.0.1:47321` only while Control Center is open. It reads the levels at most every two seconds; a level you set, by letting go of a slider or scrolling, is sent at once. A display macOS can set stays with macOS. Quit Dimmerly and its monitors go back to "Unavailable" within ten seconds.

Turning Local Control off in Dimmerly only pauses Mullion, which keeps its key and works again once it is back on. To end its access, remove Mullion in Dimmerly under **Settings > General > Local Control**. The next time you open Control Center, Mullion says that Dimmerly no longer accepts its key, drops it and offers **Connect Dimmerly…** again. Turning off Control Center's option only stops Mullion from using Dimmerly; the approval stays until you remove it there.

**Where the key is kept.** Dimmerly gives Mullion a key, and Mullion keeps it with OmniWM's other widget data, in a `.store` file in `~/.local/state/omniwm/shell` (or under `$XDG_STATE_HOME`). OmniWM doesn't encrypt that file or put it in the Keychain, and backups of your home folder include it. Any software running in your account can read it, and so may other accounts on the Mac, depending on the permissions of the file and of the folders above it. Other software could also answer at Dimmerly's port while Local Control isn't running, and be sent the key.

A copied key alone doesn't work from another program: Dimmerly remembers the code signature of the OmniWM you approved and refuses the key from anything else, and from any other account. You can move OmniWM or update it without connecting again, as long as it stays signed by the same developer with the hardened runtime. This isn't protection against all other software in your account. Not stopped are:

- Software that changes Dimmerly's saved settings, where the approved apps are listed.
- Software that gets OmniWM to act for it. Every widget or style in OmniWM counts as OmniWM, so one that OmniWM allows to connect to `127.0.0.1` and that has the key can use it.
- Software with administrator rights.

An OmniWM without a developer's signature, such as one you built yourself, has only the key: any program in your account that copies it can use it. Dimmerly says so when it asks, and in **Settings > General > Local Control**.

If Dimmerly can't check OmniWM's signature, for example because OmniWM was updated while it runs, Mullion keeps its key and tries again. If that lasts, restart OmniWM.

If you think the key was copied, remove Mullion in Dimmerly and connect again.

## iPhone, iPad and Apple Watch batteries (mullion-helper and libimobiledevice)

```sh
brew trust --formula olujicz/tap/mullion-helper   # Homebrew 7 and later
brew install olujicz/tap/mullion-helper libimobiledevice
```

Connect the iPhone by USB once and tap **Trust**. To read it without the cable, also turn on **Show this iPhone when on Wi-Fi** for it in Finder. Approve **Mullion helper**. The first Wi-Fi read asks to find devices on your local network for **Mullion helper**: choose **Allow**. Without it, only USB works. To change it later, see **System Settings > Privacy & Security > Local Network**. Over USB the battery is read every minute; over Wi-Fi every three minutes, since each read wakes the device.

An Apple Watch is read through the iPhone it is paired with. It shows while that iPhone is reachable over USB or Wi-Fi; Bluetooth alone isn't enough. The level is the one the Watch last reported to the iPhone. `mullion-helper idevices` hands the reading to `mullion-helper-idevices`, installed with it, which loads libimobiledevice when it runs. With either one missing, these batteries are left out and nothing else changes.

## Logitech batteries (OpenLogi)

```sh
brew install --cask openlogi
```

Open OpenLogi once and grant **Accessibility** and **Input Monitoring** when macOS asks. Mullion reads batteries from its running agent (`openlogi api devices`), so keep it open; it can start at login. Approve **Mullion helper**. OpenLogi replaces Logi Options+: quit and remove Logi Options+, since both drive the same devices. Logitech devices that report their battery over Bluetooth already show without OpenLogi. macOS doesn't report most of them, such as the MX Master mice.

## Meeting notifications (terminal-notifier)

```sh
brew install terminal-notifier
```

A minute before each meeting with a call, Mullion shows its meeting card with **Join** beside the Live Activity capsule. When OmniWM can't show the card, Mullion posts a macOS notification instead. Plain notifications come from Script Editor and only tell; with terminal-notifier, clicking one opens the call. Allow notifications for Script Editor or terminal-notifier in **System Settings > Notifications** if none show.

## Shortcut hints (mullion-helper)

```sh
brew trust --formula olujicz/tap/mullion-helper   # Homebrew 7 and later
brew install olujicz/tap/mullion-helper
```

While you hold Hyper, workspace and scratchpad symbols turn into their shortcut keys (see [Workspace labels](options.md#workspace-labels)). The Mullion helper runs `mullion-helper watch-hyper` to watch the Hyper key. Allow **OmniWM** under **System Settings > Privacy & Security > Input Monitoring**, since macOS checks the app that starts the helper. With that permission the helper waits for key events. Without it, hints still work, but the helper checks the keyboard every 25 ms. Without mullion-helper, hints still show in OmniWM's keyboard modes, not on Hyper hold. The Mullion helper's option **Show shortcut hints on Hyper hold** (`shortcutHints`) turns them off.

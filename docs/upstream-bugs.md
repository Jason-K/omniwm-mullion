# OmniWM bugs to report

Bugs in OmniWM itself that Mullion works around or runs into, drafted as issues for [OmniNull/OmniWM](https://github.com/OmniNull/OmniWM/issues). Once one is filed, link it here and in [Known issues](known-issues.md).

## A style's component goes missing after its folder is replaced

- **Seen with:** OmniWM 0.9.0, a style installed in `~/.config/omniwm/shell/<style>/` with bar components (`widgets/<name>/component.luau`).
- **What happens:** an install script may move the style folder away and put a new copy in its place. OmniShell then now and then reports `No component named mic is installed`. The bar then shows a warning sign that opens the component's source.
- **Expected:** OmniShell rescans the folder and finds the component, as it does for ordinary widgets.
- **Workaround:** select another profile and then the style again (`omniwmctl shell profile default`, then `omniwmctl shell profile <style>`). Touching the files or selecting the same profile again does not help.
- **Effect on Mullion:** `make install` updates files in place instead of replacing the folder, and `tools/heal.sh` switches profiles when the error shows up anyway.

## `shell toggle` from a click ignores where the click was

- **Seen with:** OmniWM 0.9.0 (build 1e6894dba), a bar widget whose button runs `onClick = "shell toggle <other widget>"`.
- **What happens:** the other widget's panel opens at that widget's own place in the bar, not next to the button clicked. With the other widget hidden (a 1 pt slot, as Mullion's controls pill uses), the panel appears away from the button.
- **Expected:** a toggle started by a click opens the panel next to the element clicked, as `onClick = ui.popout` does.
- **Likely cause:** `ShellWidgetHost.run(_:origin:for:)` handles `.toggle(widget)` with `toggle(widget, on: origin.monitor)`. It drops `origin.anchor`, which `runCommand` fills from the click. `togglePopout(of:on:anchor:)` already takes an explicit anchor, so passing `origin.anchor` through `toggle(_:on:)` would fix it.
- **Workaround:** open the panel as the clicking widget's own popout (`popout = true` with an `onClick` that names the panel in `ctx.state`).
- **Effect on Mullion:** the controls pill shows the batteries, volume and media panels as its own popout. System Stats still opens from its hidden slot above the pill, since its panel is OmniWM's own widget.

## A shown tooltip keeps its old text after the widget renders again

- **Seen with:** OmniWM 0.9.0 (build e264a7037), a bar element whose `help` reports a live value, such as Mullion's volume.
- **What happens:** hover the volume until its tooltip shows "Volume 40%", then scroll to change the volume. The icon updates, but the tooltip keeps saying 40% until the pointer leaves the element.
- **Expected:** the tooltip follows the element's `help`, as the icon does.
- **Likely cause:** `ShellWidgetSurface.updateTooltip(at:)` reads the help text once, when the pointer reaches the element, and only runs again when the pointer moves to another element. `apply` never looks at the tooltip after a render.
- **Fix (not filed yet):** local branch `fix/tooltip-follows-help` in the OmniWM checkout, uncommitted. It reads the text when the tooltip appears and, after each render, shows the new text if the element's help changed. The test `testAShownTooltipFollowsItsHelpAcrossRenders` covers it.
- **Effect on Mullion:** the volume tooltip shows a stale percentage while scrolling.

## `shell toggle` on a widget without a panel breaks the widget

- **Seen with:** OmniWM 0.9.0 (build e264a7037, protocol 24), Mullion's mic, omniwm and tray widgets and OmniWM's own scratchpads widget.
- **What happens:** `omniwmctl shell toggle <widget>` on a widget that has no `popout` function marks the widget as failed, with the error "the widget does not define a popout function". Its bar item turns into a yellow warning sign. In a capsule group the sign sits outside the bar and is cut off at the screen's left edge, and the bar's other items shift to make room. The widget stays failed until another profile is selected and then the style again.
- **Expected:** the command fails and the widget keeps working, or the toggle does nothing.
- **Likely cause:** the host renders the popout view and records the missing-entry error from `ShellRender.cpp` (`missingEntries`) as the widget's own failure, not as the command's.
- **Workaround:** select another profile and then the style again (`omniwmctl shell profile default`, then `omniwmctl shell profile mullion`).
- **Effect on Mullion:** a script or agent that toggles every widget, for example to take screenshots of each panel, leaves warning signs in the bar.

## Notification cards stack their buttons and repeat the sender

- **Seen with:** OmniWM 0.9.0 (build e264a7037), the default style's notifications widget (`widgets/notifications/init.luau`), WhatsApp notifications.
- **What happens:** a card whose text is long enough to collapse shows "Show More" on one line and "Reply" on the next, each left-aligned. WhatsApp cards also show the sender twice: once in small grey text and again as the bold title.
- **Expected:** the buttons share one row, as in macOS Notification Center, and the sender shows once.
- **Likely cause:** `notification()` appends each button as its own row of the card. The sender is skipped only when it equals the title or subtitle exactly (the `seen` table), so a sender that differs by invisible characters, such as direction marks, shows again.
- **Workaround:** none in Mullion; the widget is OmniWM's own.
- **Effect on Mullion:** the notifications panel uses this widget, so its cards show both problems.

## A style cannot tell that Increase Contrast is on

- **Seen with:** OmniWM 0.9.5 (build ecc0cf6de), macOS Accessibility > Display > Increase Contrast.
- **What happens:** OmniWM's own tab rail and hover cards draw stronger borders and fills when Increase Contrast is on (`TabRailGeometry.swift`, `TabRailHoverCard.swift`). A style has no way to read the setting: neither `ctx.data` nor `ctx.select` carries it, so a style's hairlines and translucent fills stay as faint as ever.
- **Expected:** the setting in `ctx.data` (for example `ctx.data.accessibility.increaseContrast`), redrawing widgets when it changes, as OmniWM already does for Reduce Motion and Reduce Transparency on its own side.
- **Workaround:** none.
- **Effect on Mullion:** the 12% separators (`glass.SEPARATOR`), inset hairlines and grey secondary symbols keep their low contrast for people who asked for more.

## A paused app still counts as playing in the volume mixer

- **Seen with:** OmniWM 0.9.5 (build ecc0cf6de), Spotifast paused from its own controls, in Mullion's Sound panel (`ctx.data.audioApps`).
- **What happens:** the paused app stays `playing = true`. At 100% volume it should drop out of the mixer, and Mullion would dim its icon and name; it stays listed at full strength instead.
- **Expected:** `playing` turns false while the app is paused.
- **Likely cause:** `AppAudioProcess.all()` (`AppVolumeMixer.swift`) reads `playing` from `kAudioProcessPropertyIsRunningOutput`. Players that keep their audio output open while paused stay "running". Now Playing already knows the app is paused (`ctx.data.media.playing`), so OmniWM could take that for the app whose bundle matches `media.bundle`.
- **Workaround:** `audio.model` (`lib/audio.luau`) dims the app Now Playing reports as paused (`media.bundle`). It keeps the row, since a browser with a paused video may still play sound from another tab. Other paused apps, which Now Playing does not show, still count as playing.
- **Effect on Mullion:** a paused app at 100% stays in the Sound panel's list (dimmed, if Now Playing shows it) instead of leaving it.

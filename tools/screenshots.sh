#!/bin/sh
# shellcheck shell=sh
# SPDX-License-Identifier: GPL-2.0-only
# Copyright (C) 2026 olujicz
#
# Takes the README and docs screenshots of the installed style:
#   tools/screenshots.sh [out-dir]
# It stages a neutral desktop for about half a minute, then puts everything
# back, also when it fails or is stopped:
#   - switches the main display to an empty workspace and opens Calculator
#     there, so no window with private content is behind the glass
#   - opens two apps on another empty workspace, so the bar shows how an
#     inactive workspace looks; other workspaces show their app icons too
#   - hides desktop icons and desktop widgets
#   - publishes a made-up meeting for the meeting card
# It takes the whole bar docked and in auto-hide, each in dark and light, for
# the READMEs, and the Community previews: wide crops of the bar with the
# panel beside it (see W and H below). Look through every PNG before you
# commit it: the clock and the bar's tiles are real.
set -eu
# shellcheck source=tools/ctl.sh
. "$(dirname "$0")/ctl.sh"

out=${1:-${TMPDIR:-/tmp}/mullion-screenshots}
mkdir -p "$out"
here=$(cd "$(dirname "$0")" && pwd)
config=$(python3 -c 'import os,sys; print(os.path.realpath(sys.argv[1]))' "$HOME/.config/omniwm/shell/shell.luau")
# Every Community preview is W x H points, 2:1: the gallery fits each into a
# strip 160 points high, so a tall shot of the bar shrinks to a sliver.
W=800
H=400
APPS="com.apple.calculator" # only: Chess titles its window with your name, Font Book lists your languages
# The first two of these that are not running go on an inactive workspace,
# where only their icons show; a running one would switch to its own.
INACTIVE_APPS="com.apple.iCal com.apple.Maps com.apple.weather com.apple.Stickies"

die() { echo "screenshots: $*" >&2; exit 1; }

command -v jq >/dev/null || die "needs jq"
command -v magick >/dev/null || die "needs ImageMagick (brew install imagemagick)"
ioreg -n Root -d1 -a | grep -A1 CGSSessionScreenIsLocked | grep -q true &&
    die "the screen is locked; unlock it first"
ctl ping >/dev/null || die "OmniWM doesn't answer omniwmctl"

displays=$(ctl query displays --format json)
main=$(printf '%s' "$displays" | jq -c '.result.payload.displays[] | select(.isMain)')
[ -n "$main" ] || die "no main display"
bar=$(printf '%s' "$main" | jq -c '.barFrames[0] // empty')
[ -n "$bar" ] || die "no Mullion bar on the main display"
screen_h=$(printf '%s' "$main" | jq '.frame.height')
bar_x=$(printf '%s' "$bar" | jq '.x - 0')
bar_w=$(printf '%s' "$bar" | jq '.width')
bar_h=$(printf '%s' "$bar" | jq '.height')
bar_top=$(printf '%s' "$bar" | jq --argjson sh "$screen_h" '$sh - .y - .height')
back_ws=$(printf '%s' "$main" | jq -r '.activeWorkspace.number')
display_id=$(printf '%s' "$main" | jq -r '.id')
empties=$(ctl query workspaces --format json | jq -r --arg d "$display_id" \
    '[.result.payload.workspaces[] | select(.display.id == $d and .counts.total == 0 and (.isVisible | not)) | .number] | .[0:2] | join(" ")')
empty_ws=${empties%% *}
inactive_ws=${empties#* }
[ -n "$empty_ws" ] && [ "$inactive_ws" != "$empties" ] || die "needs two empty workspaces on the main display"

was_dark=$(osascript -e 'tell application "System Events" to tell appearance preferences to get dark mode')
hide_widgets=$(defaults read com.apple.WindowManager StandardHideWidgets 2>/dev/null || echo unset)
create_desktop=$(defaults read com.apple.finder CreateDesktop 2>/dev/null || echo unset)
running=""
for app in $APPS; do
    [ "$(osascript -e "application id \"$app\" is running")" = true ] && running="$running $app"
done
inactive=""
count=0
for app in $INACTIVE_APPS; do
    [ "$count" -lt 2 ] || break
    [ "$(osascript -e "application id \"$app\" is running")" = true ] && continue
    inactive="$inactive $app"
    count=$((count + 1))
done
[ "$count" -eq 2 ] || die "needs two of these apps not running: $INACTIVE_APPS"
APPS="$APPS$inactive" # restore quits them: they were not running
backup=$(mktemp -d) # private (0700): restore reads only from here
cp "$config" "$backup/shell.luau"

set_dark() {
    osascript -e "tell application \"System Events\" to tell appearance preferences to set dark mode to $1" >/dev/null
}

restore_default() { # domain key value-or-unset
    if [ "$3" = unset ]; then
        defaults delete "$1" "$2" 2>/dev/null || true
    else
        # defaults read prints a boolean as 1 or 0, which -bool refuses.
        case "$3" in 1) set -- "$1" "$2" true ;; 0) set -- "$1" "$2" false ;; esac
        defaults write "$1" "$2" -bool "$3"
    fi
}

restore() {
    set +e
    sh "$here/scenario.sh" clear >/dev/null 2>&1
    # Written over, not moved: a linked shell.luau stays a link.
    cat "$backup/shell.luau" >"$config" && rm -rf "$backup"
    restore_default com.apple.finder CreateDesktop "$create_desktop"
    restore_default com.apple.WindowManager StandardHideWidgets "$hide_widgets"
    killall Finder 2>/dev/null
    for app in $APPS; do
        case " $running " in *" $app "*) ;; *) osascript -e "quit app id \"$app\"" 2>/dev/null ;; esac
    done
    set_dark "$was_dark"
    ctl command switch-workspace "$back_ws" >/dev/null
    echo "Desktop restored."
}
trap restore EXIT
trap 'exit 130' INT TERM HUP

# Stage the neutral desktop.
defaults write com.apple.finder CreateDesktop -bool false
defaults write com.apple.WindowManager StandardHideWidgets -bool true
killall Finder 2>/dev/null || true
ctl command switch-workspace "$inactive_ws" >/dev/null
for app in $inactive; do
    open -b "$app"
done
sleep 3
ctl command switch-workspace "$empty_ws" >/dev/null
open -b com.apple.calculator
sleep 3

# Windows on every workspace (OmniWM's Community window, say) would show in
# the previews beside the bar.
in_view=$(osascript -l JavaScript -e "ObjC.import('CoreGraphics');
    const all = ObjC.castRefToObject(\$.CGWindowListCopyWindowInfo(\$.kCGWindowListOptionOnScreenOnly | \$.kCGWindowListExcludeDesktopElements, 0));
    const names = [];
    for (let i = 0; i < all.count; i++) {
        const w = ObjC.deepUnwrap(all.objectAtIndex(i)), b = w.kCGWindowBounds;
        if (w.kCGWindowLayer === 0 && w.kCGWindowOwnerName !== 'Calculator'
            && b.X < $bar_x + $W && b.X + b.Width > $bar_x + $bar_w && b.Y < $bar_top + $bar_h && b.Y + b.Height > $bar_top)
            names.push(w.kCGWindowOwnerName + (w.kCGWindowName ? ' (' + w.kCGWindowName + ')' : ''));
    }
    names.join(', ')")
[ -z "$in_view" ] || die "close or move these windows, which would show beside the bar: $in_view"

# Each is cropped from a strip of the screen as tall as the bar, W points wide.
strips=$(mktemp -d)
strip() { # name
    screencapture -x -R"$bar_x,$bar_top,$W,$bar_h" "$strips/$1.png"
}
crop() { # name strip top [width height], in points
    px=$(magick identify -format %w "$strips/$2.png")
    s=$((px / W))
    magick "$strips/$2.png" -crop "$((${4:-$W} * s))x$((${5:-$H} * s))+0+$(($3 * s))" +repage "$out/$1.png"
}
bar() { # name: the whole bar, for the READMEs
    screencapture -x -R"$bar_x,$bar_top,$bar_w,$bar_h" "$out/$1.png"
    echo "$out/$1.png"
}

set_dark true
sleep 2
bar dark
strip docked-dark
crop workspaces docked-dark 0 $((W * 3 / 4)) $((H * 3 / 4)) # closer: the top has little beside it
echo "$out/workspaces.png"
set_dark false
sleep 2
bar light
strip docked-light
set_dark true
sleep 2

# The Sound panel, not Control Center: Control Center shows the Wi-Fi name.
ctl shell trigger controls volume >/dev/null
sleep 2
strip sound
crop sound sound $((bar_h - H))
echo "$out/sound.png"
ctl shell trigger controls volume >/dev/null
sleep 1

TITLE="Team sync" sh "$here/scenario.sh" alert >/dev/null
sleep 2
strip meeting
crop meeting-card meeting $(((bar_h - H) / 2))
echo "$out/meeting-card.png"
sh "$here/scenario.sh" clear >/dev/null
ctl shell toggle live >/dev/null 2>&1 || true
sleep 1

# Auto-hide, the bar's other mode (tools/autohide.sh), revealed by holding the
# pointer at the screen's edge in the bar's empty middle.
OMNIWM_SHELL_CONFIG=$config sh "$here/autohide.sh" on >/dev/null
sleep 2
osascript -l JavaScript -e "ObjC.import('CoreGraphics'); \$.CGEventPost(\$.kCGHIDEventTap,
    \$.CGEventCreateMouseEvent(null, \$.kCGEventMouseMoved, { x: $bar_x + 1, y: $bar_top + $bar_h / 2 }, 0))" >/dev/null
sleep 2
bar autohide-dark
strip autohide-dark
set_dark false
sleep 2
bar autohide-light
strip autohide-light

# The bar's bottom in all four looks, side by side: docked and auto-hide, in
# Dark and Light.
for look in docked-dark docked-light autohide-dark autohide-light; do
    crop "bottom-$look" "$look" $((bar_h - H)) $((W / 4))
    mv "$out/bottom-$look.png" "$strips/"
done
magick "$strips/bottom-docked-dark.png" "$strips/bottom-docked-light.png" \
    "$strips/bottom-autohide-dark.png" "$strips/bottom-autohide-light.png" +append "$out/appearances.png"
echo "$out/appearances.png"
rm -rf "$strips"

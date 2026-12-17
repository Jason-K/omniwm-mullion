#!/bin/zsh
# SPDX-License-Identifier: GPL-2.0-only
# Copyright (C) 2026 olujicz
#
# Tests for the Flex recipe's pods-control wrapper (flex/mullion-airpods,
# PODS): the /bin/sh script, read from the recipe, run with a pods-control
# stand-in, passes --device with the name in the helper's device file
# exactly as written, and nothing more without the file.
# Run: zsh tests/flex-airpods.test.zsh

setopt no_unset pipe_fail
ROOT=${0:A:h:h}
WORK=$(mktemp -d -t mullion-test) || exit 1
trap 'rm -rf $WORK' EXIT
source ${0:A:h}/lib.zsh

# The script between [[ and ]] in the recipe's PODS.
recipe=$(<$ROOT/flex/mullion-airpods/init.luau)
check "PODS runs sh" "$(grep -c '^local PODS = { "/bin/sh", "-c", \[\[' <<<$recipe)" "1"
wrapper=${${recipe#*\[\[}%%\]\]*}
# Its first line looks in Homebrew's folders only, by full path, where a
# real pods-control may be: checked as text, then replaced, so the stand-in
# is what runs.
check "Homebrew folders only" "${wrapper%%$'\n'*}" 'for pods in /opt/homebrew/bin/pods-control /usr/local/bin/pods-control; do [ -x "$pods" ] && break; pods=; done'
check "no PATH" "$(grep -c 'PATH\|\.local/bin\|exec pods-control' <<<$wrapper)" "0"
body="pods=$WORK/bin/pods-control
${wrapper#*$'\n'}"

# pods-control stand-in: prints each argument in brackets.
mkdir -p $WORK/bin
print -r -- '#!/bin/sh
printf "[%s]" "$@"' >|$WORK/bin/pods-control
chmod +x $WORK/bin/pods-control

# Runs the wrapper as the recipe does: $0 pods-control, then the arguments.
pods() {
    HOME=$WORK/home PATH=$WORK/bin:/usr/bin:/bin /bin/sh -c $body pods-control "$@"
}

mkdir -p $WORK/home/Library/Caches/mullion
DEVICE=$WORK/home/Library/Caches/mullion/airpods-device
print -rn -- 'Zoe'"'"'s "Pods" Pro  2' >|$DEVICE
check "device file" "$(pods listening-mode set off)" \
    '[--device][Zoe'"'"'s "Pods" Pro  2][listening-mode][set][off]'
rm -f $DEVICE
check "no device file" "$(pods listening-mode set off)" '[listening-mode][set][off]'
: >|$DEVICE
check "empty device file" "$(pods conversation-awareness set on)" '[conversation-awareness][set][on]'

# The whole wrapper never runs a pods-control from ~/.local/bin or PATH,
# which anything running as the user can write to: without one in
# Homebrew's folders it exits 127. Those folders are pointed elsewhere, so a
# real pods-control there is not found.
mkdir -p $WORK/home/.local/bin
print -r -- '#!/bin/sh
printf "local[%s]" "$@"' >|$WORK/home/.local/bin/pods-control
chmod +x $WORK/home/.local/bin/pods-control
cp $WORK/home/.local/bin/pods-control $WORK/bin/pods-control-path
nohome=${${wrapper//\/opt\/homebrew\/bin/$WORK/none}//\/usr\/local\/bin/$WORK/none}
out=$(HOME=$WORK/home PATH=$WORK/home/.local/bin:/usr/bin:/bin /bin/sh -c $nohome pods-control status)
check "~/.local/bin and PATH not used" "$? $out" "127 "
# One in Homebrew's folder is run by its full path.
mkdir -p $WORK/brew
cp $WORK/home/.local/bin/pods-control $WORK/brew/pods-control
inbrew=${wrapper//\/opt\/homebrew\/bin/$WORK/brew}
check "Homebrew's found" "$(HOME=$WORK/home PATH=/usr/bin:/bin /bin/sh -c $inbrew pods-control status)" 'local[status]'

finish flex-airpods

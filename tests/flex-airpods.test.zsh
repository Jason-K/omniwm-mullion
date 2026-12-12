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
failures=0

check() { # name got want
    if [[ $2 != $3 ]]; then
        (( failures++ ))
        print -r -- "FAIL $1: got [$2], want [$3]"
    fi
}

# The script between [[ and ]] in the recipe's PODS.
recipe=$(<$ROOT/flex/mullion-airpods/init.luau)
check "PODS runs sh" "$(grep -c '^local PODS = { "/bin/sh", "-c", \[\[' <<<$recipe)" "1"
wrapper=${${recipe#*\[\[}%%\]\]*}
# Its first line puts Homebrew first on PATH, where a real pods-control may
# be: checked as text, then left out, so the stand-in is found.
check "Homebrew on PATH" "${wrapper%%$'\n'*}" 'PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"'
body=${wrapper#*$'\n'}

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

if (( failures )); then
    print -r -- "flex-airpods: $failures failed"
    exit 1
fi
print "flex-airpods: ok"

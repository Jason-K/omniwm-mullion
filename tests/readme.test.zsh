#!/bin/zsh
# SPDX-License-Identifier: GPL-2.0-only
# Copyright (C) 2026 olujicz
#
# The style's README stays short: under a word budget, one gesture table
# for the bar, and no widget options (they live in docs/options.md, which
# names every option a widget or the helper offers). The table's
# right-click column is filled for exactly the tiles that have a right-click
# (tools/lint-gestures.zsh keeps each one a plain click away), and every
# link into this repository points at a file that exists.
# Run: zsh tests/readme.test.zsh

setopt no_unset pipe_fail
ROOT=${0:A:h:h}
STYLE=$ROOT/styles/mullion
README=$STYLE/README.md
OPTIONS=$ROOT/docs/options.md
WORDS=1000
failures=0

check() { # name got want
    if [[ $2 != $3 ]]; then
        (( failures++ ))
        print -r -- "FAIL $1: got [$2], want [$3]"
    fi
}

words=$(wc -w < $README | tr -d ' ')
check "README at most $WORDS words" $(( words <= WORDS )) 1

# Option titles: every title in a widget's settings.luau, and in the
# helper manifest's options block.
titles=$(
    { cat $STYLE/widgets/*/settings.luau
      awk '/^    options = \{/ { on = 1 } on' $STYLE/widgets/helper/component.manifest.luau
    } | sed -n -E 's/^[[:space:]]*title = "(.*)",$/\1/p' | sort -u)
check "option titles found" $(( $(print -r -- $titles | wc -l) >= 30 )) 1
[[ -f $OPTIONS ]] || { (( failures++ )); print -r -- "FAIL docs/options.md missing"; }
for title in ${(f)titles}; do
    [[ -f $OPTIONS ]] && ! grep -qF -- "**$title**" $OPTIONS &&
        { (( failures++ )); print -r -- "FAIL docs/options.md lacks **$title**"; }
    grep -qF -- "$title" $README &&
        { (( failures++ )); print -r -- "FAIL README still names the option \"$title\""; }
done

# One table: the gesture table.
header='| Tile | Click | Scroll | Right-click |'
check "one table header" "$(grep -cF -- '| ---' $README)" 1
check "gesture table header" "$(grep -cF -- $header $README)" 1
rows=$(awk -v h=$header '$0 == h { on = 1; next } on && /^\| ---/ { next } on && /^\|/ { print; next } on { exit }' $README)
check "gesture table rows" $(( $(print -r -- $rows | grep -c .) >= 10 )) 1
# Tiles whose last cell is not "—", by their first cell.
with=$(print -r -- $rows | awk -F'|' '{ t = $2; r = $5; gsub(/^ +| +$/, "", t); gsub(/^ +| +$/, "", r); if (r != "—") print t }' | sort | tr '\n' ',')
check "tiles with a right-click" $with "Battery,Keep Awake,Meeting countdown,Menu bar apps,Microphone,Notifications,OmniWM,Volume,Workspaces,"

# Links into this repository resolve to a file.
for link in ${(f)"$(grep -oE 'https://github.com/olujicz/omniwm-mullion/(blob|tree)/main/[^)#]+' $README | sort -u)"}; do
    target=${link#https://github.com/olujicz/omniwm-mullion/*/main/}
    [[ -e $ROOT/$target ]] || { (( failures++ )); print -r -- "FAIL README links to missing $target"; }
done
grep -qF 'blob/main/docs/options.md' $README ||
    { (( failures++ )); print -r -- "FAIL README does not link docs/options.md"; }

if (( failures )); then
    print -r -- "readme: $failures failed"
    exit 1
fi
print -r -- "readme: ok"

#!/bin/zsh
# SPDX-License-Identifier: GPL-2.0-only
# Copyright (C) 2026 olujicz
#
# Tests for tools/approve.sh: it carries an existing approval of the
# helper's provider.zsh forward to the installed copy, and changes nothing
# else in settings.luau; it never approves a script that was not approved
# from that folder, nor a denied one, nor one of several matching entries.
# Run: zsh tests/approve.test.zsh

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

sha() { shasum -a 256 $1 | cut -d ' ' -f 1 }

DEST=$WORK/shell/mullion
BACKUPS=$WORK/shell/.backups
export OMNIWM_SETTINGS=$WORK/settings.luau
mkdir -p $DEST/widgets/helper $BACKUPS/make-mullion-1/widgets/helper
print -r -- 'echo old' >|$BACKUPS/make-mullion-1/widgets/helper/provider.zsh
print -r -- 'echo new' >|$DEST/widgets/helper/provider.zsh
OLD=$(sha $BACKUPS/make-mullion-1/widgets/helper/provider.zsh)
NEW=$(sha $DEST/widgets/helper/provider.zsh)
OTHER=$(print -r -- other | shasum -a 256 | cut -d ' ' -f 1)

# settings.luau as OmniWM writes it: entry <name> <source> <sha> <denied>.
entry() {
    print -r -- "            {
                command = {
                    \"provider.zsh\",
                },
                denied = $4,
                name = \"$1\",
                sha256 = \"$3\",
                source = \"$2\",
            },"
}
settings() { # entries...
    print -r -- "return {
    shellPermissions = {
        programs = {
$*
        },
    },
}" >|$OMNIWM_SETTINGS
}
approve() { sh $ROOT/tools/approve.sh ${1:-approve} $DEST $BACKUPS </dev/null }
# settings.luau as it is now, through cat, so a missing file fails a check
# instead of reading as empty on both sides of it.
contents() {
    if [[ -f $OMNIWM_SETTINGS ]]; then
        cat -- $OMNIWM_SETTINGS
    else
        print -r -- "(no $OMNIWM_SETTINGS)"
    fi
}

# Carried forward: only this entry's SHA-256 changes, the diff is shown.
settings "$(entry helper $DEST/widgets/helper $OLD false)
$(entry helper /elsewhere/widgets/helper $OTHER false)"
chmod 600 $OMNIWM_SETTINGS
original=$(contents)
out=$(approve)
check "approved" "$?" "0"
check "diff shown" "$(grep -c '^+echo new' <<<$out)" "1"
check "new SHA-256 written" "$(grep -c "sha256 = \"$NEW\"" $OMNIWM_SETTINGS)" "1"
check "old SHA-256 gone" "$(grep -c "sha256 = \"$OLD\"" $OMNIWM_SETTINGS)" "0"
check "only the SHA-256 changed" "$(sed "s/$NEW/$OLD/" $OMNIWM_SETTINGS)" "$original"
check "other entry kept" "$(grep -c "sha256 = \"$OTHER\"" $OMNIWM_SETTINGS)" "1"
check "entry shape kept" "$(grep -c 'provider.zsh' $OMNIWM_SETTINGS)" "2"
check "mode kept" "$(stat -f %Lp $OMNIWM_SETTINGS)" "600"
check "no temporary left" "$(ls -A $WORK | grep -c '^\.settings')" "0"
before=$(contents)
check "settings read" "$(( ${#before} > 0 ))" "1"
out=$(approve)
check "already approved: quiet" "$out" ""
check "already approved: unchanged" "$(contents)" "$before"

# check only tells, and writes nothing.
settings "$(entry helper $DEST/widgets/helper $OLD false)"
before=$(contents)
check "settings read" "$(( ${#before} > 0 ))" "1"
out=$(approve check)
check "check tells" "$(grep -c 'APPROVE=1' <<<$out)" "1"
check "check writes nothing" "$(contents)" "$before"

# Never approved from this folder: nothing written.
settings "$(entry helper /elsewhere/widgets/helper $OLD false)"
before=$(contents)
check "settings read" "$(( ${#before} > 0 ))" "1"
approve >/dev/null
check "other folder: unchanged" "$(contents)" "$before"
settings "$(entry signpost $DEST/widgets/helper $OLD false)"
before=$(contents)
check "settings read" "$(( ${#before} > 0 ))" "1"
approve >/dev/null
check "other program: unchanged" "$(contents)" "$before"

# Denied: left denied.
settings "$(entry helper $DEST/widgets/helper $OLD true)"
before=$(contents)
check "settings read" "$(( ${#before} > 0 ))" "1"
out=$(approve)
check "denied: unchanged" "$(contents)" "$before"
check "denied: said" "$(grep -c denied <<<$out)" "1"

# Two matching entries: refused.
settings "$(entry helper $DEST/widgets/helper $OLD false)
$(entry helper $DEST/widgets/helper $OTHER false)"
before=$(contents)
check "settings read" "$(( ${#before} > 0 ))" "1"
approve >/dev/null 2>&1
check "ambiguous: fails" "$?" "1"
check "ambiguous: unchanged" "$(contents)" "$before"

# No backup holds the approved copy: approved, without a diff.
settings "$(entry helper $DEST/widgets/helper $OTHER false)"
out=$(approve)
check "no backup: said" "$(grep -c 'no diff' <<<$out)" "1"
check "no backup: approved" "$(grep -c "sha256 = \"$NEW\"" $OMNIWM_SETTINGS)" "1"

# No settings file: nothing to do.
rm -f $OMNIWM_SETTINGS
approve >/dev/null
check "no settings: ok" "$?" "0"
check "no settings: none made" "$([[ -e $OMNIWM_SETTINGS ]] && print yes || print no)" "no"

if (( failures )); then
    print -r -- "approve: $failures failed"
    exit 1
fi
print -r -- "approve: ok"

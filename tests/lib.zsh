# SPDX-License-Identifier: GPL-2.0-only
# Copyright (C) 2026 olujicz
#
# Shared by the zsh tests: source it, call check for each assertion, and
# finish <name> at the end (exits 1 if any check failed).

failures=0

check() { # name got want
    if [[ $2 != $3 ]]; then
        (( failures++ ))
        print -r -- "FAIL $1: got [$2], want [$3]"
    fi
}

finish() { # name
    if (( failures )); then
        print -r -- "$1: $failures failed"
        exit 1
    fi
    print -r -- "$1: ok"
}

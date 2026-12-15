#!/bin/zsh
# SPDX-License-Identifier: GPL-2.0-only
# Copyright (C) 2026 olujicz
#
# OmniShell provider for the helper component: one program, so Mullion asks
# for one approval. It publishes its readings as shell values (omniwmctl
# shell set: mullion.menubar, mullion.idevices, mullion.logitech,
# mullion.meetings, mullion.hyper, mullion.scratchpadHints and
# mullion.dimming), which widgets
# read from ctx.data.vars, since a component's provider state is not visible
# to them:
#
# mullion.menubar, within MENU_POLL seconds of a change, else every MENU_KEEP
# seconds:
#   {"autohide": bool, "items": {"wifi": bool, "bluetooth": bool, "omniwm": bool},
#    "modes": {<tile>: "auto" | "always" | "never"}, "at": seconds}
#   autohide: macOS hides the menu bar on the desktop (_HIHideMenuBar, set
#   by Automatically hide and show the menu bar: Always). items: whether Wi-Fi and Bluetooth show in the menu
#   bar (Control Center settings) and whether OmniWM shows its icon
#   (statusBar.showIcon in ~/.config/omniwm/settings.luau). modes: the
#   component's options, from OMNIWM_PROVIDER_OPTIONS (OmniWM restarts the
#   provider when they change); widgets cannot read a component's options
#   either. at: when it was read (Unix seconds); widgets treat a reading over
#   150 s old as gone. When the provider stops it publishes {"off": true},
#   so every tile shows again. It is checked every few seconds, but starts
#   its two processes (defaults) only when a preferences file it reads from
#   changed, or every MENU_REREAD seconds in case macOS has not written it
#   yet, and reads settings.luau only when it changed.
#
# mullion.dimming, within MENU_POLL seconds of a change: {"enabled": bool},
#   whether OmniWM's Dim Inactive Windows is on, for the Control Center
#   tile. Shell widgets cannot read it, so it is read with omniwmctl query
#   inactive-dimming, only when settings.luau changed: OmniWM saves the
#   setting there whichever way it is turned on or off. A query that failed
#   is tried again after DIMMING_RETRY seconds, or at once when
#   settings.luau changes again.
#
# mullion.idevices, read every DEVICE_POLL seconds, sent when it changed or
# every DEVICE_KEEP seconds: the battery of every iPhone and iPad reachable
# over USB or Wi-Fi, and of the Apple Watches paired with each iPhone (kind
# "watch"), read by mullion-helper idevices with libimobiledevice (brew
# install olujicz/tap/mullion-helper libimobiledevice):
#   {"error": null | "not-installed", "devices": [{id, name, kind, level, charging}]}
#   A device must have trusted this Mac once over USB; for Wi-Fi, also turn
#   on "Show this iPhone when on Wi-Fi" in Finder.
#   Devices over Wi-Fi are read every WIFI_POLL seconds, as each read wakes
#   the device's radio.
#
# mullion.logitech, read and sent as mullion.idevices: the batteries of the
# Logitech devices OpenLogi (brew install --cask openlogi) sees, through its
# JSON API (openlogi api devices); the OpenLogi app must be running:
#   {"error": null | "not-installed" | "not-running", "devices": [{name, kind, level, charging}]}
#
# Both device readings run in the background (start_job), so a device that
# drops off Wi-Fi delays neither the menu bar, meeting alerts nor actions.
#
# mullion.meetings, within MEETING_POLL seconds of a change in Calendar's
# database, else every MEETING_REQUERY seconds: the video-call link of each
# meeting still on or starting within 36 hours (one without an end counts as
# on for ENDLESS seconds after it starts), read from macOS Calendar's
# database (OmniWM's Full Disk Access covers this helper), for the calendar
# panel's Join buttons:
#   {"at": seconds, "meetings": [{start, finish, end, title, calendar, url}]}
#   When the database cannot be read, the reading says so, with no meetings:
#   {"at": seconds, "error": "no-access" | "query-failed", "meetings": []}
#   no-access: OmniWM's Full Disk Access does not reach the helper;
#   query-failed: the query or meetings.jq failed.
#   start, finish: Unix seconds, as OmniWM's calendar events give them; end:
#   when the meeting is over (finish, or ENDLESS after start without a
#   valid finish, see meetings.jq). A
#   minute before each one starts, the helper shows Mullion's meeting card,
#   like a Calendar notification with Join, beside the Live Activity capsule
#   of the focused display (it publishes the meeting as mullion.alert and
#   asks the capsule to open its panel with "shell trigger live alert"; see
#   lib/mullion/meetings.luau), or when
#   OmniWM cannot show it, a macOS notification (click to join with
#   terminal-notifier). The card shows one meeting: others starting at the
#   same time get a notification. url: see
#   meetings.jq (the running and soonest meetings that fit in 3,800 bytes,
#   under OmniWM's 4,096-byte limit for a shell value; at most 50). item:
#   the event's identifier, so Join goes with that event alone (see
#   links.luau); each event is its own entry, the same invite in two
#   calendars included. Cancelled and all-day events, and
#   meetings you declined, are left out (see calendar_filters). calendar: the
#   calendar's name; meetings in the calendars named in the quietCalendars
#   option (a list of names, any case; an older comma-separated string still
#   works) keep their Join button but get no alert: an invite in a quiet
#   and another calendar still alerts, once. Meetings already alerted
#   are remembered for a day in $CACHE/alerted (a private folder; a digest
#   of each meeting's start and link, never the link, which often carries
#   the passcode), so a restart of the provider
#   (OmniWM restarts it when an option changes) does not alert again; the
#   file is read and written under a lock, so two helper instances (two bars
#   or profiles) alert each meeting once.
#
# AirPods noise control, for the orb the helper draws on the bar
# (lib/mullion/airpods.luau): sent as the provider's "mode" state and in the
# answers to its actions. pods-control (brew install raulgg/tap/pods-control) is read every
# AIRPODS_POLL seconds while AirPods are connected, only every
# AIRPODS_IDLE_POLL seconds while not (the helper sends airpods-refresh when
# AirPods connect or become the sound output, so they show at once, and
# they are read every AIRPODS_POLL seconds for a minute after), and every
# AIRPODS_MISSING_POLL seconds while it is not installed, in the background
# like the device readings:
#   {"device": name, "mode": id, "modes": [id], "error": null | "not-installed" | ...,
#    "conversationAwareness": "on" | "off" (when the AirPods report it), "at": seconds}
# Actions: airpods-refresh {device?} reads it now, airpods-set {mode, device?}
# switches the mode. The device name is remembered and passed on, which
# matters when more than one pair is connected. Turned off (no pods-control
# runs) when noise control is off in the options.
# Conversation Awareness takes a second pods-control run, so it is read
# only when the mode reading changed (another pair, mode or error), after
# an action, and when the reading is due to be sent again (below);
# otherwise the last value is kept in the reading.
# The same reading goes out as the shell value mullion.airpods for the
# sound panel (lib/mullion/noise-control.luau), which cannot read the
# provider's state. It is sent when it changes and at least every
# AIRPODS_REPUBLISH seconds while AirPods answer (a reading without them is
# sent again with each idle reading), and {"off": true} when the provider
# stops.
# The pair it was read from is also written to $CACHE/airpods-device, for
# the Flex recipe flex/mullion-airpods: its commands cannot read shell
# values, and without --device pods-control could set another pair.
#
# libimobiledevice, OpenLogi and pods-control are optional and looked up again now and then
# while missing, so installing them later works without restarting OmniWM.
# Protocol: JSON Lines over stdin/stdout, built and parsed with jq (macOS 15
# and later ship /usr/bin/jq; without any jq the provider reports an error
# and exits). Shell values are published with omniwmctl; only the AirPods
# "mode" goes out as provider state, plus "error" for a problem the
# provider cannot work around.
#
# OmniWM's approval covers this file's bytes only, so the files it loads
# (status-icon.awk, shortcuts.awk, meetings.jq) are copied into the private
# temporary folder at start and used only when their SHA-256 matches
# SOURCE_SHA256 below; a changed file is reported as the "error" state.
# After editing one of them, update its hash here (tests/helper.test.zsh
# checks they match).
#
# tests/helper.test.zsh sources this file: the loop at the end runs only when
# it is run as a program.

setopt no_unset pipe_fail
typeset -F SECONDS
zmodload zsh/datetime
zmodload zsh/zselect
zmodload zsh/system
zmodload zsh/parameter # jobstates

zmodload -F zsh/stat b:zstat
# Built-in rm, mv and mkdir: the loop and the background readings use them
# often, and each external one would start a process.
zmodload -F zsh/files b:rm b:mv b:mkdir

JQ=/usr/bin/jq
[[ -x $JQ ]] || JQ=${commands[jq]:-}
typeset -A SOURCE_SHA256=(
    status-icon.awk 8b361a3addff22d33c6b36e9018cd81203badc98533a49f965b66c41a5e8630f
    shortcuts.awk 4c8ba5e55a52a92d46a6c6604fe8f6e16957d93331d1850cc2193700da111d84
    meetings.jq a6d8fe502e8c55d08a5fb7f1029009209c6d66a48763529b51dfbbb17b77cf7c
)
MENU_POLL=3
MENU_FILES=($HOME/Library/Preferences/com.apple.controlcenter.plist
    $HOME/Library/Preferences/.GlobalPreferences.plist)
MENU_REREAD=300 # read again without a file change, in case macOS had not written it
MENU_KEEP=120 # an unchanged reading is sent again (menubar.luau STALE: 150)
WIFI_POLL=180
CTL_TIMEOUT=2
DEVICE_POLL=60 # also how often a missing tool is looked for again
DEVICE_KEEP=180 # an unchanged reading is sent again (power.luau STALE: 300)
TOOL_TIMEOUT=8
MEETING_POLL=60 # how often Calendar's database is checked for a change
MEETING_REQUERY=300 # queried again without a change, and the reading sent (links.luau STALE: 600)
ALERT_BEFORE=60
ALERT_AFTER=60
ALERT_KEEP=86400 # how long an alerted meeting is remembered
ENDLESS=900 # how long a meeting without an end counts as on (for meetings.jq)
CALENDAR_TIMEOUT=5 # sqlite3 waits up to 2 s for Calendar's lock itself
CARD_TRIES=3 # passes that try the meeting card before a notification
CARD_CHECK=8 # seconds after the meeting card before triggering it again (meeting_card)
meeting_reading='{"meetings":[]}'
typeset -a meeting_starts
typeset -A alerted alert_tries card_at job_pid job_run
card_recheck=0
CALENDAR_DB="$HOME/Library/Group Containers/group.com.apple.calendar/Calendar.sqlitedb"
calendar_where=
calendar_join=
calendar_name="''"
calendar_item="''"
calendar_checked=
# The private temporary folder, $TMPDIR/mullion-helper.XXXXXXXX. Its pid
# file names the provider that owns it, so a later start can tell a folder
# a killed provider left (see jobs_prune) from a live instance's.
JOBS=$(mktemp -d -t mullion-helper) || exit 1
print -r -- $$ >|$JOBS/pid
trap on_exit EXIT
ID_OUTPUT=$JOBS/idevices.out
LG_OUTPUT=$JOBS/logitech.out
CTL=/Applications/OmniWM.app/Contents/MacOS/omniwmctl
[[ -x $CTL ]] || CTL=${commands[omniwmctl]:-omniwmctl}
SETTINGS=$HOME/.config/omniwm/settings.luau
HERE=${0:A:h}
CACHE=$HOME/Library/Caches/mullion
hyper_pid=
menubar_reading=
menubar_files=
menubar_read_at=-999
# The component's options, read with one jq, a line each:
# modes: the tile modes; only known values are kept.
# quiet: calendars without meeting alerts, lower case, from the
#   quietCalendars option, a list of names.
# airpods_enabled: noise control runs unless the noiseControl option is false.
# hyper_enabled: shortcut hints run unless the shortcutHints option is false.
typeset -a provider_options
provider_options=("${(@f)$($JQ -r '(objects // {}) as $o
    | ($o | with_entries(select(.value == "auto" or .value == "always" or .value == "never")) | tojson),
      ([$o.quietCalendars // []
        | if type == "array" then map(strings) else [] end
        | .[] | gsub("^\\s+|\\s+$"; "") | ascii_downcase | select(. != "")] | tojson),
      (if $o.noiseControl == false then "off" else "on" end),
      (if $o.shortcutHints == false then "off" else "on" end)' \
    <<<"${OMNIWM_PROVIDER_OPTIONS:-{\}}" 2>/dev/null)}")
modes=${provider_options[1]:-}
[[ $modes == '{'* ]] || modes='{}'
quiet=${provider_options[2]:-}
[[ $quiet == '['* ]] || quiet='[]'
airpods_enabled=1
[[ ${provider_options[3]:-} == off ]] && airpods_enabled=
hyper_enabled=1
[[ ${provider_options[4]:-} == off ]] && hyper_enabled=
unset provider_options
next_idevices=0
next_logitech=0
next_meetings=0
next_airpods=0
AIRPODS_POLL=10
# While no AirPods answer: the orb asks for a reading (airpods-refresh) when
# AirPods become the sound output, so they show at once. For AIRPODS_SETTLE
# seconds after it asks, a failed reading is tried again every
# AIRPODS_POLL seconds, as a pair that just connected may not answer yet.
AIRPODS_IDLE_POLL=300
AIRPODS_SETTLE=60
airpods_settle_until=0
# How often the unchanged reading is sent to the sound panel again, so it
# never looks stale (it is dropped after AIRPODS_STALE in noise-control.luau).
AIRPODS_REPUBLISH=60
AIRPODS_MISSING_POLL=600
AIRPODS_TIMEOUT=5
AIRPODS_DEVICE_FILE=$CACHE/airpods-device
airpods_device=

# Publish a reading ($1: shell value name) for the widgets. omniwmctl gets
# CTL_TIMEOUT seconds, so a busy OmniWM cannot stall the loop.
publish() {
    TOOL_TIMEOUT=$CTL_TIMEOUT timed /dev/null "$CTL" shell set $1 "$2"
}

# Publish a timed reading ($1: name, $2: the reading, "at" included) only
# when it changed or $3 seconds passed since it was last sent. $4 is what
# is compared: the reading without its "at". Every new text redraws each
# widget that reads the value on every display, so an unchanged reading
# goes out only to stay fresh (widgets drop one older than their STALE,
# which $3 stays well under). Remembered only once sent, so a failed
# publish is tried again at the next pass.
typeset -A sent_same sent_at
publish_kept() {
    if [[ -n ${sent_at[$1]:-} && ${sent_same[$1]:-} == "$4" ]] && (( SECONDS - sent_at[$1] < $3 )); then
        return 0
    fi
    publish $1 "$2" || return 1
    sent_same[$1]=$4
    sent_at[$1]=$SECONDS
}

# Report a problem the provider cannot work around ($1: plain text) as its
# "error" state, which OmniShell keeps for the component. Built without jq,
# which may be the problem, so quotes, backslashes and control characters
# are left out of the text: part of it may come from another program (a
# mullion-helper's version).
report() {
    local message=${1//[\"\\[:cntrl:]]/}
    print -r -- "[\"state\",\"error\",\"$message\"]"
}

# Take back an "error" state that mh_find reported, once the problem is
# gone (another mullion-helper, or none): OmniShell keeps a state until the
# provider sends another, and null clears it. A file that failed its check
# (verify_sources) is reported again instead, as that error still holds.
mh_reported=
mh_unreport() {
    [[ -n $mh_reported ]] || return 0
    mh_reported=
    local name
    for name in ${(ok)source_state}; do
        if [[ $source_state[$name] == bad ]]; then
            source_report $name
            return 0
        fi
    done
    print -r -- '["state","error",null]'
}

# ---- The files this program loads ----

# Copy each file this program loads into the private temporary folder and
# keep the copy only when its SHA-256 is the one in SOURCE_SHA256; the
# copies are what runs, so the file cannot change between check and use.
# A file that does not match is reported and not used. Runs once, at start
# (main), before anything reads source_ok.
typeset -A source_state
verify_sources() {
    local name copy sum
    mkdir -p $JOBS/src || return
    for name in ${(k)SOURCE_SHA256}; do
        copy=$JOBS/src/$name
        sum=
        cp -f $HERE/$name $copy 2>/dev/null && sum=$(/usr/bin/shasum -a 256 $copy 2>/dev/null)
        if [[ -n $sum && ${sum%% *} == $SOURCE_SHA256[$name] ]]; then
            source_state[$name]=ok
        else
            source_state[$name]=bad
            rm -f $copy
            source_report $name
        fi
    done
}

# Report a loaded file ($1) that failed verify_sources.
source_report() {
    report "$1 is not the file this helper was approved with: reinstall Mullion"
}

# Whether a loaded file ($1) passed verify_sources, and where its copy is.
source_ok() {
    [[ ${source_state[$1]:-} == ok ]]
}
source_path() {
    print -r -- $JOBS/src/$1
}

# The first executable among the paths given, printed; 1 when none is.
# Empty paths (an unset ${commands[...]}) are skipped.
find_bin() {
    local candidate
    for candidate in "$@"; do
        if [[ -n $candidate && -x $candidate ]]; then
            print -r -- $candidate
            return 0
        fi
    done
    return 1
}

# An optional tool ($1: its name), printed, as find_bin: in each of
# TOOL_DIRS (Homebrew on Apple silicon and Intel, ~/.local/bin), then any
# other paths given ($2...), then PATH unless TOOL_USE_PATH is empty (the
# tests empty it). The same places for every tool: pods-control,
# terminal-notifier, OpenLogi and mullion-helper.
TOOL_DIRS=(/opt/homebrew/bin /usr/local/bin $HOME/.local/bin)
TOOL_USE_PATH=1
find_tool() {
    local name=$1
    shift
    find_bin ${^TOOL_DIRS}/$name "$@" ${TOOL_USE_PATH:+${commands[$name]:-}}
}

# Run a command with its output in a file ($1), stopping it after
# TOOL_TIMEOUT seconds: SIGTERM, then SIGKILL a second later if it ignores
# that. Waits by polling instead of a sleeping watchdog, so no stray sleep
# is left behind when the command ends first. Returns the command's status;
# its errors go to the file TIMED_ERR when set. With JOB_NAME set (a
# background reading in widgets/helper), the tool's pid is noted in a
# .child file beside the job's run file (JOB_RUN) while it runs, so
# stop_job can signal it at once. The job also ends the tool itself, as at
# the time limit (SIGTERM, then SIGKILL), once its run file is gone, so a
# tool that ignores SIGTERM or started just as the job was stopped does not
# outlive it; and no tool starts once the run file is gone, so a job
# stopped between two tools does not start the next. In the provider's own
# shell the pid is kept in timed_pid instead, for stop() to end: once the
# provider exits, nothing would enforce the time limit any more.
timed_pid=
timed() {
    local out=$1 child=
    shift
    [[ -z ${JOB_RUN:-} || -e $JOB_RUN ]] || return 143
    "$@" >|$out 2>|${TIMED_ERR:-/dev/null} &
    local pid=$! deadline=$(( SECONDS + TOOL_TIMEOUT )) signal=TERM
    if [[ -n ${JOB_NAME:-} ]]; then
        child=${JOB_RUN:+${JOB_RUN%.run}.child}
        child=${child:-$JOBS/$JOB_NAME.child}
        print -r -- $pid >|$child
    elif [[ $ZSH_SUBSHELL == 0 ]]; then
        timed_pid=$pid
    fi
    while kill -0 $pid 2>/dev/null; do
        # Stopped: end it now, as at the time limit.
        if [[ -n ${JOB_RUN:-} && ! -e $JOB_RUN ]] && (( deadline > SECONDS + 1 )); then
            deadline=$SECONDS
        fi
        if (( SECONDS >= deadline )); then
            kill -$signal $pid 2>/dev/null
            [[ $signal == KILL ]] && break
            signal=KILL
            deadline=$(( SECONDS + 1 ))
        fi
        zselect -t 5
    done
    wait $pid 2>/dev/null
    local result=$?
    # Gone, so stop() must not signal a pid the system may hand out again.
    [[ -n $child ]] && rm -f $child
    [[ $timed_pid == $pid ]] && timed_pid=
    return $result
}

# ---- Background readings ----

# Whether a background reading ($1) is still running: its run file is there
# (the job removes it as it ends, so a finished job's pid, which the system
# may hand out again, never counts) and its process is.
job_running() {
    local pid=${job_pid[$1]:-} run=${job_run[$1]:-}
    [[ -n $pid && -n $run && -e $run ]] && kill -0 $pid 2>/dev/null
}

# Start a reading ($1: idevices, logitech or airpods) in the background with
# the function that prints it ($2), unless one is still running. The reading
# is written to a file of this run and renamed, so collect_jobs sees it
# whole or not at all. Every file is this run's own (job_result), and
# collect_jobs takes only the current run's: a job stopped meanwhile hands
# on nothing, even while it is still ending its tool as the next one runs.
start_job() {
    local name=$1 fn=$2
    job_running $name && return
    local run=$JOBS/$name.${EPOCHREALTIME/./}.run
    : >|$run
    job_run[$name]=$run
    {
        JOB_NAME=$name JOB_RUN=$run
        local tmp=${run%.run}.tmp
        if $fn >|$tmp && [[ -e $run ]]; then
            mv -f $tmp ${run%.run}.json
            # Stopped just now: nothing will collect it.
            [[ -e $run ]] || rm -f ${run%.run}.json
        fi
        rm -f $run $tmp
    } &
    job_pid[$name]=${!} # not $!: zsh stores that literally in an array element
}

# Stop a background reading ($1): its run file goes, so no further tool of
# it starts, the running one is sent SIGTERM now and is killed by the job a
# second later if it ignores that (see timed), and its result, if any, is
# dropped. The job itself is left to end on its own, so something is
# always there to kill a stubborn tool. Only a job still running is
# signalled.
stop_job() {
    local name=$1
    local run=${job_run[$name]:-}
    local child=${run:+${run%.run}.child}
    if job_running $name; then
        rm -f $run
        [[ -n $child && -r $child ]] && kill $(<$child) 2>/dev/null
    fi
    [[ -n $run ]] && rm -f $run ${run%.run}.json
    unset "job_pid[$name]" "job_run[$name]"
}

# The file the current run of a background reading ($1) hands its reading
# on in, in REPLY; empty when none is running or done.
job_result() {
    REPLY=${job_run[$1]:-}
    [[ -n $REPLY ]] && REPLY=${REPLY%.run}.json
}

# Publish the background readings that are done, stamped with the time, so
# the widgets drop a reading the helper stopped renewing (see power.luau).
collect_jobs() {
    local name reading
    job_result airpods
    if [[ -n $REPLY && -s $REPLY ]]; then
        reading=$(<$REPLY)
        rm -f $REPLY
        unset "job_pid[airpods]" "job_run[airpods]"
        airpods_apply "$reading"
    fi
    for name in idevices logitech; do
        job_result $name
        [[ -n $REPLY && -s $REPLY ]] || continue
        # Each job prints one compact JSON object, so the time is added to
        # the text without starting jq. Sent when it changed or every
        # DEVICE_KEEP seconds (publish_kept).
        reading=$(<$REPLY)
        rm -f $REPLY
        unset "job_pid[$name]" "job_run[$name]"
        [[ $reading == '{'*'}' ]] &&
            publish_kept mullion.$name "${reading%\}},\"at\":$EPOCHSECONDS}" $DEVICE_KEEP "$reading"
    done
}

# ---- Menu bar ----

# Whether the Control Center defaults ($1, as `defaults read` prints them)
# show an item ($2), in REPLY; missing counts as the given default ($3).
cc_flag() {
    local line=${(M)${(f)1}:#*\"NSStatusItem VisibleCC $2\" = *}
    if [[ -z $line ]]; then
        REPLY=$3
    elif [[ $line == *'= 1;'* || $line == *'= true;'* ]]; then
        REPLY=true
    else
        REPLY=false
    fi
}

# A cache key for file $1 in REPLY: its modification time and size, or empty
# when it is missing. The time counts whole seconds, so two writes within
# one second would leave a key on the time alone stale; the size catches most.
file_key() {
    local -A st
    REPLY=
    zstat -H st -- $1 2>/dev/null && REPLY="$st[mtime] $st[size]"
}

# OmniWM's statusBar.showIcon, true unless set to false. Reads the statusBar
# table by brace depth, so a one-line table and nested tables both count;
# comments are ignored. Sets icon_value; cached until settings.luau
# changes (see file_key). Runs in the provider itself (not in $( )), so the
# cache lasts.
icon_key=
icon_value=true
omniwm_icon() {
    local REPLY
    file_key $SETTINGS
    if [[ -z $REPLY ]]; then
        icon_key=
        icon_value=true
        return
    fi
    if [[ $REPLY != $icon_key ]]; then
        icon_value=
        source_ok status-icon.awk && icon_value=$(awk -f $(source_path status-icon.awk) $SETTINGS 2>/dev/null)
        [[ $icon_value == (true|false) ]] || icon_value=true
        icon_key=$REPLY
    fi
}

# The modification times of the files the menu bar reading comes from (the
# Control Center and global preferences, settings.luau), 0 for a missing
# one, in REPLY, without starting a process.
menubar_stamp() {
    local file
    REPLY=
    local -a mtime
    for file in $MENU_FILES $SETTINGS; do
        mtime=()
        zstat -A mtime +mtime -- $file 2>/dev/null
        REPLY+="${mtime[1]:-0} "
    done
}

# The menu bar reading, read when a file it comes from changed or
# MENU_REREAD seconds passed (macOS may hold a preference change in memory
# a while before it writes the file), and sent when it changed or every
# MENU_KEEP seconds (publish_kept).
menubar_refresh() {
    local REPLY
    menubar_stamp
    if [[ $REPLY != "$menubar_files" ]] || (( SECONDS - menubar_read_at >= MENU_REREAD )); then
        menubar_files=$REPLY
        menubar_read_at=$SECONDS
        menubar_read
    fi
    publish_kept mullion.menubar "${menubar_reading%\}},\"at\":$EPOCHSECONDS}" $MENU_KEEP "$menubar_reading"
}

# Read the menu bar settings into menubar_reading (without "at").
menubar_read() {
    local cc autohide wifi bluetooth REPLY
    # Within CTL_TIMEOUT seconds each, like omniwmctl: this runs in the loop,
    # so a stuck defaults would hold up actions and meeting alerts.
    TOOL_TIMEOUT=$CTL_TIMEOUT timed $JOBS/defaults.out defaults read com.apple.controlcenter
    cc=$(<$JOBS/defaults.out)
    TOOL_TIMEOUT=$CTL_TIMEOUT timed $JOBS/defaults.out defaults read -g _HIHideMenuBar
    autohide=$(<$JOBS/defaults.out)
    [[ $autohide == (1|true) ]] && autohide=true || autohide=false
    omniwm_icon
    cc_flag "$cc" WiFi true
    wifi=$REPLY
    cc_flag "$cc" Bluetooth false
    bluetooth=$REPLY
    menubar_reading="{\"autohide\":$autohide,\"items\":{\"wifi\":$wifi,\"bluetooth\":$bluetooth,\"omniwm\":$icon_value},\"modes\":$modes}"
}

# ---- mullion-helper (optional binary) ----

# mullion-helper (brew install olujicz/tap/mullion-helper) reads the Hyper
# key and Apple devices' batteries. It is optional: without it those
# readings stay off and nothing else changes. It is looked for every
# DEVICE_POLL seconds, so installing, upgrading or removing it takes effect
# without restarting OmniWM. Each binary is asked once (by its resolved
# path, which a brew upgrade changes) for its capabilities:
#   {"protocol": 1, "version": "…", "features": ["watch-hyper", "idevices", …]}
# and only the features it lists are used, and only when it speaks
# MH_PROTOCOL. OmniWM's approval does not cover it: like pods-control, it
# runs because the user installed it.
MH_PROTOCOL=1
# capabilities only prints a line; the handshake runs in the provider's own
# loop, so a binary that does not answer must not hold it long.
MH_TIMEOUT=2
MH=
mh_key=
typeset -A mh_features
mh_find() {
    local found key answer
    found=$(find_tool mullion-helper) || found=
    if [[ -z $found ]]; then
        MH=
        mh_key=
        mh_features=()
        mh_unreport
        return 1
    fi
    MH=$found
    key=${found:A}
    if [[ $key == $mh_key ]]; then
        (( ${#mh_features} ))
        return
    fi
    mh_key=
    mh_features=()
    TOOL_TIMEOUT=$MH_TIMEOUT timed $JOBS/mh.out "$MH" capabilities || return 1
    answer=$($JQ -r --argjson want $MH_PROTOCOL 'select(type == "object"
        and (.protocol | type) == "number" and (.features | type) == "array")
        | if .protocol == $want then "ok \(.features | map(strings) | join(" "))"
          else "old \(.protocol) \(.version // "?")" end' $JOBS/mh.out 2>/dev/null | head -n 1)
    case $answer in
        ok*)
            local name
            for name in ${=answer#ok}; do
                mh_features[$name]=1
            done
            mh_key=$key
            mh_unreport
            ;;
        old*)
            # Kept, so it is said once per binary.
            local -a words=(${=answer})
            report "mullion-helper $words[3] speaks protocol $words[2]; this Mullion needs $MH_PROTOCOL: upgrade both"
            mh_reported=1
            mh_key=$key
            return 1
            ;;
        *) return 1 ;;
    esac
}

# The periodic lookup: when it finds another binary (installed, upgraded or
# removed), the Hyper watcher follows at once rather than at the next
# HYPER_CHECK.
mh_refresh() {
    local before=$mh_key
    mh_find
    [[ $mh_key == $before ]] || hyper_start
}

# ---- iPhone, iPad and Apple Watch (mullion-helper idevices) ----

IDEVICES_TIMEOUT=10 # the helper's own deadline (8 s) ends it first

# The id of a device's JSON line ($1) in REPLY, read without starting jq.
line_id() {
    REPLY=${${1#*\"id\":\"}%%\"*}
}

# The devices and watches on one route ($1: usb or network), as JSON lines;
# ids in the seen array are skipped. When the helper cannot load
# libimobiledevice, $JOBS/idevices.nolib is created.
devices_on() {
    local line id REPLY
    TOOL_TIMEOUT=$IDEVICES_TIMEOUT timed $ID_OUTPUT "$MH" idevices --route $1
    (( $? == 69 )) && : >|$JOBS/idevices.nolib
    for line in ${(f)"$(<$ID_OUTPUT)"}; do
        [[ $line == '{"id":"'* ]] || continue
        line_id $line
        id=$REPLY
        [[ -n $id && -z ${seen[$id]:-} ]] || continue
        seen[$id]=1
        print -r -- $line
    done
}

# The idevices reading (runs in the background, see start_job). Devices on
# Wi-Fi are read every WIFI_POLL seconds; in between, their last lines (in
# $JOBS/wifi.lines) stand in, unless one of them is now on USB. The ids
# read over USB are kept in $JOBS/usb.ids for the next reading.
idevices_read() {
    local not_installed='{"error":"not-installed","devices":[]}'
    if [[ -z $MH || -z ${mh_features[idevices]:-} ]]; then
        print -r -- $not_installed
        return
    fi
    local -A seen
    local -a found wifi mtime usb
    local line id REPLY
    rm -f $JOBS/idevices.nolib
    # USB first: it answers faster and also works without Wi-Fi sync.
    found=(${(f)"$(devices_on usb)"})
    if [[ -e $JOBS/idevices.nolib ]]; then
        print -r -- $not_installed
        return
    fi
    for line in $found; do
        line_id $line
        id=$REPLY
        seen[$id]=1
        [[ $line == *'"kind":"watch"'* ]] || usb+=$id
    done
    # A device just unplugged from USB is in neither list: the Wi-Fi lines
    # were read while it was on USB, so they skip it. Read Wi-Fi again now
    # rather than leave it out until they are WIFI_POLL seconds old.
    if [[ -r $JOBS/usb.ids ]]; then
        for id in ${(f)"$(<$JOBS/usb.ids)"}; do
            [[ -n $id && -z ${seen[$id]:-} ]] && { rm -f $JOBS/wifi.lines; break }
        done
    fi
    print -rl -- $usb >|$JOBS/usb.ids
    zstat -A mtime +mtime -- $JOBS/wifi.lines 2>/dev/null
    if (( ${mtime[1]:-0} && EPOCHSECONDS - mtime[1] < WIFI_POLL )); then
        for line in ${(f)"$(<$JOBS/wifi.lines)"}; do
            line_id $line
            id=$REPLY
            [[ -n $line && -z ${seen[$id]:-} ]] && wifi+=$line
        done
    else
        wifi=(${(f)"$(devices_on network)"})
        print -rl -- $wifi >|$JOBS/wifi.lines
    fi
    found+=($wifi)
    # Line by line, so one line that is not JSON drops only itself.
    print -rl -- $found | $JQ -Rcn '[inputs | fromjson? | objects] | {error: null, devices: .}'
}

# ---- Logitech (OpenLogi) ----

# OpenLogi is optional and looked up again on every read while missing, so
# installing it later works without restarting OmniWM.
OPENLOGI=
find_openlogi() {
    [[ -n $OPENLOGI && -x $OPENLOGI ]] && return
    OPENLOGI=$(find_tool openlogi /Applications/OpenLogi.app/Contents/MacOS/openlogi) || OPENLOGI=
}

# The logitech reading (runs in the background, see start_job).
logitech_read() {
    find_openlogi
    if [[ -z $OPENLOGI ]]; then
        print -r -- '{"error":"not-installed","devices":[]}'
        return
    fi
    timed $LG_OUTPUT "$OPENLOGI" api devices
    # Online devices with a battery. Without a percentage, the coarse level
    # stands in for one.
    local reading
    reading=$($JQ -c 'if .ok == true then {error: null, devices: [.data.devices[]?
            | select(.online == true and .battery != null)
            | {name: (.name // "Logitech"), kind: (.kind // "other"),
               level: (.battery.percentage // ({full: 100, good: 60, low: 15, critical: 5}[.battery.level // ""])),
               charging: (.battery.status == "charging")}
            | select(.level != null)]}
        else {error: "not-running", devices: []} end' <$LG_OUTPUT 2>/dev/null)
    [[ -n $reading ]] || reading='{"error":"not-running","devices":[]}'
    print -r -- $reading
}

# ---- AirPods noise control (pods-control) ----

PODS=
find_pods() {
    [[ -n $PODS && -x $PODS ]] && return
    PODS=$(find_tool pods-control) || PODS=
}

# Run pods-control with --json for the remembered pair and print what it
# printed, or a JSON error object when it is not installed. A run over
# AIRPODS_TIMEOUT seconds is stopped (see timed), so a hung Bluetooth query
# cannot stall the reading. Each run writes a file of its own (named by the
# process and the time) and removes it: a stopped background reading may
# still be ending its run while an action's begins, and a shared file would
# hand the action what the stopped run wrote last.
pods_raw() {
    find_pods
    if [[ -z $PODS ]]; then
        print -r -- '{"result":"error","error":"not-installed"}'
        return
    fi
    local -a target=()
    [[ -n $airpods_device ]] && target=(--device "$airpods_device")
    local out=$JOBS/airpods.$sysparams[pid].${EPOCHREALTIME/./}.out
    TOOL_TIMEOUT=$AIRPODS_TIMEOUT timed $out "$PODS" "${target[@]}" "$@" --json
    print -r -- "$(<$out)"
    rm -f $out
}

# pods_raw, but always one JSON object.
pods() {
    local out=$(pods_raw "$@")
    if ! $JQ -e 'type == "object"' <<<"$out" >/dev/null 2>&1; then
        out='{"result":"error","error":"bad-output"}'
    fi
    print -r -- "$out"
}

# The mode reading, from pods-control's listening-mode list. One jq both
# checks and reads it, as this runs every AIRPODS_IDLE_POLL seconds even
# without AirPods.
airpods_read() {
    local out
    out=$($JQ -c 'if type == "object" then
            {device, mode: .listeningMode, modes: (.supportedListeningModes // []),
             error: (if .result == "ok" then null else (.error // "failed") end)}
        else error("bad") end' <<<"$(pods_raw listening-mode list)" 2>/dev/null)
    [[ -n $out ]] || out='{"device":null,"mode":null,"modes":[],"error":"bad-output"}'
    # Conversation Awareness ("on" or "off") for the sound panel; "none"
    # when the AirPods answer without it, which airpods_apply leaves out.
    # Read when airpods_start asked for it (after an action, or when the
    # reading is due to be sent again, unless the AirPods said they have
    # none: nothing can have set it since), the mode reading changed or
    # there is no value to keep (the last read failed); otherwise the last
    # value is kept. This runs in a background job, so it sees those as
    # they were when the job started.
    if [[ $out == *'"error":null}' ]]; then
        local ca=$airpods_ca
        if [[ $airpods_ca_due == action || ( -n $airpods_ca_due && $ca != none ) \
            || $out != "$airpods_base" || -z $ca ]]; then
            ca=$($JQ -r 'objects | select(.result == "ok") | .conversationAwareness
                | if . == "on" or . == "off" then . else "none" end' \
                <<<"$(pods_raw conversation-awareness get)" 2>/dev/null)
        fi
        [[ -n $ca ]] && out=${out%\}},\"conversationAwareness\":\"$ca\"}
    fi
    print -r -- $out
}

# Start a reading in the background (see airpods_read), unless one is still
# running. Conversation Awareness is read too when $1 is set (after an
# action) or when the reading is due to be sent again: then the reading
# sent on a timer never carries a value kept from before, which would undo
# what a Flex command set since.
airpods_ca_due=
airpods_start() {
    job_running airpods && return
    airpods_ca_due=
    if [[ -n ${1:-} ]]; then
        airpods_ca_due=action
    elif (( SECONDS >= airpods_published_at + AIRPODS_REPUBLISH )); then
        airpods_ca_due=republish
    fi
    start_job airpods airpods_read
}

# Hand a mode reading ($1) to the component, and plan the next one: soon
# while AirPods answer, rarely while none are connected (the pill sends
# airpods-refresh when they connect) or pods-control is missing. One jq.
# The reading is sent again on a timer only when it read Conversation
# Awareness anew (see airpods_start); the next one does, a pass later.
airpods_state='{}'
airpods_published=
airpods_published_at=0
# The last mode reading without Conversation Awareness, and its value
# ("none" when the AirPods do not report it), for airpods_read; the pair
# this run wrote to AIRPODS_DEVICE_FILE, at first a newline, which no pair's
# name holds, so the first reading without a pair removes one an earlier
# run left.
airpods_base=
airpods_ca=
airpods_device_saved=$'\n'
airpods_apply() {
    local -a out
    out=("${(@f)$($JQ -r --argjson at $EPOCHSECONDS 'objects
        | (.conversationAwareness // "" | tostring) as $ca
        | if $ca == "none" then del(.conversationAwareness) else . end
        | (["state", "mode", .] | tojson), (.error // "" | tostring),
          (del(.at) | tojson), (. + {at: $at} | tojson),
          (del(.at, .conversationAwareness) | tojson), $ca,
          (.device // "" | tostring), tojson' \
        <<<"$1" 2>/dev/null)}")
    [[ ${out[1]:-} == '["state",'* ]] || return
    airpods_state=${out[8]:-$1}
    airpods_base=${out[5]:-}
    airpods_ca=${out[6]:-}
    print -r -- $out[1]
    if [[ ${out[3]:-} != "$airpods_published" ]] \
        || { [[ -n $airpods_ca_due ]] && (( SECONDS >= airpods_published_at + AIRPODS_REPUBLISH )) }; then
        publish mullion.airpods "${out[4]}" && airpods_published=${out[3]} airpods_published_at=$SECONDS
    fi
    airpods_save_device "${out[7]:-}"
    local wait
    case ${out[2]:-} in
        '') wait=$AIRPODS_POLL ;;
        not-installed) wait=$AIRPODS_MISSING_POLL ;;
        *) (( SECONDS < airpods_settle_until )) && wait=$AIRPODS_POLL || wait=$AIRPODS_IDLE_POLL ;;
    esac
    next_airpods=$(( SECONDS + wait ))
}

# Write the pair the reading came from ($1, empty for none) to
# AIRPODS_DEVICE_FILE when the file does not already hold it, through a new
# private file renamed over the old one, so the Flex recipe never reads
# half a name. The file is compared, not what this run wrote last: a second
# provider instance (another bar) may have removed or changed it, and the
# next reading puts it right. With no pair the file goes when it holds what
# this run wrote (see airpods_drop_device), or, at the first reading,
# whatever an earlier run left; the recipe's commands then leave the choice
# to pods-control.
airpods_save_device() {
    if [[ -z $1 ]]; then
        if [[ $airpods_device_saved == $'\n' ]]; then
            rm -f $AIRPODS_DEVICE_FILE 2>/dev/null
        else
            airpods_drop_device
        fi
        airpods_device_saved=
        return 0
    fi
    local saved=
    [[ -r $AIRPODS_DEVICE_FILE ]] && { saved=$(<$AIRPODS_DEVICE_FILE) } 2>/dev/null
    if [[ $saved == "$1" ]]; then
        airpods_device_saved=$1
        return 0
    fi
    cache_dir || return 0
    local tmp
    tmp=$(/usr/bin/mktemp $AIRPODS_DEVICE_FILE.XXXXXX 2>/dev/null) || return 0
    if print -rn -- "$1" >|$tmp 2>/dev/null && mv -f $tmp $AIRPODS_DEVICE_FILE 2>/dev/null; then
        airpods_device_saved=$1
    else
        rm -f $tmp
    fi
}

# Remove AIRPODS_DEVICE_FILE only while it holds the pair this run wrote,
# so a stopping instance does not take away another one's.
airpods_drop_device() {
    [[ -n $airpods_device_saved && $airpods_device_saved != $'\n' && -r $AIRPODS_DEVICE_FILE ]] || return 0
    local saved=
    { saved=$(<$AIRPODS_DEVICE_FILE) } 2>/dev/null
    [[ $saved == "$airpods_device_saved" ]] && rm -f $AIRPODS_DEVICE_FILE 2>/dev/null
    return 0
}

# An AirPods action ($1: id, $2: name, $3: mode, $4: device). A background
# reading still running is stopped first, so it cannot hand on an older mode
# after this one. Both answer at once with the last reading (after a set,
# with the new mode, also sent as the "mode" state and mullion.airpods, so
# the orb does not snap back until the next reading) and read the
# AirPods in the background, Conversation Awareness included, so the loop
# waits for at most one pods-control run (airpods-set's), not two or three.
airpods_action() {
    local id=$1 name=$2 mode=$3
    [[ -n $4 ]] && airpods_device=$4
    stop_job airpods
    case $name in
        airpods-refresh)
            airpods_settle_until=$(( SECONDS + AIRPODS_SETTLE ))
            result "$id" true "$airpods_state"
            airpods_start now
            ;;
        airpods-set)
            case $mode in
                off|transparency|adaptive|noise-cancellation) ;;
                *)
                    result "$id" false "$(text "Unknown mode: $mode")"
                    return
                    ;;
            esac
            # One jq: "ok", or "error " and pods-control's reason.
            local answer
            answer=$(pods listening-mode set "$mode" | $JQ -r \
                'if .result == "ok" then "ok" else "error " + (.error // "" | tostring) end' 2>/dev/null)
            if [[ $answer == ok ]]; then
                local changed
                changed=$($JQ -c --arg mode "$mode" 'objects | select(.mode | type == "string") | .mode = $mode' \
                    <<<"$airpods_state" 2>/dev/null)
                [[ $changed == '{'* ]] && airpods_apply "$changed"
                result "$id" true "$airpods_state"
            else
                answer=${answer#error}
                result "$id" false "$(text "${${answer# }:-Could not change the mode}")"
            fi
            airpods_start now
            ;;
    esac
}

# result <id> <true|false> <json value>
result() {
    $JQ -cn --arg id "$1" --argjson ok "$2" --argjson value "$3" '["result", $id, $ok, $value]'
}

# A JSON string.
text() {
    $JQ -cn --arg text "$1" '$text'
}

# ---- Meeting links (macOS Calendar) ----

# Core Data dates count from 2001-01-01.
APPLE_EPOCH=978307200

# Query Calendar's database read-only ($1: SQL; the rest: sqlite3 options)
# into $JOBS/calendar.out, its errors into $JOBS/calendar.err; returns
# sqlite3's status. Callers read both with calendar_read, which removes
# them: the rows hold titles, links and descriptions (passcodes), which must
# not stay on disk. Within CALENDAR_TIMEOUT seconds (see timed): this runs
# in the loop, so a hung sqlite3 must not hold up actions and alerts.
calendar_sql() {
    local sql=$1
    shift
    # A busy timeout, so a moment's lock while Calendar writes is waited out
    # instead of reading as a failed query.
    TOOL_TIMEOUT=$CALENDAR_TIMEOUT TIMED_ERR=$JOBS/calendar.err timed $JOBS/calendar.out \
        /usr/bin/sqlite3 -readonly -cmd '.timeout 2000' "$@" "file:$CALENDAR_DB?mode=ro" "$sql"
}

# calendar_sql's output ($1: out or err) into REPLY; removes both files.
calendar_read() {
    REPLY=$(<$JOBS/calendar.$1)
    rm -f $JOBS/calendar.out $JOBS/calendar.err
}

# The columns of a table ($1) in Calendar's database, space-separated and
# with a space at each end; just "  " when they cannot be read.
calendar_columns() {
    local columns= REPLY
    if calendar_sql "select group_concat(name, ' ') from pragma_table_info('$1')"; then
        calendar_read out && columns=$REPLY
    else
        calendar_read err
    fi
    print -r -- " $columns "
}

# The conditions that leave out cancelled and all-day events and meetings
# you declined, for the columns this Calendar database has (Apple does not
# document it): CalendarItem.status 3 is cancelled and Participant.status 3
# is declined, as EKEventStatus and EKParticipantStatus number them. Read
# once per provider run.
calendar_filters() {
    local item participant calendar
    item=$(calendar_columns CalendarItem)
    participant=$(calendar_columns Participant)
    calendar=$(calendar_columns Calendar)
    calendar_where=
    calendar_join=
    calendar_name="''"
    calendar_item="''"
    # The event's identifier (EKCalendarItem.calendarItemIdentifier, which
    # OmniWM's calendar event ids start with), so Join goes with its own
    # event (links.luau).
    [[ $item == *' UUID '* ]] && calendar_item="coalesce(ci.UUID, '')"
    if [[ $item == *' calendar_id '* && $calendar == *' title '* ]]; then
        calendar_join="left join Calendar cal on cal.ROWID = ci.calendar_id"
        calendar_name="coalesce(cal.title, '')"
    fi
    [[ $item == *' all_day '* ]] && calendar_where+=" and coalesce(ci.all_day, 0) = 0"
    [[ $item == *' status '* ]] && calendar_where+=" and coalesce(ci.status, 0) != 3"
    if [[ $item == *' self_attendee_id '* && $participant == *' status '* ]]; then
        calendar_where+=" and not exists (select 1 from Participant p where p.ROWID = ci.self_attendee_id and p.status = 3)"
    fi
    # Only once the columns were read: a locked database at the first read
    # must not leave the filters out for the rest of the run.
    [[ $item == *[a-z]* ]] && calendar_checked=1
}

# A reading that says the meetings cannot be read ($1: no-access or
# query-failed). Alerts go on from the last good reading meanwhile.
meetings_failed() {
    meetings_key=
    publish_kept mullion.meetings "{\"at\":$EPOCHSECONDS,\"error\":\"$1\",\"meetings\":[]}" \
        $MEETING_REQUERY "error $1"
}

# Calendar's database cannot be read: no-access when macOS refuses it (no
# Full Disk Access for the helper) or it is not there, else query-failed.
# $1: sqlite3's error output.
meetings_error() {
    if [[ ! -e $CALENDAR_DB || $1 == *(authoriz|ermission|unable to open|not permitted)* ]]; then
        print -r -- no-access
    else
        print -r -- query-failed
    fi
}

# jq: the meetings that may alert ($quiet: the quietCalendars, lower case);
# meetings in a quiet calendar are left out.
LOUD='def loud: select((.calendar // "" | ascii_downcase) as $c | $quiet | index($c) | not);'

# Calendar's database is queried only when it changed (the database or its
# write-ahead log, where Calendar writes first) or the reading was last sent
# MEETING_REQUERY seconds ago, and the reading is sent only when it changed
# or then (publish_kept): a meeting that ended may stay in the reading that
# long, but the widgets judge it by its end (links.luau) and meetings_due by
# the time now. meetings_key: the files' keys at the last good reading; a
# failed one is tried again at the next pass.
meetings_key=
meetings_refresh() {
    next_meetings=$(( SECONDS + MEETING_POLL ))
    local REPLY key
    file_key $CALENDAR_DB
    key=$REPLY
    file_key $CALENDAR_DB-wal
    key+=" / $REPLY"
    [[ -n $meetings_key && $key == "$meetings_key" ]] &&
        (( SECONDS - ${sent_at[mullion.meetings]:-0} < MEETING_REQUERY )) && return
    if [[ ! -r $CALENDAR_DB ]]; then
        meeting_reading="{\"at\":$EPOCHSECONDS,\"meetings\":[]}"
        meeting_starts=()
        meetings_failed no-access
        return
    fi
    if ! source_ok meetings.jq; then
        meetings_failed query-failed
        return
    fi
    [[ -n $calendar_checked ]] || calendar_filters
    # From 12 hours back, so a meeting that is still on keeps its Join
    # button until it ends (meetings.jq drops the finished ones).
    local from=$(( EPOCHSECONDS - 12 * 3600 - APPLE_EPOCH )) to=$(( EPOCHSECONDS + 36 * 3600 - APPLE_EPOCH ))
    # Occurrences, so repeating meetings count too, with the text a link can
    # be in. Read-only: Calendar keeps writing the database meanwhile.
    local rows
    calendar_sql "
        select cast(coalesce(oc.occurrence_start_date, oc.occurrence_date) + $APPLE_EPOCH as integer) as start,
            cast(coalesce(oc.occurrence_start_date, oc.occurrence_date) + $APPLE_EPOCH
                + coalesce(ci.end_date - ci.start_date, 0) as integer) as finish,
            ci.summary as title,
            $calendar_name as calendar,
            $calendar_item as item,
            coalesce(ci.conference_url, '') || ' ' || coalesce(ci.conference_url_detected, '') || ' ' ||
            coalesce(ci.url, '') || ' ' || coalesce(l.title, '') || ' ' || coalesce(ci.description, '') as text
        from OccurrenceCache oc
        join CalendarItem ci on ci.ROWID = oc.event_id
        left join Location l on l.ROWID = ci.location_id
        $calendar_join
        where coalesce(oc.occurrence_start_date, oc.occurrence_date) between $from and $to$calendar_where" \
        -json
    if (( $? )); then
        calendar_read err
        meetings_failed $(meetings_error "$REPLY")
        return
    fi
    calendar_read out
    rows=$REPLY
    local reading
    reading=$($JQ -c --argjson at $EPOCHSECONDS --argjson endless $ENDLESS \
        -f $(source_path meetings.jq) <<<"${rows:-[]}" 2>/dev/null)
    if [[ -z $reading ]]; then
        meetings_failed query-failed
        return
    fi
    meeting_reading=$reading
    # meetings.jq keeps the reading under OmniWM's limit, but should OmniWM
    # still refuse it, the panel would go on showing the last reading it
    # took: replace that with an error, and say why in the provider's log.
    if publish_kept mullion.meetings "$reading" $MEETING_REQUERY "${reading#\{\"at\":<->,}"; then
        meetings_key=$key
    else
        print -ru2 -- "mullion helper: OmniWM did not take the meetings reading (${#reading} characters)"
        meetings_failed query-failed
    fi
    # The meetings that may alert, "<start> <end> <link>" (meetings_due's
    # order): quiet calendars are left out.
    meeting_starts=(${(f)"$($JQ -r --argjson quiet "$quiet" "$LOUD"'
        .meetings[] | loud | "\(.start) \(.end) \(.url // "")"' <<<"$reading" 2>/dev/null)"})
}

# Alert once per meeting, from ALERT_BEFORE seconds before a meeting with a
# call until ALERT_AFTER seconds after it starts, unless it is over by then.
# alerted is keyed by start and a digest of start and link (see alert_key),
# so meetings starting at the same time each get one. The meeting card holds
# one meeting: the first gets it, the others a notification. jq runs only
# when a meeting not yet alerted is in that window, once for all due
# meetings: four lines each (start, end, link, title on one line). The
# alerted file is read again and written under a lock meanwhile, so a second
# helper instance (another bar or profile) does not alert the same meeting.
# While the other instance holds the lock, this pass leaves the alerts to it
# and the next pass looks again; without a lock file to lock (an unwritable
# cache), the alerts go out unlocked.
meetings_alert() {
    local key start end rest due= REPLY
    # The meeting card's second trigger (meeting_card); a failure is left
    # alone, as the card may well show.
    if (( card_recheck && EPOCHSECONDS >= card_recheck )); then
        card_recheck=0
        TOOL_TIMEOUT=$CTL_TIMEOUT TIMED_ERR=/dev/null timed /dev/null "$CTL" shell trigger live alert
    fi
    for key in $meeting_starts; do
        start=${key%% *} rest=${key#* }
        end=${rest%% *}
        [[ $start == <-> && $end == <-> ]] || continue
        # Over already: meetings_due would skip it, so it is never alerted.
        (( end > EPOCHSECONDS )) || continue
        (( start - EPOCHSECONDS <= ALERT_BEFORE && EPOCHSECONDS - start <= ALERT_AFTER )) || continue
        alert_key $start "${rest#* }" || continue
        [[ ${alerted[$REPLY]:-} != 1 ]] && { due=1; break }
    done
    [[ -n $due ]] || return 0
    local lock=
    # flock needs the file to be there.
    [[ -e $ALERTED.lock ]] || { cache_dir && : >>$ALERTED.lock } 2>/dev/null
    if [[ -e $ALERTED.lock ]]; then
        zsystem flock -t 0.3 -i 0.05 -f lock $ALERTED.lock 2>/dev/null
        case $? in
            0) ;;
            2) return 0 ;; # held: the other instance is alerting
            *) lock= ;;
        esac
    fi
    alerted_load
    meetings_due
    [[ -n $lock ]] && zsystem flock -u $lock
    return 0
}

# The due meetings' alerts (see meetings_alert). A meeting is over at its
# end (meetings.jq works it out); the reading may be a minute old, so that
# is checked again here. The reading holds each event, so an invite in two
# calendars is there twice: quiet calendars are left out first, then one
# alert goes out per start and link, so the copy in an audible calendar
# still alerts.
meetings_due() {
    local start finish url title key card=1 changed= REPLY
    local -a fields
    fields=("${(@f)$($JQ -r --argjson now $EPOCHSECONDS --argjson before $ALERT_BEFORE \
        --argjson after $ALERT_AFTER --argjson quiet "$quiet" "$LOUD"'
        [.meetings[] | select(.start - $now <= $before and $now - .start <= $after) | loud
            | select(.end > $now)]
        | reduce .[] as $m ([]; if any(.[]; .start == $m.start and .url == $m.url) then . else . + [$m] end)
        | .[]
            | .start, .end, (.url // ""),
              (if (.title // "") == "" then "Meeting" else .title end | gsub("[\\r\\n\\t]"; " "))' \
        <<<"$meeting_reading" 2>/dev/null)}")
    while (( ${#fields} >= 4 )); do
        start=$fields[1] finish=$fields[2] url=$fields[3] title=$fields[4]
        fields=("${(@)fields[5,-1]}")
        alert_key $start "$url" || continue
        key=$REPLY
        [[ ${alerted[$key]:-} == 1 ]] && { card=0; continue }
        meeting_alert $start $finish "$url" "$title" $card
        [[ ${alerted[$key]:-} == 1 ]] && changed=1
        card=0
    done
    [[ -n $changed ]] && alerted_save
}

# A meeting's key in alerted, alert_tries and the alerted file ($1: start,
# $2: link), in REPLY: "<start> <SHA-256 of start and link>", so the link,
# which often carries the passcode, is never written to disk. Each is
# worked out once per run (alert_keys).
typeset -A alert_keys
alert_key() {
    local plain="$1 $2" sum
    REPLY=${alert_keys[$plain]:-}
    [[ -n $REPLY ]] && return 0
    [[ $1 == <-> ]] || return 1
    sum=$(print -rn -- "$plain" | /usr/bin/shasum -a 256 2>/dev/null) || return 1
    sum=${sum%% *}
    [[ $sum =~ '^[0-9a-f]{64}$' ]] || return 1
    REPLY="$1 $sum"
    alert_keys[$plain]=$REPLY
}

# The helper's cache folder, private to the user (0700): made so, or made
# so again when something left it open to others.
cache_dir() {
    [[ -d $CACHE ]] || mkdir -p -m 700 $CACHE 2>/dev/null || return
    local -a mode
    zstat -A mode +mode -- $CACHE 2>/dev/null || return
    (( (mode[1] & 8#077) == 0 )) || /bin/chmod 700 $CACHE 2>/dev/null
}

# Meetings already alerted, kept in a file for a day: "<start> <digest>"
# lines (see alert_key), added to the ones this run remembers. Lines of any
# other form (an older helper's) are left out.
ALERTED=$CACHE/alerted
alerted_load() {
    [[ -r $ALERTED ]] || return 0
    local line
    for line in ${(f)"$(<$ALERTED)"}; do
        [[ $line =~ '^[0-9]+ [0-9a-f]{64}$' ]] && (( EPOCHSECONDS - ${line%% *} < ALERT_KEEP )) && alerted[$line]=1
    done
}

# Keeps only the entries of the associative array named $1 whose key starts
# with a start under ALERT_KEEP seconds old. The array is rebuilt rather
# than unset key by key, as unset would read brackets in a link as part of
# the subscript.
alerts_prune() {
    local key value
    local -a fresh
    for key value in "${(@Pkv)1}"; do
        [[ ${key%% *} == <-> ]] && (( EPOCHSECONDS - ${key%% *} < ALERT_KEEP )) && fresh+=("$key" "$value")
    done
    set -A $1 "${fresh[@]}"
}

# Meetings over a day old leave the file and this run's memory alike
# (alerted, alert_tries, card_at and alert_keys), so none grows for as long as the
# provider runs. The file is written to a new private file (mktemp) and
# renamed over the old one.
alerted_save() {
    local key tmp
    local -a keep
    alerts_prune alerted
    alerts_prune alert_tries
    alerts_prune card_at
    alerts_prune alert_keys
    for key in ${(k)alerted}; do
        [[ ${alerted[$key]} == 1 ]] && keep+=$key
    done
    cache_dir || return 0
    tmp=$(/usr/bin/mktemp $CACHE/alerted.XXXXXX 2>/dev/null) || return 0
    if print -rl -- $keep >|$tmp 2>/dev/null; then
        mv -f $tmp $ALERTED 2>/dev/null || rm -f $tmp
    else
        rm -f $tmp
    fi
}

# The video service of a call link, by its host (as links.luau does), in
# REPLY; empty for any other host.
call_service() {
    local host=${${1:l}#https://}
    host=${host%%[/?#]*}
    case $host in
        meet.google.com) REPLY="Google Meet" ;;
        zoom.us|*.zoom.us) REPLY="Zoom" ;;
        teams.microsoft.com|teams.live.com) REPLY="Microsoft Teams" ;;
        *) REPLY= ;;
    esac
}

# The meeting card ($1: start, $2: end, $3: link, $4: title, $5: its
# alerted key): publishes the meeting as mullion.alert, then triggers the
# live widget, which opens its panel for the card unless it is open already
# (meetings.openCard in lib/mullion/meetings.luau). The alert keeps the
# `at` of its first try, so trying again neither opens the card twice nor
# brings back one answered. CARD_CHECK seconds later meetings_alert
# triggers once more, so the widget can check that the panel did open.
# OmniWM answers the trigger "not_found" (on stdout) when the live widget is
# not on the bar; meeting_alert tells that apart from other failures. Fails
# without showing the card.
meeting_card() {
    local card at=${card_at[$5]:-$EPOCHSECONDS}
    card_at[$5]=$at
    card=$($JQ -cn --arg title "$4" --arg url "$3" --argjson start $1 --argjson finish $2 \
        --argjson at $at '{at: $at, title: $title, start: $start, finish: $finish, url: $url}') || return
    publish mullion.alert "$card" || return
    TOOL_TIMEOUT=$CTL_TIMEOUT TIMED_ERR=$JOBS/trigger.err timed $JOBS/trigger.out \
        "$CTL" shell trigger live alert || return
    card_recheck=$(( EPOCHSECONDS + CARD_CHECK ))
}

# One meeting's alert ($1: start, $2: end, as meetings.jq works it out, $3:
# link, $4: title, $5: 1 to use the meeting card).
meeting_alert() {
    local start=$1 finish=$2 url=$3 title=$4
    [[ $start == <-> && $finish == <-> ]] || return
    local REPLY key
    alert_key $start "$url" || return
    key=$REPLY
    alerted[$key]=1
    if (( $5 )); then
        : >|$JOBS/trigger.out >|$JOBS/trigger.err
        meeting_card $start $finish "$url" "$title" $key && return
        local answer
        answer=$(<$JOBS/trigger.out)$'\n'$(<$JOBS/trigger.err)
        # No Live Activity capsule: notify. Any other failure (OmniWM busy, a
        # timeout) may still have shown the card, so try again on the next
        # pass instead of notifying as well, up to CARD_TRIES passes: the
        # widget opens each alert once (meeting_card), and an OmniWM that
        # keeps failing still leaves a notification.
        if [[ $answer != *not_found* ]]; then
            alert_tries[$key]=$(( ${alert_tries[$key]:-0} + 1 ))
            if (( alert_tries[$key] < CARD_TRIES )); then
                alerted[$key]=0
                return
            fi
        fi
    fi
    local detail from to
    strftime -s from %H:%M $start
    strftime -s to %H:%M $finish
    detail="$from–$to"
    call_service $url
    [[ -n $REPLY ]] && detail+=" · $REPLY"
    meetings_notify "$title" "$url" "$detail"
}

# terminal-notifier, looked up on every use so installing it later works
# without restarting OmniWM.
find_notifier() {
    find_tool terminal-notifier
}

# terminal-notifier reads its arguments as macOS defaults, which take a value
# starting with one of these as a list, a dictionary or a flag: a backslash
# keeps it text.
notifier_text() {
    if [[ $1 == [\[\(\{\<\"-]* ]]; then
        print -r -- "\\$1"
    else
        print -r -- "$1"
    fi
}

# Without the meeting card, a macOS notification instead ($1: title, $2:
# link, $3: detail). With terminal-notifier installed, clicking it opens the
# call; otherwise it only tells.
meetings_notify() {
    local title=$1 url=$2 notifier
    if notifier=$(find_notifier); then
        "$notifier" -title "$(notifier_text "$title")" -message "$(notifier_text "$3")" \
            -open "$url" -sound default -group "mullion.meeting.$url" >/dev/null 2>&1 &!
    else
        osascript - "$title" "$3" >/dev/null 2>&1 <<'APPLESCRIPT' &!
on run argv
    display notification (item 2 of argv) with title (item 1 of argv) sound name "default"
end run
APPLESCRIPT
    fi
}

# An action from the component, ["action", id, name, value]: the AirPods
# actions (see airpods_action); any other asks for every reading now. It is
# answered at once, before the readings (the meetings and the menu bar are
# read in the loop, within their timeouts), and the readings arrive when
# they are done.
handle() {
    local id= name= mode= target=
    {
        read -r id
        read -r name
        read -r mode
        read -r target
    } < <($JQ -r 'select(type == "array" and .[0] == "action") | (.[1] | tostring), (.[2] | tostring),
        ((.[3] | objects | .mode | strings) // ""), ((.[3] | objects | .device | strings) // "")' <<<"$1" 2>/dev/null)
    [[ -n $id ]] || return
    case $name in
        airpods-refresh|airpods-set)
            if [[ -n $airpods_enabled ]]; then
                airpods_action "$id" "$name" "$mode" "$target"
            else
                result "$id" false "$(text "Noise control is turned off")"
            fi
            return
            ;;
    esac
    next_idevices=0
    next_logitech=0
    next_meetings=0
    next_airpods=0
    menubar_read_at=-999
    meetings_key=
    # Every reading is sent again, changed or not.
    sent_at=()
    result "$id" true null
    refresh
}

# The shortcut hints' settings from settings.luau, read by shortcuts.awk
# (which skips comments as status-icon.awk does): shortcuts_hyper, the
# hyperKeyModifiers, and shortcuts_hints, the scratchpad letters as JSON
# ({"<id>": "<key>"}). Cached until settings.luau changes (see file_key);
# a missing settings.luau, or a shortcuts.awk that failed verify_sources,
# gives neither. Runs in the provider itself (not in $( )), so the cache
# lasts.
shortcuts_key=-
shortcuts_hyper=
shortcuts_hints='{}'
shortcuts_read() {
    local REPLY
    file_key $SETTINGS
    [[ $REPLY == "$shortcuts_key" ]] && return
    shortcuts_key=$REPLY
    shortcuts_hyper=
    shortcuts_hints='{}'
    [[ -n $REPLY ]] && source_ok shortcuts.awk || return 0
    local line parsed
    local -a fields hints
    parsed=$(awk -f $(source_path shortcuts.awk) $SETTINGS 2>/dev/null)
    for line in ${(f)parsed}; do
        fields=("${(@ps:\t:)line}")
        case $fields[1] in
            hyper) shortcuts_hyper=${fields[2]:-} ;;
            hint) (( ${#fields} == 3 )) && hints+=($line) ;;
        esac
    done
    (( ${#hints} )) || return 0
    shortcuts_hints=$(print -rl -- $hints | $JQ -Rnc 'reduce (inputs | split("\t")) as $p ({};
        if ($p | length) == 3 then .[$p[1]] = $p[2] else . end)' 2>/dev/null)
    [[ $shortcuts_hints == '{'* ]] || shortcuts_hints='{}'
}

# Start the Hyper modifier watcher (mullion-helper watch-hyper); it
# publishes mullion.hyper directly via omniwmctl on hold/release. Called at
# start and then from refresh at most every HYPER_CHECK seconds, so a
# watcher that died is started again, and one is restarted when
# hyperKeyModifiers changes or mullion-helper is upgraded, and stopped when
# it is removed. The watcher needs omniwmctl's absolute path: without one
# (omniwmctl not found) none starts.
HYPER_CHECK=10
hyper_checked=-999
hyper_key_running=
# Whether the watcher is still running: its job is in this shell's job
# table (jobstates), which zsh leaves once it has reaped the watcher, so a
# pid the system has handed out again never counts. Once it does not run,
# hyper_pid is cleared, so nothing signals that pid later.
hyper_running() {
    [[ -n $hyper_pid ]] || return 1
    if [[ -n ${(M)${(v)jobstates}:#running:*:$hyper_pid=*} ]] && kill -0 $hyper_pid 2>/dev/null; then
        return 0
    fi
    hyper_pid=
    return 1
}
# hyper_announced: mullion.hyper's first value went out; tried again at
# each check until it does.
hyper_announced=
# mullion.hyper with Hyper not held: whether hints are on, from the options.
hyper_off() {
    local on=false
    [[ -n $hyper_enabled ]] && on=true
    publish mullion.hyper "{\"enabled\":$on,\"hyper\":false}"
}
hyper_start() {
    hyper_checked=$SECONDS
    [[ -n $hyper_announced ]] || { hyper_off && hyper_announced=1 }
    [[ -n $hyper_enabled ]] || return 0
    shortcuts_read
    local ctl=
    [[ $CTL == */* && -x $CTL ]] && ctl=${CTL:a}
    local want="$mh_key $ctl $shortcuts_hyper"
    if hyper_running; then
        [[ $want == $hyper_key_running ]] && return 0
        kill $hyper_pid 2>/dev/null
    fi
    hyper_pid=
    [[ -n $MH && -n ${mh_features[watch-hyper]:-} && -n $ctl ]] || return 1
    "$MH" watch-hyper "$ctl" "$shortcuts_hyper" </dev/null >/dev/null 2>&1 &
    hyper_pid=$!
    hyper_key_running=$want
}

# Publish Dim Inactive Windows' state (see mullion.dimming above) when
# settings.luau changed since the last reading that was published. The
# query runs in the loop, within CTL_TIMEOUT seconds, so one that failed
# (OmniWM busy or too old to answer) is tried again only after
# DIMMING_RETRY seconds, unless settings.luau changes again meanwhile.
DIMMING_RETRY=60
dimming_key=-
dimming_failed_key=-
dimming_retry_at=0
dimming_refresh() {
    local REPLY key reading
    file_key $SETTINGS
    key=$REPLY
    [[ $key == "$dimming_key" ]] && return 0
    [[ $key == "$dimming_failed_key" ]] && (( SECONDS < dimming_retry_at )) && return 0
    if TOOL_TIMEOUT=$CTL_TIMEOUT timed $JOBS/dimming.out "$CTL" query inactive-dimming --format json; then
        reading=$($JQ -c '.result.payload | objects | {enabled: (.enabled == true)}' $JOBS/dimming.out 2>/dev/null)
        if [[ $reading == '{'* ]] && publish mullion.dimming "$reading"; then
            dimming_key=$key
            return 0
        fi
    fi
    dimming_failed_key=$key
    dimming_retry_at=$(( SECONDS + DIMMING_RETRY ))
    return 0
}

# Publish the scratchpad shortcut letters (toggleScratchpad.<id>, see
# shortcuts_read) as mullion.scratchpadHints whenever they change; {} once
# settings.luau is gone, so no stale letters stay.
hints_last=
scratchpad_hints_refresh() {
    [[ -n $hyper_enabled ]] || return 0
    shortcuts_read
    [[ $shortcuts_hints == "$hints_last" ]] && return 0
    # Remembered only once sent, so a failed publish is tried again.
    publish mullion.scratchpadHints "$shortcuts_hints" && hints_last=$shortcuts_hints
}

# Every reading that is due.
refresh() {
    collect_jobs
    menubar_refresh
    scratchpad_hints_refresh
    dimming_refresh
    (( SECONDS - hyper_checked >= HYPER_CHECK )) && hyper_start
    if (( SECONDS >= next_idevices )); then
        next_idevices=$(( SECONDS + DEVICE_POLL ))
        # Here, not in the job, so what is found is remembered.
        mh_refresh
        start_job idevices idevices_read
    fi
    if (( SECONDS >= next_logitech )); then
        next_logitech=$(( SECONDS + DEVICE_POLL ))
        start_job logitech logitech_read
    fi
    if [[ -z $airpods_enabled ]]; then
        # No readings: a pair file an earlier run left goes, so the Flex
        # recipe does not keep naming it.
        airpods_save_device ''
    elif (( SECONDS >= next_airpods )); then
        # Until the reading arrives; airpods_apply plans the next one.
        next_airpods=$(( SECONDS + AIRPODS_POLL ))
        airpods_start
    fi
    (( SECONDS >= next_meetings )) && meetings_refresh
    meetings_alert
}

# Remove the temporary folders ($1: where they are) that providers which
# are gone left behind, with what they held (calendar rows, which may hold
# passcodes, after a SIGKILL). A folder counts as gone when the pid in its
# pid file no longer runs; one without a pid file (an older helper's, or
# one killed before writing it) only once it was not changed for
# JOBS_STALE seconds, as a live provider changes its folder every minute.
# Only the user's own folders, and never this run's.
JOBS_STALE=3600
jobs_prune() {
    local dir pid
    local -a mtime
    for dir in $1/mullion-helper.*(N/U); do
        [[ $dir == $JOBS ]] && continue
        pid=
        [[ -r $dir/pid ]] && pid=$(<$dir/pid)
        if [[ $pid == <-> ]]; then
            kill -0 $pid 2>/dev/null && continue
        else
            zstat -A mtime +mtime -- $dir 2>/dev/null || continue
            (( EPOCHSECONDS - mtime[1] >= JOBS_STALE )) || continue
        fi
        rm -rf $dir
    done
}

# Leaving: this run's temporary folder goes. When the provider ends any
# other way than through stop (an error, or exit at start), the Hyper
# watcher is ended and mullion.hyper set off, best effort within
# CTL_TIMEOUT seconds, so no hint letters stay up.
stopped=
on_exit() {
    if [[ -z $stopped && -n $hyper_announced ]]; then
        hyper_running && kill $hyper_pid 2>/dev/null
        hyper_off
    fi
    rm -rf $JOBS
}

# Stopping: tell the widgets, so tiles do not stay hidden on a stale reading.
# OmniWM closes stdin, then sends SIGTERM: either way, say so first.
# The values are set at once, each within a second, since OmniWM
# kills the provider two seconds after asking it to stop.
stop() {
    # Once only: OmniWM's SIGTERM comes while the end of input is still
    # being handled, and a second run would send every value twice.
    trap '' TERM HUP INT
    stopped=1
    local name hints_on=false
    local -a sets
    [[ -n $hyper_enabled ]] && hints_on=true
    [[ -n $timed_pid ]] && kill $timed_pid 2>/dev/null
    hyper_running && kill $hyper_pid 2>/dev/null
    for name in ${(k)job_pid}; do
        stop_job $name
    done
    # The pair goes with the readings, so the Flex recipe leaves the choice
    # to pods-control.
    airpods_drop_device
    # Device batteries the helper no longer renews go too.
    local -A off=(
        mullion.menubar '{"off":true}'
        mullion.hyper "{\"enabled\":$hints_on,\"hyper\":false}"
        mullion.idevices '{"devices":[]}'
        mullion.logitech '{"devices":[]}'
        mullion.airpods '{"off":true}'
        mullion.dimming '{"off":true}'
    )
    for name in ${(k)off}; do
        TOOL_TIMEOUT=1 timed /dev/null "$CTL" shell set $name "$off[$name]" &
        sets+=$!
    done
    wait $sets 2>/dev/null
    exit 0
}

# The next line from stdin into line, waiting at most $1 seconds. Returns 0
# for a line, 1 when the time is up and 2 at the end of input (OmniShell
# stopped the provider). sysread tells the two apart by its status (4: time
# up, 5: end of input), which read -t cannot; input is kept in inbuf until
# its line is whole.
inbuf=
read_line() {
    local chunk st
    while [[ $inbuf != *$'\n'* ]]; do
        chunk=
        sysread -t $1 -i 0 chunk
        st=$?
        case $st in
            0) inbuf+=$chunk ;;
            4) return 1 ;;
            *)
                # End of input (5) or a read error: a last unterminated line
                # still counts.
                [[ -n $inbuf ]] || return 2
                line=$inbuf
                inbuf=
                return 0
                ;;
        esac
    done
    line=${inbuf%%$'\n'*}
    inbuf=${inbuf#*$'\n'}
    return 0
}

main() {
    if [[ -z $JQ ]]; then
        report "jq is missing: Mullion helper needs macOS 15 or later, or jq installed"
        exit 1
    fi
    trap stop TERM HUP INT
    jobs_prune ${JOBS:h}
    verify_sources
    mh_find
    hyper_start
    refresh
    local line
    while true; do
        line=
        read_line $MENU_POLL
        case $? in
            0)
                handle "$line"
                collect_jobs
                ;;
            1) refresh ;;
            *) stop ;;
        esac
    done
}

[[ $ZSH_EVAL_CONTEXT == toplevel ]] && main

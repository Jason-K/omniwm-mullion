#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-only
# Copyright (C) 2026 olujicz
#
# After an install: OmniWM runs the helper's provider.zsh only while
# settings.luau approves its exact contents (shellPermissions.programs, the
# file's SHA-256), so a changed script stops until it is approved again.
#
#   approve.sh check <style folder> <backups folder>
#     Says so when the installed script differs from the approved one.
#   approve.sh approve <style folder> <backups folder>
#     Carries an existing approval forward to the installed script: shows
#     the diff from the approved copy (found among the install backups),
#     asks when run from a terminal, then writes the new SHA-256 into that
#     one entry.
#
# It never approves a script that was not approved before: only an entry
# that is allowed (denied = false), named "helper", runs provider.zsh and
# comes from this very folder is changed. A style from OmniWM's gallery is
# approved through OmniWM, never here. OMNIWM_SETTINGS overrides the path
# of settings.luau (for the tests).
set -eu
mode=${1:?usage: approve.sh check|approve <style folder> <backups folder>}
dest=${2:?usage: approve.sh check|approve <style folder> <backups folder>}
backups=${3:?usage: approve.sh check|approve <style folder> <backups folder>}
settings=${OMNIWM_SETTINGS:-$HOME/.config/omniwm/settings.luau}
folder=$dest/widgets/helper
script=$folder/provider.zsh

[ -f "$script" ] && [ -f "$settings" ] || exit 0
new=$(shasum -a 256 "$script" | cut -d ' ' -f 1)

# entry get|set [sha]: the one approval entry for this folder's script.
# get prints its SHA-256 (exit 3 when there is none, 4 when it is denied,
# 5 when more than one matches); set writes settings.luau with the SHA-256
# replaced, through a private file renamed into place.
entry() {
    APPROVE_SOURCE=$folder APPROVE_SHA=${2:-} perl -0777 -e '
        my ($mode, $path) = @ARGV;
        open(my $in, "<", $path) or exit 3;
        local $/; my $text = <$in>; close($in);
        my $source = quotemeta($ENV{APPROVE_SOURCE});
        my @found;
        # Each table one level deep, as OmniWM writes a program entry.
        while ($text =~ /\{((?:[^{}]|\{[^{}]*\})*)\}/g) {
            my ($body, $end) = ($1, pos($text));
            next unless $body =~ /(?:^|[\s,])name\s*=\s*"helper"\s*,/
                && $body =~ /(?:^|[\s,])source\s*=\s*"$source"\s*,/
                && $body =~ /(?:^|[\s,])command\s*=\s*\{\s*"provider\.zsh"\s*,?\s*\}/
                && $body =~ /(?:^|[\s,])sha256\s*=\s*"[0-9a-f]{64}"/;
            push @found, [$end - length($body) - 1, $body]; # where the body starts
            pos($text) = $end;
        }
        exit 3 unless @found;
        exit 5 if @found > 1;
        my ($start, $body) = @{$found[0]};
        exit 4 unless $body =~ /(?:^|[\s,])denied\s*=\s*false\s*,/;
        my ($old) = $body =~ /sha256\s*=\s*"([0-9a-f]{64})"/;
        if ($mode eq "get") { print "$old\n"; exit 0 }
        my $sha = $ENV{APPROVE_SHA};
        exit 2 unless $sha =~ /^[0-9a-f]{64}$/;
        (my $next = $body) =~ s/(sha256\s*=\s*")[0-9a-f]{64}"/$1$sha"/;
        substr($text, $start, length($body)) = $next;
        print $text;
    ' "$1" "$settings"
}

status=0
old=$(entry get) || status=$?
case $status in
0) ;;
3) # Never approved from this folder: OmniWM asks the first time.
    [ "$mode" = check ] || echo "approve: the helper was never approved from $folder; approve it once in OmniWM's Settings"
    exit 0 ;;
4)
    echo "approve: the helper is denied in OmniWM's Settings; left as it is"
    exit 0 ;;
5)
    echo "approve: more than one approval for $folder in $settings; approve it in OmniWM's Settings" >&2
    exit 1 ;;
*)
    echo "approve: could not read $settings" >&2
    exit 1 ;;
esac
[ "$old" = "$new" ] && exit 0

if [ "$mode" = check ]; then
    echo "The helper's provider.zsh changed, so OmniWM stops running it until it is approved:"
    echo "approve it in OmniWM's Settings, or run: make install APPROVE=1"
    exit 0
fi

# The approved copy, from the newest install backup that holds it.
# Backups are named by date, so the glob lists them oldest first.
approved=
for copy in "$backups"/*/widgets/helper/provider.zsh; do
    [ -f "$copy" ] || continue
    [ "$(shasum -a 256 "$copy" | cut -d ' ' -f 1)" = "$old" ] && approved=$copy
done
echo "Approving the helper's provider.zsh: $old -> $new"
if [ -n "$approved" ]; then
    diff -u "$approved" "$script" || true
else
    echo "(no backup holds the approved copy, so there is no diff to show)"
fi
if [ -t 0 ]; then
    printf 'Approve this provider.zsh in OmniWM? [y/N] '
    read -r answer
    case $answer in
    [yY] | [yY][eE][sS]) ;;
    *)
        echo "Not approved: OmniWM will ask"
        exit 0 ;;
    esac
fi

# Beside settings.luau, so the rename stays on one file system.
tmp=$(mktemp "$(dirname "$settings")/.settings.luau.XXXXXX")
trap 'rm -f "$tmp"' EXIT
entry set "$new" >"$tmp"
chmod "$(stat -f %Lp "$settings")" "$tmp"
mv -f "$tmp" "$settings"
trap - EXIT
echo "Approved in $settings"

#!/bin/sh
# First chat. The local profile takes effect when the student opens the child folder.
set -eu
[ "$(pwd -P)" = "$(cd "$HOME" && pwd -P)/Decision614" ] || {
    echo "Open Decision614 directly inside your home folder." >&2
    exit 1
}
for entry in * .[!.]* ..?*; do
    [ -e "$entry" ] || [ -L "$entry" ] || continue
    [ "$entry" = ".DS_Store" ] && continue
    echo "Keep existing files. Use an empty Decision614 or reopen the prepared Forecasting project." >&2
    exit 1
done
umask 077
mkdir Forecasting Forecasting/.codex Forecasting/.course Forecasting/.course/tmp
tmp=$(printf '%s' "$(pwd -P)/Forecasting/.course/tmp" | sed 's/[&|]/\\&/g')
sed -e "s|COURSE_TMP|$tmp|" -e 's/^#mac //' -e '/^#windows /d' "$(dirname "$0")/desktop-profile.toml" > Forecasting/.codex/config.toml
printf '%s\n' 'Decision 614 permission check only.' > outside.txt
echo 'Open Decision614/Forecasting as a new Local project. Check for duke_forecasting before continuing.'

#!/bin/bash
# Builds Sill.app for a macOS VM on an Intel host (x86_64 alone) and keeps two builds: this one and
# the one before (CLAUDE.md, "This fork").
#
#   Scripts/build-vm.sh     builds/current/Sill.app; what was there goes to builds/previous,
#                           and the build that was in builds/previous is deleted
#
# Nothing in builds/ moves until the new app is built, signed and checked, so a failed build leaves
# both as they were. It installs nothing: copy builds/current/Sill.app to the VM's /Applications.
set -euo pipefail
cd "$(dirname "$0")/.."

next=builds/next
rm -rf "$next"            # a run that failed half way
mkdir -p "$next"
trap 'rm -rf "$next"' EXIT
SILL_UNIVERSAL=1 SILL_ARCHS=x86_64 SILL_APP_OUT="$next/Sill.app" Scripts/make-app.sh

codesign --verify --strict --deep "$next/Sill.app"
archs="$(lipo -archs "$next/Sill.app/Contents/MacOS/Sill")"
[ "$archs" = x86_64 ] || { echo "error: built for '$archs', not x86_64; builds/ is as it was." >&2; exit 1; }

if [ -d builds/current ]; then
    rm -rf builds/previous
    mv builds/current builds/previous
fi
mv "$next" builds/current

for which in current previous; do
    plist="builds/$which/Sill.app/Contents/Info.plist"
    [ -f "$plist" ] || continue
    echo "$which: $(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$plist")" \
        "($(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$plist"))," \
        "$(/usr/libexec/PlistBuddy -c 'Print :SillCommit' "$plist" 2>/dev/null || echo 'no commit')"
done

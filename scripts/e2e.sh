#!/bin/bash
# Drives the built app the way a person would: copy, ⇧⌥⌘V, press a number, check what landed.
# For CI machines only. It edits the system permission database, which a normal Mac forbids.
set -euo pipefail
cd "$(dirname "$0")/.."
[ "${CI:-}" = true ] || { echo "CI only"; exit 1; }
out=dist/e2e; mkdir -p "$out"
trap 'screencapture -x "$out/last.png" || true' EXIT

keys() { osascript -e "tell application \"System Events\" to $1"; }
shortcut() { keys 'key code 9 using {shift down, option down, command down}'; sleep 1; }

allow="INSERT OR REPLACE INTO access (service, client, client_type, auth_value, auth_reason, auth_version, flags) VALUES ('kTCCServiceAccessibility','com.alliswell.paste-o',0,2,4,1,0);"
sudo sqlite3 "/Library/Application Support/com.apple.TCC/TCC.db" "$allow"

open dist/Paste-O.app; sleep 3
pgrep -x PasteO

# A bold rich-text copy, then a plain one, so the rich one is item 2.
printf '{\\rtf1\\ansi{\\fonttbl\\f0\\fswiss Helvetica-Bold;}\\f0\\b\\fs72 Rich and bold}' > "$out/rich.rtf"
osascript -e "set the clipboard to (read (POSIX file \"$PWD/$out/rich.rtf\") as «class RTF »)"; sleep 1
printf 'Second line of copy\nwith a line break' | pbcopy; sleep 1

printf '{\\rtf1\\ansi }' > "$out/target.rtf"
open -a TextEdit "$out/target.rtf"; sleep 4
shortcut
screencapture -x "$out/picker.png"
keys 'key code 19'; sleep 1          # 2
keys 'key code 1 using command down'; sleep 2  # ⌘S
screencapture -x "$out/pasted.png"

cat "$out/target.rtf"
[ "$(textutil -convert txt -stdout "$out/target.rtf" | tr -d '\n')" = "Rich and bold" ]
! grep -q 'Helvetica-Bold' "$out/target.rtf"
! grep -q 'fs72' "$out/target.rtf"

# Passwords stay out: a concealed copy must not become item 1.
osascript -l JavaScript -e '
ObjC.import("AppKit"); const p = $.NSPasteboard.generalPasteboard; p.clearContents;
p.setStringForType("hunter2", "public.utf8-plain-text"); p.setStringForType("", "org.nspasteboard.ConcealedType");' ; sleep 1
shortcut
screencapture -x "$out/concealed.png"
keys 'key code 18'; sleep 1          # 1
keys 'key code 1 using command down'; sleep 2
textutil -convert txt -stdout "$out/target.rtf" | tee /dev/stderr | grep -q 'Rich and boldRich and bold'

# Pins survive a quit: pin item 1, restart, and it is still item 1 after a newer copy.
printf 'Pinned reply' | pbcopy; sleep 1
shortcut
keys 'key code 35'; sleep 1          # P
screencapture -x "$out/pinned.png"
keys 'key code 53'; sleep 1          # esc
pkill -x PasteO; sleep 1; open dist/Paste-O.app; sleep 3
printf 'Newer copy' | pbcopy; sleep 1
open -a TextEdit; sleep 1
shortcut
screencapture -x "$out/pinned-after-restart.png"
keys 'key code 18'; sleep 1          # 1
keys 'key code 1 using command down'; sleep 2
textutil -convert txt -stdout "$out/target.rtf" | tee /dev/stderr | grep -q 'Pinned reply$'
echo "E2E passed"

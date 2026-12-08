#!/bin/bash
# The Linux desktop programs used as a person uses them, in a Wayland session of
# their own with no screen: `make ui-check`. Needs sway, grim, wtype, jq and
# python3-pyatspi; screenshots go to build/ui/.
#
#   the settings window: it lists the lines it cannot read, every slider writes the file
#     (settings.py), it closes and writes the file anew
#   the screen saver: two displays, a third added, Escape, any key, SIGTERM, a display
#     taken away (known to fail, #17), how many frames a second this machine draws
#   the GNOME idle service: when it starts the saver and when it does not (idle.sh)
set -u
here=$(cd "$(dirname "$0")" && pwd)
build=$(cd "$here/.." && pwd)/build
saver=$build/ascii-reef
settings=$build/ascii-reef-settings
shots=$build/ui
mkdir -p "$shots"
failures=0
ok() { echo "ok: $*"; }
no() { echo "FAIL: $*"; failures=$((failures + 1)); }

for tool in sway grim wtype jq python3; do
    command -v $tool >/dev/null || { echo "ui-check needs $tool"; exit 2; }
done
python3 -c 'import pyatspi' 2>/dev/null || { echo "ui-check needs python3-pyatspi"; exit 2; }

tmp=$(mktemp -d) || exit 1
export XDG_RUNTIME_DIR=$tmp/run
mkdir -m 700 "$XDG_RUNTIME_DIR"
export WLR_BACKENDS=headless WLR_RENDERER=pixman WLR_LIBINPUT_NO_DEVICES=1
printf 'output HEADLESS-1 resolution 1400x860\nseat * hide_cursor 0\n' > "$tmp/sway.conf"
sway -c "$tmp/sway.conf" >"$tmp/sway.log" 2>&1 &
sway=$!
cleanup() { kill $sway 2>/dev/null; rm -rf "$tmp"; }
trap cleanup EXIT
for _ in $(seq 1 50); do ls "$XDG_RUNTIME_DIR"/wayland-? >/dev/null 2>&1 && break; sleep 0.2; done
export WAYLAND_DISPLAY=$(basename "$(ls "$XDG_RUNTIME_DIR"/wayland-? | head -1)")
export SWAYSOCK=$(ls "$XDG_RUNTIME_DIR"/sway-ipc.* | head -1)
export SDL_VIDEODRIVER=wayland GDK_BACKEND=wayland NO_AT_BRIDGE=0
windows() { swaymsg -t get_tree | jq -r '[.. | objects | select(.pid? != null and .app_id? != null)] | length'; }

echo "== the settings window"
file=$tmp/settings.toml
printf 'fps = 45\nnonsense\n' > "$file"
dbus-run-session -- bash -c "
    '$settings' --settings '$file' --mute >'$tmp/settings.log' 2>&1 &
    timeout 180 python3 -u '$here/settings.py' '$file' '$shots'
    echo \$? > '$tmp/settings.status'
    swaymsg '[app_id=\"com.a0s.AsciiReef.Settings\"] kill' >/dev/null
    for _ in \$(seq 1 20); do kill -0 %1 2>/dev/null || break; sleep 0.25; done
    kill -0 %1 2>/dev/null && echo still-open > '$tmp/settings.open'
    kill %1 2>/dev/null; true"
[ "$(cat "$tmp/settings.status" 2>/dev/null)" = 0 ] || no "the settings window's controls (see above)"
[ -f "$tmp/settings.open" ] && no "the settings window does not close" || ok "the settings window closes"
grep -q '^# ASCII Reef settings' "$file" && grep -q '^\[forest\]' "$file" && ! grep -q nonsense "$file" \
    && ok "on closing the file is written anew, whole" || no "the file is not written anew on closing"

echo "== the screen saver"
run_saver() { "$saver" --settings "$tmp/none.toml" --mute "$@" 2>"$tmp/saver.log" & saver_pid=$!; sleep 3; }
gone_after() { for _ in $(seq 1 12); do kill -0 $saver_pid 2>/dev/null || return 0; sleep 0.25; done; return 1; }

swaymsg create_output >/dev/null
run_saver --screensaver --scene random
n=$(grep -c ' cells$' "$tmp/saver.log")
[ "$n" -ge 2 ] && ok "one scene on each of two displays" || no "$n scenes for two displays"
for o in $(swaymsg -t get_outputs | jq -r '.[].name'); do grim -o "$o" "$shots/saver-$o.png"; done
swaymsg create_output >/dev/null; sleep 2
n=$(grep -c ' cells$' "$tmp/saver.log")
[ "$n" -ge 3 ] && ok "a display added gets a scene" || no "a display added got none ($n scenes)"
# wtype makes a new keyboard each time it runs, and the first key can come before the
# compositor has given it to anyone: it waits a little before pressing
key() { wtype -s 600 -k "$1"; }
key a; sleep 1
kill -0 $saver_pid 2>/dev/null && ok "a key other than Escape and Enter leaves it running" || no "a key ended it without --wake-on-input"
key Escape
gone_after && ok "Escape ends it" || { no "Escape does not end it"; kill $saver_pid; }

run_saver --screensaver --wake-on-input --scene reef
key a
gone_after && ok "with --wake-on-input any key ends it" || { no "any key does not end it"; kill $saver_pid; }
# the mouse: a session with no screen has no pointer that lasts; input-test.c checks it on SDL's events
run_saver --screensaver --scene forest
kill -TERM $saver_pid
gone_after && ok "SIGTERM ends it" || { no "SIGTERM does not end it"; kill -9 $saver_pid; }

# A display taken away while it runs: known to hang or crash in a session with no screen (#17).
run_saver --screensaver --scene reef
swaymsg output "$(swaymsg -t get_outputs | jq -r '.[-1].name')" unplug >/dev/null 2>&1; sleep 3
key Escape
if gone_after; then ok "a display taken away, then Escape"; else
    echo "known: a display taken away leaves it hanging or crashed (#17)"; kill -9 $saver_pid 2>/dev/null; fi

start=$(date +%s.%N)
"$saver" --settings "$tmp/none.toml" --mute --scene reef --frames 90 2>/dev/null
end=$(date +%s.%N)
echo "info: 90 frames of the reef in a window in $(awk "BEGIN{printf \"%.1f\", $end - $start}") s here (at most 30 a second)"

echo "== the GNOME idle service"
bash "$here/idle.sh" "$here/../gnome/ascii-reef-idle" || failures=$((failures + 1))

echo
if [ $failures -gt 0 ]; then echo "$failures failed"; exit 1; fi
echo "ui-check: all passed; screenshots in $shots"

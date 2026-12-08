#!/bin/bash
# ascii-reef-idle against a GNOME that is not there: gdbus and the saver are stand-ins
# that say what the test wants and note when the saver is started.
set -u
idle_script=$1
tmp=$(mktemp -d) || exit 1
trap 'kill $watcher 2>/dev/null; sleep 1; pkill -f "$tmp/bin/saver"; rm -rf "$tmp"' EXIT
mkdir "$tmp/bin"
cat > "$tmp/bin/gdbus" <<'EOF'
#!/bin/bash
case "$*" in
    *GetIdletime*) echo "(uint64 $(cat "$STATE/idle"),)" ;;
    *ScreenSaver.GetActive*) echo "($(cat "$STATE/locked"),)" ;;
    *IsInhibited*) echo "($(cat "$STATE/inhibited"),)" ;;
esac
EOF
cat > "$tmp/bin/saver" <<'EOF'
#!/bin/bash
echo "$*" >> "$STATE/started"
# until the test says it is ended by hand, or the idle service ends it
trap 'echo ended >> "$STATE/stopped"; exit 0' TERM
while [ ! -f "$STATE/leave" ]; do sleep 0.2; done
rm -f "$STATE/leave"
EOF
chmod +x "$tmp/bin/gdbus" "$tmp/bin/saver"
export STATE=$tmp PATH=$tmp/bin:$PATH ASCII_REEF=$tmp/bin/saver
failures=0
check() { # what the session is like, then whether the saver should have started
    echo "$1" > "$tmp/idle"; echo "$2" > "$tmp/locked"; echo "$3" > "$tmp/inhibited"
    rm -f "$tmp/started"; sleep 6
    started=no; [ -f "$tmp/started" ] && started=yes
    [ $started = yes ] && touch "$tmp/leave"
    if [ "$started" = "$4" ]; then echo "ok: $5"; else echo "FAIL: $5 (started: $started)"; failures=$((failures + 1)); fi
}
bash "$idle_script" 60 &
watcher=$!
check 10000 false false no "not idle long enough: nothing starts"
check 70000 false false yes "idle a minute and more: the saver starts"
grep -q -- '--screensaver --wake-on-input' "$tmp/started" 2>/dev/null \
    && echo "ok: it starts full screen, to end on any input" || { echo "FAIL: started without --screensaver --wake-on-input"; failures=$((failures + 1)); }
check 70000 true false no "the screen locked: nothing starts"
check 70000 false true no "something keeps the screen awake: nothing starts"

# GNOME blanks the screen while it runs: it ends, so neither music nor drawing goes on in the dark
echo 1000 > "$tmp/idle"; sleep 6
echo 70000 > "$tmp/idle"; echo false > "$tmp/locked"; echo false > "$tmp/inhibited"; rm -f "$tmp/stopped" "$tmp/leave" "$tmp/started"
for _ in $(seq 1 40); do [ -f "$tmp/started" ] && break; sleep 0.25; done
echo true > "$tmp/locked"; sleep 4
if [ -f "$tmp/stopped" ]; then echo "ok: the screen blanked while it ran: it is ended"
else echo "FAIL: the screen blanked while it ran and it goes on"; failures=$((failures + 1)); touch "$tmp/leave"; fi
kill $watcher

# without a number it takes the minutes the settings window wrote, read anew every round
mkdir -p "$tmp/config/ascii-reef"
printf 'idleMinutes = 3\n' > "$tmp/config/ascii-reef/settings.toml"
XDG_CONFIG_HOME=$tmp/config bash "$idle_script" &
watcher=$!
check 150000 false false no "idle 2.5 minutes, 3 set in the settings: nothing starts"
check 190000 false false yes "idle over 3 minutes, 3 set in the settings: the saver starts"
printf 'idleMinutes = 1\n' > "$tmp/config/ascii-reef/settings.toml"
check 1000 false false no "someone came back: nothing starts"
sleep 6 # the round after a saver ends comes up to 12 s later
check 70000 false false yes "the settings changed to 1 minute: it holds at once"
check 1000 false false no "someone came back: nothing starts"
sleep 6
printf 'idleMinutes = 0\n' > "$tmp/config/ascii-reef/settings.toml"
check 3600000 false false no "Never in the settings: nothing starts, an hour idle or not"
exit $failures

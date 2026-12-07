#!/bin/bash
# ascii-reef-idle against a GNOME that is not there: gdbus and the saver are stand-ins
# that say what the test wants and note when the saver is started.
set -u
idle_script=$1
tmp=$(mktemp -d) || exit 1
trap 'kill $watcher 2>/dev/null; rm -rf "$tmp"' EXIT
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
EOF
chmod +x "$tmp/bin/gdbus" "$tmp/bin/saver"
export STATE=$tmp PATH=$tmp/bin:$PATH ASCII_REEF=$tmp/bin/saver
failures=0
check() { # what the session is like, then whether the saver should have started
    echo "$1" > "$tmp/idle"; echo "$2" > "$tmp/locked"; echo "$3" > "$tmp/inhibited"
    rm -f "$tmp/started"; sleep 6
    started=no; [ -f "$tmp/started" ] && started=yes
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
exit $failures

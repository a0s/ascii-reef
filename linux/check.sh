#!/bin/sh
# Run the same simulator and OpenGL shader as the windowed viewer, via EGL.
set -eu
bin=$1
tmp=$(mktemp -d "${TMPDIR:-/tmp}/ascii-reef-check.XXXXXXXX")
pid=
cleanup() {
    if [ -n "$pid" ]; then kill -TERM "$pid" 2>/dev/null || true; fi
    rm -rf "$tmp"
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM
export SDL_VIDEODRIVER=${SDL_VIDEODRIVER:-offscreen}

capture() {
    "$bin" --scene "$scene" --size 640x360 --fixed-start --seed 7 --no-hud --mute "$@"
}

for scene in reef aquarium; do
    capture --time 5 --text > "$tmp/$scene.txt"
    awk 'length != 160 {exit 1} END {if (NR != 45) exit 1}' "$tmp/$scene.txt"
    capture --time 5 --snapshot "$tmp/$scene.png"
    capture --time 5 --snapshot "$tmp/repeat.png"
    cmp "$tmp/$scene.png" "$tmp/repeat.png"
    capture --time 12 --snapshot "$tmp/later.png"
    if cmp -s "$tmp/$scene.png" "$tmp/later.png"; then
        echo "$scene produced identical images at 5 and 12 seconds" >&2
        exit 1
    fi
    capture --frames 30
done

if cmp -s "$tmp/reef.txt" "$tmp/aquarium.txt"; then
    echo 'reef and aquarium produced identical grids' >&2
    exit 1
fi

"$bin" --scene reef --screensaver --mute 2>"$tmp/saver.log" &
pid=$!
# Wait until a real scene exists before delivering the signal.
for i in $(seq 1 100); do
    if grep -q ' cells$' "$tmp/saver.log"; then break; fi
    sleep 0.05
done
grep -q ' cells$' "$tmp/saver.log"
kill -TERM "$pid"
wait "$pid"
pid=
echo 'OK: two animated scenes, repeatable PNG captures, 30-frame playback and SIGTERM'

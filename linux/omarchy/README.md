# ASCII Reef on Omarchy

This optional integration replaces Omarchy's idle screensaver with ASCII Reef. It clones the idle service and leaves the lock service in charge of authentication. It has been prepared for Omarchy **4.6.0-1**; the generator checks the installed service's SHA-256 before applying its patch. The configured idle and lock times remain in `~/.config/omarchy/shell.json`.

## Generate and enable the clone

Build the Linux executable first, then run these commands from the repository root in an Omarchy session:

```bash
binary="$PWD/linux/build/ascii-reef"
scene=random
plugin=$(linux/omarchy/build-plugin "$binary" "$scene")
printf '%s\n' "$plugin"
```

The first argument is an absolute path to the executable; the second is `reef`, `aquarium`, or `random`. Both default to the values above. The generated command runs muted. To preview it:

```bash
"$binary" --scene "$scene" --fullscreen --mute --screensaver
```

Check the currently enabled services and record the idle and lock settings:

```bash
omarchy plugin list --json | jq -e '
  any(.[]; .id == "omarchy.idle" and .enabled) and
  all(.[]; .clonedFrom != "omarchy.idle" or (.enabled | not))
'
omarchy-shell idle status | jq '{enabled, stayAwake, appInhibitors, screensaver, lock}'
omarchy-shell lock status | jq '{locked, secure, passwordPam}'
```

If the first command returns `true`, install the generated clone and enable it. The script refuses to overwrite an existing plugin and backs up `shell.json` before enabling the clone.

```bash
(
  set -eu
  test -x "$binary"
  test -f "$plugin/manifest.json"
  config="$HOME/.config/omarchy"
  plugins="$config/plugins"
  destination="$plugins/ascii-reef.idle"
  if [ -e "$destination" ] || [ -L "$destination" ]; then
    printf 'A plugin already exists at %s\n' "$destination" >&2
    exit 1
  fi
  if [ -f "$config/shell.json" ]; then
    backup=$(mktemp linux/omarchy/build/shell.json.before.XXXXXX)
    cp -- "$config/shell.json" "$backup"
    printf 'Backup: %s\n' "$backup"
  fi
  mkdir -p -- "$plugins"
  stage=$(mktemp -d -- "$config/.ascii-reef.XXXXXX")
  trap 'rm -rf -- "$stage"' EXIT
  cp -a -- "$plugin/." "$stage/"
  mv -T --update=none-fail -- "$stage" "$destination"
  omarchy-shell shell rescanPlugins
)

omarchy plugin list --json | jq '.[] | select(.id == "ascii-reef.idle")'
omarchy plugin enable ascii-reef.idle
omarchy-shell idle status | jq '{enabled, stayAwake, appInhibitors, screensaver, lock}'
```

Confirm that `ascii-reef.idle` is enabled, `omarchy.idle` is disabled, `omarchy.lock` is enabled, and the idle and lock times match those recorded before the change. Restarting the Omarchy shell may be necessary if Qt has cached an older version of the plugin: run `omarchy restart shell` while the session is unlocked, then check the service status again.

## Verify the session

1. Wait for the configured screensaver timeout. Move the mouse and check that the animation continues. Press Enter or Escape before the lock deadline and confirm that the desktop returns.
2. Wait through another cycle until the lock deadline, then confirm that Omarchy requests your usual authentication. `omarchy-shell lock status` reports `secure: true` while the compositor holds the session lock.
3. Test a manual lock while the screensaver is running and confirm that it has closed after unlocking. Also test suspend and resume according to your authentication settings.

## Revert

```bash
omarchy plugin disable ascii-reef.idle
omarchy plugin list --json | jq '.[] | select(.id == "omarchy.idle" or .id == "ascii-reef.idle")'
omarchy-shell idle status
```

Disabling the clone restores the original service. If needed, explicitly select it with `omarchy plugin enable omarchy.idle`. After confirming that the original service is enabled, the clone directory can be moved out of the plugin directory:

```bash
archive=$(mktemp -d linux/omarchy/build/clone-disabled.XXXXXX)
mv -- "$HOME/.config/omarchy/plugins/ascii-reef.idle" "$archive/"
omarchy-shell shell rescanPlugins
```

## Behavior and limits

- With the clone enabled, the settings window shows these idle and lock times in place of "Start after", with a link that opens `shell.json` in Omarchy's editor.
- The clone honors the original idle and lock times, application inhibitors and Stay Awake setting. It stops the screensaver when the session locks or the idle cycle is cancelled by an inhibitor or configuration change.
- Enter and Escape close the screensaver. Mouse input does not close it, and mouse activity does not cancel the pending lock deadline. The other options come from `~/.config/ascii-reef/settings.toml`, which the settings window writes.
- Manual `omarchy launch screensaver force` still launches the native saver. The Omarchy screensaver toggle remains in effect. If the executable cannot start, the idle service continues to the lock deadline and reports the launch error in the shell log.
- Disable the clone before updating Omarchy, then review it for compatibility with the updated service. Existing D-Bus inhibitors may need to be requested again when switching services.

The original idle service, plugin loader and lock commands were inspected on December 5, 2026. Earlier integration tests used an isolated Quickshell instance and a headless Sway session; lock and wake actions were simulated. Validate real authentication and suspend behavior in your own session. The current version was exercised on one physical Hyprland display; physical multi-monitor behavior remains unverified.

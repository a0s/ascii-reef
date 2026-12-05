# ASCII Reef on Linux

This port runs the original Swift simulations on Linux and renders their character grids with SDL2, Cairo and OpenGL ES. The reef has a clownfish and a crab; the aquarium has a crab, sea grass, a clam and bubbles. In screensaver mode, each display gets its own scene.

## Build and run

The build requires GNU Make 4.3 or later, a C compiler, a Linux Swift toolchain with Foundation, `pkg-config`, SDL2, Cairo and OpenGL ES 3.0. If libmpv is available at build time, the original ambient track can play in a loop. Mesa can render the shader in software.

```sh
make -C linux -j2
build/linux/ascii-reef --scene reef
build/linux/ascii-reef --scene aquarium --fish --fish-count 3
```

Make looks for `build/linux/toolchain/usr/bin/swiftc` first, then `swiftc` on `PATH`. Set `SWIFTC=/path/to/swiftc` to choose a toolchain. The default build links the Swift runtime and Foundation statically; other graphics and audio libraries remain dynamic dependencies. Copy `ambient.m4a` alongside the executable to retain audio. For toolchains without static libraries, build with `make -C linux SWIFT_LINK=` and provide the Swift runtime at execution time.

### Isolated Swift toolchain on Arch x86-64

The port was built with Swift 6.4.3. If Swift is already installed, use it directly. The following downloads the official UBI 10 toolchain, verifies its SHA-256 and installs it in the ignored `build/linux/toolchain` directory. Extraction requires roughly 4.7 GiB. The compatibility links provide ncurses library names expected by this toolchain; `libxml2.so.2` must also be available.

```sh
(
  set -eu
  tc=build/linux/toolchain
  archive=$(mktemp "${TMPDIR:-/tmp}/ascii-reef-swift.XXXXXXXX")
  trap 'rm -f "$archive"' EXIT
  mkdir -p "$tc"
  url=https://download.swift.org/swift-6.4.3-release/ubi10/swift-6.4.3-RELEASE/swift-6.4.3-RELEASE-ubi10.tar.gz
  curl -fL --retry 2 "$url" -o "$archive"
  echo "9ce6ec35b13bf5cb106ae67fa940a7e68939da0d677ca49352a079bab28e3deb  $archive" | sha256sum -c -
  tar -xzf "$archive" -C "$tc" --strip-components=1
  for lib in ncurses panel form; do
    ln -sfn "/usr/lib/lib${lib}w.so.6" "$tc/usr/lib/swift/linux/lib${lib}.so.6"
  done
  "$tc/usr/bin/swiftc" --version
)
make -C linux -j2
```

For other distributions and architectures, see [Swift for Linux](https://www.swift.org/install/linux/) and its [tarball signature instructions](https://www.swift.org/install/linux/tarball/).

## Preferences

The optional file `${XDG_CONFIG_HOME:-$HOME/.config}/ascii-reef/config.json` controls persistent settings:

```json
{
  "mouse_dismiss": false,
  "show_hud": false
}
```

With `mouse_dismiss` set to `true`, mouse movement, clicks or scrolling close the screensaver. The default is `false`, which leaves Enter and Escape as the dismissal keys. `show_hud` defaults to `true`; set it to `false` to hide the status line. The file is read at startup. Command-line options such as `--no-hud` and `--dismiss-on-mouse` override it.

## Screensaver

```sh
build/linux/ascii-reef --screensaver --scene random --mute
```

The process runs in the foreground and does not inhibit compositor idle detection. Enter, Escape or `SIGTERM` closes all windows. With `--scene random`, each output chooses a scene independently. Use `--fullscreen` for a single full-screen window; Escape or Q closes normal and single-window full-screen modes. See the [Omarchy integration](omarchy/README.md) for automatic activation.

Adding or removing displays updates the windows. The program preserves scenes for outputs with unique SDL names; outputs with duplicate names may restart when the display topology changes. Resizing a window also recreates its scene for the new grid.

## Tests and captures

```sh
make -C linux check

# Capture a deterministic aquarium frame without a graphical session.
SDL_VIDEODRIVER=offscreen build/linux/ascii-reef --scene aquarium --size 1920x1080 \
  --seed 7 --fixed-start --time 5 --no-hud --snapshot build/linux/aquarium.png

# Print the simulation as text without SDL or OpenGL.
build/linux/ascii-reef --scene reef --size 1920x1080 --seed 7 --fixed-start --time 5 --no-hud --text

# Run a window for 90 frames.
build/linux/ascii-reef --scene reef --mute --frames 90
```

The automated check compares repeatable captures, verifies that both scenes change over time, displays 30 frames of each and sends `SIGTERM` to a running screensaver. It uses SDL's offscreen EGL driver by default; use `SDL_VIDEODRIVER=wayland make -C linux check` to run against a compositor.

A separate test used a headless Sway session with two virtual outputs, added a third and removed it again. The first two window IDs remained stable and successive captures differed on each output. Physical multi-monitor setups on Hyprland have not been tested.

## Implementation and limitations

The build reuses the 12 shared Swift simulation files, including both habitats, physics and animal behavior. A local `simd` module supplies the vector operations used by the engine. Scenes update at 60 Hz and target 30 displayed frames per second. Each scene is updated and rendered in sequence to preserve its habitat-specific fog parameter.

An OpenGL ES shader composites the character cells, water, light, glow and vignette. Cairo renders the glyph atlas using Liberation Mono and system font fallback. Glyphs may look different from the macOS font; pixel-by-pixel parity with Metal has not been verified. The macOS preferences panel, crab inspection stage, and the Apple player's audio fades and randomized starting position are not included. See `--help` for the available command-line options.

## Credits

ASCII Reef and its simulation are by the original project author and contributors. The Linux port was developed with OpenAI GPT-6.2 Astra in Codex, with GPT-6.2 Sol assisting with Omarchy integration and review.

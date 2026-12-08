#!/bin/sh
# ASCII Reef on a Linux desktop, from a release, for this user:
#
#   curl -fsSL https://github.com/a0s/ascii-reef/releases/latest/download/install-linux.sh | sh
#   curl -fsSL https://github.com/a0s/ascii-reef/releases/latest/download/install-linux.sh | sh -s -- --uninstall
#
# It puts the screen saver, its settings window and the music under ~/.local, the
# settings window in the menu, and on GNOME a user service that starts the saver
# when the session is idle. The libraries it needs come from the system's packages
# (apt, pacman or dnf, through sudo) when they are missing. x86_64, glibc 2.38 or
# later: Ubuntu 24.04, Debian 13, Fedora 39, Arch and the like. ASCII_REEF_VERSION=v1.6.0
# picks a release; ASCII_REEF_TARBALL=FILE installs from a file already downloaded.
set -eu

repo=a0s/ascii-reef
here=$HOME/.local/share/ascii-reef
bin=$HOME/.local/bin
apps=$HOME/.local/share/applications
units=${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user

say() { printf 'ascii-reef: %s\n' "$*"; }
die() { printf 'ascii-reef: %s\n' "$*" >&2; exit 1; }

user_systemd() { command -v systemctl >/dev/null && systemctl --user show-environment >/dev/null 2>&1; }

uninstall() {
    if user_systemd; then systemctl --user disable --now ascii-reef-idle.service >/dev/null 2>&1 || true; fi
    rm -f "$units/ascii-reef-idle.service" "$apps/ascii-reef-settings.desktop" "$bin/ascii-reef" "$bin/ascii-reef-settings"
    rm -rf "$here"
    if user_systemd; then systemctl --user daemon-reload || true; fi
    say "removed (the settings stay in ${XDG_CONFIG_HOME:-$HOME/.config}/ascii-reef)"
}

case "${1:-}" in
    --uninstall) uninstall; exit 0 ;;
    '') ;;
    *) die "unknown option $1 (--uninstall removes it)" ;;
esac

[ "$(uname -s)" = Linux ] || die "this is for Linux; on a Mac: brew install --cask a0s/ascii-reef/ascii-reef"
arch=$(uname -m)
[ "$arch" = x86_64 ] || die "there is a ready build for x86_64 only; on $arch build it from source: https://github.com/$repo/tree/main/linux"

as_root() {
    if [ "$(id -u)" = 0 ]; then "$@"; elif command -v sudo >/dev/null; then sudo "$@"; else die "needs root for: $*"; fi
}

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT INT TERM

name=ascii-reef-linux-$arch.tar.gz
if [ -n "${ASCII_REEF_TARBALL:-}" ]; then
    cp "$ASCII_REEF_TARBALL" "$tmp/$name"
else
    version=${ASCII_REEF_VERSION:-latest}
    case $version in
        latest) url=https://github.com/$repo/releases/latest/download ;;
        *) url=https://github.com/$repo/releases/download/$version ;;
    esac
    command -v curl >/dev/null || die "needs curl"
    say "downloading $name ($version)"
    curl -fsSL -o "$tmp/$name" "$url/$name" || die "could not download $url/$name"
    curl -fsSL -o "$tmp/$name.sha256" "$url/$name.sha256" || die "could not download $url/$name.sha256"
    (cd "$tmp" && sha256sum -c "$name.sha256" >/dev/null) || die "$name does not match its checksum"
fi
tar xzf "$tmp/$name" -C "$tmp"
src=$tmp/ascii-reef
[ -x "$src/ascii-reef" ] && [ -x "$src/ascii-reef-settings" ] || die "$name is not a build of ASCII Reef"

missing() { (ldd "$src/ascii-reef"; ldd "$src/ascii-reef-settings") 2>&1 | grep -E 'not found' || true; }
if [ -n "$(missing)" ]; then
    id=$( . /etc/os-release 2>/dev/null; echo "${ID:-} ${ID_LIKE:-}")
    say "installing the libraries it needs"
    case " $id " in
        *" debian "*|*" ubuntu "*)
            as_root apt-get update -qq
            as_root apt-get install -y -qq libsdl2-2.0-0 libcairo2 libgles2 libgtk-4-1 libmpv2 >/dev/null ;;
        *" arch "*) as_root pacman -S --needed --noconfirm sdl2 cairo libglvnd gtk4 mpv >/dev/null ;;
        *" fedora "*|*" rhel "*) as_root dnf install -y -q SDL2 cairo libglvnd-gles gtk4 mpv-libs >/dev/null ;;
        *) die "install SDL2, Cairo, OpenGL ES, GTK 4 and libmpv with your package manager, then run this again" ;;
    esac
fi
if [ -n "$(missing)" ]; then
    missing >&2
    die "still missing the libraries above (glibc 2.38 or later is needed)"
fi

install -d "$here" "$bin" "$apps"
install -m 755 "$src/ascii-reef" "$src/ascii-reef-settings" "$src/ascii-reef-idle" "$here/"
install -m 644 "$src/ambient.m4a" "$here/"
ln -sf "$here/ascii-reef" "$here/ascii-reef-settings" "$bin/"
sed "s|^Exec=.*|Exec=$here/ascii-reef-settings|" "$src/ascii-reef-settings.desktop" > "$apps/ascii-reef-settings.desktop"
say "installed in $here; the settings window is in the menu as \"ASCII Reef\""

gnome=no
case "${XDG_CURRENT_DESKTOP:-}" in *GNOME*) gnome=yes ;; esac
if [ $gnome = yes ] && user_systemd; then
    install -d "$units"
    sed "s|^ExecStart=.*|ExecStart=$here/ascii-reef-idle|" "$src/ascii-reef-idle.service" > "$units/ascii-reef-idle.service"
    systemctl --user daemon-reload
    systemctl --user enable ascii-reef-idle.service >/dev/null 2>&1
    systemctl --user restart ascii-reef-idle.service
    say "it starts when the session is idle: \"Start after\" in the settings window says when"
else
    say "not GNOME: start it with 'ascii-reef --screensaver' from your idle daemon (Omarchy: https://github.com/$repo/tree/main/linux/omarchy)"
fi
case ":$PATH:" in *":$bin:"*) ;; *) say "$bin is not on PATH: the programs are in $here" ;; esac

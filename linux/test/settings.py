"""The settings window through its accessibility tree.

Run by ui-check.sh inside a headless Wayland session with the window already open on
SETTINGS (the file it was given). Each slider is moved and the file read back after it.
GTK 4 offers AT-SPI no actions and no focus for check boxes, popups and toggle buttons,
and a session with no screen has no pointer, so those are left to a person.
"""
import os
import re
import subprocess
import sys
import time

import pyatspi

SETTINGS = sys.argv[1]
SHOTS = sys.argv[2]
failures = []


def fail(what):
    failures.append(what)
    print("FAIL:", what)


def shot(name):
    subprocess.run(["grim", os.path.join(SHOTS, name + ".png")], check=False)


def window():
    for _ in range(40):
        for app in pyatspi.Registry.getDesktop(0):
            if app is not None and app.name == "ascii-reef-settings":
                return app
        time.sleep(0.25)
    sys.exit("the settings window did not come up")


def nodes(root):
    stack = [root]
    while stack:
        n = stack.pop()
        try:
            kids = list(n)
        except Exception:
            kids = []
        yield n
        stack.extend(reversed(kids))


def find(role, name=None):
    for n in nodes(window()):
        try:
            if n.getRoleName() == role and (name is None or n.name == name):
                return n
        except Exception:
            pass
    return None


def showing(n):
    return n is not None and n.getState().contains(pyatspi.STATE_SHOWING)


def slider(label):
    """The slider in the row that `label` starts; the first one that is on show."""
    for n in nodes(window()):
        try:
            if n.getRoleName() == "label" and n.name.strip() == label and showing(n):
                row = n.parent
                for s in row:
                    if s.getRoleName() == "slider":
                        return s
        except Exception:
            pass
    return None


def setvalue(n, v):
    n.queryValue().currentValue = v
    time.sleep(0.4)


def text():
    with open(SETTINGS) as f:
        return f.read()


def value(key, section=None):
    part = text()
    if section:
        m = re.search(r"^\[" + section + r"\]\n(.*?)(?=^\[|\Z)", part, re.S | re.M)
        part = m.group(1) if m else ""
    else:
        part = part.split("\n[", 1)[0]
    m = re.search(r"^" + re.escape(key) + r" = (.*)$", part, re.M)
    return m.group(1) if m else None


def expect(key, want, section=None):
    got = value(key, section)
    where = f"[{section}] " if section else ""
    if got != want:
        fail(f"{where}{key} is {got!r} in the file, expected {want!r}")
    else:
        print(f"ok: {where}{key} = {want}")


window()
time.sleep(1)
shot("1-opened")

# a broken file: the window says which lines it could not read
note = next((n for n in nodes(window()) if n.getRoleName() == "label" and "could not be read" in (n.name or "")), None)
if note is None or "line 1" not in note.name:
    fail("the window does not list the line it could not read")
else:
    print("ok: the unreadable line is listed")

# every slider writes its value: those for all the scenes, then the reef's own
for label, v, key, want, section in [
        ("Volume", 0.3, "volume", "0.3", None),
        ("Character size", 0.5, "charSize", "0.5", None),
        ("Fish's lowest", 0.4, "lowest", "0.4", "reef"),
        ("Fish size", 0.5, "fishSize", "0.5", "reef"),
        ("Jellyfish size", -0.25, "jellySize", "-0.25", "reef"),
        ("Tentacles", 1.0, "tentacles", "1", "reef"),
        ("Mouth arms", 0.5, "arms", "0.5", "reef"),
        ("Weight", 0.5, "weight", "0.5", "reef"),
]:
    s = slider(label)
    if s is None:
        fail(f"no slider {label!r}")
        continue
    setvalue(s, v)
    expect(key, want, section)
shot("2-changed")

if failures:
    print(f"{len(failures)} failed")
    sys.exit(1)
print("settings window: its sliders write the file (its check boxes, popups and tabs are checked by hand:"
      " GTK 4 gives AT-SPI no actions for them)")

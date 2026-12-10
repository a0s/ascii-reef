# Add your own creature

Any animal can live in ASCII Reef: a seahorse, an octopus, a school of sardines.
You do not need to know Swift or how the engine works. Your AI coding agent
(Claude Code, Codex, Cursor or another) does the work and opens the pull request.

## How to use it

Give your agent this one line, with your animal at the end:

```
Follow https://github.com/a0s/ascii-reef/blob/main/ADD_YOUR_CREATURE.md and add seahorses.
```

That is all. The agent researches the real animal, builds it, puts it in the
scenes, checks it, takes screenshots and opens a pull request. Expect it to work
for an hour or more. It may ask you to log in to GitHub once.

What you need:

- an agent that can run commands on your computer and read web pages;
- macOS 14 or newer with Xcode, or Linux with Swift 6.4;
- a GitHub account, with the `gh` command logged in.

---

## For the agent

You are adding one species of animal to ASCII Reef, a screen saver that draws a
living underwater scene in text characters. The user named the animal; if they
named none, ask once. The maintainer will judge the pull request by how real the
animal looks and behaves, so take your time on the research and the model.

Work through the steps in order. Do not skip the checks. Do not ask the user
anything else unless you are blocked; decide yourself and explain your choices
in the pull request.

### 1. Get the code

```
gh repo fork a0s/ascii-reef --clone && cd ascii-reef
git checkout -b creature/<key>
```

`<key>` is the animal's key: lower-case letters and digits, 3 to 16, e.g.
`seahorse`. Build and check once before you change anything:

```
make -C common check
```

It must end without a FAIL. If it does not, stop and tell the user.

### 2. Read the rules

Read these in full before writing code:

- `docs/CREATURES.md`: what an animal may use and the rules it is held to;
- `common/Engine/Creature.swift`: the interface (`Creature`, `Species`, `Body`,
  `World`, `Birth`);
- `common/Engine/Pen.swift`: the only way an animal draws;
- `common/Engine/Room.swift`: where it may be;
- `common/Creatures/Jellyfish.swift` (a swimmer) and `common/Creatures/Crab.swift`
  (a walker): how a finished animal is written. Copy their structure, not their
  numbers.

### 3. Research the real animal

Before writing code, find out how the animal really looks and moves. Use at
least five sources: photographs and videos from several angles, a field guide or
an encyclopedia entry, and at least one scientific paper on its behaviour or
locomotion. Write down:

- **Body:** proportions (length, height, width in body lengths), the parts it is
  made of, their colours and patterns, what is rigid and what bends.
- **Movement:** how it swims or walks, at what speed in body lengths per second,
  what moves when (fins, legs, tail, bell), the rhythm of it.
- **Behaviour:** what it does through a day: resting, feeding, hiding, reacting to
  something larger coming near, to its own kind. How often and for how long.
- **Habitat:** which of the three scenes it would really live in. The reef is a
  tropical coral reef with a sea anemone, the aquarium is a small sea-water tank
  with grass, a clam and stones, the kelp forest is cold open water between kelp.
  An animal goes only where it would live, and only into these three.

Keep the list of sources with links: it goes into the pull request.

### 4. Plan the behaviour

From the research, write a short behaviour model before coding: the states the
animal is in (for example: hold on to grass, drift, swim to a new place, flee),
what moves it from one state to another, and how long each lasts. Use what the
others show through `World.bodies` (size, heft, `alarm`, `onFloor`), never their
species names. Randomness comes only from the animal's own dice
(`Birth.dice`), so the same scene runs the same way every time.

### 5. Build it

Write one file, `common/Creatures/<Name>.swift`, with `final class <Name>: Creature`,
and add `<Name>.self` to `listed` in `common/Creatures/All.swift`. Touch no other
file in `common/`, `macos/`, `linux/`, `terminal/` or `web/`: the options windows,
the settings file, the command line and the site take the new animal from its
`Species` by themselves.

The model:

- It is a real 3D body made of triangles (`pen.surface`), seen from any angle,
  lit by the scene's light and hiding what is behind it. No flat sprites, no
  letters spelling a picture, no see-through tricks.
- Every visible part is at least 2 to 3 characters thick at the usual size. Use
  `pen.thread` only for what is really thinner than a character (a whisker, a
  fin ray) and `pen.dot` only for what is smaller than one (an eye).
- Split it into parts (`Species.parts`) where one part lies over another, so
  each gets its own outline.
- Choose characters and colours in `cell(_:)` from the light and the part, as the
  crab and the jellyfish do.
- It moves the way the research says: its parts move, not only the whole.

The options, in its `Species`:

- `key`, `name`, `names`, `about` (one sentence for a tooltip), `realm`,
  `home` (the scenes from step 3, of `.reef`, `.aquarium` and `.forest` only),
  `size`, `most` (at most 9), `heft`.
- `knobs`: two to four things a person would want to turn about this animal,
  each an `amount`, a `level` or a `choice` of words. Behaviour that would only
  annoy when turned off is not a knob: build it in. Every amount and level gets
  a spread, and every species a count, a size and a spread, without you doing
  anything.

Keep code comments to a line of "why" where the code cannot say it.

### 6. Check it

```
make -C common check
```

Every check must pass. They hold every animal, yours too, to these rules among
others (the table in `docs/CREATURES.md` names each check): it draws in every
scene it can be in, with colours that are numbers; it stays in its room; one seed
gives one run; it is never inside another animal or the clam; nothing it hands the
scene that is out of range stops anything; each of it costs at most twice what a
jellyfish does; and fish and crabs do nothing otherwise before it comes near them.
If a check fails, fix the animal, never the check.

Then look at it, alone and in every scene of its home:

```
make -C common creature NAME=<key>        # it alone, in a window or in the terminal
make -C common shots NAME=<key>           # PNG pictures into shots/<key>/
```

The stand lists its keys on its status line: how many, its size, and each of
its knobs. The pictures are one for each scene of its home with a few of it
there, and `closeup.png` of it alone.

Open the pictures and look at them as the maintainer will. Is it recognisable at
a glance? Is any part thinner than two characters, or flickering? Does it go
through anything? Compare it with the photographs from step 3 and improve it
until you would put it next to the crab and the jellyfish. This is the step that
decides whether the pull request is accepted.

### 7. Open the pull request

Add a line about the animal to "Animals from others" in `README.md`, in the
format the comment there shows. Commit only your animal's file, the line in
`All.swift` and the README line:

```
git add common/Creatures/<Name>.swift common/Creatures/All.swift README.md
git commit -m "Creature: <names>"
git push -u origin creature/<key>
```

The pictures do not go into the repository. Put them on a branch of their own in
your fork and link them from the pull request:

```
git checkout --orphan creature/<key>-shots && git rm -rq --cached .
git add -f shots/<key> && git commit -m "Pictures of the <names>" && git push -u origin creature/<key>-shots
git checkout creature/<key>
```

Each picture is then at
`https://raw.githubusercontent.com/<your login>/ascii-reef/creature/<key>-shots/shots/<key>/<file>.png`.
Write `pr.md` and open the pull request:

```
gh pr create --repo a0s/ascii-reef --head <your login>:creature/<key> --title "Creature: <names>" --body-file pr.md
```

`pr.md` has:

- one paragraph about the animal and where it lives;
- the pictures from `shots/<key>/`, one per scene and the close-up;
- its behaviour model from step 4, short;
- its options and what each does;
- the sources from step 3, with links;
- the output's last line of `make -C common check`;
- that it was written by an AI agent, and which one.

Then tell the user the pull request's address and what you could not do, if
anything.

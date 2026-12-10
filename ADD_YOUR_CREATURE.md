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

Give it a high reasoning effort if it has such a setting. We gave this page to
four agents to add seahorses: on both models we tried, Claude Opus and Fable, high
effort made the best animals, and Opus at medium effort an acceptable one.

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

- `docs/CREATURES.md`: what an animal may use, how large things are on the
  screen, what each scene has to go to, what the other animals do about a
  newcomer, and the rules it is held to;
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

You may not be able to watch a video, and many journals answer a script with a
login or a check for robots, or send a PDF that does not open. Then an abstract,
a field guide, a museum or aquarium page, or a photograph's caption will do. Where
no source gives a number you need, such as a swimming speed, make your own
estimate from what you have, and say in the pull request that it is one.

### 4. Plan the behaviour

From the research, write a short behaviour model before coding: the states the
animal is in (for example: rest near a quiet place, drift, swim to a new place,
flee), what moves it from one state to another, and how long each lasts. Use what
the others show through `World.bodies` (size, heft, `alarm`, `onFloor`), never their
species names. Randomness comes only from the animal's own dice
(`Birth.dice`), so the same scene runs the same way every time.

Fit the plan to what the scenes give (the landmarks table in `docs/CREATURES.md`):

- Nothing gives a blade of grass, a branch of a sea fan or a stem of kelp, so an
  animal cannot really hold on to one. It can stay by a quiet place in the tank
  (`.nook`) or at the foot of a sea fan (`.post`) as if it held on.
- Every swimmer is checked in all five scenes, its home or not (a walker in
  those with a floor), and some have no landmarks at all: the plan must also
  work with none.
- The fish goes round anything lighter than it (`heft` under 1), and the crab
  rears at any swimmer larger than itself that comes near. Choose `size` from the
  real animal next to the clownfish (1.2 for about 10 cm) and `heft` from how
  hard it would be to push aside, knowing what each does to them.

### 5. Build it

Write one file, `common/Creatures/<Name>.swift`, with `final class <Name>: Creature`,
and add `<Name>.self` to `listed` in `common/Creatures/All.swift`. Touch no other
file in `common/`, `macos/`, `linux/`, `terminal/` or `web/`: the options windows,
the settings file, the command line and the site take the new animal from its
`Species` by themselves. Use only what `docs/CREATURES.md` lists under "What an
animal may use", the helpers there included.

The model:

- It is a real 3D body made of triangles (`pen.surface`), seen from any angle,
  lit by `world.light` and hiding what is behind it. No flat sprites, no
  letters spelling a picture, no see-through tricks.
- Every visible part is at least 2 to 3 characters thick at the size its species
  gives it, at the default character size: rows are twice as high as columns
  are wide, so a part that runs level needs to be thicker in world units than
  one that stands (`docs/CREATURES.md`, "How large it is"). Use
  `pen.thread` only for what is really thinner than a character (a whisker, a
  fin ray) and `pen.dot` only for what is smaller than one (an eye).
- Split it into parts (`Species.parts`) where one part lies over another, so
  each gets its own outline.
- Choose characters and colours in `cell(_:)` from the light and the part, as the
  crab and the jellyfish do.
- It moves the way the research says: its parts move, not only the whole.
- All movement is worked out in `step`. `draw` is called twice in some frames
  (once more for its shadow) and must change nothing; so must `cell`.
- `pushOut` has no default: write it, or the grass, the kelp and the anemone's
  arms go through the animal.
- `size` can change at any moment (the options): nothing may jump when it does.

The options, in its `Species`:

- `key` (3 to 16 lower-case letters and digits), `name`, `names`, `title` (only
  if its name with a capital is wrong on its box), `about` (one sentence for a
  tooltip), `realm`, `home` (the scenes from step 3, of `.reef`, `.aquarium` and
  `.forest` only), `size` (on the reef), `sizes` (where `size` scaled for the
  scene comes out wrong: in the tank everyone is 0.43 of their reef size),
  `most` (at most 9), `parts` (how many parts it draws with, 8 unless given),
  `heft`, `crowds` (how many are in each scene of its home until the user says
  otherwise: one unless given).
- `knobs`: two to four things a person would want to turn about this animal,
  each an `amount`, a `level` or a `choice` of words, with a key of 3 to 12
  lower-case letters. Behaviour that would only annoy when turned off is not a
  knob: build it in. Every amount and level gets a spread, and every species a
  count, a size and a spread, without you doing anything.

Keep code comments to a line of "why" where the code cannot say it.

### 6. Check it

```
make -C common check
```

Every check must pass. They hold every animal, yours too, to these rules among
others (the table in `docs/CREATURES.md` names each check): it draws in all five
scenes, its home or not, with colours that are numbers; it stays in its room; one
seed gives one run; it is never inside another animal or the clam; nothing it
hands the scene that is out of range stops anything; each of it costs at most
twice what a jellyfish does; and fish and crabs do nothing otherwise before it
comes near them. The last lines of the output are one for each added animal:
whether it passes and, if not, which checks fail and the first failure; then how
many failures name no animal of yours. If a check fails, fix the animal, never
the check. The lint that runs first reads code, not comments.

Then look at it, alone and in every scene of its home:

```
make -C common shots NAME=<key>                # PNG pictures into shots/<key>/
make -C common shots NAME=<key> AT=8,8.5,9     # three moments of one run, to see it move
make -C common shots NAME=<key> HOUR=2 ALONE=1 # at night, nobody else in its scenes
make -C common mesh NAME=<key>                 # its own triangles from five sides, into shots/<key>/mesh/
make -C common creature NAME=<key>             # it alone, live, in a window or in the terminal
```

The pictures are one for each scene of its home with a few of it there, and
`closeup.png` of it alone, at seed 7, 12 s in, at noon unless `AT`, `HOUR`,
`SEED` or `ALONE` say otherwise. Look at it at the hours its behaviour changes,
and at a few moments in a row for its movement. `mesh` shows the model before it
becomes characters, from the front, the side, behind, above and at a slant: look
there for gaps, parts that go through each other and wrong proportions.
`creature` needs someone to look at a screen; if you cannot see one, the
pictures are enough.

Open the pictures and look at them as the maintainer will. Is it recognisable at
a glance? Is any part thinner than two characters, or flickering? Does it go
through anything? Compare it with the photographs from step 3 and improve it
until you would put it next to the crab and the jellyfish. This is the step that
decides whether the pull request is accepted.

### 7. Open the pull request

Add a line about the animal to "Animals from others" in `README.md`, in the
format the comment there shows: it ends with "By @your-login." and no pull
request number, which does not exist yet. Commit only your animal's file, the
line in `All.swift` and the README line:

```
git add common/Creatures/<Name>.swift common/Creatures/All.swift README.md
git commit -m "Creature: <names>"
git push -u origin creature/<key>
```

The pictures do not go into the repository. Put them on a branch of their own in
your fork, made in a separate folder so that your checkout stays as it is, and
link them from the pull request:

```
R=$(git rev-parse --show-toplevel); P=$(mktemp -d)/pictures
git worktree add -q --detach "$P"
git -C "$P" checkout -q --orphan <key>-shots && git -C "$P" rm -rqf .
mkdir -p "$P/shots/<key>" && cp "$R"/shots/<key>/*.png "$P/shots/<key>/"
git -C "$P" add -f shots && git -C "$P" commit -qm "Pictures of the <names>"
git -C "$P" push -u origin <key>-shots
git worktree remove --force "$P"
```

Add `"$R"/shots/<key>/mesh/sheet.png` to the `cp` if you want the mesh in the pull
request too. Each picture is then at
`https://raw.githubusercontent.com/<your login>/ascii-reef/<key>-shots/shots/<key>/<file>.png`.
Write the pull request's text into `shots/<key>/pr.md`, which git does not keep,
and open it:

```
gh pr create --repo a0s/ascii-reef --head <your login>:creature/<key> --title "Creature: <names>" --body-file shots/<key>/pr.md
```

The text has:

- one paragraph about the animal and where it lives;
- the pictures from `shots/<key>/`, one per scene and the close-up;
- its behaviour model from step 4, short;
- its options and what each does;
- the sources from step 3, with links, and which numbers are your own estimates;
- the line for your animal at the end of `make -C common check`;
- that it was written by an AI agent, and which one.

Then tell the user the pull request's address and what you could not do, if
anything.

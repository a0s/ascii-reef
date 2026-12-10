# Which model to run the prompt on

[ADD_YOUR_CREATURE.md](../ADD_YOUR_CREATURE.md) works with any coding agent. To
see what different models make of it, we gave it to four fresh agents in
December 2026, each with the same line: "add seahorses". Each worked alone in
its own copy of the repository, from the same commit, and nobody helped it.
Nothing of what they made was merged: the runs are only here to show.

| Model, reasoning effort | Time | Tokens | Lines of code | Checks |
| --- | --- | --- | --- | --- |
| Claude Opus, medium | 20 min | 249k | 557 | pass |
| Claude Opus, high | 38 min | 307k | 854 | pass |
| Claude Fable, medium | 31 min | 270k | 637 | pass |
| Claude Fable, high | stopped once by a usage limit, then went on | 438k | 889 | pass |

The four seahorses in characters, as the screen saver draws them, each from
the scene's eye and at one size (`make -C common mesh NAME=seahorse`,
`*-eye-ascii.png`), 12 s and 8 s after the scene begins:

![The four seahorses in characters, side by side](models/seahorse-characters.jpg)

The same four as the triangles they are made of, before they become
characters, a hue for each part, and in their own colours. Fable at high effort
says its front is the way its trunk points, up, so its row is seen from other sides:

![The four seahorses as triangles, side by side](models/seahorse-mesh.jpg)

To our eye, Claude Fable at high effort made the best seahorse: the arched
neck, the long snout and the curled tail read at once. All four passed the
checks.

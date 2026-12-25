# Build order

The order every area's stories are built in, chunk by chunk. How it is made, and what each status means, are in [build-order.md](../workflow/build-order.md). Finished chunks are in [the done list](chunks-done.md).

## Areas

| Area | Stories | Frames | Architecture | Build |
| --- | --- | --- | --- | --- |
| [dotfiles](build-order/dotfiles.md) | Done 2026-12-25: DOT-01 to DOT-21 approved | Not started | Not started: Step 3 is next | Not started: 14 chunks approved 2026-12-25; first CH-01, after Step 3 |

## Chunks

### In progress

None.

### Waiting

None.

### Not started

In build order. The order is checked again when the dotfiles area's Step 3 ends.

| Chunk | Title | Who | Stories | Area | What it builds | Waits on | Likely new libraries | Status |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| CH-01 | Local settings and the difference view | developer | DOT-01, DOT-02 | dotfiles | A place for local settings that git never sees, and a view of what differs here | | The tool Step 3 picks | Not started |
| CH-02 | Sessions, keys, and copying | developer | DOT-21 | dotfiles | History search, copying, and the session list that do what they say on each machine | CH-01 | A history tool, if chosen | Not started |
| CH-03 | Set-up menu with a preview | developer | DOT-05, DOT-06 | dotfiles | The menu, its guesses, saved choices, the preview, and a record of each run | CH-01 | A menu program | Not started |
| CH-04 | Pieces on and off | developer | DOT-07 | dotfiles | Switching one piece without touching the others, and the shell split into pieces | CH-03 | None | Not started |
| CH-05 | What a piece needs | developer | DOT-08 | dotfiles | Missing programs named and installed after a yes, and the private values still needed | CH-04 | None | Not started |
| CH-06 | Safe updates and undo | developer | DOT-09, DOT-19 | dotfiles | An update that cannot break a live file, undo, and recovery from a stopped run | CH-05 | None | Not started |
| CH-07 | Health check and a shell that always opens | developer | DOT-13, DOT-18 | dotfiles | One pass or fail check, a plain shell when config is broken, and a measured start | CH-06 | None | Not started |
| CH-08 | Sharing with a private check | developer | DOT-03, DOT-04 | dotfiles | One command from a local change to a pull request, and a check that stops private details | CH-07 | A secret scanner | Not started |
| CH-09 | Bring in the existing machines | developer | DOT-10 | dotfiles | A guided move of each machine onto the new setup, one at a time | CH-08 | None | Not started |
| CH-10 | Catalogue of pieces | developer | DOT-17 | dotfiles | Every piece with its state and the owner's decision, and new pieces from config found here | CH-08 | None | Not started |
| CH-11 | Editor and add-on versions | developer | DOT-14, DOT-20 | dotfiles | An editor that opens ready to type, and the same add-on versions everywhere | CH-10 | Editor add-ons, each asked about | Not started |
| CH-12 | Find any shortcut | developer | DOT-11 | dotfiles | One searchable list of the keys and short commands in every terminal tool | CH-02, CH-11 | None | Not started |
| CH-13 | One look everywhere | developer | DOT-12 | dotfiles | One theme choice that every terminal tool follows | CH-02, CH-11 | Theme files or a prompt program | Not started |
| CH-14 | Helpers and app settings | developer | DOT-15, DOT-16 | dotfiles | A list that runs the helper scripts, and app presets that travel without app clutter | CH-09, CH-10 | A command runner, if chosen | Not started |

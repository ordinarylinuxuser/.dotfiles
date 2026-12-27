# Build order

The order every area's stories are built in, chunk by chunk. How it is made, and what each status means, are in [build-order.md](../workflow/build-order.md). Finished chunks are in [the done list](chunks-done.md).

## Areas

| Area | Stories | Frames | Architecture | Build |
| --- | --- | --- | --- | --- |
| [dotfiles](build-order/dotfiles.md) | Done 2026-12-25: DOT-01 to DOT-21 approved | Not started: frames are off in this project | Done 2026-12-25: chezmoi with the dots script | In progress 2026-12-27: CH-09, `dots adopt` built, next the desktop moves over |

## Chunks

### In progress

| Chunk | Title | Who | Stories | Area | What it builds | Waits on | Likely new libraries | Status |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| CH-09 | Bring in the existing machines | developer | DOT-10 | dotfiles | A guided move of each machine onto the new setup, one at a time | CH-08, CH-12, CH-13 | None | In progress |

### Waiting

None.

### Not started

In build order, checked against the architecture on 2026-12-25.

| Chunk | Title | Who | Stories | Area | What it builds | Waits on | Likely new libraries | Status |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| CH-14 | Helpers and app settings | developer | DOT-15, DOT-16 | dotfiles | A list that runs the helper scripts, and app presets that travel without app clutter | CH-09, CH-10 | A command runner, if chosen | Not started |

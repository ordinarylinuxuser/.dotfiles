# Build order

The order every area's stories are built in, chunk by chunk. How it is made, and what each status means, are in [build-order.md](../workflow/build-order.md). Finished chunks are in [the done list](chunks-done.md).

## Areas

| Area | Stories | Frames | Architecture | Build |
| --- | --- | --- | --- | --- |
| [dotfiles](build-order/dotfiles.md) | Done 2026-12-25: DOT-01 to DOT-21 approved | Not started: frames are off in this project | Done 2026-12-25: chezmoi with the dots script | In progress 2026-12-27: CH-14 built, waits for a try on the desktop, next CH-15 |

## Chunks

### In progress

None.

### Waiting

| Chunk | Title | Who | Stories | Area | What it builds | Waits on | Likely new libraries | Status |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| CH-14 | Helpers and app settings | developer | DOT-15, DOT-16 | dotfiles | A list that runs the helper scripts, and app presets that travel without app clutter | CH-09, CH-10 | None | Built 2026-12-27, waits for the owner to try it on the desktop |

### Not started

In build order, checked against the architecture on 2026-12-25.

| Chunk | Title | Who | Stories | Area | What it builds | Waits on | Likely new libraries | Status |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| CH-15 | Arch guides, corrected and joined | developer | None | dotfiles | The install guides brought up to date and joined into one path that ends in dots (Q-009) | CH-14 | None | Not started |

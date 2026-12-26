# Docs

## Arch Linux guides

- [Base install](guides/arch/01-base-install.md)
- Desktop, pick one:
  - [GNOME](guides/arch/02-desktop-gnome.md)
  - [KDE](guides/arch/02-desktop-kde.md)
  - [Hyprland](guides/arch/02-desktop-hyprland.md)
- [Hardware drivers](guides/arch/03-hardware-drivers.md)
- [Terminal setup](guides/arch/04-terminal-setup.md)
- [Essential apps](guides/arch/05-apps.md)

## Other guides

- [Git and SSH keys](guides/git-ssh-setup.md)
- [Game modding on Linux](guides/linux-game-modding.md)
- [virsh commands](guides/virsh-commands.md)
- [Windows 11 VM](guides/windows-11-vm.md)

## Workflow

How changes to this repo are made, from the FreeOrbit workflow kit. `npx wf docs sync` keeps the first two tables; the logs are listed by hand.

### Words we use

<!-- wf:index words -->
| Word | Meaning |
| --- | --- |
| Area | One part of the product with its own stories, such as the app or a plugin. Each area goes through the four steps on its own. |
| Step | One of the four steps: stories and flows, frames, architecture, implementation. |
| Story | One thing a user wants, with an ID of its area's prefix and a number, and acceptance lines that are the test. |
| Chunk | One small piece of the build in Step 4: a few whole stories, built, tested, reviewed, and committed together, with an id such as CH-01, a title, and a role. |
| Track | How much ceremony a change gets: quick, chunk, or area, from `wf ready` and `wf done`. |
<!-- /wf:index words -->

### Workflow docs

<!-- wf:index workflow -->
| Doc | What it holds |
| --- | --- |
| [workflow/ai-tools.md](workflow/ai-tools.md) | Shared Claude Code and OpenCode instructions, skills, generated agents, command adapters, and local handoffs. |
| [workflow/asking.md](workflow/asking.md) | When an agent asks the role that owns a choice before making it, when it does not, and how it asks. |
| [workflow/branches.md](workflow/branches.md) | Branch names, pull requests, squash merges, and the hooks that keep work off the base branch. |
| [workflow/build-order.md](workflow/build-order.md) | How an area's build order is made and kept: chunks, the rules for their order, and each status word. |
| [workflow/code-standards.md](workflow/code-standards.md) | The rules code is written and reviewed against, and the severity scale. It grows only by findings the reviewer accepts. |
| [workflow/data-standards.md](workflow/data-standards.md) | The data rules for schemas, migrations, and data models: names, keys, types, integrity, lifecycle, and the project's own database's conventions. |
| [workflow/efficiency.md](workflow/efficiency.md) | The efficiency hypothesis and how it is tested. |
| [workflow/four-steps.md](workflow/four-steps.md) | The four steps for each area, the tracks, chunk start and end, and the check of stories against frames. |
| [workflow/ids.md](workflow/ids.md) | Every ID the workflow makes, its pattern, and where it is defined; npx wf id finds one. |
| [workflow/overview.md](workflow/overview.md) | How the plugin and its features, the wf command, the docs, GitHub, the app, and the client board fit together, with diagrams. Start here. |
| [workflow/performance-standards.md](workflow/performance-standards.md) | The performance rules for hot paths: work and data, databases, calls to other services, screens, and shipping, with their sources. |
| [workflow/tools.md](workflow/tools.md) | Every outside program the workflow and the project need, why, what breaks without it, and what an agent does when one is missing. |
| [workflow/writing-docs.md](workflow/writing-docs.md) | Story and flow formats, IDs, table cells, and the files a new area gets. |
| [workflow/config.md](workflow/config.md) | Every setting in .workflow/config.json: what it does, its default, and why. Generated from the kit. |
| [workflow/languages/lua.md](workflow/languages/lua.md) | Lua standards: the rules that sharpen the generic ones, for the files review.languages names. |
| [workflow/languages/python.md](workflow/languages/python.md) | Python standards: the rules that sharpen the generic ones, for the files review.languages names. |
| [workflow/languages/shell.md](workflow/languages/shell.md) | Shell standards: the rules that sharpen the generic ones, for the files review.languages names. |
<!-- /wf:index workflow -->

### Logs

| Doc | What it holds |
| --- | --- |
| [log/build-order.md](log/build-order.md) | Each area's step status, and the chunks not finished yet, by where they stand. |
| [log/build-order/dotfiles.md](log/build-order/dotfiles.md) | The dotfiles area's chunk notes: what a chunk row holds that its row has no room for. |
| [log/open-questions.md](log/open-questions.md) | Every question not settled yet, under the chunk it blocks. |
| [log/questions-resolved.md](log/questions-resolved.md) | Open questions that are settled, with the date, so the reason behind a chunk is not lost. |
| [log/chunks-done.md](log/chunks-done.md) | Every finished chunk, with what it delivered. |
| [log/troubleshooting.md](log/troubleshooting.md) | Every issue that took real debugging, with the symptom, cause, and fix. Search it before debugging a symptom. |
| [log/efficiency-log.md](log/efficiency-log.md) | Real wasted effort, who corrected it, the change made, and whether it held. |
| [log/decisions/dotfiles.md](log/decisions/dotfiles.md) | Decisions for the dotfiles area, `D-DOT-`, newest on top. |
| [log/decisions/stack.md](log/decisions/stack.md) | Decisions about stack, `D-ST-`, newest on top. Superseded ones are in `log/decisions-closed/`. |
| [log/decisions/design.md](log/decisions/design.md) | Decisions about design, `D-DS-`, newest on top. Superseded ones are in `log/decisions-closed/`. |
| [log/decisions/workflow.md](log/decisions/workflow.md) | Decisions about workflow, `D-WF-`, newest on top. Superseded ones are in `log/decisions-closed/`. |

The code review's ledger, `log/review/`, is on the owner's computer only: it lists open weaknesses, and this repo is public.

### Dotfiles area

| Doc | What it holds |
| --- | --- |
| [User stories](dotfiles/user-stories.md) | The dotfiles area's stories. |
| [User flows](dotfiles/user-flows.md) | The dotfiles area's flows. |
| [Architecture](dotfiles/architecture.md) | How the setup is kept, put in place, updated, and shared. |
| [Data model](dotfiles/data-model.md) | What the setup keeps on each machine, and what removes it. |
| [Threat model](dotfiles/threat-model.md) | What is protected, who could attack it, and where trust changes. |
| [Private values](dotfiles/private.example) | The names of the private values the setup reads, without the values. |
| [Hot paths](dotfiles/hot-paths.md) | What runs often or on a lot of data, and its budget. |

Research notes, `docs/research/`, are on the owner's computer only: they describe the owner's machines, and this repo is public.

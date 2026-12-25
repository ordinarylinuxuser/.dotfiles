# Open questions

Every question not settled yet, in one table under the chunk it blocks, or under "Not tied to a chunk yet". Do not treat one as a decision. Add one with `wf question add`. When the role in Needs answers, the answer goes in [decisions](decisions/), and `wf question resolve` moves the row to [the resolved questions](questions-resolved.md) with the date.

## CH-01: Local settings and the difference view

| ID | Question | Needs | From | Story | Raised |
| --- | --- | --- | --- | --- | --- |
| Q-001 | Which tool keeps the setup and applies it on each machine? | owner | developer | DOT-01, DOT-02, DOT-05, DOT-07, DOT-09, DOT-10, DOT-16, DOT-19 | 2026-12-25 |

- **Q-001.** Settled in Step 3, by trying each candidate on a throwaway home folder. The trial must show that:
  - a piece turned off removes its files and brings the old ones back (DOT-07);
  - a clash is settled before any live file changes (DOT-19);
  - a stopped run can be finished or put back (DOT-09);
  - being behind is told apart from a change made here (DOT-01, DOT-10);
  - an app that rewrites its own config leaves the repo clean (DOT-16).

## CH-02: Sessions, keys, and copying

| ID | Question | Needs | From | Story | Raised |
| --- | --- | --- | --- | --- | --- |
| Q-003 | Does each new terminal window open the same tmux session, as now, or a new one? | owner | developer | DOT-21 | 2026-12-25 |

## CH-05: What a piece needs

| ID | Question | Needs | From | Story | Raised |
| --- | --- | --- | --- | --- | --- |
| Q-006 | Should set-up fetch the private settings, or only check that they are there? | owner | developer | DOT-08 | 2026-12-25 |

- **Q-006.** Ask it in Step 3, if the design has to know.

## CH-07: Health check and a shell that always opens

| ID | Question | Needs | From | Story | Raised |
| --- | --- | --- | --- | --- | --- |
| Q-004 | Is 500 ms the right budget for a new shell? | owner | developer | DOT-13 | 2026-12-25 |

- **Q-004.** Proposed in Step 3 with the hot paths.

## CH-10: Catalogue of pieces

| ID | Question | Needs | From | Story | Raised |
| --- | --- | --- | --- | --- | --- |
| Q-005 | Which config that is not in the repo should join it: git, Konsole and Yakuake, KDE shortcuts, user services? | owner | developer | DOT-17 | 2026-12-25 |

## CH-13: One look everywhere

| ID | Question | Needs | From | Story | Raised |
| --- | --- | --- | --- | --- | --- |
| Q-002 | Which one theme do the terminal tools share: Catppuccin, Rose Pine, or Alacritty's own colours? | owner | developer | DOT-12 | 2026-12-25 |

## Not tied to a chunk yet

| ID | Question | Needs | From | Story | Raised |
| --- | --- | --- | --- | --- | --- |
| Q-007 | What should the server's backups do beyond keeping running: failure notices, a restore test, easier new services? | owner | developer | none | 2026-12-25 |
| Q-008 | Should the installer also place and compare the Windows VM host files under system/? | owner | developer | none | 2026-12-25 |
| Q-009 | Should the Arch guides be corrected and joined into one path with the installer? | owner | developer | none | 2026-12-25 |

- **Q-007.** Revisit when: CH-09 is done
- **Q-008.** Revisit when: CH-09 is done
- **Q-009.** Revisit when: CH-03 is done

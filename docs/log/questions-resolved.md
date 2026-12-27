# Resolved questions

Questions from [open-questions.md](open-questions.md) that are settled, oldest first, with the date and the decision each led to. The decision itself is in [decisions](decisions/).

| ID | Question | Needs | From | Story | Raised | Resolved | Decision |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Q-001 | Which tool keeps the setup and applies it on each machine? | owner | developer | DOT-01, DOT-02, DOT-05, DOT-07, DOT-09, DOT-10, DOT-16, DOT-19 | 2026-12-25 | 2026-12-25 | D-ST-001, D-ST-002 |
| Q-006 | Should set-up fetch the private settings, or only check that they are there? | owner | developer | DOT-08 | 2026-12-25 | 2026-12-25 | D-DOT-018 |
| Q-004 | Is 500 ms the right budget for a new shell? | owner | developer | DOT-13 | 2026-12-25 | 2026-12-25 | D-DOT-019 |
| Q-010 | Do the files in home/ keep chezmoi's dot_ names? | owner | owner | none | 2026-12-25 | 2026-12-25 | D-DOT-021 |
| Q-003 | Does each new terminal window open the same tmux session, as now, or a new one? | owner | developer | DOT-21 | 2026-12-25 | 2026-12-25 | D-DOT-022 |
| Q-011 | Does sesh's own picker replace our session script? | owner | developer | DOT-21 | 2026-12-25 | 2026-12-25 | D-ST-005 |
| Q-012 | How does dots show a difference: as a coloured list, or side by side in Neovim? | owner | owner | DOT-06 | 2026-12-25 | 2026-12-25 | D-DOT-023 |
| Q-013 | Should dots offer to save and remove old files that nothing reads any more? | owner | owner | DOT-06 | 2026-12-25 | 2026-12-25 | D-DOT-024 |
| Q-014 | How should the dots menu look? | owner | owner | DOT-05, DOT-06 | 2026-12-25 | 2026-12-25 | D-DOT-025, D-ST-006 |
| Q-015 | How finely is the shell split into pieces? | owner | owner | DOT-07 | 2026-12-25 | 2026-12-25 | D-DOT-027 |
| Q-016 | How does the menu show that a piece depends on another? | owner | owner | DOT-07, DOT-08 | 2026-12-25 | 2026-12-25 | D-DOT-028 |
| Q-017 | How does dots install missing programs, those from the AUR too? | owner | owner | DOT-08 | 2026-12-25 | 2026-12-25 | D-DOT-029 |
| Q-018 | What does bringing back saved files look like? | owner | owner | DOT-09 | 2026-12-25 | 2026-12-25 | D-DOT-030 |
| Q-019 | Does an update say what is new in words, beside the files? | owner | owner | DOT-19 | 2026-12-25 | 2026-12-25 | D-DOT-031 |
| Q-020 | Should Yakuake start tmux too? | owner | owner | DOT-21 | 2026-12-25 | 2026-12-25 | D-DOT-032 |
| Q-021 | What does the health check look like, and when does it run? | owner | owner | DOT-18 | 2026-12-26 | 2026-12-26 | D-DOT-033 |
| Q-022 | How does a broken setup still give a working shell? | owner | owner | DOT-13 | 2026-12-26 | 2026-12-26 | D-DOT-034 |
| Q-023 | What does sharing a change look like? | owner | owner | DOT-03 | 2026-12-26 | 2026-12-26 | D-DOT-035 |
| Q-024 | Does GitHub check a pull request for private details too? | owner | owner | DOT-04 | 2026-12-26 | 2026-12-26 | D-DOT-036 |
| Q-025 | What happens to the private addresses that are public already? | owner | owner | DOT-04 | 2026-12-26 | 2026-12-26 | D-DOT-037 |
| Q-026 | Who merges the pull request of a shared change? | owner | owner | DOT-03 | 2026-12-26 | 2026-12-26 | D-DOT-038 |
| Q-027 | What does the list of every piece look like? | owner | owner | DOT-17 | 2026-12-26 | 2026-12-26 | D-DOT-039 |
| Q-005 | Which config that is not in the repo should join it: git, Konsole and Yakuake, KDE shortcuts, user services? | owner | developer | DOT-17 | 2026-12-25 | 2026-12-26 | D-DOT-041 |
| Q-028 | What happens to each piece: keep, improve, redo, replace, or drop? | owner | owner | DOT-17 | 2026-12-26 | 2026-12-26 | D-DOT-040, D-DOT-042 |
| Q-029 | Which git settings do all machines share? | owner | owner | DOT-17 | 2026-12-26 | 2026-12-26 | D-DOT-043 |
| Q-030 | Is the new editor right? | owner | owner | DOT-14 | 2026-12-26 | 2026-12-26 | D-DOT-044 |
| Q-031 | Which languages get full help, and how is one turned off? | owner | owner | DOT-14 | 2026-12-26 | 2026-12-26 | D-DOT-045 |
| Q-032 | Who fetches the add-ons of the shell and tmux? | owner | owner | DOT-20 | 2026-12-26 | 2026-12-26 | D-DOT-046 |
| Q-033 | Which key opens the list of keys, and what does Enter do in it? | owner | owner | DOT-11 | 2026-12-26 | 2026-12-26 | D-DOT-047 |
| Q-034 | Does closing a tmux pane ask first? | owner | owner | DOT-11 | 2026-12-26 | 2026-12-26 | D-DOT-048 |
| Q-035 | Does the shell follow the file manager to its folder? | owner | owner | DOT-11 | 2026-12-26 | 2026-12-26 | D-DOT-049 |
| Q-036 | What does Enter do over the editor and the file manager? | owner | owner | DOT-11 | 2026-12-26 | 2026-12-26 | D-DOT-050 |
| Q-037 | Where do icons help? | owner | owner | DOT-11 | 2026-12-26 | 2026-12-26 | D-DOT-051 |
| Q-038 | May the look be changed, and how? | owner | owner | DOT-12 | 2026-12-26 | 2026-12-26 | D-DOT-052 |
| Q-002 | Which one theme do the terminal tools share: Catppuccin, Rose Pine, or Alacritty's own colours? | owner | developer | DOT-12 | 2026-12-25 | 2026-12-26 | D-DOT-053 |
| Q-039 | What is in the bar of tmux, and who draws it? | owner | owner | DOT-12 | 2026-12-26 | 2026-12-26 | D-DOT-054 |
| Q-009 | Should the Arch guides be corrected and joined into one path with the installer? | owner | developer | none | 2026-12-25 | 2026-12-27 | none: a chunk of its own, CH-15, after CH-14 |
| Q-008 | Should the installer also place and compare the Windows VM host files under system/? | owner | developer | none | 2026-12-25 | 2026-12-27 | D-DOT-063 |
| Q-040 | Which helper scripts are still in use? | owner | developer | DOT-15 | 2026-12-27 | 2026-12-27 | none: VMs, HDR, networks, and firewall ports, all fixed for dots run |
| Q-041 | Which desktops do the Arch guides cover? | owner | developer | none | 2026-12-27 | 2026-12-27 | D-DOT-065 |
| Q-042 | Does the base install make btrfs snapshots? | owner | developer | none | 2026-12-27 | 2026-12-27 | D-DOT-066 |

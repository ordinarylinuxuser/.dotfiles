# dotfiles decisions

Decisions in dotfiles that are in force, newest on top. Cite one by its ID, and find it with `wf doc:find <ID>`. Add one with `wf decision add dotfiles`.

| ID | Date | Decision | Why | Status |
| --- | --- | --- | --- | --- |
| D-DOT-027 | 2026-12-25 | The shell is five pieces: shell (basics), shell-addons (oh-my-zsh), search (fzf), jump (zoxide), and node (nvm). A machine with shell on starts with all five on. | A machine can leave out what it does not need, such as a server without Node, and nothing changes for one already set up. | active |
| D-DOT-026 | 2026-12-25 | CH-09, which moves the existing machines over, comes after CH-13. Only CH-14 follows it. | All that can be tried on the virtual machine is finished before a machine in daily use changes. CH-14 needs the desktop. | active |
| D-DOT-025 | 2026-12-25 | Every file that would change is one row in one list, with its difference beside it. The owner answers there, and a file without an answer stays theirs. | One question after another read like a book, and gave no overview with many files. | active |
| D-DOT-024 | 2026-12-25 | dots offers to save and remove files under names the setup had before, once nothing here reads them. A file that is still read stays and is named. | Desktop and server hold the same leftovers, and a file nobody reads looks as if it still counts. | active |
| D-DOT-023 | 2026-12-25 | dots shows a difference as a coloured list of what taking the shared file would do: + comes, - goes, as in git and chezmoi. | It works in any terminal and over SSH. Side by side in Neovim needs a wide window and Neovim on every machine. | active |
| D-DOT-022 | 2026-12-25 | A new terminal window gets a tmux session of its own. The first opens Home, and one local setting goes back to sharing one session. | Windows that share a session follow each other, so a second one is of little use. | active |
| D-DOT-021 | 2026-12-25 | Files in home/ keep chezmoi's dot_ names where a program insists on a name with a dot. Our own files get plain names in folders. | chezmoi skips a source name that starts with a dot, and renaming on every run would be more code of our own. | active |
| D-DOT-020 | 2026-12-25 | The command that runs the setup is called dots. | It is typed often, and is short. | active |
| D-DOT-019 | 2026-12-25 | A new shell is ready within 200 ms, and Node stays reachable for the git hooks. | It feels instant, and loading Node's version manager only when used gets there. | active |
| D-DOT-018 | 2026-12-25 | On a new machine, set-up offers to fetch the private settings repo. It asks for the address once and keeps it on that machine only. | No guide mentions the private settings, so they are easy to forget. | active |
| D-DOT-017 | 2026-12-25 | The 21 stories are built in 14 chunks, CH-01 to CH-14, in the order the build order gives. Step 3 checks the order again once the tool is chosen. | Per-machine differences and daily faults come first, and no machine in use changes layout before CH-09. | active |
| D-DOT-016 | 2026-12-25 | Helper scripts, audio, gaming and video pieces, and config not in the repo yet are in this round. Server backups, Windows VM host files, and the Arch guides come later. | The installer must switch the first group on and off. The rest need the server or the host to test. | active |
| D-DOT-015 | 2026-12-25 | The dotfiles serve Arch machines of four kinds: a desktop, a server, a virtual machine, and a laptop. Fedora is not supported. | These are the kinds in use. The login file's Fedora branch goes when that file is next changed. | active |
| D-DOT-006 | 2026-12-25 | Values that belong to one machine or network live in local settings, not in the repo. Past commits are left as they are. | Rewriting would mean replacing every clone, for little gain. | active |
| D-DOT-005 | 2026-12-25 | A terminal tool is replaced where another is clearly better, and each swap is put to the owner with its cost. | Some add-ons are archived or abandoned. Asking before each swap keeps the owner in control. | active |
| D-DOT-004 | 2026-12-25 | Shell, tmux and Neovim add-ons have the same version on every machine, raised on purpose. | A new machine works like the others, and an upstream change cannot surprise anyone. | active |
| D-DOT-003 | 2026-12-25 | The installer lists the programs a piece needs and installs them only after a yes. | One run gives a working machine, and each package is seen first. | active |
| D-DOT-002 | 2026-12-25 | One command takes a shared change from a machine to a branch and a pull request. | It keeps the rule that nothing goes straight to master, without the hand work that lets changes drift today. | active |
| D-DOT-001 | 2026-12-25 | A setting changed on one machine stays on that machine until it is shared on purpose. | The repo is public, and machine-specific settings should not be committed by accident. Sharing is one extra step. | active |

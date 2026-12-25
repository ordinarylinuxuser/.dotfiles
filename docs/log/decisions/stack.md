# stack decisions

Decisions in stack that are in force, newest on top. Cite one by its ID, and find it with `wf doc:find <ID>`. Add one with `wf decision add stack`.

| ID | Date | Decision | Why | Status |
| --- | --- | --- | --- | --- |
| D-ST-006 | 2026-12-25 | fzf draws the menu and the list of files, in place of gum. Without it, or with one that is too old, dots asks plain questions. | fzf shows a difference beside the list and stays usable with hundreds of files, and the shell needs it anyway. | active |
| D-ST-005 | 2026-12-25 | sesh's own picker replaces our session script in the new layout, on the same key, with Ctrl-D to end a session. | It asks before ending a session, always ends the right one, shows previews, and is not ours to maintain. | active |
| D-ST-004 | 2026-12-25 | The dotfiles architecture and data model are approved as the design that CH-01 to CH-14 build. | The steps that can lose a file were tried on the real config in a sandbox and corrected first. | active |
| D-ST-002 | 2026-12-25 | The script saves a dated backup before each change and asks about each file in the way. Undo, merging, and bringing back an older file are done by hand. | Doing them automatically costs about four times the code to look after. Local settings in their own files make them rare. | active |
| D-ST-001 | 2026-12-25 | chezmoi keeps the setup and writes it into the home folder, with a short script of our own around it for the pieces and the safety steps. | No tool kept every promise alone. This is about a quarter of the code of our own full program, for steps that should be rare. | active |

# Troubleshooting

Issues we ran into, newest group first, so the next person or agent does not debug them again. Add an entry in the same change that fixes an issue that took real debugging, including one fixed by a workaround or left open.

Each entry has a short title, the date, and a status (Fixed, Workaround, Open, Harmless, or Avoid), then the symptom with the exact error text, the cause, and the fix.

## The dots script

### dots shows its plain list although fzf is new (2026-12-27, Fixed)

- **Symptom.** On a machine with a new fzf from pacman, `dots` asked `Numbers to turn on or off` in place of the list with a preview, and said nothing of why.
- **Cause.** An older fzf in `~/.fzf`, installed by hand, came first on the path, since `fzf.zsh` put it there. It does not know the options of the list. It was 0.64, and that of pacman 0.76.
- **Fix.** `fzf.zsh` puts that folder last, and `dots` says why its lists are plain, with the path of fzf and its first error.
- **Next time.** `type -a fzf` in the shell where it happens. A shell without the setup finds another one.

### gitleaks finds nothing when git only warns (2026-12-26, Fixed)

- **Symptom.** `gitleaks git` ended with 0 and an empty report on a commit that held a private address. Its log said `ERR error="stderr is not empty"`.
- **Cause.** gitleaks 8.30 starts git itself, stops at any word git writes to stderr, and still ends with 0. An odd line in `.gitattributes` or `color.diff = always` is enough. It also leaves out what git calls binary, and files by their name.
- **Fix.** `tools/private-check` lets git write the difference with every setting fixed, checks how git ended, and gives gitleaks only text.
- **Next time.** Test a guard with its helper failing and warning, and not only with something to find.

### dots changed files without asking "Go ahead?" (2026-12-25, Fixed)

- **Symptom.** A test failed about once in fifteen full runs under load: `'Go ahead?' never showed in w:`, with `Done.` on the screen.
- **Cause.** `cat lists | grep -q . || ! cmp …` under `set -o pipefail`. `grep -q` stops at the first line, `cat` then dies of SIGPIPE when it is slow, and the whole pipe counts as failed, which read as nothing to do.
- **Fix.** Each list is tested by itself with `[ ! -s … ]`, so that a test that fails leads to the question (ERR-022).
- **Next time.** Never let `… | grep -q` decide under `pipefail`. Repeat a test that fails now and then, and keep its output, before calling it flaky.

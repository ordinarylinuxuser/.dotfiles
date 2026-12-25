# Troubleshooting

Issues we ran into, newest group first, so the next person or agent does not debug them again. Add an entry in the same change that fixes an issue that took real debugging, including one fixed by a workaround or left open.

Each entry has a short title, the date, and a status (Fixed, Workaround, Open, Harmless, or Avoid), then the symptom with the exact error text, the cause, and the fix.

## The dots script

### dots changed files without asking "Go ahead?" (2026-12-25, Fixed)

- **Symptom.** A test failed about once in fifteen full runs under load: `'Go ahead?' never showed in w:`, with `Done.` on the screen.
- **Cause.** `cat lists | grep -q . || ! cmp …` under `set -o pipefail`. `grep -q` stops at the first line, `cat` then dies of SIGPIPE when it is slow, and the whole pipe counts as failed, which read as nothing to do.
- **Fix.** Each list is tested by itself with `[ ! -s … ]`, so that a test that fails leads to the question (ERR-022).
- **Next time.** Never let `… | grep -q` decide under `pipefail`. Repeat a test that fails now and then, and keep its output, before calling it flaky.

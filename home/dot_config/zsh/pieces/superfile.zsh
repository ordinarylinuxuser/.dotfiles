# Ctrl-/ or spf opens the file manager. Leaving it with Q keeps the folder you were in, and with q
# the shell stays where it was. A half-typed command stays as it is.
if command -v spf &>/dev/null; then
  spf() {
    local file=${XDG_STATE_HOME:-$HOME/.local/state}/superfile/lastdir folder code
    rm -f -- $file
    command spf "$@"
    code=$?
    if [[ -s $file ]]; then
      # It is a line to run, cd 'folder'. Only the folder is taken from it, and nothing is run.
      folder=${(Q)${(z)"$(<$file)"}[2]}
      rm -f -- $file
      [[ ! -d $folder ]] || cd -- $folder
    fi
    return $code
  }
  open-file-manager() {
    spf </dev/tty
    # The prompt names the folder, and is made anew only when asked
    local hook
    for hook in $precmd_functions; do $hook; done
    zle reset-prompt
  }
  zle -N open-file-manager
  bindkey '^_' open-file-manager
fi

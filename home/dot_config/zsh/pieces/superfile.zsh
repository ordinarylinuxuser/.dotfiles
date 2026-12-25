# Ctrl-/ opens the file manager, and leaves a half-typed command as it was
if command -v spf &>/dev/null; then
  open-file-manager() {
    spf </dev/tty
    zle reset-prompt
  }
  zle -N open-file-manager
  bindkey '^_' open-file-manager
fi

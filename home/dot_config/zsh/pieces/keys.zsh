# Alt-/ opens the list of all keys and short commands. A command picked there is typed here, and never
# run. With something typed already, that stays as it is.
if command -v dots &>/dev/null; then
  find-a-key() {
    setopt local_options local_traps
    TRAPINT() { return 0 } # Ctrl-C ends the list, and not the line that is being typed
    # Made only when something is picked, so a window that is closed leaves nothing
    local picked=${XDG_RUNTIME_DIR:-$HOME/.cache}/dots-key-$$
    rm -f -- $picked
    {
      dots keys --pick $picked </dev/tty
      # Also when only the lines before this one have something, as after an open quote
      [[ -n $PREBUFFER$BUFFER || ! -r $picked ]] || LBUFFER=$(<$picked)
      zle reset-prompt
    } always {
      rm -f -- $picked
    }
  }
  zle -N find-a-key
  bindkey '^[/' find-a-key
fi

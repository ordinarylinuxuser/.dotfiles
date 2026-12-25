# Ctrl-R searches the history with fzf. Read after oh-my-zsh, which takes the key for itself.
if (( $+widgets[fzf-history-widget] )); then
  bindkey -M emacs '^R' fzf-history-widget
  bindkey -M vicmd '^R' fzf-history-widget
  bindkey -M viins '^R' fzf-history-widget
fi

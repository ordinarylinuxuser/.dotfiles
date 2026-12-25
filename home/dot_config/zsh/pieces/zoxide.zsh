# zoxide: cd takes a part of a folder's name, and goes to the one used most
if command -v zoxide &>/dev/null; then
  eval "$(zoxide init --cmd cd zsh)"
fi

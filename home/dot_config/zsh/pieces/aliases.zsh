# Set personal aliases, overriding those provided by oh-my-zsh libs,
# plugins, and themes. Aliases can be placed here, though oh-my-zsh
# users are encouraged to define aliases within the ZSH_CUSTOM folder.
# For a full list of active aliases, run `alias`.
# eza in place of ls, where it is installed. Without it, ls stays what it is.
if command -v eza &>/dev/null; then
  alias ll="eza -a -l -g -H --icons -s=type"
  alias ls="eza -a --icons -s=type"
  alias lt="eza --tree --icons -a -I '.git|__pycache__|.mypy_cache|.ipynb_checkpoints'"
else
  alias ll="ls -la"
fi
alias vm="~/scripts/connect_vm.sh"
alias work-vm="~/scripts/work-vm.sh"
alias lzg="lazygit"
alias lzs="lazyssh"
alias lzd="lazydocker"

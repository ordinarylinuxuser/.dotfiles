# Short commands. The words behind the # show in the list of Alt-/, also for those in zsh.zsh of this
# machine.
# eza in place of ls, where it is installed. Without it, ls stays what it is.
if command -v eza &>/dev/null; then
  alias ll="eza -a -l -g -H --icons -s=type" # All files, with their details
  alias ls="eza -a --icons -s=type" # All files
  alias lt="eza --tree --icons -a -I '.git|__pycache__|.mypy_cache|.ipynb_checkpoints'" # Files and folders as a tree
else
  alias ll="ls -la" # All files, with their details
fi
# These come with the piece helpers
if [[ -x ~/scripts/connect_vm.sh ]]; then
  alias vm="~/scripts/connect_vm.sh" # Connect to a VM
  alias work-vm="~/scripts/work-vm.sh" # Connect to the VM for work
fi
alias lzg="lazygit" # git, in lazygit
alias lzs="lazyssh" # Pick a server for SSH, in lazyssh
alias lzd="lazydocker" # Containers, in lazydocker

# oh-my-zsh: its theme and its plugins. ~/.zshrc loads it, after the settings of this machine.
export ZSH="$HOME/.oh-my-zsh"

# See https://github.com/ohmyzsh/ohmyzsh/wiki/Themes
ZSH_THEME="robbyrussell"

zstyle ':omz:update' mode auto # update automatically without asking

# Red dots while waiting for completion
COMPLETION_WAITING_DOTS="true"

# Standard plugins are in $ZSH/plugins/, and others in $ZSH_CUSTOM/plugins/. Too many slow down
# the start of a shell. The last two wrap what is there before them, so they stay last.
plugins=(git colored-man-pages command-not-found pip themes)
if [[ -r ~/.config/zsh/pieces/fzf-tab.zsh ]]; then
  source ~/.config/zsh/pieces/fzf-tab.zsh
  plugins+=(fzf-tab)
fi
plugins+=(zsh-syntax-highlighting zsh-autosuggestions)

# oh-my-zsh: its theme and its plugins. ~/.zshrc loads it, after the settings of this machine.
# dots fetches it and the add-ons below, at the versions in ~/.config/zsh/addons.lock.
dots_addons=~/.local/share/dotfiles/addons/zsh
export ZSH=$dots_addons/oh-my-zsh
# One of your own from before does as long as that is not here
[[ -r $ZSH/oh-my-zsh.sh || ! -r ~/.oh-my-zsh/oh-my-zsh.sh ]] || export ZSH=~/.oh-my-zsh
# Themes and plugins of your own: where they were, or else beside the settings of this machine
ZSH_CUSTOM=~/.config/dotfiles/local/oh-my-zsh
[[ ! -d ~/.oh-my-zsh/custom ]] || ZSH_CUSTOM=~/.oh-my-zsh/custom
export ZSH_CACHE_DIR=~/.cache/oh-my-zsh
[[ -d $ZSH_CACHE_DIR/completions ]] || mkdir -p $ZSH_CACHE_DIR/completions

# See https://github.com/ohmyzsh/ohmyzsh/wiki/Themes
ZSH_THEME="robbyrussell"

zstyle ':omz:update' mode disabled # a version is only raised on purpose, with dots addons

# Red dots while waiting for completion
COMPLETION_WAITING_DOTS="true"

# Those that oh-my-zsh brings itself. Too many slow down the start of a shell.
plugins=(git colored-man-pages command-not-found pip themes)

# The others, which ~/.zshrc loads after oh-my-zsh. The last two wrap what is there before them, so
# they stay last.
after_addons=()
if [[ -r ~/.config/zsh/pieces/fzf-tab.zsh ]]; then
  source ~/.config/zsh/pieces/fzf-tab.zsh
  after_addons+=(fzf-tab)
fi
# Those that were added since: each other name in the lock file
if [[ -r ~/.config/zsh/addons.lock ]]; then
  for addon in ${(f)"$(<~/.config/zsh/addons.lock)"}; do
    addon=${addon%%[[:space:]]*}
    case $addon in
      ''|*[^A-Za-z0-9._-]*|oh-my-zsh|fzf-tab|zsh-syntax-highlighting|zsh-autosuggestions) ;;
      *)
        after_addons+=($addon)
        # What it can complete, which oh-my-zsh looks for before any of these loads
        for folder in $dots_addons/$addon{,/src,/completions}(N/); do
          completions=($folder/_*(N))
          (( ! $#completions )) || fpath+=($folder)
        done
        ;;
    esac
  done
  unset addon folder completions
fi
after_addons+=(zsh-syntax-highlighting zsh-autosuggestions)

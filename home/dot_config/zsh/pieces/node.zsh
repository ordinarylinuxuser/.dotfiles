# Node, through nvm: see node.sh, which bash reads too. Here, Tab after nvm loads it.
[[ -r ~/.config/zsh/pieces/node.sh ]] && source ~/.config/zsh/pieces/node.sh
if (( $+functions[dots_load_nvm] && $+functions[compdef] )) && [[ $functions[nvm] == *dots_load_nvm* ]]; then
  _dots_nvm() {
    # While completing, zsh has a PREFIX of its own, which nvm takes for a setting
    () { local -h PREFIX; unset PREFIX; nvm --version } &>/dev/null
    [[ -z $_comps[nvm] || $_comps[nvm] == _dots_nvm ]] || ${(z)_comps[nvm]}
  }
  compdef _dots_nvm nvm
fi
true # without nvm there is nothing to say

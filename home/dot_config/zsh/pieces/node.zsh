# nvm, which gives each project its own version of Node. A NVM_DIR of this machine is kept.
if [[ -r /usr/share/nvm/init-nvm.sh ]]; then
  source /usr/share/nvm/init-nvm.sh # Arch's package
else
  for piece_dir in "$NVM_DIR" ~/.nvm ${XDG_CONFIG_HOME:-~/.config}/nvm; do
    [[ -n $piece_dir && -r $piece_dir/nvm.sh ]] || continue
    export NVM_DIR=$piece_dir
    source $NVM_DIR/nvm.sh
    [[ -r $NVM_DIR/bash_completion ]] && source $NVM_DIR/bash_completion
    break
  done
  unset piece_dir
fi

# Node, through nvm, which gives each project its own version. Read by zsh, and by bash at
# sign-in, so it keeps to what both know. nvm itself takes 160 ms to load, so that waits for its
# first use, while Node is on the path from the start (D-DOT-019). A NVM_DIR of this machine is
# kept.
# shellcheck shell=bash
dots_nvm=
if [ -r /usr/share/nvm/init-nvm.sh ]; then
  # Arch's package, with the folder that it would choose
  dots_nvm=/usr/share/nvm/init-nvm.sh
  [ -n "${NVM_DIR:-}" ] || NVM_DIR=${XDG_CONFIG_HOME:+$XDG_CONFIG_HOME/nvm}
  export NVM_DIR="${NVM_DIR:-$HOME/.nvm}"
else
  for dots_dir in "${NVM_DIR:-}" "$HOME/.nvm" "${XDG_CONFIG_HOME:-$HOME/.config}/nvm"; do
    [ -n "$dots_dir" ] && [ -r "$dots_dir/nvm.sh" ] || continue
    dots_nvm=$dots_dir/nvm.sh
    export NVM_DIR="$dots_dir"
    break
  done
  unset dots_dir
fi

# The version that nvm has as its default, into dots_version: nothing when it has none that is
# here, and unknown when only nvm itself can tell.
dots_default_node() {
  local want=default name _
  dots_version=
  [ -d "$NVM_DIR/versions/node" ] || return 0
  # An alias can name another one, as default does with lts/*
  for _ in 1 2 3 4 5; do
    [ -r "$NVM_DIR/alias/$want" ] || break
    name=
    IFS= read -r name < "$NVM_DIR/alias/$want" || [ -n "$name" ] || break
    want=$name
  done
  case $want in
    system | iojs*) return 0 ;;
    # Without a default, nvm goes by the file .nvmrc of the folder that a shell starts in
    default) [ ! -e .nvmrc ] || dots_version=unknown; return 0 ;;
    node | stable) want= ;;
    v[0-9]* | [0-9]*) want=${want#v} ;;
    *) dots_version=unknown; return 0 ;;
  esac
  if [ -x "$NVM_DIR/versions/node/v$want/bin/node" ]; then dots_version=v$want
  else
    # A part of a version, such as 24, means the newest of those
    dots_version=$(command ls "$NVM_DIR/versions/node" | command grep -E "^v${want:-[0-9]+}\\." | sort -V | tail -n 1)
  fi
}
# Puts Node first on the path, as nvm does. One of nvm that is there already was chosen, unless it
# is gone, or was only the default of an earlier start.
dots_node() {
  local all="$PATH:" folder rest='' chosen='' dots_version
  while [ -n "$all" ]; do
    folder=${all%%:*} all=${all#*:}
    case $folder in
      "$NVM_DIR"/versions/node/*) [ -n "$chosen" ] || [ ! -x "$folder/node" ] || chosen=$folder ;;
      *) rest=$rest${rest:+:}$folder ;;
    esac
  done
  if [ -z "$chosen" ] || [ "$chosen" = "${DOTS_NODE:-}" ]; then
    dots_default_node
    if [ "$dots_version" = unknown ]; then
      [ -n "$chosen" ] || { PATH=$rest; nvm --version > /dev/null 2>&1; return 0; }
    else
      chosen=${dots_version:+$NVM_DIR/versions/node/$dots_version/bin}
      export DOTS_NODE="$chosen"
    fi
  fi
  PATH=${chosen:+$chosen:}$rest
  export PATH
  [ -z "$chosen" ] || export NVM_BIN="$chosen" NVM_INC="${chosen%/bin}/include/node"
}

if [ -n "$dots_nvm" ]; then
  dots_load_nvm() {
    unset -f nvm nvm_find_nvmrc
    # shellcheck source=/dev/null
    . "$dots_nvm"
    # Arch's file does this itself
    # shellcheck source=/dev/null
    [ ! -r "$NVM_DIR/bash_completion" ] || [ "$dots_nvm" != "$NVM_DIR/nvm.sh" ] || . "$NVM_DIR/bash_completion"
  }
  nvm() { dots_load_nvm; nvm "$@"; }
  # The hook in nvm's own guide, which follows .nvmrc, asks for this one first
  nvm_find_nvmrc() { dots_load_nvm; nvm_find_nvmrc "$@"; }
  dots_node
fi
unset -f dots_node dots_default_node

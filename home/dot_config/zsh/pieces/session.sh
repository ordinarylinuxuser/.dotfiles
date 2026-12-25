# The program folders, the editor, and the other variables of a session, the same in each shell as
# in the apps of the desktop. They are in ~/.config/environment.d/, which systemd reads for the
# desktop and not for a shell over SSH. So this asks systemd's own reader, which takes 2 ms and
# writes each value quoted for a shell: nothing in a value is ever run. Read by zsh and bash, so it
# keeps to what both know.
# shellcheck shell=bash
dots_session() {
  local reader=/usr/lib/systemd/user-environment-generators/30-systemd-environment-d-generator
  local before=$PATH line name all folder found=''
  if [ -x "$reader" ]; then
    while IFS= read -r line; do
      name=${line%%=*}
      case $name in '' | [0-9]* | *[!A-Za-z0-9_]*) continue ;; esac
      # The windows that ask for a password need a screen
      case $name in GIT_ASKPASS | SSH_ASKPASS | SSH_ASKPASS_REQUIRE) [ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ] || continue ;; esac
      # Only a value that needs it is quoted
      case ${line#*=} in \"* | \$\'*) eval "export $line" ;; *) export "$line" ;; esac
    done << EOT
$("$reader" 2>/dev/null)
EOT
  else
    PATH=$HOME/bin:$HOME/.local/bin:$PATH
  fi
  # Each folder once, since a shell inside another one would have them twice, and none of those
  # from before is ever lost, or no program could be found
  all=$PATH:$before:
  while [ -n "$all" ]; do
    folder=${all%%:*} all=${all#*:}
    case ":$found:" in *":$folder:"*) ;; *) [ -z "$folder" ] || found=$found${found:+:}$folder ;; esac
  done
  export PATH="$found"
}
dots_session
unset -f dots_session

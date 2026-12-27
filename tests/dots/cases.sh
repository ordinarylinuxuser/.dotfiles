#!/bin/bash
# Runs one case of run.sh, inside its sandbox. What the cases share is here, and they are in
# cases/. /new is this repo as it is now, and /old the last version before the new layout.
set -u
CASE=$1
UP=/tmp/up.git
WORK=/tmp/work
DOTFILES=$HOME/.dotfiles
LOCAL=$HOME/.config/dotfiles/local
export GIT_CONFIG_GLOBAL=/tmp/gitconfig DOTS_ADDONS=no
git config --global user.name test
git config --global user.email test@example.com
git config --global init.defaultBranch master
# git would tidy a repo in the background, while a case clones it
git config --global maintenance.auto false
git config --global gc.auto 0

die() { echo "NOT MET: $*"; exit 1; }
skip() { echo "$*"; exit 77; }
says() { [[ $1 == *"$2"* ]] || die "expected '$2' in:"$'\n'"$1"; }
says_not() { [[ $1 != *"$2"* ]] || die "did not expect '$2' in:"$'\n'"$1"; }
write() { mkdir -p "$(dirname "$1")"; printf '%s\n' "${@:2}" > "$1"; }
clean() { local s; s=$(git -C "$DOTFILES" status --porcelain --untracked-files=all); [ -z "$s" ] || die "git sees: $s"; }
# Every file and folder of the home folder: how it is, and what is in it. Two programs for each file would
# be most of the time that a case takes.
picture() {
    { find "$HOME" -path "$DOTFILES/.git" -prune -o -printf '%p %y %l %m %T@\n'; find "$HOME" -path "$DOTFILES/.git" -prune -o -type f -print0 | xargs -0r md5sum; find "$HOME" -path "$DOTFILES/.git" -prune -o -type l -print0 | xargs -0rn 1 sh -c '[ ! -f "$1" ] || md5sum "$1"' _; } | sort
}

publish() { # a new shared version, from a folder
    [ -d $WORK/.git ] || { git init -q --bare $UP; git clone -q $UP $WORK 2>/dev/null; }
    find $WORK -mindepth 1 -maxdepth 1 ! -name .git -exec rm -rf {} +
    cp -a "$1"/. $WORK/
    commit "$2"
}
commit() { git -C $WORK add -A -f; git -C $WORK commit -qm "$1"; git -C $WORK push -q origin HEAD:master; }

# shellcheck disable=SC2120 # the cases in cases/ name files
apply() { # chezmoi on its own: a quick way to a home with everything in place, for the cases about looking
    chezmoi --source "$DOTFILES" --config "$HOME/.config/dotfiles/chezmoi.toml" \
        --persistent-state "$HOME/.local/state/dotfiles/chezmoi.db" --force apply "$@"
}
set_up() { # a machine on the new layout, with everything in place
    publish /new one
    git clone -q $UP "$DOTFILES"
    write "$HOME/.config/dotfiles/chezmoi.toml" '[data]'
    mkdir -p "$HOME/.local/state/dotfiles"
    apply || die "chezmoi could not put the setup in place"
}
dots() { "$DOTFILES/bin/dots" "$@"; }
# Before a case measures time: run.sh lets one go on once nothing else runs. What it needs is ready then.
alone() { [ -d /turn ] || return 0; : > "/turn/$CASE.ready"; until [ -e "/turn/$CASE.go" ]; do sleep 0.05; done; }

# A person at a terminal: a window of a tmux that only this test uses, which types and reads
# shellcheck disable=SC2033 # the case that fakes tmux gives driver the real one
driver() {
    local _
    if [ "$1" != new-session ]; then tmux -L driver -f /dev/null "$@"; return; fi
    # The one before can still be on its way out
    for _ in 1 2 3 4 5; do ! tmux -L driver -f /dev/null "$@" 2>/dev/null || return 0; sleep 0.1; done
    tmux -L driver -f /dev/null "$@"
}
window() { driver new-session -d -s "$1" -x 150 -y 40 "${@:2}" || die "no window"; driver set -s set-clipboard on; }
press() { driver send-keys -t "$1" "${@:2}"; }
types() { driver send-keys -t "$1" -l -- "$2"; }
prompt() { # the shell reads keys now, and has done all that was typed while it started
    local _
    for _ in $(seq 40); do
        types "$1" 'echo $((40+2))ok'; press "$1" Enter
        for _ in 1 2 3 4 5 6; do sleep 0.05; [[ $(screen "$1") != *42ok* ]] || { types "$1" 'echo $((40+3))ok'; press "$1" Enter; until_shows "$1" 43ok; settled "$1"; return 0; }; done
    done
    die "no prompt in $1:"$'\n'"$(screen "$1")"
}
screen() { driver capture-pane -p -t "$1"; }
# Looked at often at first, and less so after a while, since each look starts a program. For long, since
# many cases run at once. A key that comes while a program draws can be lost, so the screen is still then.
until_shows() {
    local look
    for look in $(seq 240); do
        [[ $(screen "$1") != *"$2"* ]] || { settled "$1" 2; return 0; }
        look_again "$look"
    done
    die "'$2' never showed in $1:"$'\n'"$(screen "$1")"
}
until_true() {
    local look
    for look in $(seq 240); do ! eval "$1" || return 0; look_again "$look"; done
    die "never came true: $1"
}
look_again() { if [ "$1" -lt 20 ]; then sleep 0.05; elif [ "$1" -lt 60 ]; then sleep 0.1; else sleep 0.15; fi; }
# Something is there, and nothing moved for a while: a quarter of a second, or as many looks as given
settled() {
    local was='' now same=0 _
    for _ in $(seq 40); do
        now=$(driver capture-pane -p -e -t "$1" 2>/dev/null)
        if [ "$now" = "$was" ] && [[ $now == *[![:space:]]* ]]; then same=$((same + 1)); [ $same -lt "${2:-5}" ] || return 0; else same=0 was=$now; fi
        sleep 0.05
    done
}
said() { driver capture-pane -p -S - -t "$1"; } # all of it, also what scrolled away
sessions() { tmux list-sessions -F '#{session_name}' 2>/dev/null | sort | tr '\n' ' '; }
# Programs that record what they were given, in place of the real ones
fake() { mkdir -p /tmp/fake; printf '#!/bin/sh\n%s\n' "$2" > "/tmp/fake/$1"; chmod +x "/tmp/fake/$1"; export PATH=/tmp/fake:/usr/bin; }
# A folder of links to every program but those named, since the sandbox has the real ones
most_programs() { local tool; mkdir /most; ln -s /usr/bin/* /most/; for tool; do rm -f "/most/$tool"; done; }
# A shared setup whose pieces need programs that no computer has. The stand-ins install them.
made_up_needs() {
    sed -i -e '/^better_with = { bat = "bat" }$/d' -e 's/^programs = { fastfetch = .*/programs = { x-info = "x-info" }\nbetter_with = { x-extra = "x-extra" }/' -e 's/^programs = { spf = .*/programs = { x-files = "x-files (AUR)" }/' "$WORK/home/.chezmoidata/pieces.toml"
    commit needs; git -C "$DOTFILES" pull -q
    printf '%s\n' 'fzf 0.76.0-1' 'tmux 3.8-1' > /tmp/packages; : > /tmp/ran
    fake sudo 'echo "sudo $*" >> /tmp/ran; exec "$@"'
    fake pacman 'if [ "$1" = -Q ]; then cat /tmp/packages; exit; fi; echo "pacman $*" >> /tmp/ran; [ ! -e /tmp/broken ] || exit 1; shift 2; for p; do printf "#!/bin/sh\n" > /tmp/fake/$p; chmod +x /tmp/fake/$p; done'
    fake yay 'echo "yay $*" >> /tmp/ran; [ ! -e /tmp/broken ] || exit 1; shift 2; for p; do printf "#!/bin/sh\n" > /tmp/fake/$p; chmod +x /tmp/fake/$p; done'
}
real_add_ons() { # for a group: zsh, tmux, or nvim
    [ -d /add-ons ] || skip "the add-ons are not here: tests/dots/get-add-ons"
    if [ "$1" = nvim ]; then mkdir -p ~/.local/share; if [ -d /editor-add-ons ]; then ln -s /editor-add-ons ~/.local/share/nvim; else cp -R /add-ons/nvim ~/.local/share/nvim; fi; else mkdir -p ~/.local/share/dotfiles/addons; cp -R "/add-ons/dotfiles/addons/$1" ~/.local/share/dotfiles/addons/; fi
}
shell_add_ons() { real_add_ons zsh; mkdir -p "$LOCAL"; }
old_shell_add_ons() { # as they were cloned by hand
    shell_add_ons; mv ~/.local/share/dotfiles/addons/zsh/oh-my-zsh ~/.oh-my-zsh; mv ~/.local/share/dotfiles/addons/zsh/* ~/.oh-my-zsh/custom/plugins/; rm -r ~/.local/share/dotfiles; write "$LOCAL/zsh-early.zsh" "zstyle ':omz:update' mode disabled"
}

# The menu and the six steps, answered as a person would, in a window (DOT-05, DOT-06)
machine() { # how the guesses see this one: a kind, with or without a screen
    mkdir -p /tmp/system/sys/class/dmi/id /tmp/system/usr/share; echo 3 > /tmp/system/sys/class/dmi/id/chassis_type; rm -f /tmp/system/usr/share/wayland-sessions/x.desktop
    [ "$1" != laptop ] || echo 10 > /tmp/system/sys/class/dmi/id/chassis_type
    [ "$1" = vm ] && fake systemd-detect-virt 'exit 0' || fake systemd-detect-virt 'exit 1'
    [ "$1" = server ] || write /tmp/system/usr/share/wayland-sessions/x.desktop x
}
new_machine() { publish /new one; git clone -q $UP "$DOTFILES"; machine "${1:-server}"; }
# One with these pieces in place, as dots apply puts them there. The first case that wants a kind of
# machine makes it, and the others of this run get a copy, which is theirs alone.
ready_machine() { # its kind, and the pieces
    local made
    made=/ready/$(printf '%s' "$*" | sha256sum | cut -c 1-16).tar
    if [ -d /ready ] && [ -f "$made" ]; then
        # git notes the time and place of each file, which a copy has not kept, and would take it for a change
        tar -xpf "$made" -C / && git -C "$DOTFILES" update-index -q --refresh && git -C "$WORK" update-index -q --refresh && machine "$1" && return
        die "the machine made before could not be copied"
    fi
    new_machine "$1"; choose "$2"; quietly >/dev/null 2>&1 || true
    [ ! -d /ready ] || { tar -cf "$made.$CASE" -C / "${HOME#/}" "${UP#/}" "${WORK#/}" && mv -- "$made.$CASE" "$made"; }
}
# One with every program that has keys, and a shell on it
all_tools() { ready_machine server '"shell", "shell-addons", "sessions", "editor", "files", "search"'; shell_add_ons; real_add_ons tmux; real_add_ons nvim; }
at_the_prompt() { window w env -u TMUX -u TMUX_PANE TERM=xterm-256color PATH="$HOME/.local/bin:$PATH" zsh -i; prompt w; press w C-l; settled w; }
# A window with tmux, a program in it, and the list over it
over() { window w env -u TMUX -u TMUX_PANE TERM=tmux-256color PATH="$HOME/.local/bin:$PATH" tmux -f ~/.config/tmux/tmux.conf new-session -s inside zsh -i; prompt w; press w C-l; settled w; types w "$1"; press w Enter; until_true '[[ $(tmux display-message -p -t inside "#{pane_current_command}") != zsh ]]'; settled w 12; }
welcomed() { until_shows w 'Thanks for using'; press w Escape; until_true '[[ $(screen w) != *"Thanks for using"* ]]'; settled w; } # the first start of superfile
# dots in a window of its own: its name, width, and height, then what dots is given
# Without icons, so that a row is what a case looks for. cases/icons.sh turns them on.
open_dots() { driver new-session -d -s "$1" -x "$2" -y "$3" env DOTS_TEST_SYSTEM=/tmp/system "PATH=/tmp/fake:/usr/bin" DOTS_INSTALL=no DOTS_CHECK=no DOTS_ADDONS=no DOTS_ICONS=no ${LIST_ENV:-A=b} bash -c '"$@"; echo "ended with $?"; exec sleep 99' _ "$DOTFILES/bin/dots" "${@:4}" || die "no window"; }
asks() { LIST_ENV=DOTS_PLAIN=yes open_dots "$1" 150 40 "${@:2}"; }
# The windows are closed, for the next one. Its server has to be gone for that, and not only its answers.
again() {
    local pid
    pid=$(driver display-message -p '#{pid}' 2>/dev/null) || return 0
    driver kill-server 2>/dev/null
    while kill -0 "$pid" 2>/dev/null; do sleep 0.02; done
}
in_list() { command -v fzf >/dev/null || skip "fzf is not installed"; open_dots w "$@"; }
key() { press w "$1"; until_shows w "$2"; } # a key, and what shows that it was taken
go_to() { local _; for _ in $(seq 40); do [[ $(screen w) =~ '>'[^$'\n']*"$1" ]] && return; press w Down; sleep 0.15; done; die "never got to $1: $(screen w)"; }
# Only when the question is the last thing there, since what is typed before it is forgotten
answer() { until_shows "$1" "$2"; until_true "[[ \$(screen $1 | grep . | tail -n 1) =~ (stop|stops):\$ ]]"; press "$1" "${3:-}" ${4:-Enter}; }
yes_if_asked() { until_true '[[ $(said w) == *"Go ahead?"* || $(said w) == *"ended with"* ]]'; [[ $(said w) == *'ended with'* ]] || answer w 'Go ahead?' y; }
quietly() { DOTS_TEST_SYSTEM=/tmp/system dots apply --unattended; }
choose() { mkdir -p ~/.config/dotfiles; chmod 700 ~/.config/dotfiles; printf '[data]\npieces = [%s]\n' "$1" > ~/.config/dotfiles/chezmoi.toml; }
backups() { find ~/.local/share/dotfiles/backups -name '*.tar' 2>/dev/null | sort; }
saved() { tar -xOf "$(backups | tail -n "${2:-1}" | head -n 1)" "$1"; }

for part in /tests/cases/*.sh; do
    # shellcheck source=/dev/null # each is checked by itself
    source "$part"
done
"$1"

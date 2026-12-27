#!/bin/bash
# Tests of the scripts that report a state.
# Each runs in its own temporary home, with stand-ins for nmcli, virsh, and the like,
# so nothing real is read or changed. Run: bash tests/scripts.test.sh

REPO=$(cd "$(dirname "$0")/.." && pwd)
WORK=$(mktemp -d)
trap 'rm -rf -- "$WORK"' EXIT
PASSED=0
FAILED=0

# A fresh home, and a folder of stand-in commands first in PATH
setup() {
    T=$(mktemp -d "$WORK/t.XXXXXX")
    export HOME="$T/home"
    mkdir -p "$HOME/.dotfiles-private" "$T/bin"
    PATH="$T/bin:$REAL_PATH"
}
REAL_PATH=$PATH

# stub <name>: a stand-in command, its body on stdin
stub() {
    { echo '#!/bin/bash'; cat; } >"$T/bin/$1"
    chmod +x "$T/bin/$1"
}

# run <command...>: keep its output in OUT and its exit code in CODE
run() {
    OUT=$("$@" 2>&1 </dev/null)
    CODE=$?
}

check() { # check <what> <command...>
    local what="$1"
    shift
    if "$@"; then
        PASSED=$((PASSED + 1))
    else
        FAILED=$((FAILED + 1))
        printf 'FAIL %s: %s\n' "$TEST" "$what"
        printf '%s\n' "$OUT" | sed 's/^/     | /'
    fi
}
says() { [[ "$OUT" == *"$1"* ]]; }
silent() { [[ "$OUT" != *"$1"* ]]; }
code() { [ "$CODE" -eq "$1" ]; }
failed() { [ "$CODE" -ne 0 ]; }
is() { [ "$1" = "$2" ]; }
missing() { [ ! -e "$1" ]; }

# --- the helper scripts ---

helper() { run bash "$REPO/scripts/$1.sh" "${@:2}"; }
# picks <answer>: a stand-in for fzf that takes the row with this in it, and a terminal for it to be asked at
picks() {
    stub fzf <<<"cat >'$T/rows'; grep -m 1 -- '$1' '$T/rows'"
}
at_a_terminal() { # the helper and its words, with a terminal
    OUT=$(script -qec "bash $REPO/scripts/$1.sh ${*:2}" /dev/null </dev/null 2>&1)
    CODE=$?
}

test_each_helper_explains_itself() { # with no program and no private file there
    setup
    local file
    mkdir "$T/few"
    for tool in bash awk dirname readlink; do ln -s "/usr/bin/$tool" "$T/few/"; done
    for file in "$REPO"/scripts/*.sh; do
        [ "${file##*/}" != helper-base.sh ] || continue
        run env PATH="$T/few" bash "$file" --help
        check "${file##*/} --help exits 0" code 0
        check "${file##*/} names how it is called" says "${file##*/}"
        check "${file##*/} shows nothing of its own" silent 'needs:'
        run bash "$file" --nope
        check "${file##*/} refuses a wrong word" failed
    done
}

network() { # network <on|off> [stuck]: a connection called home, which nmcli turns on and off unless it is stuck
    setup
    echo "$1" >"$T/state"
    stub nmcli <<<"case \"\$*\" in
        *GENERAL.STATE*) [ \$(cat '$T/state') = off ] || echo activated ;;
        *UUID,ACTIVE*) printf '%s\n' '1-1:no:vpn:a:b' '2-2:yes:802-3-ethernet:home' '3-3:yes:loopback:lo' ;;
        *connection.id*) echo home ;;
        *'show nope') exit 10 ;;
        'connection up '*) echo \"\$3\" >'$T/called'; [ '${2-}' = stuck ] || echo on >'$T/state' ;;
        'connection down '*) echo \"\$3\" >'$T/called'; [ '${2-}' = stuck ] || echo off >'$T/state' ;;
    esac"
}

test_network_reads_the_state_back() {
    network on
    helper toggle_network_connection up home
    check "leaves one that is on" says "is on already"
    helper toggle_network_connection down home
    check "turns it off" says "'home' is off."
    helper toggle_network_connection down home
    check "leaves one that is off" says "is off already"
    network off stuck
    helper toggle_network_connection up home
    check "fails when it did not work" failed
    check "says how it is" says "It is off"
    helper toggle_network_connection up nope
    check "fails for a wrong name" failed
    check "says so" says "no connection 'nope'"
    helper toggle_network_connection home
    check "fails without up or down" failed
}

test_network_is_picked() {
    network on
    picks home
    at_a_terminal toggle_network_connection
    check "asks nmcli by the number that only it has" is "$(cat "$T/called")" 2-2
    OUT=$(cat "$T/rows")
    check "has a name with the sign between the fields" says "off  a:b"
    check "leaves out the machine itself" silent "lo"
    helper toggle_network_connection
    check "fails without a terminal" failed
    check "names those there are" says "home"
}

screens() { # screens <HDR of DP-1> [stuck]: DP-1 and eDP-1 connected, and DP-10 not
    setup
    echo "$1" >"$T/hdr"
    stub sleep <<<':'
    stub kscreen-doctor <<<"case \"\$*\" in
        -o) printf '\033[1mOutput: \033[0m1 eDP-1 x\n\t\033[1mconnected\033[0m\n\tHDR: incapable\nOutput: 2 DP-10 x\n\tdisconnected\n\tHDR: enabled\nOutput: 3 DP-1 x\n\tconnected\n\t\033[1mHDR: \033[0m%s\n\t\tSDR brightness: 9\n' \"\$(cat '$T/hdr')\" ;;
        *) echo \"\$*\" >'$T/called'; [ '${2-}' = stuck ] || { [[ \$* == *enable* ]] && echo enabled || echo disabled; } >'$T/hdr' ;;
    esac"
}

test_hdr_is_that_of_the_named_monitor() {
    screens disabled
    helper toggle-hdr DP-1
    check "turns it on" says "HDR of DP-1 is on."
    check "asks for that monitor" is "$(cat "$T/called")" "output.DP-1.hdr.enable output.DP-1.wcg.enable"
    helper toggle-hdr DP-1
    check "and off" says "HDR of DP-1 is off."
    rm "$T/called"
    helper toggle-hdr DP-1 off
    check "leaves it when it is so" missing "$T/called"
    helper toggle-hdr DP-10
    check "fails for one that is not connected" failed
    check "names those that are" says "eDP-1 DP-1"
    helper toggle-hdr eDP-1
    check "fails for one without HDR" failed
    check "says that" says "eDP-1 has no HDR"
    screens disabled stuck
    helper toggle-hdr DP-1 on
    check "fails when nothing changed" failed
    check "says how it is" says "still off"
    screens enabled
    picks DP-1
    at_a_terminal toggle-hdr
    check "offers only those with HDR" is "$(wc -l <"$T/rows")" 1
    check "takes the one picked" says "HDR of DP-1 is off."
}

firewall() { # firewall [stuck]: one port open, and a stand-in that keeps what is open now and later
    setup
    echo 80/tcp >"$T/now"
    echo 80/tcp >"$T/later"
    stub sudo <<<'exec "$@"'
    stub firewall-cmd <<<"file='$T/now'; [ \"\$1\" != --permanent ] || { file='$T/later'; shift; }
    port=\${1#*=}
    case \$1 in
        --state) ;;
        --list-ports) paste -sd ' ' \"\$file\" ;;
        --query-port=*) if grep -qx \"\$port\" \"\$file\"; then echo yes; else echo no; exit 1; fi ;;
        --add-port=*) [ -n '${1-}' ] || echo \"\$port\" >>\"\$file\" ;;
        --remove-port=*) [ -n '${1-}' ] || sed -i \"\\\\|^\$port\$|d\" \"\$file\" ;;
        *) echo \"asked \$1\" >&2; exit 2 ;;
    esac"
}

test_a_port_is_closed_only_when_it_is() {
    firewall
    helper firewalld_port_manage
    check "fails without a terminal" failed
    helper firewalld_port_manage list
    check "lists what is open" says "80/tcp"
    helper firewalld_port_manage open 8080/TCP
    check "takes tcp in any letters" says "8080/tcp is open."
    check "opens it for later too" is "$(tail -n 1 "$T/later")" 8080/tcp
    helper firewalld_port_manage close 8080/tcp
    check "closes it" says "8080/tcp is closed."
    for wrong in 0/tcp 70000/tcp 80 80/ip '80/tcp --panic-on' 90-80/udp; do
        helper firewalld_port_manage open "$wrong"
        check "refuses $wrong" says "is no port"
    done
    firewall stuck
    helper firewalld_port_manage close 80/tcp
    check "fails when it is still open" failed
    check "says so" says "80/tcp is open now, and open after a restart"
    firewall
    sed -i 's/--query-port=\*).*/--query-port=*) exit 1 ;;/' "$T/bin/firewall-cmd"
    helper firewalld_port_manage close 80/tcp
    check "fails when it cannot be asked" says "does not say how 80/tcp is now"
    firewall
    picks 80/tcp
    at_a_terminal firewalld_port_manage
    check "closes the one picked" says "80/tcp is closed."
}

vm() { # vm <state of win11>: private settings, and stand-ins that record how FreeRDP is called
    setup
    echo "$1" >"$T/state"
    printf "WIN11_VM_NAME=windows\nWIN11_USER=me\nWIN11_PASS='s3cret pass'\n" >"$HOME/.dotfiles-private/.connect_vm.env" # gitleaks:allow
    echo 'IP_WIN11_VM=192.0.2.1' >"$HOME/.dotfiles-private/.ip.env"
    stub sleep <<<':'
    stub timeout <<<'exit 0'
    stub virt-viewer <<<"echo \"\$*\" >'$T/viewer'"
    stub virsh <<<"case \"\$*\" in
        *list*) printf 'windows\nother one\n\n' ;;
        *domstate*) cat '$T/state' ;;
        *start*) [ ! -e '$T/broken' ] || { echo no such vm; exit 1; }; [ -e '$T/stuck' ] || echo running >'$T/state' ;;
    esac"
    stub xfreerdp3 <<<"echo \"\$*\" >'$T/args'; cat >'$T/stdin'; exit \$(cat '$T/code' 2>/dev/null || echo 0)"
}

test_the_vm_password_is_not_on_the_command_line() {
    vm running
    helper connect_vm win11
    check "exits 0" code 0
    check "goes in on stdin" is "$(cat "$T/stdin")" 's3cret pass'
    OUT=$(cat "$T/args")
    check "is not an argument" silent s3cret
    check "takes the first monitor" says "/monitors:0"
    helper connect_vm -m 2 windows
    OUT=$(cat "$T/args")
    check "takes its own name and a monitor" says "/monitors:2"
    echo 132 >"$T/code"
    helper connect_vm win11
    check "fails when the sign-in did" failed
    echo 12 >"$T/code"
    helper connect_vm win11
    check "is content when it was signed off" code 0
}

test_a_vm_that_will_not_start_stops_with_an_error() {
    vm "shut off"
    helper connect_vm win11
    check "starts it" code 0
    check "says how it is" says "windows is running"
    vm "shut off"
    touch "$T/broken"
    helper connect_vm win11
    check "exits non-zero" failed
    check "says why" says "no such vm"
    rm "$T/broken"
    touch "$T/stuck"
    helper connect_vm win11
    check "gives up in the end" says "giving up"
    check "exits non-zero when it gives up" failed
    vm "shut off"
    stub timeout <<<'exit 1'
    helper connect_vm win11
    check "says when it cannot be signed in to" says "does not answer at its address"
    check "and does not try to" missing "$T/args"
}

test_a_vm_is_one_that_exists() {
    vm running
    helper connect_vm nope
    check "fails for a wrong name" failed
    check "names those there are" says "windows, other one"
    helper connect_vm "other one"
    check "opens one without settings in the viewer" is "$(cat "$T/viewer")" "--connect qemu:///system --attach --full-screen other one"
    picks windows
    at_a_terminal connect_vm
    check "takes the one picked" code 0
    OUT=$(cat "$T/rows")
    check "shows how each is" says "windows, running"
    sed -i '/PASS/d' "$HOME/.dotfiles-private/.connect_vm.env"
    helper connect_vm win11
    check "says that a setting is missing" says "is not set in ~/.dotfiles-private"
    vm running
    stub xfreerdp3 <<<"[ \"\$1\" != /list:monitor ] || { [ -e '$T/mute' ] || printf '      * [0] 3840x2160\t+0+0\n        [1] 1920x1080\t+3840+0\n'; exit; }; echo \"\$*\" >'$T/args'"
    picks 1920x1080
    at_a_terminal connect_vm win11 -m
    OUT=$(cat "$T/args")
    check "takes the monitor picked" says "/monitors:1"
    touch "$T/mute"
    helper connect_vm win11 -m
    check "says that there is no list of monitors" says "Give a number after -m"
    helper connect_vm -m x win11
    check "says which VM word is wrong" failed
}

test_the_plain_list_of_a_helper() { # without fzf, by number, and a name that would draw on the terminal
    network on
    printf 'x\ta\033[2Jb\302\2332J\ny\ttwo\n' >"$T/in"
    mkdir "$T/few"
    for tool in bash tr cut sed awk wc env; do ln -s "/usr/bin/$tool" "$T/few/"; done
    cat >"$T/ask.sh" <<<"source '$REPO/scripts/helper-base.sh'; pick 'Which?' <'$T/in' >'$T/picked'"
    OUT=$({ sleep 0.5; echo 2; sleep 0.3; } | PATH="$T/few" /usr/bin/script -qec "bash $T/ask.sh" /dev/null 2>&1)
    check "takes the second" is "$(cat "$T/picked")" y
    check "numbers them" says "  2  two"
    check "draws nothing" silent $'\033[2J'
    check "nor in the other way to write that" silent $'\302\233'
}

test_pci_groups() {
    setup
    stub lspci <<<"printf '%s\n' '0000:01:00.0 VGA one' '0000:02:00.0 USB two'"
    mkdir -p "$T/groups/2/devices/0000:01:00.0" "$T/groups/10/devices/0000:02:00.0"
    run env IOMMU_GROUPS="$T/groups" bash "$REPO/scripts/pci_groups.sh"
    check "in the order of their numbers" is "$(grep -o 'Group [0-9]*' <<<"$OUT" | paste -sd ' ')" "Group 2 Group 10"
    check "with what each device is" says "0000:01:00.0 VGA one"
    run env IOMMU_GROUPS="$T/none" bash "$REPO/scripts/pci_groups.sh"
    check "fails when there are none" failed
    check "says why" says "IOMMU is off"
}

# --- the scripts of DaVinci Resolve ---

DELIVER="$REPO/home/dot_local/share/DaVinciResolve/Fusion/Scripts/Deliver"
video() { # a render at $T/out, ffmpeg and ffprobe that note what they got, and a timeline with three markers
    setup
    mkdir "$T/out"
    echo source >"$T/out/film.mov"
    stub ffprobe <<<'echo 183500800'
    stub ffmpeg <<<"printf '%s\n' \"\$*\" >'$T/args'; echo made >\"\${@: -1}\"; exit \$(cat '$T/fails' 2>/dev/null || echo 0)"
    cat >"$T/DaVinciResolveScript.py" <<'PY'
import os
class Timeline:
    def GetMarkers(self):
        return {90000: {'color': 'Blue', 'name': 'late'}, 50: {'color': 'Blue', 'name': 'start'}, 75: {'color': 'Red', 'name': 'mine'}}
class Project:
    def GetRenderJobList(self): return [{'JobId': 'j1', 'TargetDir': os.environ['OUT'], 'OutputFilename': os.environ['FILM']}]
    def GetCurrentTimeline(self): return Timeline()
    def GetName(self): return 'My film'
    def GetSetting(self, name): return '25'
class App:
    def GetProjectManager(self): return self
    def GetCurrentProject(self): return Project()
def scriptapp(name): return App()
PY
    cat >"$T/start.py" <<'PY'
import runpy, sys
import DaVinciResolveScript as script
path, status = sys.argv[1:]
sys.argv = [path]
runpy.run_path(path, {'job': 'j1', 'status': status, 'error': 'no disk', 'resolve': script.scriptapp('Resolve')}, '__main__')
PY
}
render() { # render <the rendered file> [status]
    run env PYTHONPATH="$T" PYTHONDONTWRITEBYTECODE=1 OUT="$T/out" FILM="$1" python3 "$T/start.py" "$DELIVER/CONVERT_TO_MP4_H264_AAC.py" "${2:-RenderCompleted}"
}

test_a_render_becomes_an_mp4_with_its_markers() {
    video
    render film.mov
    check "exits 0" code 0
    check "makes the video" is "$(cat "$T/out/film.mp4")" made
    check "keeps the source" is "$(cat "$T/out/film.mov")" source
    check "counts the blue markers only" says "Exported 2 blue markers"
    check "names those it left out" says "left out 1"
    check "writes their times" is "$(tr -d '\r' <"$T/out/My_film_TIMESTMAPS.csv" | tr '\n' ' ')" "Timecode,Marker Name 00:02,start 1:00:00,late "
    check "leaves nothing else" is "$(ls -A "$T/out" | wc -l)" 3
    OUT=$(cat "$T/args")
    check "can take 4:2:2" says "-pix_fmt yuv420p"
    check "keeps the bit rate" says "-b:v 183500k"
}

test_an_mp4_is_not_written_over() {
    video
    mv "$T/out/film.mov" "$T/out/film.mp4"
    render film.mp4
    check "exits 0" code 0
    check "keeps the source" is "$(cat "$T/out/film.mp4")" source
    check "takes another name" is "$(cat "$T/out/film_h264.mp4")" made
    render film.mp4
    check "fails the second time" failed
    check "says why" says "film_h264.mp4 is there already"
    check "says that of the markers too" says "TIMESTMAPS.csv is there already"
}

test_a_failed_conversion_leaves_nothing_behind() {
    video
    echo 1 >"$T/fails"
    render film.mov
    check "fails" failed
    check "says so" says "The conversion failed"
    check "leaves no half video" is "$(ls -A "$T/out" | grep -c mp4)" 0
    check "keeps the source" is "$(cat "$T/out/film.mov")" source
    stub ffmpeg <<<"echo other >'$T/out/film.mp4'; echo made >\"\${@: -1}\""
    rm "$T/out/"*.csv
    render film.mov
    check "fails when another file came meanwhile" failed
    check "keeps that one" is "$(cat "$T/out/film.mp4")" other
    check "still leaves nothing" is "$(ls -A "$T/out" | grep -c converting)" 0
}

test_a_render_that_did_not_complete() {
    video
    render film.mov Failed
    check "fails" failed
    check "says why" says "no disk"
    check "makes nothing" is "$(ls -A "$T/out")" film.mov
    render gone.mov
    check "fails without a file" failed
    check "names it" says "There is no rendered file"
}

for TEST in $(declare -F | awk '$3 ~ /^test_/ {print $3}'); do
    "$TEST"
done

echo "$PASSED passed, $FAILED failed"
[ "$FAILED" -eq 0 ]

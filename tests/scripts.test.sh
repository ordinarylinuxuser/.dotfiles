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

# --- the scripts that report a state ---

network() { # network <state nmcli gives>
    setup
    stub nmcli <<<"case \"\$*\" in *GENERAL.STATE*) echo '$1' ;; *' up '*|*' down '*) echo \"called \$2\" ;; esac"
}
toggle() { run bash "$REPO/scripts/toggle_network_connection.sh" "$@"; }

test_network_toggle_reads_the_state() {
    network activated
    toggle down home
    check "takes an active one down" says "called down"
    toggle up home
    check "leaves an active one up" says "already active"
    network ''
    toggle up home
    check "brings an inactive one up" says "called up"
    toggle down home
    check "leaves an inactive one down" says "already inactive"
}

vm() { # vm: private settings, and stand-ins that record how FreeRDP is called
    setup
    printf "WIN11_VM_NAME=win11\nWIN11_USER=me\nWIN11_PASS='s3cret pass'\n" >"$HOME/.dotfiles-private/.connect_vm.env" # gitleaks:allow
    echo 'IP_WIN11_VM=192.0.2.1' >"$HOME/.dotfiles-private/.ip.env"
    stub grep <<<'exit 0' # an Arch system
    stub sleep <<<':'
    stub xfreerdp3 <<<"echo \"\$*\" >'$T/args'; cat >'$T/stdin'"
}

test_the_vm_password_is_not_on_the_command_line() {
    vm
    stub virsh <<<'echo running'
    run bash "$REPO/scripts/connect_vm.sh"
    check "exits 0" code 0
    check "goes in on stdin" is "$(cat "$T/stdin")" 's3cret pass'
    OUT=$(cat "$T/args")
    check "is not an argument" silent s3cret
}

test_a_vm_that_will_not_start_stops_with_an_error() {
    vm
    stub virsh <<<'[[ "$*" == *start* ]] && { echo no such vm; exit 1; }; echo "shut off"'
    run bash "$REPO/scripts/connect_vm.sh"
    check "exits non-zero" failed
    check "says why" says "no such vm"
    stub virsh <<<'echo "shut off"'
    run bash "$REPO/scripts/connect_vm.sh"
    check "gives up in the end" says "giving up"
    check "exits non-zero when it gives up" failed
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

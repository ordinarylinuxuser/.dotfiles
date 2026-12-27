# Settings of apps that write files of their own (DOT-16). Read by cases.sh.
# shellcheck shell=bash

case_the_microphone_preset() { # DOT-16.1, 3, and 4: it is where the app looks, a change is listed, and what the app keeps for itself is not
    ready_machine desktop '"audio"'; preset=".local/share/easyeffects/input/Ken's Effects.json"; [ -f ~/"$preset" ] && python3 -m json.tool ~/"$preset" >/dev/null || die "no preset"; says "$(dots list audio)" 'EasyEffects'
    write ~/.config/easyeffects/db/easyeffectsrc '[Window]' 'height=9'; write ~/.local/share/easyeffects/output/other.json '{}'; [ "$(dots diff)" = 'Nothing differs from the shared setup.' ] || die "$(dots diff)"; clean
    # As the app saves it: the same file, written anew
    sed 's/"target": -23.0/"target": -20.0/' ~/"$preset" > /tmp/new; cat /tmp/new > ~/"$preset"; says "$(dots status)" "$preset"; says "$(dots diff)" '-20.0'; says_not "$(dots status)" easyeffectsrc; clean
    machine server; choose '"info"'; asks w; until_shows w 'q to stop'; says_not "$(said w)" 'audio'
}

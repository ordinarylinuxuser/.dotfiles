# dots help: every command and its options from the list commands, beside this file, or all about one
# command. Read by bin/dots.
# shellcheck shell=bash

COMMAND_LIST=${BASH_SOURCE[0]%/*}/commands

usage() { # one command, or none for all of them
    awk -F '|' -v one="${1-}" -v all="$([ $# = 0 ] && echo yes)" -v bold="$BOLD" -v name="$TURN" -v option="$GOOD" -v faint="$FAINT" -v off="$PLAIN" '
        # The sign that a line starts with counts too, so that all the words begin in one column
        function row(before, colour, what, args, does, wide, pad) {
            pad = wide - length(before what (args == "" ? "" : " " args)); if (pad < 2) pad = 2
            return before colour what off (args == "" ? "" : " " faint args off) sprintf("%" pad "s", "") does
        }
        /^#/ || /^$/ { next }
        $1 == "command" { mine = $2 == one }
        all {
            if ($1 == "group") print "\n" bold $2 off
            else if ($1 == "command" && $2 == "") print row("", name, "dots", "", $5, 30)
            else if ($1 == "command") print row("  ", name, $2, $3, $5, 30)
            else if ($1 == "option") print row("    ", option, $2, $3, $5, 30)
            else if ($1 == "setting") print row("  ", option, $2, "", $3, 30)
            next
        }
        $1 == "group" || $1 == "setting" { mine = 0 }
        !mine { next }
        $1 == "command" { found = 1; print name bold "dots" ($2 == "" ? "" : " " $2) off ($3 == "" ? "" : " " faint $3 off); print "  " $5 }
        $1 == "more" { more = more "  " $2 "\n" }
        $1 == "option" { options = options row("  ", option, $2, $3, $5, 24) "\n" }
        $1 == "example" { examples = examples "  " name $2 off "\n      " $3 "\n" }
        END {
            if (all) { print "\nAll about one of them: " name "dots help addons" off; exit }
            if (!found) exit 1
            if (more != "") printf "\n%s", more
            if (options != "") printf "\n%sOptions%s\n%s", bold, off, options
            if (examples != "") printf "\n%sExamples%s\n%s", bold, off, examples
        }' "$COMMAND_LIST"
}
# When a command got words that it does not take. Shows only what is about that command.
misused() { # what is wrong
    { usage "$COMMAND"; echo; } >&2
    fail "$1"
}

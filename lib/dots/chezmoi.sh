# The way dots starts chezmoi. Read by bin/dots, before the other parts.
# shellcheck shell=bash

CHANGING=no

# chezmoi, always with our own config and record, never the ones it would look for by itself
cm() {
    local config=$CONFIG record=$RECORD
    [ -f "$config" ] || config=/dev/null
    # Looking makes no record. Only a change does, and that one has to be kept.
    [ -s "$record" ] || [ "$CHANGING" = yes ] || record=$WORK/record.db
    chezmoi --source "$REPO" --working-tree "$CHECKOUT" --config "$config" --config-format toml --persistent-state "$record" \
        --cache "$WORK/cache" --no-pager "$@"
}
